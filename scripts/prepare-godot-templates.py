#!/usr/bin/env python3
"""Fetch the exact official Godot 4.7.2 Windows export templates without downloading other platforms.

The official TPZ is ~1.28 GB. This helper reads its ZIP central directory with HTTP Range
requests, downloads only the selected Windows members in parallel chunks, verifies each
member's ZIP CRC/size, and installs them under the Godot user-data tree. It never edits the
project under test. The full TPZ remains available for an optional SHA-512 spot check.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
import zlib

RELEASE_TAG = "4.7.2-stable"
GODOT_VERSION = "4.7.2.stable"
ASSET_ID = 519686380
ASSET_NAME = "Godot_v4.7.2-stable_export_templates.tpz"
ASSET_SIZE = 1_281_349_702
ASSET_SHA256 = "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011"
ASSET_SHA512 = "ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079"
API_URL = f"https://api.github.com/repos/godotengine/godot/releases/assets/{ASSET_ID}"
USER_AGENT = "se-release-prep-godot-templates/1.0"
ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DATA_ROOT = ROOT / "cache" / "godot-appdata"

# Expected central-directory facts (Windows x64 only). Kept as a guard against selecting
# the wrong member or silently accepting a changed official asset.
EXPECTED = {
    "templates/version.txt": {"csize": 13, "usize": 13, "crc": 1150721213},
    "templates/windows_release_x86_64.exe": {"csize": 37890306, "usize": 109268480, "crc": 518542888},
    "templates/windows_release_x86_64_console.exe": {"csize": 76459, "usize": 188928, "crc": 3009174634},
    "templates/windows_debug_x86_64.exe": {"csize": 34252108, "usize": 103176704, "crc": 2852782436},
    "templates/windows_debug_x86_64_console.exe": {"csize": 76459, "usize": 188928, "crc": 2615479594},
}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def github_token() -> str:
    for key in ("GH_TOKEN", "GITHUB_TOKEN"):
        if os.environ.get(key):
            return os.environ[key]
    try:
        return subprocess.check_output(["gh", "auth", "token"], text=True, timeout=20).strip()
    except Exception as exc:  # noqa: BLE001 - actionable one-line error
        raise RuntimeError("No GitHub token. Run `gh auth login` or set GH_TOKEN/GITHUB_TOKEN.") from exc


def resolve_signed_url(token: str) -> str:
    req = urllib.request.Request(
        API_URL,
        headers={
            "Authorization": f"Bearer {token}",
            "Accept": "application/octet-stream",
            "Range": "bytes=0-0",
            "User-Agent": USER_AGENT,
        },
    )
    opener = urllib.request.build_opener(NoRedirect)
    try:
        with opener.open(req, timeout=30) as resp:
            if resp.status == 200:
                return API_URL
            raise RuntimeError(f"Unexpected asset response HTTP {resp.status}")
    except urllib.error.HTTPError as exc:
        if exc.code in (301, 302, 303, 307, 308) and exc.headers.get("Location"):
            return exc.headers["Location"]
        raise RuntimeError(f"Could not resolve GitHub asset {ASSET_ID}: HTTP {exc.code}") from exc


def get_bytes(url: str, start: int, end: int, timeout: int = 120) -> bytes:
    req = urllib.request.Request(url, headers={"Range": f"bytes={start}-{end}", "User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        if resp.status != 206:
            raise RuntimeError(f"Expected HTTP 206 for range {start}-{end}, got {resp.status}")
        data = resp.read()
    expected = end - start + 1
    if len(data) != expected:
        raise RuntimeError(f"Short range read {start}-{end}: {len(data)} != {expected}")
    return data


def get_with_retry(url: str, start: int, end: int, attempts: int = 7) -> bytes:
    last = None
    for attempt in range(1, attempts + 1):
        try:
            return get_bytes(url, start, end)
        except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, OSError, RuntimeError) as exc:
            last = exc
            if attempt == attempts:
                break
            delay = min(30, 0.75 * (2 ** (attempt - 1)))
            print(f"[templates] range {start}-{end} attempt {attempt} failed ({exc}); retry in {delay:.2f}s", file=sys.stderr)
            time.sleep(delay)
    raise RuntimeError(f"Range {start}-{end} failed after {attempts} attempts: {last}")


def read_central_directory(url: str) -> tuple[dict[str, dict], int]:
    tail_start = ASSET_SIZE - 4096
    tail = get_with_retry(url, tail_start, ASSET_SIZE - 1)
    pos = tail.rfind(b"PK\x05\x06")
    if pos < 0 or pos + 22 > len(tail):
        raise RuntimeError("ZIP EOCD record not found in the last 4 KiB of the official TPZ")
    _, disk, cd_disk, entries_disk, entries_total, cd_size, cd_offset, comment_len = struct.unpack_from("<4s4H2LH", tail, pos)
    if disk or cd_disk or entries_disk != entries_total or comment_len or cd_offset + cd_size > ASSET_SIZE:
        raise RuntimeError("Unexpected ZIP layout; refusing partial extraction")
    cd = get_with_retry(url, cd_offset, cd_offset + cd_size - 1)
    if len(cd) != cd_size:
        raise RuntimeError("Central directory length mismatch")
    members: dict[str, dict] = {}
    p = 0
    for _ in range(entries_total):
        if cd[p:p + 4] != b"PK\x01\x02":
            raise RuntimeError(f"Bad central-directory entry at byte {p}")
        v = struct.unpack_from("<4s6H3L5H2L", cd, p)
        nlen, elen, clen = v[10], v[11], v[12]
        name = cd[p + 46:p + 46 + nlen].decode("utf-8")
        members[name] = {
            "method": v[4],
            "flags": v[3],
            "crc": v[7],
            "csize": v[8],
            "usize": v[9],
            "local_offset": v[16],
        }
        p += 46 + nlen + elen + clen
    if len(members) != entries_total:
        raise RuntimeError("Duplicate or missing central-directory member names")
    return members, tail_start


def member_data_offset(url: str, info: dict) -> int:
    header = get_with_retry(url, info["local_offset"], info["local_offset"] + 29)
    sig, _, _, _, _, _, _, _, _, nlen, elen = struct.unpack("<4s5H3L2H", header)
    if sig != b"PK\x03\x04":
        raise RuntimeError("Bad local ZIP header signature")
    return info["local_offset"] + 30 + nlen + elen


def download_member(url: str, name: str, info: dict, workers: int, chunk_size: int) -> bytes:
    start = member_data_offset(url, info)
    end = start + info["csize"] - 1
    total_chunks = (info["csize"] + chunk_size - 1) // chunk_size
    print(f"[templates] {name}: {info['csize']:,} compressed bytes, {total_chunks} chunks, {workers} workers", flush=True)
    results: dict[int, bytes] = {}
    lock = threading.Lock()

    def one(idx: int) -> tuple[int, bytes]:
        a = start + idx * chunk_size
        b = min(end, a + chunk_size - 1)
        data = get_with_retry(url, a, b)
        with lock:
            done = sum(len(x) for x in results.values()) + len(data)
            results[idx] = data
            if idx == total_chunks - 1 or idx % max(1, total_chunks // 8) == 0 or len(results) == total_chunks:
                print(f"[templates]   {name}: {len(results)}/{total_chunks} chunks, {done * 100 / info['csize']:.0f}%", flush=True)
        return idx, data

    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
        futures = [pool.submit(one, i) for i in range(total_chunks)]
        for fut in concurrent.futures.as_completed(futures):
            fut.result()
    return b"".join(results[i] for i in range(total_chunks))


def verify_and_extract(name: str, info: dict, compressed: bytes, dest: Path, method: int) -> str:
    if method == 0:
        raw = compressed
    elif method == 8:
        raw = zlib.decompress(compressed, -zlib.MAX_WBITS)
    else:
        raise RuntimeError(f"Unsupported compression method {method} for {name}")
    if len(raw) != info["usize"]:
        raise RuntimeError(f"{name}: uncompressed size {len(raw)} != {info['usize']}")
    if zlib.crc32(raw) & 0xFFFFFFFF != info["crc"]:
        raise RuntimeError(f"{name}: ZIP CRC mismatch")
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    tmp.write_bytes(raw)
    os.replace(tmp, dest)
    return hashlib.sha256(raw).hexdigest()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--data-root", type=Path, default=DEFAULT_DATA_ROOT,
                    help="Godot user-data root; installed under Godot/export_templates/<version>")
    ap.add_argument("--include-debug", action="store_true", help="also fetch the x64 debug template")
    ap.add_argument("--workers", type=int, default=20, help="parallel HTTP range workers (default 20)")
    ap.add_argument("--chunk-size", type=int, default=1_048_576, help="range chunk bytes (default 1 MiB)")
    ap.add_argument("--force", action="store_true", help="redownload and replace existing files")
    ap.add_argument("--manifest", type=Path, default=None, help="provenance JSON path")
    ap.add_argument("--output", type=Path, default=None, help="exact template directory to populate")
    ap.add_argument("--members", nargs="+", default=None, help="only fetch these members, e.g. templates/version.txt ...")
    args = ap.parse_args()

    data_root = args.data_root.resolve()
    template_dir = args.output.resolve() if args.output else data_root / ("Godot" if os.name == "nt" else "godot") / "export_templates" / GODOT_VERSION
    if args.members:
        wanted = [m if m.startswith("templates/") else "templates/" + m for m in args.members]
        unknown = [m for m in wanted if m not in EXPECTED]
        if unknown:
            raise RuntimeError(f"unknown template member(s): {unknown}")
    else:
        wanted = ["templates/version.txt", "templates/windows_release_x86_64.exe", "templates/windows_release_x86_64_console.exe"]
        if args.include_debug:
            wanted += ["templates/windows_debug_x86_64.exe", "templates/windows_debug_x86_64_console.exe"]
    template_dir.mkdir(parents=True, exist_ok=True)
    manifest_path = args.manifest or (template_dir.parent / "templates-4.7.2.manifest.json")
    state = {"asset": {"id": ASSET_ID, "name": ASSET_NAME, "size": ASSET_SIZE, "sha256": ASSET_SHA256, "sha512": ASSET_SHA512},
             "version": GODOT_VERSION, "template_dir": str(template_dir), "files": {}}
    if manifest_path.exists():
        try:
            state.update(json.loads(manifest_path.read_text(encoding="utf-8")))
        except Exception:  # noqa: BLE001
            pass

    needed = []
    for name in wanted:
        target_name = Path(name).name
        dest = template_dir / target_name
        expected = EXPECTED[name]
        if dest.exists() and not args.force:
            raw = dest.read_bytes()
            ok = len(raw) == expected["usize"] and (zlib.crc32(raw) & 0xFFFFFFFF) == expected["crc"]
            if ok:
                state["files"][target_name] = {"sha256": hashlib.sha256(raw).hexdigest(), "size": len(raw), "crc32": expected["crc"]}
                print(f"[templates] OK cached {dest} ({len(raw):,} bytes)")
                continue
        needed.append(name)
    if needed:
        token = github_token()
        signed = resolve_signed_url(token)
        members, _ = read_central_directory(signed)
        for name in needed:
            if name not in members:
                raise RuntimeError(f"{name} missing from official TPZ central directory")
            info = members[name]
            for key in ("csize", "usize", "crc"):
                if info[key] != EXPECTED[name][key]:
                    raise RuntimeError(f"{name}: central-directory {key} {info[key]} != pinned {EXPECTED[name][key]}")
            compressed = download_member(signed, name, info, args.workers, args.chunk_size)
            if len(compressed) != info["csize"]:
                raise RuntimeError(f"{name}: compressed length mismatch")
            dest = template_dir / Path(name).name
            digest = verify_and_extract(name, info, compressed, dest, info["method"])
            state["files"][dest.name] = {"sha256": digest, "size": info["usize"], "crc32": info["crc"]}
            print(f"[templates] OK extracted {dest} ({info['usize']:,} bytes, sha256 {digest[:16]}…)", flush=True)
    state["source"] = {"kind": "GitHub release asset, HTTP Range partial ZIP extraction", "asset_id": ASSET_ID, "asset_name": ASSET_NAME}
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(state, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    version_bytes = (template_dir / "version.txt").read_bytes()
    if version_bytes.strip() != GODOT_VERSION.encode():
        raise RuntimeError(f"version.txt is {version_bytes!r}, expected {GODOT_VERSION!r}")
    exe = template_dir / "windows_release_x86_64.exe"
    with exe.open("rb") as f:
        if f.read(2) != b"MZ":
            raise RuntimeError("windows_release_x86_64.exe is not a PE executable")
    print(f"[templates] READY {template_dir} :: version={GODOT_VERSION} release={exe.stat().st_size} bytes")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001 - concise nonzero failure for CI
        print(f"[templates] ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
