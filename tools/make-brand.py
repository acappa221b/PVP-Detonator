"""Builds the icons and banners of PvP Detonator.

The mark is the torpedo of Auction Detonator (the same shape: path below, from its torpedo.svg),
two times, crossed like two swords: the PvP sign. Three styles:
    duel      both torpedoes orange (the Auction Detonator color)
    factions  one blue (Alliance), one red (Horde)
    clash     nose to nose: blue from the left, red from the right, a spark between

Outputs (assets/brand/):
    options.png                        the three styles side by side (to choose)
    store/curseforge-avatar-400.png    the CurseForge project avatar
    store/curseforge-banner-1600x400.png
    store/icon-512.png                 rounded corners (GitHub, Discord)
    PVPDetonator/Media/Icon.tga        64, the addon list icon (## IconTexture)

Usage (Python 3 + Pillow): python tools/make-brand.py [duel|factions|clash]
"""
import math
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BRAND = ROOT / "assets" / "brand"
FONT = ROOT / "PVPDetonator" / "Media" / "Fonts" / "Inter-SemiBold.ttf"

PATH = "M3 13c0-3 4-6 11-6h4l5 6-5 6h-4C7 19 3 16 3 13z"
EYE = (9.0, 13.0, 1.8)
ORANGE = (255, 154, 31, 255)
BLUE = (56, 132, 255, 255)
RED = (235, 56, 51, 255)
EYE_COLOR = (26, 18, 6, 255)
TILE = (26, 26, 26, 255)
TEXT = (232, 230, 225, 255)
SUPER = 4


def cubic(p0, p1, p2, p3, steps=48):
    out = []
    for i in range(1, steps + 1):
        t = i / steps
        u = 1 - t
        out.append((u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0],
                    u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]))
    return out


def polygon(d):
    """The points of the SVG path (M, C, H, L, z; lower case = relative)."""
    pts, cur, start = [], (0.0, 0.0), (0.0, 0.0)
    for cmd, args in re.findall(r"([MmCcHhVvLlZz])([^MmCcHhVvLlZz]*)", d):
        n = [float(x) for x in re.findall(r"-?\d*\.?\d+", args)]
        rel = cmd.islower()
        c = cmd.upper()
        ox, oy = cur if rel else (0.0, 0.0)
        if c == "M":
            cur = start = (n[0] + ox, n[1] + oy)
            pts.append(cur)
        elif c == "L":
            for i in range(0, len(n), 2):
                ox, oy = cur if rel else (0.0, 0.0)
                cur = (n[i] + ox, n[i + 1] + oy)
                pts.append(cur)
        elif c == "H":
            for x in n:
                cur = (x + (cur[0] if rel else 0), cur[1])
                pts.append(cur)
        elif c == "C":
            for i in range(0, len(n), 6):
                ox, oy = cur if rel else (0.0, 0.0)
                p1, p2, p3 = (n[i] + ox, n[i + 1] + oy), (n[i + 2] + ox, n[i + 3] + oy), (n[i + 4] + ox, n[i + 5] + oy)
                pts.extend(cubic(cur, p1, p2, p3))
                cur = p3
        elif c == "Z":
            cur = start
    return pts


POLY = polygon(PATH)
MIN_X, MAX_X = min(p[0] for p in POLY), max(p[0] for p in POLY)
MIN_Y, MAX_Y = min(p[1] for p in POLY), max(p[1] for p in POLY)
CENTER = ((MIN_X + MAX_X) / 2, (MIN_Y + MAX_Y) / 2)


def torpedo(draw, cx, cy, length, angle, color, outline=None, width=0.0, thin=1.0):
    """A torpedo `length` px long, its center on (cx, cy), the nose at `angle` degrees (0 = right,
    90 = up). With outline: first a bigger copy in that color (a gap where two torpedoes cross).
    thin < 1 makes it slimmer (crossed torpedoes must not cover each other)."""
    scale = length / (MAX_X - MIN_X)
    a = math.radians(-angle)
    ca, sa = math.cos(a), math.sin(a)

    def place(x, y, grow=0.0):
        x, y = x - CENTER[0], y - CENTER[1]
        if grow:
            dist = math.hypot(x, y) or 1
            x, y = x + x / dist * grow, y + y / dist * grow
        x, y = x * scale, y * scale * thin
        return (cx + x * ca - y * sa, cy + x * sa + y * ca)

    if outline:
        draw.polygon([place(x, y, width / scale) for x, y in POLY], fill=outline)
    draw.polygon([place(x, y) for x, y in POLY], fill=color)
    ex, ey = place(EYE[0], EYE[1])
    r = EYE[2] * scale * max(thin, 0.75)
    draw.ellipse((ex - r, ey - r, ex + r, ey + r), fill=EYE_COLOR)


def mark(size, style, background=TILE):
    """The mark on a `size` px square (drawn 4x bigger, then made smaller: smooth edges)."""
    big = size * SUPER
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    c = big / 2
    gap = big * 0.035
    if style == "clash":
        length = big * 0.46
        torpedo(draw, c - length * 0.52, c, length, 0, BLUE)
        torpedo(draw, c + length * 0.52, c, length, 180, RED)
        # The spark: a small star where the noses meet.
        s = big * 0.075
        star = []
        for i in range(16):
            rr = s if i % 2 == 0 else s * 0.38
            t = math.radians(i * 22.5)
            star.append((c + math.cos(t) * rr, c - big * 0.0 + math.sin(t) * rr))
        draw.polygon(star, fill=(255, 226, 140, 255))
    else:
        length = big * 0.92
        first, second = (ORANGE, ORANGE) if style == "duel" else (BLUE, RED)
        torpedo(draw, c, c, length, 45, first, thin=0.5)
        torpedo(draw, c, c, length, 135, second, outline=background, width=gap, thin=0.5)
    return img.resize((size, size), Image.LANCZOS)


def tile(size, style, radius=0.22, fill=0.86):
    """The mark on a dark rounded square."""
    big = size * SUPER
    base = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    ImageDraw.Draw(base).rounded_rectangle((0, 0, big - 1, big - 1), radius=round(big * radius), fill=TILE)
    base = base.resize((size, size), Image.LANCZOS)
    m = mark(round(size * fill), style)
    base.alpha_composite(m, ((size - m.width) // 2, (size - m.height) // 2))
    return base


def avatar(size, style):
    """A square, no rounded corners (CurseForge rounds it itself)."""
    img = Image.new("RGBA", (size, size), TILE)
    m = mark(round(size * 0.86), style)
    img.alpha_composite(m, ((size - m.width) // 2, (size - m.height) // 2))
    return img


def banner(w, h, style):
    """The mark and the name: "PvP " plus "Detonator" in orange, on dark."""
    img = Image.new("RGBA", (w, h), (18, 18, 18, 255))
    parts = [("PvP ", TEXT), ("Detonator", ORANGE)]
    size = 160
    while True:
        font = ImageFont.truetype(str(FONT), size)
        text_w = sum(font.getlength(p) for p, _ in parts)
        m = mark(round(size * 1.5), style, background=(18, 18, 18, 255))
        gap = round(size * 0.2)
        if m.width + gap + text_w <= w * 0.82 and m.height <= h * 0.85:
            break
        size -= 2
    x0 = (w - (m.width + gap + text_w)) / 2
    img.alpha_composite(m, (round(x0), round(h / 2 - m.height / 2)))
    draw = ImageDraw.Draw(img)
    x = x0 + m.width + gap
    for part, color in parts:
        draw.text((x, h / 2), part, font=font, fill=color, anchor="lm")
        x += font.getlength(part)
    return img


def options():
    """The three styles side by side, each big and at 32 px (how it looks small)."""
    styles = ["duel", "factions", "clash"]
    sheet = Image.new("RGBA", (3 * 300 + 40, 360), (40, 40, 44, 255))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(str(FONT), 22)
    for i, style in enumerate(styles):
        x = 20 + i * 300
        sheet.alpha_composite(tile(240, style), (x + 10, 20))
        small = tile(32, style)
        sheet.alpha_composite(small, (x + 10, 290))
        sheet.alpha_composite(tile(64, style), (x + 56, 274))
        draw.text((x + 140, 306), f"{i + 1}. {style}", font=font, fill=TEXT, anchor="lm")
    return sheet


def main():
    style = sys.argv[1] if len(sys.argv) > 1 else "duel"
    store = BRAND / "store"
    store.mkdir(parents=True, exist_ok=True)
    options().save(BRAND / "options.png")
    avatar(400, style).convert("RGB").save(store / "curseforge-avatar-400.png")
    banner(1600, 400, style).convert("RGB").save(store / "curseforge-banner-1600x400.png")
    tile(512, style).save(store / "icon-512.png")
    # The addon list icon: a 64 px TGA, no compression.
    tile(64, style, fill=0.92).save(ROOT / "PVPDetonator" / "Media" / "Icon.tga", compression=None)
    print("ok:", style)


if __name__ == "__main__":
    main()
