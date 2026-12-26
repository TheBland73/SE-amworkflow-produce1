#!/usr/bin/env python3
"""Build the EMBERLINE Windows icon from the project's original hero sprite.

Usage:
  python scripts/make-icon.py --hero <project>/assets/sprites/player/hero_idle.png \
      --out-dir overlay
Outputs icon.png (256x256 RGBA) and icon.ico (16..256 multi-size).
"""
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

S = 4  # supersample the smooth background; keep the pixel-art hero nearest-neighbour


def rounded_mask(size: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return mask


def radial(size: int, color: tuple[int, int, int], alpha: int) -> Image.Image:
    gradient = ImageOps.invert(Image.radial_gradient("L").resize((size, size), Image.Resampling.BICUBIC))
    layer = Image.new("RGBA", (size, size), color + (0,))
    layer.putalpha(gradient.point(lambda v: int(v * alpha / 255)))
    return layer


def make(hero_path: Path, size: int = 256) -> Image.Image:
    big = size * S
    canvas = Image.new("RGBA", (big, big), (8, 24, 38, 255))
    px = canvas.load()
    top, bottom = (6, 22, 36), (15, 58, 69)
    for y in range(big):
        t = y / (big - 1)
        row = tuple(int(top[i] * (1 - t) + bottom[i] * t) for i in range(3)) + (255,)
        for x in range(big):
            px[x, y] = row

    # Soft teal and ember glows, centered slightly behind the hero.
    canvas.alpha_composite(radial(int(big * 0.92), (35, 205, 190), 72), (int(big * 0.04), int(big * 0.33)))
    canvas.alpha_composite(radial(int(big * 0.72), (255, 101, 53), 225), (int(big * 0.30), int(big * 0.09)))

    draw = ImageDraw.Draw(canvas, "RGBA")
    # Ember sun ring behind the hero: warm center for contrast against the teal armor.
    cx, cy = int(big * 0.535), int(big * 0.415)
    for radius, color in [(int(big * 0.275), (40, 16, 22, 255)), (int(big * 0.255), (255, 105, 53, 255)),
                          (int(big * 0.205), (255, 179, 71, 235)), (int(big * 0.145), (255, 229, 153, 210))]:
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=color)

    # Subtle pixel grid / scanline texture.
    for g in range(0, big, 16 * S):
        draw.line((0, g, big, g), fill=(4, 18, 30, 32), width=S)
        draw.line((g, 0, g, big), fill=(4, 18, 30, 20), width=S)
    # A few sparks in the corners.
    for sx, sy, ss, col in [(0.11, 0.21, 5, (255, 184, 77, 235)), (0.86, 0.16, 4, (114, 245, 221, 230)),
                            (0.85, 0.73, 5, (255, 133, 71, 230)), (0.12, 0.75, 3, (255, 213, 128, 220)),
                            (0.25, 0.11, 3, (114, 245, 221, 200)), (0.72, 0.86, 3, (255, 213, 128, 200))]:
        x, y, ss = int(big * sx), int(big * sy), ss * S
        draw.rectangle((x, y, x + ss, y + ss), fill=col)

    # Rounded app tile + double frame.
    mask = rounded_mask(big, int(big * 0.18))
    canvas.putalpha(mask)
    rim = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim)
    rd.rounded_rectangle((int(big * 0.022), int(big * 0.022), big - int(big * 0.022) - 1, big - int(big * 0.022) - 1),
                         radius=int(big * 0.165), outline=(76, 224, 204, 235), width=int(big * 0.016))
    rd.rounded_rectangle((int(big * 0.048), int(big * 0.048), big - int(big * 0.048) - 1, big - int(big * 0.048) - 1),
                         radius=int(big * 0.143), outline=(255, 152, 74, 120), width=int(big * 0.006))
    canvas.alpha_composite(rim)
    # Small diagonal glass highlight in the upper-left.
    gloss = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(gloss).polygon([(0, 0), (int(big * 0.48), 0), (0, int(big * 0.48))], fill=(190, 255, 245, 18))
    gloss.putalpha(Image.composite(gloss.getchannel("A"), Image.new("L", (big, big), 0), mask))
    canvas.alpha_composite(gloss)

    bg = canvas.resize((size, size), Image.Resampling.LANCZOS)
    bg.putalpha(rounded_mask(size, int(size * 0.18)))
    out = bg.copy()

    # Crisp nearest-neighbour hero, scaled 6x (24x32 -> 144x192).
    hero = Image.open(hero_path).convert("RGBA")
    hero = hero.resize((hero.width * 6, hero.height * 6), Image.Resampling.NEAREST)
    hx, hy = (size - hero.width) // 2, 30
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).ellipse((58, 211, 198, 231), fill=(0, 8, 16, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(4))
    out.alpha_composite(shadow)
    out.alpha_composite(hero, (hx, hy))
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--hero", type=Path, required=True)
    ap.add_argument("--out-dir", type=Path, required=True)
    args = ap.parse_args()
    args.out_dir.mkdir(parents=True, exist_ok=True)
    icon = make(args.hero)
    png = args.out_dir / "icon.png"
    ico = args.out_dir / "icon.ico"
    icon.save(png, "PNG", optimize=True)
    # Pillow writes each requested size as a PNG-compressed ICO frame.
    icon.save(ico, format="ICO", sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)], bitmap_format="png")
    print(f"icon.png {png.stat().st_size} bytes {icon.size}; icon.ico {ico.stat().st_size} bytes")


if __name__ == "__main__":
    main()
