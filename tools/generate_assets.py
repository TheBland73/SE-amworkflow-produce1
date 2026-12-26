#!/usr/bin/env python3
"""EMBERLINE original asset forge.

Every bitmap and sound in assets/ is synthesized here from hand-authored pixel
geometry and oscillators. No external artwork, samples, fonts or trademarks.
Run from the game project root with a Python that provides Pillow.
"""
from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPR = ROOT / "assets" / "sprites"
TILES = ROOT / "assets" / "tiles"
AUDIO = ROOT / "assets" / "audio"


def rgba(hex_color: str, alpha: int = 255):
    h = hex_color.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def rect(d: ImageDraw.ImageDraw, x0, y0, x1, y1, color):
    if x1 >= x0 and y1 >= y0:
        d.rectangle((x0, y0, x1, y1), fill=color)


def poly(d: ImageDraw.ImageDraw, pts, color):
    d.polygon(pts, fill=color)


def save(img: Image.Image, folder: Path, name: str):
    img.save(folder / name, "PNG")


def scale2(img: Image.Image, factor: int = 2) -> Image.Image:
    return img.resize((img.width * factor, img.height * factor), Image.Resampling.NEAREST)


# --------------------------------------------------------------------------
# EMBER RUNNER // teal ceramic armour, amber visor, trailing orange scarf
# --------------------------------------------------------------------------
O = rgba("#091421")
A = rgba("#19A99E")
A2 = rgba("#0E7183")
H = rgba("#72F5DD")
D = rgba("#0A465D")
V = rgba("#FFD166")
V2 = rgba("#FFF4C4")
S = rgba("#FF783D")
S2 = rgba("#B93F35")
G = rgba("#D7E4E8")
G2 = rgba("#718AA3")
K = rgba("#26324C")
K2 = rgba("#526789")
W = rgba("#FFF9E8")


def hero_upper(d: ImageDraw.ImageDraw, pose: str):
    # Scarf tail, flowing with momentum.
    if pose == "idle":
        rect(d, 0, 11, 7, 15, O)
        rect(d, 1, 12, 6, 14, S)
        rect(d, 1, 14, 4, 14, S2)
        rect(d, 2, 12, 4, 12, V2)
    elif pose == "run_0":
        rect(d, 0, 8, 7, 13, O)
        rect(d, 1, 9, 7, 11, S)
        rect(d, 0, 11, 4, 12, S2)
        rect(d, 2, 9, 5, 9, V2)
    elif pose == "run_1":
        rect(d, 0, 9, 7, 16, O)
        rect(d, 1, 10, 7, 12, S)
        rect(d, 0, 13, 4, 15, S2)
        rect(d, 2, 10, 5, 10, V2)
    else:
        rect(d, 0, 6, 8, 14, O)
        rect(d, 1, 7, 7, 10, S)
        rect(d, 0, 10, 5, 13, S2)
        rect(d, 2, 7, 6, 7, V2)
    # Rear arm tucked behind the torso.
    rect(d, 3, 15, 7, 22, O)
    rect(d, 4, 16, 6, 20, A2)
    rect(d, 4, 18, 6, 18, H)
    # Helmet shell.
    rect(d, 10, 2, 16, 2, O)
    rect(d, 8, 3, 18, 3, O)
    rect(d, 7, 4, 19, 11, O)
    rect(d, 8, 12, 18, 13, O)
    rect(d, 10, 3, 16, 3, A)
    rect(d, 9, 4, 17, 4, A)
    rect(d, 8, 5, 18, 11, A)
    rect(d, 9, 5, 14, 6, H)
    rect(d, 9, 5, 10, 9, H)
    rect(d, 8, 11, 18, 11, A2)
    rect(d, 9, 12, 16, 12, D)
    # Amber visor wraps toward the facing edge.
    rect(d, 12, 5, 19, 10, O)
    rect(d, 13, 6, 19, 9, D)
    rect(d, 13, 7, 19, 9, V)
    rect(d, 15, 7, 18, 7, V2)
    rect(d, 13, 9, 19, 9, S2)
    rect(d, 18, 8, 19, 8, V2)
    # Side comms unit and energy crest.
    rect(d, 8, 7, 9, 10, O)
    rect(d, 8, 8, 8, 9, S)
    rect(d, 11, 2, 12, 2, S)
    # Torso shell with inset chest reactor.
    rect(d, 6, 13, 17, 24, O)
    rect(d, 7, 14, 16, 22, A)
    rect(d, 7, 18, 16, 22, A2)
    rect(d, 8, 15, 12, 16, H)
    rect(d, 8, 17, 9, 21, H)
    rect(d, 11, 16, 11, 21, D)
    rect(d, 13, 17, 15, 20, O)
    rect(d, 14, 17, 14, 17, V2)
    rect(d, 13, 18, 15, 18, V)
    rect(d, 14, 19, 14, 19, V2)
    rect(d, 15, 19, 15, 19, S)
    rect(d, 7, 22, 16, 24, O)
    rect(d, 8, 23, 15, 23, K2)
    rect(d, 12, 22, 14, 23, V)
    rect(d, 13, 22, 13, 22, V2)
    # Scarf collar sits over the neck joint.
    rect(d, 6, 11, 15, 14, O)
    rect(d, 7, 12, 14, 13, S)
    rect(d, 10, 12, 14, 12, S2)
    rect(d, 8, 12, 9, 12, V2)


def hero_legs(d: ImageDraw.ImageDraw, pose: str):
    if pose == "idle":
        rect(d, 7, 22, 11, 30, O)
        rect(d, 8, 23, 10, 27, A2)
        rect(d, 8, 23, 8, 26, A)
        rect(d, 7, 27, 11, 30, K)
        rect(d, 8, 27, 10, 28, K2)
        rect(d, 11, 22, 17, 30, O)
        rect(d, 12, 23, 15, 27, A)
        rect(d, 12, 23, 13, 26, H)
        rect(d, 15, 24, 15, 27, A2)
        rect(d, 11, 27, 17, 30, K)
        rect(d, 12, 27, 16, 28, K2)
        rect(d, 14, 29, 16, 29, G2)
    elif pose == "run_0":
        # Rear leg drives back-left, front leg reaches right.
        rect(d, 7, 22, 11, 25, O)
        rect(d, 5, 23, 9, 26, O)
        rect(d, 3, 25, 7, 29, O)
        rect(d, 2, 27, 8, 30, O)
        rect(d, 8, 23, 10, 23, A2)
        rect(d, 6, 24, 8, 24, A2)
        rect(d, 5, 25, 7, 27, A2)
        rect(d, 5, 25, 5, 26, A)
        rect(d, 3, 27, 7, 29, K)
        rect(d, 4, 27, 7, 27, K2)
        rect(d, 11, 22, 16, 25, O)
        rect(d, 12, 24, 19, 28, O)
        rect(d, 14, 26, 21, 30, O)
        rect(d, 12, 23, 15, 24, A)
        rect(d, 12, 23, 13, 24, H)
        rect(d, 13, 25, 18, 27, A)
        rect(d, 16, 25, 18, 27, A2)
        rect(d, 15, 28, 20, 29, K)
        rect(d, 16, 28, 19, 28, K2)
        rect(d, 19, 29, 20, 29, G2)
    elif pose == "run_1":
        # Passing stride: rear boot planted, front knee lifted.
        rect(d, 6, 22, 11, 26, O)
        rect(d, 5, 25, 11, 30, O)
        rect(d, 8, 23, 10, 25, A2)
        rect(d, 7, 26, 10, 27, A2)
        rect(d, 5, 27, 11, 29, K)
        rect(d, 6, 27, 10, 27, K2)
        rect(d, 12, 22, 17, 27, O)
        rect(d, 13, 25, 20, 30, O)
        rect(d, 12, 23, 15, 25, A)
        rect(d, 12, 23, 13, 25, H)
        rect(d, 15, 24, 16, 26, A2)
        rect(d, 14, 26, 18, 27, A2)
        rect(d, 14, 27, 19, 29, K)
        rect(d, 15, 27, 18, 27, K2)
        rect(d, 17, 29, 19, 29, G2)
    else:
        # Airborne tuck, knees bent away from the hip.
        rect(d, 6, 22, 11, 27, O)
        rect(d, 4, 25, 10, 30, O)
        rect(d, 7, 23, 10, 25, A2)
        rect(d, 5, 26, 9, 28, A2)
        rect(d, 5, 26, 5, 27, A)
        rect(d, 4, 27, 9, 29, K)
        rect(d, 5, 27, 8, 27, K2)
        rect(d, 3, 29, 4, 29, G2)
        rect(d, 11, 22, 17, 28, O)
        rect(d, 12, 25, 20, 30, O)
        rect(d, 12, 23, 16, 26, A)
        rect(d, 12, 23, 13, 25, H)
        rect(d, 17, 24, 17, 26, A2)
        rect(d, 13, 26, 18, 28, A2)
        rect(d, 13, 27, 19, 29, K)
        rect(d, 14, 27, 18, 27, K2)
        rect(d, 17, 29, 19, 29, G2)


def hero_weapon(d: ImageDraw.ImageDraw):
    # Forward arm, gauntlet and pulse carbine.
    rect(d, 15, 15, 19, 20, O)
    rect(d, 16, 16, 18, 19, A)
    rect(d, 16, 16, 17, 17, H)
    rect(d, 17, 18, 19, 19, S2)
    rect(d, 16, 18, 18, 19, V2)
    rect(d, 17, 16, 23, 20, O)
    rect(d, 18, 17, 22, 18, G)
    rect(d, 21, 17, 22, 17, W)
    rect(d, 18, 19, 21, 19, G2)
    rect(d, 19, 19, 19, 19, V2)
    rect(d, 23, 18, 23, 18, V)
    rect(d, 18, 20, 19, 22, O)
    rect(d, 18, 20, 19, 21, G2)
    rect(d, 18, 21, 18, 21, V)


def make_hero():
    for pose in ("idle", "run_0", "run_1", "jump"):
        img = Image.new("RGBA", (24, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        hero_legs(d, pose)
        hero_upper(d, pose)
        hero_weapon(d)
        save(img, SPR / "player", f"hero_{pose}.png")
    # Compact crouch frame: 24x20 pixels, bottom-aligned in the engine.
    img = Image.new("RGBA", (24, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rect(d, 0, 9, 7, 14, O)
    rect(d, 1, 10, 6, 12, S)
    rect(d, 1, 12, 4, 13, S2)
    rect(d, 2, 10, 5, 10, V2)
    rect(d, 3, 15, 7, 18, O)
    rect(d, 4, 16, 6, 17, A2)
    rect(d, 5, 15, 19, 19, O)
    rect(d, 6, 16, 11, 18, A2)
    rect(d, 12, 17, 19, 18, K)
    rect(d, 13, 17, 18, 17, K2)
    rect(d, 6, 18, 10, 18, K)
    rect(d, 7, 18, 9, 18, K2)
    rect(d, 6, 10, 17, 18, O)
    rect(d, 7, 11, 16, 16, A)
    rect(d, 7, 14, 16, 16, A2)
    rect(d, 8, 12, 12, 13, H)
    rect(d, 11, 12, 11, 16, D)
    rect(d, 12, 17, 14, 17, V)
    rect(d, 10, 1, 16, 1, O)
    rect(d, 8, 2, 18, 2, O)
    rect(d, 7, 3, 19, 9, O)
    rect(d, 10, 2, 16, 2, A)
    rect(d, 9, 3, 17, 3, A)
    rect(d, 8, 4, 18, 9, A)
    rect(d, 9, 4, 14, 5, H)
    rect(d, 9, 4, 10, 8, H)
    rect(d, 8, 9, 18, 9, A2)
    rect(d, 12, 5, 19, 9, O)
    rect(d, 13, 6, 19, 8, D)
    rect(d, 13, 7, 19, 8, V)
    rect(d, 15, 7, 18, 7, V2)
    rect(d, 8, 7, 8, 9, S)
    rect(d, 6, 9, 15, 12, O)
    rect(d, 7, 10, 14, 11, S)
    rect(d, 10, 10, 14, 10, S2)
    rect(d, 15, 13, 19, 17, O)
    rect(d, 16, 14, 18, 16, A)
    rect(d, 16, 14, 17, 14, H)
    rect(d, 17, 15, 19, 16, V2)
    rect(d, 17, 13, 23, 17, O)
    rect(d, 18, 14, 22, 15, G)
    rect(d, 21, 14, 22, 14, W)
    rect(d, 18, 16, 21, 16, G2)
    rect(d, 19, 16, 19, 16, V2)
    rect(d, 23, 15, 23, 15, V)
    save(img, SPR / "player", "hero_crouch.png")


# --------------------------------------------------------------------------
# CRIMSON SENTINEL // horned patrol trooper, jagged silhouette, amber eye
# --------------------------------------------------------------------------
def make_patrol():
    P_OUT = rgba("#1B0D24")
    P_RED = rgba("#B83252")
    P_HI = rgba("#F15C6C")
    P_SHA = rgba("#6D2147")
    P_PINK = rgba("#FF9B9B")
    P_AMB = rgba("#FFD166")
    P_HAZ = rgba("#FFAE3D")
    P_STEEL = rgba("#6E7797")
    P_DARK = rgba("#303048")
    P_CYAN = rgba("#69F0D0")
    for frame in range(2):
        img = Image.new("RGBA", (24, 28), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        back_shift = -3 if frame == 0 else 0
        front_shift = 2 if frame == 0 else 0
        # Heavy boots and greaves.
        rect(d, 4 + back_shift, 20, 10 + back_shift, 27, P_OUT)
        rect(d, 5 + back_shift, 21, 9 + back_shift, 24, P_SHA)
        rect(d, 4 + back_shift, 24, 10 + back_shift, 26, P_DARK)
        rect(d, 5 + back_shift, 24, 9 + back_shift, 24, P_STEEL)
        rect(d, 13 + front_shift, 20, 19 + front_shift, 27, P_OUT)
        rect(d, 14 + front_shift, 21, 18 + front_shift, 24, P_RED)
        rect(d, 14 + front_shift, 21, 15 + front_shift, 24, P_HI)
        rect(d, 13 + front_shift, 24, 20 + front_shift, 26, P_DARK)
        rect(d, 14 + front_shift, 24, 19 + front_shift, 24, P_STEEL)
        # Rear power pack and coolant tube.
        rect(d, 2, 10, 7, 20, P_OUT)
        rect(d, 3, 11, 5, 19, P_SHA)
        rect(d, 3, 13, 4, 14, P_CYAN)
        rect(d, 3, 16, 4, 17, P_CYAN)
        # Hunched crimson cuirass.
        rect(d, 4, 9, 19, 22, P_OUT)
        rect(d, 5, 10, 18, 21, P_RED)
        rect(d, 5, 17, 18, 21, P_SHA)
        rect(d, 6, 11, 11, 14, P_HI)
        rect(d, 6, 12, 10, 12, P_PINK)
        rect(d, 12, 12, 13, 20, P_SHA)
        rect(d, 14, 12, 17, 15, P_RED)
        # Hazard-yellow chest chevrons.
        for i in range(3):
            rect(d, 6 + i * 2, 15, 7 + i * 2, 16, P_HAZ)
            rect(d, 7 + i * 2, 17, 8 + i * 2, 18, P_OUT)
        rect(d, 15, 16, 17, 16, P_AMB)
        rect(d, 17, 17, 18, 17, P_AMB)
        # Bull-like helmet with swept pale horns.
        rect(d, 9, 3, 18, 11, P_OUT)
        rect(d, 11, 4, 16, 4, P_RED)
        rect(d, 10, 5, 17, 10, P_RED)
        rect(d, 11, 5, 14, 6, P_HI)
        rect(d, 11, 8, 18, 9, P_OUT)
        rect(d, 14, 8, 18, 8, P_AMB)
        rect(d, 16, 8, 17, 8, P_PINK)
        rect(d, 12, 10, 16, 10, P_SHA)
        rect(d, 6, 3, 10, 5, P_OUT)
        rect(d, 7, 2, 9, 3, P_STEEL)
        rect(d, 7, 2, 8, 2, P_PINK)
        rect(d, 8, 4, 10, 5, P_STEEL)
        rect(d, 18, 4, 20, 6, P_OUT)
        rect(d, 19, 3, 20, 4, P_STEEL)
        rect(d, 20, 2, 20, 2, P_PINK)
        # Forward pauldron and arm.
        rect(d, 15, 10, 22, 15, P_OUT)
        rect(d, 16, 11, 21, 14, P_HI)
        rect(d, 16, 11, 19, 11, P_PINK)
        rect(d, 17, 14, 21, 14, P_SHA)
        rect(d, 16, 15, 21, 20, P_OUT)
        rect(d, 17, 16, 20, 19, P_SHA)
        rect(d, 18, 18, 21, 20, P_DARK)
        # Boxy rivet cannon.
        rect(d, 17, 16, 23, 21, P_OUT)
        rect(d, 18, 17, 22, 19, P_STEEL)
        rect(d, 21, 17, 22, 17, P_PINK)
        rect(d, 19, 19, 20, 19, P_AMB)
        rect(d, 23, 18, 23, 18, P_AMB)
        rect(d, 17, 20, 18, 21, P_DARK)
        save(img, SPR / "enemies", f"patrol_{frame}.png")


# --------------------------------------------------------------------------
# PRISM TURRET // violet iron pillbox, hazard collar, hot magenta lens
# --------------------------------------------------------------------------
def make_turret():
    T_OUT = rgba("#160D2B")
    T_V = rgba("#5B3B82")
    T_HI = rgba("#A17AD6")
    T_D = rgba("#35224F")
    T_Y = rgba("#FFBE4D")
    T_Y2 = rgba("#FFE4A1")
    T_M = rgba("#FF4F7B")
    T_M2 = rgba("#FFD0DC")
    T_C = rgba("#52E5E0")
    img = Image.new("RGBA", (26, 28), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Splayed stabiliser feet.
    rect(d, 3, 23, 22, 27, T_OUT)
    rect(d, 4, 24, 21, 26, T_D)
    rect(d, 5, 24, 10, 25, T_V)
    rect(d, 15, 24, 20, 25, T_V)
    rect(d, 10, 25, 15, 26, T_Y)
    rect(d, 11, 25, 13, 25, T_Y2)
    # Pedestal with inset channels.
    rect(d, 7, 18, 18, 25, T_OUT)
    rect(d, 8, 19, 17, 24, T_V)
    rect(d, 8, 19, 9, 23, T_HI)
    rect(d, 15, 20, 17, 24, T_D)
    rect(d, 10, 21, 12, 23, T_D)
    rect(d, 11, 21, 11, 22, T_C)
    # Faceted turret shell.
    rect(d, 7, 6, 18, 7, T_OUT)
    rect(d, 6, 7, 19, 18, T_OUT)
    rect(d, 5, 9, 20, 17, T_OUT)
    rect(d, 7, 7, 18, 8, T_V)
    rect(d, 6, 8, 19, 16, T_V)
    rect(d, 6, 8, 10, 10, T_HI)
    rect(d, 7, 7, 11, 7, T_HI)
    rect(d, 13, 11, 16, 15, T_D)
    rect(d, 15, 12, 19, 17, T_D)
    rect(d, 7, 15, 19, 17, T_D)
    # Hazard collar across the brow.
    rect(d, 5, 16, 20, 19, T_OUT)
    rect(d, 6, 17, 19, 18, T_Y)
    for x in (6, 10, 14, 18):
        rect(d, x, 17, x + 1, 18, T_OUT)
    rect(d, 8, 17, 8, 17, T_Y2)
    rect(d, 16, 17, 16, 17, T_Y2)
    # Red-hot optic in a dark socket.
    rect(d, 11, 10, 15, 16, T_OUT)
    rect(d, 12, 11, 14, 15, T_M)
    rect(d, 12, 11, 13, 12, T_M2)
    rect(d, 13, 14, 14, 15, T_Y)
    rect(d, 7, 12, 8, 14, T_C)
    rect(d, 17, 12, 18, 13, T_C)
    # Crown antenna / field projector.
    rect(d, 11, 3, 14, 6, T_OUT)
    rect(d, 12, 4, 13, 6, T_HI)
    rect(d, 12, 2, 13, 2, T_C)
    rect(d, 4, 11, 6, 15, T_OUT)
    rect(d, 19, 11, 21, 15, T_OUT)
    save(img, SPR / "enemies", "turret_base.png")
    # Forward-facing barrel: the engine places its left edge on the pivot.
    img = Image.new("RGBA", (24, 10), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rect(d, 0, 1, 23, 8, T_OUT)
    rect(d, 1, 2, 21, 7, T_D)
    rect(d, 2, 2, 20, 4, T_V)
    rect(d, 3, 3, 16, 3, T_HI)
    rect(d, 7, 2, 9, 7, T_Y)
    rect(d, 8, 2, 9, 3, T_Y2)
    rect(d, 10, 5, 19, 6, T_OUT)
    rect(d, 14, 5, 16, 6, T_C)
    rect(d, 20, 1, 23, 8, T_OUT)
    rect(d, 21, 2, 22, 7, T_M)
    rect(d, 21, 3, 21, 4, T_M2)
    rect(d, 23, 4, 23, 5, T_Y2)
    save(img, SPR / "enemies", "turret_barrel.png")


# --------------------------------------------------------------------------
# RAZOR WISP // violet dive drone with lime blade wings and cyan exhaust
# --------------------------------------------------------------------------
def make_diver():
    D_OUT = rgba("#170D38")
    D_V = rgba("#6A42C9")
    D_HI = rgba("#A988F5")
    D_D = rgba("#3E2784")
    D_L = rgba("#B7F55D")
    D_L2 = rgba("#EAFFA8")
    D_R = rgba("#FF466C")
    D_R2 = rgba("#FFD0D8")
    D_T = rgba("#3DE1FF")
    D_Y = rgba("#FFD166")
    frames = []
    for frame in range(2):
        img = Image.new("RGBA", (28, 20), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        up = frame == 0
        if up:
            left_out = [(11, 8), (4, 1), (0, 2), (2, 6), (3, 9), (9, 12)]
            left_fill = [(10, 8), (4, 3), (2, 3), (3, 6), (4, 8), (9, 10)]
            right_out = [(16, 8), (23, 1), (27, 2), (25, 6), (24, 9), (18, 12)]
            right_fill = [(17, 8), (23, 3), (25, 3), (24, 6), (23, 8), (18, 10)]
        else:
            left_out = [(10, 10), (3, 10), (0, 15), (2, 17), (8, 15), (12, 13)]
            left_fill = [(10, 11), (4, 12), (2, 15), (4, 16), (8, 14), (11, 13)]
            right_out = [(17, 10), (24, 10), (27, 15), (25, 17), (19, 15), (15, 13)]
            right_fill = [(17, 11), (23, 12), (25, 15), (23, 16), (19, 14), (16, 13)]
        poly(d, left_out, D_OUT)
        poly(d, left_fill, D_L)
        poly(d, right_out, D_OUT)
        poly(d, right_fill, D_L)
        # Metallic wing ribs and edge glints.
        if up:
            rect(d, 3, 4, 8, 5, D_L2)
            rect(d, 4, 6, 7, 8, D_D)
            rect(d, 19, 4, 24, 5, D_L2)
            rect(d, 20, 6, 23, 8, D_D)
        else:
            rect(d, 2, 14, 8, 15, D_L2)
            rect(d, 4, 12, 7, 14, D_D)
            rect(d, 19, 14, 25, 15, D_L2)
            rect(d, 20, 12, 23, 14, D_D)
        # Dorsal fins.
        rect(d, 11, 4, 13, 7, D_OUT)
        rect(d, 12, 5, 12, 6, D_HI)
        rect(d, 16, 3, 17, 7, D_OUT)
        rect(d, 16, 4, 17, 5, D_Y)
        # Armoured core.
        rect(d, 9, 7, 18, 14, D_OUT)
        rect(d, 10, 8, 17, 13, D_V)
        rect(d, 11, 8, 14, 9, D_HI)
        rect(d, 10, 12, 17, 13, D_D)
        rect(d, 12, 10, 13, 11, D_Y)
        # Cyclops sensor facing right.
        rect(d, 14, 8, 19, 11, D_OUT)
        rect(d, 15, 8, 18, 10, D_R)
        rect(d, 16, 8, 17, 8, D_R2)
        rect(d, 18, 9, 19, 10, D_Y)
        # Exhaust nozzle and pixel plasma.
        rect(d, 5, 9, 9, 12, D_OUT)
        rect(d, 6, 10, 8, 11, D_T)
        rect(d, 3, 10, 5, 11, D_T)
        rect(d, 1, 11, 3, 11, D_V)
        save(img, SPR / "enemies", f"diver_{frame}.png")
        frames.append(img)


# --------------------------------------------------------------------------
# Terrain: low-resolution motifs doubled with nearest-neighbour for chunky px
# --------------------------------------------------------------------------
def hnoise(x, y, seed):
    n = (x * 374761393 + y * 668265263 + seed * 982451653) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 0xFF


def make_moss_tiles():
    grass = rgba("#7CE8A4")
    grass_hi = rgba("#D2FFD9")
    grass_d = rgba("#31AE87")
    moss_d = rgba("#1C746C")
    soil = rgba("#143945")
    soil_l = rgba("#1A4952")
    soil_d = rgba("#0C2935")
    stone = rgba("#24606A")
    stone_hi = rgba("#3B8A8B")
    root = rgba("#E7A65A")
    # Top tile.
    img = Image.new("RGBA", (32, 32), soil)
    px = img.load()
    for y in range(32):
        for x in range(32):
            t = hnoise(x, y, 11)
            if y <= 2:
                px[x, y] = grass if t > 50 else grass_hi
            elif y <= 5:
                px[x, y] = grass_d if (t > 85 or (x + y) % 5) else grass
            elif y <= 7:
                px[x, y] = moss_d if t > 70 else grass_d
            else:
                if y == 8 + ((x * 7 + 3) % 3) and t > 120:
                    px[x, y] = moss_d
                elif t < 42:
                    px[x, y] = soil_l
                elif t > 225:
                    px[x, y] = soil_d
    d = ImageDraw.Draw(img)
    # Dripping moss tongues.
    for x, dep in ((2, 12), (9, 10), (16, 13), (22, 10), (28, 12)):
        rect(d, x, 6, x + 1, dep, moss_d)
        rect(d, x, 6, x, 7, grass_d)
        rect(d, x, dep + 1, x, dep + 1, soil_d)
    # Rounded cobbles embedded in the bank.
    for x, y, w in ((3, 14, 9), (15, 15, 11), (27, 13, 7), (0, 24, 8), (11, 24, 12), (25, 25, 8)):
        rect(d, x, y, x + w - 1, y + 5, soil_d)
        rect(d, x + 1, y + 1, x + w - 2, y + 4, stone)
        rect(d, x + 2, y + 1, x + w - 3, y + 1, stone_hi)
        px[(x + w - 2) % 32, y + 4] = soil_l
    # Exposed little roots.
    for x, y in ((6, 11), (7, 12), (7, 13), (23, 10), (24, 11), (24, 12), (18, 22), (19, 23)):
        px[x, y] = root
    save(scale2(img), TILES, "tile_top_moss.png")
    # Repeating body tile (no grass cap, tiles seamlessly).
    img = Image.new("RGBA", (32, 32), soil)
    px = img.load()
    for y in range(32):
        for x in range(32):
            t = hnoise(x, y, 23)
            if t < 24:
                px[x, y] = soil_l
            elif t > 235:
                px[x, y] = soil_d
    d = ImageDraw.Draw(img)
    for row, y in enumerate((1, 11, 21)):
        off = 0 if row % 2 == 0 else 7
        for start in range(-off, 32, 16):
            x = start % 32
            for k in range(13):
                xx = (x + k) % 32
                px[xx, y] = soil_d
                if k < 11 and y + 8 < 32:
                    px[xx, y + 8] = soil_d
            for k in range(1, 12):
                for yy in range(y + 1, min(y + 8, 32)):
                    xx = (x + k) % 32
                    val = hnoise(xx, yy, 7)
                    px[xx, yy] = stone if val > 80 else soil_l
                px[(x + 1) % 32, y + 1] = stone_hi if y > 8 else stone
            # Tiny fossil flecks.
            if row == 1:
                px[(x + 6) % 32, y + 4] = moss_d
                px[(x + 7) % 32, y + 4] = root
                px[(x + 7) % 32, y + 5] = root
    save(scale2(img), TILES, "tile_body_moss.png")
    # One-way platform strip 24x12 -> 48x24.
    img = Image.new("RGBA", (24, 12), rgba("#0A222C"))
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, 23, 0, grass_hi)
    rect(d, 0, 1, 23, 2, grass)
    rect(d, 0, 3, 23, 4, grass_d)
    rect(d, 0, 5, 23, 7, stone)
    rect(d, 0, 5, 23, 5, stone_hi)
    rect(d, 0, 8, 23, 8, soil_d)
    rect(d, 0, 9, 23, 11, rgba("#123440"))
    for x in (2, 7, 13, 18):
        rect(d, x, 5, x, 5, grass_d)
    for x, ln in ((3, 10), (10, 11), (17, 9), (21, 10)):
        rect(d, x, 8, x, ln, moss_d)
    rect(d, 5, 6, 5, 7, root)
    rect(d, 15, 6, 15, 7, root)
    save(scale2(img), TILES, "platform_moss.png")


def make_foundry_tiles():
    hot = rgba("#FF8A4C")
    hot_hi = rgba("#FFE08A")
    hot_d = rgba("#D45337")
    iron = rgba("#3B263B")
    iron_l = rgba("#523549")
    iron_d = rgba("#241725")
    plate = rgba("#4A2D42")
    bolt = rgba("#D6A15C")
    cyan = rgba("#53E0D2")
    img = Image.new("RGBA", (32, 32), iron_d)
    px = img.load()
    for y in range(32):
        for x in range(32):
            t = hnoise(x, y, 41)
            px[x, y] = plate if t > 100 else (iron if t > 30 else iron_d)
    d = ImageDraw.Draw(img)
    # Glowing furnace lip.
    rect(d, 0, 0, 31, 0, hot_hi)
    rect(d, 0, 1, 31, 2, hot)
    for x in range(32):
        px[x, 1] = hot_hi if hnoise(x, 1, 4) > 170 else hot
        px[x, 3] = hot_d if hnoise(x, 2, 4) > 90 else hot
    rect(d, 0, 4, 31, 5, rgba("#2B1725"))
    rect(d, 0, 6, 31, 7, iron_l)
    # Rivets on the upper beam.
    for x in (3, 11, 19, 27):
        px[x, 6] = bolt
        px[x + 1, 6] = hot_hi
    # Heat fissures running into the plating.
    for pts in (
        ((4, 9), (4, 11), (5, 12), (5, 14), (7, 15), (7, 17), (6, 18), (6, 20)),
        ((15, 10), (15, 12), (14, 13), (14, 16), (16, 17), (16, 19), (15, 20), (15, 23)),
        ((23, 8), (23, 10), (24, 11), (24, 13), (25, 14), (25, 16)),
        ((29, 12), (29, 15), (28, 16), (28, 18)),
    ):
        for (x, y) in pts:
            px[x, y] = hot
        for (x, y) in pts[::3]:
            px[x, y + 1 if y + 1 < 32 else y] = hot_d
        for (x, y) in pts[1::4]:
            px[x, y] = hot_hi
    # Heavy plate seams.
    rect(d, 0, 26, 31, 26, iron_d)
    rect(d, 12, 8, 12, 13, iron_d)
    rect(d, 13, 8, 13, 13, iron_l)
    rect(d, 21, 19, 21, 25, iron_d)
    rect(d, 22, 19, 22, 25, iron_l)
    for x, y in ((2, 22), (10, 11), (18, 26), (27, 21)):
        px[x, y] = bolt
        px[x + 1, y + 1] = iron_d
    save(scale2(img), TILES, "tile_top_foundry.png")
    # Repeating riveted metal body.
    img = Image.new("RGBA", (32, 32), plate)
    px = img.load()
    for y in range(32):
        for x in range(32):
            t = hnoise(x, y, 57)
            px[x, y] = rgba("#41283D") if t > 90 else (iron if t > 28 else rgba("#2B1A2C"))
    d = ImageDraw.Draw(img)
    for row, y in enumerate((-1, 10, 21)):
        rect(d, 0, y, 31, y, iron_d)
        rect(d, 0, y + 1, 31, y + 1, iron_l)
        off = 0 if row % 2 == 0 else 10
        for x in range(-off, 32, 20):
            xx = x % 32
            rect(d, xx, y, xx, y + 9, iron_d)
            for yy in (y + 3, y + 7):
                px[(xx + 3) % 32, yy] = bolt
                px[(xx + 17) % 32, yy] = bolt
    # Sparse teal oxidised spots contrast the hot palette.
    for x, y in ((6, 6), (7, 6), (18, 15), (19, 15), (26, 28), (5, 25), (12, 7), (29, 17)):
        px[x, y] = cyan if (x + y) % 3 else rgba("#2B8A8A")
    save(scale2(img), TILES, "tile_body_foundry.png")
    img = Image.new("RGBA", (24, 12), rgba("#1D1224"))
    d = ImageDraw.Draw(img)
    rect(d, 0, 0, 23, 0, hot_hi)
    rect(d, 0, 1, 23, 1, hot)
    rect(d, 0, 2, 23, 5, plate)
    rect(d, 0, 2, 23, 2, iron_l)
    for x in range(0, 24, 6):
        rect(d, x, 3, x + 2, 5, hot)
        rect(d, x + 1, 4, x + 2, 5, rgba("#2B1725"))
        px[(x + 4) % 24, 4] = bolt
    rect(d, 0, 6, 23, 7, iron_d)
    rect(d, 0, 8, 23, 11, rgba("#231629"))
    for x in (4, 12, 20):
        rect(d, x, 8, x, 9, cyan)
    save(scale2(img), TILES, "platform_foundry.png")


# --------------------------------------------------------------------------
# Tiny synthesizer for original non-empty PCM sound effects
# --------------------------------------------------------------------------
SR = 44100


def write_wav(name: str, samples):
    AUDIO.mkdir(parents=True, exist_ok=True)
    with wave.open(str(AUDIO / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(v * 32767)))
        w.writeframes(bytes(frames))


def osc_square(phase, duty=0.5):
    return 1.0 if (phase % 1.0) < duty else -1.0


def make_audio():
    rnd = random.Random(7331)

    def sweep(dur, f0, f1, vol=0.3, duty=0.5, noise=0.0, curve=1.0):
        n = int(SR * dur)
        phase = 0.0
        out = []
        for i in range(n):
            t = i / n
            f = f0 + (f1 - f0) * (t ** curve)
            phase += f / SR
            env = min(1.0, i / (SR * 0.008)) * (1.0 - t) ** 1.3
            s = osc_square(phase, duty) * 0.55 + math.sin(phase * 2 * math.pi) * 0.45
            s += (rnd.random() * 2 - 1) * noise
            out.append(s * env * vol)
        return out

    def silence(dur):
        return [0.0] * int(SR * dur)

    def concat(*parts):
        out = []
        for p in parts:
            out.extend(p)
        return out

    def mix(a, b, offset=0.0):
        out = list(a)
        start = int(offset * SR)
        need = start + len(b)
        if len(out) < need:
            out.extend([0.0] * (need - len(out)))
        for i, v in enumerate(b):
            out[start + i] += v
        return out

    # Pulse rifle: sharp downward chirp with a breath of noise.
    s = sweep(0.105, 980, 320, 0.36, 0.35, 0.07, 0.7)
    s = mix(s, sweep(0.06, 1900, 900, 0.11, 0.5, 0.0))
    write_wav("shoot.wav", s)
    # Jump: rising bouncy chirp.
    write_wav("jump.wav", sweep(0.19, 290, 760, 0.30, 0.4, 0.0, 0.65))
    # Armour ping / hit.
    write_wav("hit.wav", concat(sweep(0.06, 720, 520, 0.25, 0.5, 0.25), sweep(0.13, 250, 110, 0.30, 0.3, 0.12)))
    # Explosion: filtered noise with sub thump.
    n = int(SR * 0.38)
    out, low = [], 0.0
    for i in range(n):
        t = i / n
        nz = rnd.random() * 2 - 1
        low = low * 0.82 + nz * 0.18
        env = (1 - t) ** 1.7
        out.append((nz * 0.23 + low * 0.65 + math.sin(2 * math.pi * 62 * i / SR) * 0.3) * env)
    write_wav("explode.wav", out)
    # Boss phase shift: low siren alternating between two tones.
    parts = []
    for k in range(4):
        parts.append(sweep(0.15, 180 if k % 2 == 0 else 240, 150 if k % 2 == 0 else 210, 0.32, 0.32, 0.05))
    write_wav("boss_phase.wav", concat(*parts))
    # Start jingle.
    parts = []
    for f in (392, 523, 659, 784):
        parts.append(sweep(0.085, f, f, 0.25, 0.45, 0.0))
    write_wav("start.wav", concat(*parts))
    # Down jingle.
    parts = []
    for f in (440, 330, 247, 165):
        parts.append(sweep(0.12, f, f * 0.86, 0.28, 0.35, 0.02))
    write_wav("player_down.wav", concat(*parts))
    # Victory fanfare.
    parts = []
    for f in (523, 659, 784, 1047, 784, 1047):
        parts.append(sweep(0.10, f, f, 0.26, 0.4, 0.0) if f != 1047 else sweep(0.26, f, f, 0.27, 0.4, 0.0))
    write_wav("victory.wav", concat(*parts))
    # Pause blip.
    write_wav("pause.wav", sweep(0.085, 600, 420, 0.23, 0.5, 0.0))


def make_contact_sheet():
    """A labelled preview built strictly from the generated PNG pixels."""
    out_dir = ROOT.parent.parent / "screenshots"
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (1280, 720), rgba("#0B1320"))
    d = ImageDraw.Draw(sheet)
    rect(d, 0, 0, 1279, 63, rgba("#111D2E"))
    rect(d, 0, 63, 1279, 65, rgba("#FF8A4C"))
    d.text((32, 16), "EMBERLINE // ORIGINAL ASSET FORGE", fill=rgba("#FFF4D6"))
    d.text((32, 38), "Hand-authored pixel sprites & tiles, synthesized from tools/generate_assets.py", fill=rgba("#72F5DD"))
    # Player frames at 5x.
    d.text((36, 88), "01  EMBER RUNNER  /  teal ceramic + amber visor", fill=rgba("#72F5DD"))
    x = 40
    for name in ("idle", "run_0", "run_1", "jump", "crouch"):
        im = Image.open(SPR / "player" / f"hero_{name}.png").convert("RGBA")
        enlarged = im.resize((im.width * 5, im.height * 5), Image.Resampling.NEAREST)
        y = 116 if name != "crouch" else 150
        rect(d, x - 5, y - 5, x + enlarged.width + 4, y + enlarged.height + 4, rgba("#182638"))
        sheet.alpha_composite(enlarged, (x, y))
        d.text((x, 286), name, fill=rgba("#B8C7D9"))
        x += 122 if name != "crouch" else 140
    # Enemies at 4x along the right.
    d.text((692, 88), "02  HOSTILES  /  distinct silhouettes + palettes", fill=rgba("#FF9B9B"))
    entries = [
        ("patrol_0.png", "SENTINEL", 692, 122, 4),
        ("patrol_1.png", "march", 802, 122, 4),
        ("turret_base.png", "PRISM TURRET", 934, 116, 4),
        ("turret_barrel.png", "barrel", 934, 244, 4),
        ("diver_0.png", "RAZOR WISP", 1082, 130, 4),
        ("diver_1.png", "flap", 1082, 228, 4),
    ]
    for fn, label, ex, ey, fac in entries:
        im = Image.open(SPR / "enemies" / fn).convert("RGBA")
        en = im.resize((im.width * fac, im.height * fac), Image.Resampling.NEAREST)
        rect(d, ex - 4, ey - 4, ex + en.width + 3, ey + en.height + 3, rgba("#182334"))
        sheet.alpha_composite(en, (ex, ey))
        d.text((ex, ey + en.height + 10), label, fill=rgba("#B8C7D9"))
    # Tiles preview along the bottom.
    rect(d, 0, 326, 1279, 327, rgba("#314458"))
    d.text((36, 346), "03  TWO BIOMES  /  moss islands vs. furnace works", fill=rgba("#FFD166"))
    labels = [
        ("tile_top_moss.png", "MOSS CAP", 36, 388),
        ("tile_body_moss.png", "MOSS BANK", 172, 388),
        ("platform_moss.png", "MOSS LEDGE", 308, 404),
        ("tile_top_foundry.png", "FURNACE CAP", 452, 388),
        ("tile_body_foundry.png", "IRONWORK", 588, 388),
        ("platform_foundry.png", "HOT LEDGE", 724, 404),
    ]
    for fn, label, ex, ey in labels:
        im = Image.open(TILES / fn).convert("RGBA")
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        rect(d, ex - 4, ey - 4, ex + im2.width + 3, ey + im2.height + 3, rgba("#070D16"))
        sheet.alpha_composite(im2, (ex, ey))
        d.text((ex, 532), label, fill=rgba("#B8C7D9"))
    # Palette swatches.
    rect(d, 894, 386, 1244, 612, rgba("#101C2C"))
    d.text((912, 402), "PALETTE CONTRACT", fill=rgba("#FFF4D6"))
    swatches = [
        ("RUNNER", "#19A99E", "#FF783D", "#FFD166"),
        ("SENTINEL", "#B83252", "#FFAE3D", "#FFD166"),
        ("TURRET / WISP", "#5B3B82", "#B7F55D", "#FF4F7B"),
        ("MOSS", "#31AE87", "#143945", "#E7A65A"),
        ("FOUNDRY", "#D45337", "#3B263B", "#FFE08A"),
    ]
    for i, (label, c1, c2, c3) in enumerate(swatches):
        yy = 432 + i * 34
        d.text((912, yy + 4), label, fill=rgba("#B8C7D9"))
        for j, c in enumerate((c1, c2, c3)):
            rect(d, 1042 + j * 58, yy, 1090 + j * 58, yy + 20, rgba(c))
    d.text((36, 654), "All shapes, colours and samples are original. No third-party sprites, sounds or trademarks are bundled.", fill=rgba("#8CA3B8"))
    d.text((36, 678), "This is a static asset preview; runtime captures are produced separately by the Godot engine.", fill=rgba("#8CA3B8"))
    sheet.convert("RGB").save(out_dir / "assets_contact_sheet.png")


def main():
    for folder in (SPR / "player", SPR / "enemies", TILES, AUDIO):
        folder.mkdir(parents=True, exist_ok=True)
    make_hero()
    make_patrol()
    make_turret()
    make_diver()
    make_moss_tiles()
    make_foundry_tiles()
    make_audio()
    make_contact_sheet()
    files = sorted([*SPR.rglob("*.png"), *TILES.rglob("*.png"), *AUDIO.rglob("*.wav")])
    for f in files:
        print(f"{f.relative_to(ROOT)} {f.stat().st_size} bytes")
    print(f"GENERATED {len(files)} asset files")


if __name__ == "__main__":
    main()
