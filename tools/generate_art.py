#!/usr/bin/env python3
"""Medieval dungeon fantasy pixel-art generator for Delvesweeper.

Produces crisp 32x32 and 24x24 pixel-art sprites designed for nearest-neighbor
rendering over Balatro-inspired CRT scanlines and swirling backdrops.
"""

import os
import math
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
os.makedirs(OUT_DIR, exist_ok=True)

OUTLINE = (18, 13, 26, 255)


def rgba(hex_str: str, a: int = 255) -> tuple:
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def add_outline(img: Image.Image, color=OUTLINE) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                        dst[x, y] = color
                        break
    return out


def save(name: str, img: Image.Image) -> None:
    img.save(os.path.join(OUT_DIR, name))


# --- Dungeon Tiles (32x32) ---------------------------------------------------

def make_stone_tile(variant: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base = rgba("4d4366")
    hi = rgba("756896")
    hi2 = rgba("9182b8")
    lo = rgba("2d2640")
    deep = rgba("1b1628")
    inner = rgba("574c73")

    # Outer dark mortar frame
    d.rectangle([0, 0, 31, 31], fill=deep)
    # Main block bevel
    d.rectangle([1, 1, 30, 30], fill=lo)
    d.rectangle([1, 1, 28, 28], fill=hi)
    d.rectangle([2, 2, 28, 28], fill=base)
    # Top-left bright bevel edge
    d.line([2, 1, 27, 1], fill=hi2)
    d.line([1, 2, 1, 27], fill=hi2)
    d.point((2, 2), fill=hi2)
    # Subtle carved inner recess
    d.rectangle([5, 5, 25, 25], outline=rgba("43395a"))
    d.rectangle([6, 6, 24, 24], fill=inner)
    d.line([6, 6, 23, 6], fill=rgba("655885"))
    d.line([6, 6, 6, 23], fill=rgba("655885"))

    # Stone speckles for hand-chiseled texture
    specks = [(9, 10), (21, 9), (14, 18), (22, 22), (10, 21), (18, 13)]
    for i, (sx, sy) in enumerate(specks):
        col = rgba("685b88") if (i + variant) % 2 == 0 else rgba("3e3554")
        d.point(((sx + variant * 3) % 18 + 6, (sy + variant * 5) % 18 + 6), fill=col)

    # Per-variant character: cracks, tiny moss tufts, or corner runes
    if variant == 1:
        # Tiny diagonal masonry crack
        for px, py in [(8, 8), (9, 9), (10, 9), (11, 10), (12, 11)]:
            d.point((px, py), fill=lo)
        d.point((9, 8), fill=hi)
    elif variant == 2:
        # Mossy dungeon corner
        for px, py in [(3, 25), (4, 26), (5, 26), (4, 27), (6, 27), (5, 25)]:
            d.point((px, py), fill=rgba("438a5e"))
        for px, py in [(4, 25), (5, 26)]:
            d.point((px, py), fill=rgba("66c484"))
    elif variant == 3:
        # Chipped top-right + subtle mortar notch
        for px, py in [(24, 7), (23, 8), (22, 8), (23, 9)]:
            d.point((px, py), fill=lo)
        d.point((22, 7), fill=hi)
    return img


def make_floor_tile(variant: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), rgba("1c1727"))
    d = ImageDraw.Draw(img)
    bg = rgba("251f33")
    edge = rgba("2f2840")
    groove = rgba("191423")
    d.rectangle([1, 1, 30, 30], fill=bg)
    d.line([1, 1, 30, 1], fill=edge)
    d.line([1, 1, 1, 30], fill=edge)
    d.line([1, 30, 30, 30], fill=groove)
    d.line([30, 1, 30, 30], fill=groove)
    # Subtle flagstone wear
    if variant == 1:
        d.line([5, 16, 11, 16], fill=groove)
        d.point((12, 17), fill=groove)
    elif variant == 2:
        d.point((8, 9), fill=edge)
        d.point((23, 22), fill=groove)
        d.point((24, 22), fill=groove)
    elif variant == 3:
        d.line([19, 8, 22, 11], fill=groove)
        d.point((7, 24), fill=rgba("2b3d38"))
    return img


# --- Entities (32x32) --------------------------------------------------------

def make_mine() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Iron spikes protruding
    iron_dark = rgba("201e2b")
    iron_mid = rgba("3a374d")
    iron_hi = rgba("7c7899")
    for ang in range(0, 360, 45):
        r = math.radians(ang)
        x1 = int(round(16 + math.cos(r) * 11))
        y1 = int(round(17 + math.sin(r) * 11))
        d.line([16, 17, x1, y1], fill=iron_mid, width=2)
        d.point((x1, y1), fill=iron_hi)
    # Bomb sphere
    d.ellipse([7, 8, 25, 26], fill=iron_dark)
    d.ellipse([8, 9, 23, 24], fill=iron_mid)
    d.ellipse([9, 10, 19, 20], fill=rgba("4e4a66"))
    # Glossy metallic specular highlight
    d.rectangle([11, 12, 14, 14], fill=rgba("b4b0cf"))
    d.point((11, 12), fill=rgba("ffffff"))
    # Fuse collar & cord
    d.rectangle([14, 6, 18, 9], fill=rgba("b58c43"))
    d.line([16, 6, 19, 3], fill=rgba("d9b878"), width=2)
    # Fiery golden spark star!
    d.rectangle([20, 2, 24, 6], fill=rgba("ff6b35"))
    d.line([22, 0, 22, 8], fill=rgba("ffd166"))
    d.line([18, 4, 26, 4], fill=rgba("ffd166"))
    d.rectangle([21, 3, 23, 5], fill=rgba("fff8cc"))
    return add_outline(img)


def make_trap() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Base steel plate
    d.rectangle([4, 22, 27, 27], fill=rgba("4b475e"))
    d.rectangle([5, 22, 26, 24], fill=rgba("7a7594"))
    d.rectangle([6, 25, 25, 26], fill=rgba("2d293b"))
    # 3 forged iron spikes with crimson venom/blood glint
    for sx in (6, 13, 20):
        d.polygon([(sx, 22), (sx + 6, 22), (sx + 3, 7)], fill=rgba("8f8ba8"))
        d.polygon([(sx + 3, 22), (sx + 6, 22), (sx + 3, 7)], fill=rgba("595570"))
        d.line([(sx + 1, 21), (sx + 3, 8)], fill=rgba("d0cde3"))
        # Crimson tips
        d.polygon([(sx + 2, 12), (sx + 4, 12), (sx + 3, 6)], fill=rgba("fe4a49"))
        d.point((sx + 3, 7), fill=rgba("ff9999"))
    # Rivets
    for rx in (7, 16, 24):
        d.point((rx, 24), fill=rgba("d4d0e6"))
    return add_outline(img)


def make_flag() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Stone pedestal
    d.rectangle([8, 25, 20, 28], fill=rgba("5c5473"))
    d.rectangle([9, 25, 19, 26], fill=rgba("9086ad"))
    # Steel spear pole
    d.rectangle([12, 5, 14, 25], fill=rgba("c8c5db"))
    d.line([12, 5, 12, 25], fill=rgba("ffffff"))
    # Golden finial tip
    d.rectangle([11, 3, 15, 6], fill=rgba("f5c542"))
    d.point((13, 2), fill=rgba("fff3b0"))
    # Heraldic crimson pennant with swallowtail & gold emblem
    d.polygon([(15, 6), (27, 10), (24, 13), (27, 16), (15, 19)], fill=rgba("e63946"))
    d.polygon([(15, 6), (26, 10), (15, 11)], fill=rgba("ff6b6b"))
    d.line([15, 18, 25, 16], fill=rgba("9e1b2a"))
    # Gold chevron stripe
    d.line([17, 10, 20, 12], fill=rgba("ffd166"), width=2)
    d.line([17, 15, 20, 13], fill=rgba("ffd166"), width=2)
    return add_outline(img)


def make_vault() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Shackle (heavy brass/steel arch)
    d.arc([9, 4, 23, 18], 180, 360, fill=rgba("b88b32"), width=4)
    d.arc([10, 5, 22, 17], 195, 345, fill=rgba("ffe07d"), width=2)
    # Ornate padlock body
    d.rounded_rectangle([6, 13, 26, 28], radius=3, fill=rgba("c98d28"))
    d.rounded_rectangle([7, 14, 24, 26], radius=2, fill=rgba("f5c542"))
    d.rectangle([8, 15, 23, 17], fill=rgba("fff099"))
    d.rectangle([7, 25, 25, 27], fill=rgba("996515"))
    # Rivets at corners
    for rx, ry in [(9, 16), (22, 16), (9, 24), (22, 24)]:
        d.point((rx, ry), fill=rgba("8a5710"))
    # Keyhole
    d.ellipse([13, 17, 19, 22], fill=rgba("2b1b0a"))
    d.rectangle([15, 20, 17, 25], fill=rgba("2b1b0a"))
    return add_outline(img)


def make_slime(mood: str) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if mood == "sleep":
        body, hi, dark, rim = rgba("3a9982"), rgba("6cd4b8"), rgba("236355"), rgba("a6f5df")
    elif mood == "angry":
        body, hi, dark, rim = rgba("f27429"), rgba("ffad42"), rgba("a83219"), rgba("ffe680")
    else:
        body, hi, dark, rim = rgba("3ec464"), rgba("74eb92"), rgba("217a3b"), rgba("c5ffd4")

    # Plump gelatinous dome
    d.ellipse([4, 9, 28, 28], fill=dark)
    d.ellipse([5, 9, 27, 26], fill=body)
    d.ellipse([7, 11, 22, 20], fill=hi)
    # Glossy jelly shine
    d.rectangle([9, 12, 12, 14], fill=rim)
    d.point((8, 14), fill=rim)
    # Flat jelly bottom puddle
    d.rectangle([5, 24, 27, 27], fill=dark)
    d.rectangle([7, 23, 25, 25], fill=body)

    if mood == "sleep":
        # Peaceful closed eyes
        d.line([9, 18, 13, 18], fill=OUTLINE, width=2)
        d.line([19, 18, 23, 18], fill=OUTLINE, width=2)
        # Tiny pixel "z" floating above right
        for px, py in [(22, 4), (23, 4), (24, 4), (23, 5), (22, 6), (23, 6), (24, 6)]:
            d.point((px, py), fill=rgba("a8c8ff"))
    elif mood == "angry":
        # Glowing yellow eyes + fierce brows
        for ex in (10, 19):
            d.rectangle([ex, 16, ex + 3, 20], fill=rgba("fff3a1"))
            d.rectangle([ex + 1, 17, ex + 2, 19], fill=rgba("a81212"))
        d.line([9, 14, 14, 16], fill=OUTLINE, width=2)
        d.line([23, 14, 18, 16], fill=OUTLINE, width=2)
        # Ember sparks
        for px, py in [(6, 7), (25, 6), (16, 5)]:
            d.point((px, py), fill=rgba("ffe66d"))
    else:
        # Expressive cute-menacing dungeon slime eyes
        for ex in (10, 19):
            d.rectangle([ex, 16, ex + 3, 20], fill=rgba("ffffff"))
            d.rectangle([ex + 1, 17, ex + 2, 20], fill=OUTLINE)
            d.point((ex, 16), fill=rgba("ffffff"))
        # Cheek blush
        d.point((8, 21), fill=rgba("ff8fab"))
        d.point((23, 21), fill=rgba("ff8fab"))

    return add_outline(img)


# --- HUD Icons (24x24) -------------------------------------------------------

def make_heart(full: bool) -> Image.Image:
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = [
        (12, 20), (4, 12), (3, 8), (6, 4), (10, 4), (12, 7),
        (14, 4), (18, 4), (21, 8), (20, 12),
    ]
    if full:
        d.polygon(pts, fill=rgba("d92638"))
        # Inner ruby facet
        d.polygon([(12, 17), (6, 11), (6, 7), (9, 6), (12, 9), (15, 6), (18, 7), (18, 11)], fill=rgba("ff5964"))
        d.rectangle([7, 7, 9, 9], fill=rgba("ffb3b8"))
        d.point((7, 7), fill=rgba("ffffff"))
    else:
        d.polygon(pts, fill=rgba("2f283d"))
        d.polygon([(12, 17), (6, 11), (7, 7), (10, 6), (12, 9), (14, 6), (17, 7), (18, 11)], fill=rgba("3e364f"))
        d.line([11, 10, 13, 14], fill=rgba("1c1726"))
    return add_outline(img)


def make_icon_gold() -> Image.Image:
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 21, 21], fill=rgba("c78618"))
    d.ellipse([4, 4, 20, 20], fill=rgba("f5c542"))
    d.ellipse([6, 6, 18, 18], outline=rgba("b87614"))
    d.rectangle([10, 8, 14, 16], fill=rgba("fff3a8"))
    d.point((8, 7), fill=rgba("ffffff"))
    return add_outline(img)


def make_icon_key() -> Image.Image:
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Key ring
    d.ellipse([3, 6, 12, 15], fill=rgba("f5c542"))
    d.ellipse([5, 8, 10, 13], fill=(0, 0, 0, 0))
    # Shaft & teeth
    d.rectangle([11, 9, 20, 12], fill=rgba("f5c542"))
    d.line([11, 9, 20, 9], fill=rgba("fff3a8"))
    d.rectangle([15, 12, 17, 16], fill=rgba("d99b1e"))
    d.rectangle([18, 12, 20, 17], fill=rgba("d99b1e"))
    return add_outline(img)


def make_icon_mine() -> Image.Image:
    return make_mine().resize((24, 24), Image.NEAREST)


def make_icon_stairs() -> Image.Image:
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for step in range(4):
        y = 5 + step * 4
        x = 4 + step * 3
        d.rectangle([x, y, 20, y + 3], fill=rgba("786e99"))
        d.line([x, y, 20, y], fill=rgba("b6add6"))
    return add_outline(img)


# --- Relic & Supply Icons (32x32) --------------------------------------------

def make_relic_icon(id_name: str) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    if id_name == "heart_locket":
        d.arc([9, 3, 23, 14], 180, 360, fill=rgba("f5c542"), width=2)
        d.polygon([(16, 27), (6, 17), (6, 11), (10, 8), (16, 12), (22, 8), (26, 11), (26, 17)], fill=rgba("e6b02e"))
        d.polygon([(16, 24), (9, 17), (9, 12), (11, 10), (16, 14), (21, 10), (23, 12), (23, 17)], fill=rgba("fe4a49"))
        d.rectangle([11, 12, 13, 14], fill=rgba("ffb3b8"))

    elif id_name == "bomb_suit":
        # Medieval iron knight helmet
        d.rounded_rectangle([7, 6, 25, 25], radius=6, fill=rgba("7c859e"))
        d.rounded_rectangle([9, 8, 23, 16], radius=4, fill=rgba("b0b9d1"))
        d.rectangle([9, 16, 23, 19], fill=rgba("1c1826"))
        d.line([15, 7, 17, 25], fill=rgba("e69f45"), width=2)
        d.rectangle([12, 3, 20, 7], fill=rgba("e68a3e"))

    elif id_name == "lucky_charm":
        # Four-leaf emerald clover in gold ring
        for dx, dy in [(-5, -5), (5, -5), (-5, 5), (5, 5)]:
            d.ellipse([16 + dx - 5, 15 + dy - 5, 16 + dx + 5, 15 + dy + 5], fill=rgba("38b86a"))
            d.ellipse([16 + dx - 3, 15 + dy - 3, 16 + dx + 2, 15 + dy + 2], fill=rgba("78f0a4"))
        d.line([16, 20, 14, 28], fill=rgba("26824b"), width=2)
        d.ellipse([13, 12, 19, 18], fill=rgba("f5c542"))

    elif id_name == "metal_detector":
        # Arcane brass compass / astrolabe
        d.ellipse([5, 5, 27, 27], fill=rgba("b88732"))
        d.ellipse([7, 7, 25, 25], fill=rgba("24304a"))
        d.ellipse([9, 9, 23, 23], outline=rgba("6a8db8"))
        d.polygon([(16, 9), (19, 16), (16, 17), (13, 16)], fill=rgba("fe5f55"))
        d.polygon([(16, 23), (19, 16), (16, 15), (13, 16)], fill=rgba("7fd6ff"))
        d.ellipse([14, 14, 18, 18], fill=rgba("ffe380"))

    elif id_name == "skeleton_key":
        # Ornate golden skull-bow key
        d.ellipse([6, 4, 20, 16], fill=rgba("f5c542"))
        d.rectangle([9, 8, 11, 10], fill=OUTLINE)
        d.rectangle([15, 8, 17, 10], fill=OUTLINE)
        d.rectangle([12, 16, 16, 28], fill=rgba("f5c542"))
        d.line([12, 16, 12, 28], fill=rgba("fff3a8"))
        d.rectangle([16, 20, 22, 22], fill=rgba("d99b1e"))
        d.rectangle([16, 24, 24, 27], fill=rgba("d99b1e"))

    elif id_name == "vampire_fang":
        # Curved ivory fang with ruby blood drop
        d.polygon([(10, 5), (21, 5), (19, 15), (14, 24), (11, 15)], fill=rgba("f2eee4"))
        d.polygon([(16, 5), (21, 5), (19, 15), (14, 24)], fill=rgba("cbc2b3"))
        d.ellipse([12, 23, 18, 29], fill=rgba("e62246"))
        d.point((14, 25), fill=rgba("ff99aa"))

    elif id_name == "thick_skin":
        # Studded oak & bronze heater shield
        d.polygon([(7, 6), (25, 6), (25, 17), (16, 27), (7, 17)], fill=rgba("a67c52"))
        d.polygon([(9, 8), (23, 8), (23, 16), (16, 24), (9, 16)], fill=rgba("785233"))
        d.line([16, 8, 16, 24], fill=rgba("d4a46a"), width=2)
        d.line([9, 14, 23, 14], fill=rgba("d4a46a"), width=2)
        d.ellipse([13, 11, 19, 17], fill=rgba("e3b341"))

    elif id_name == "greed_idol":
        # Golden dungeon idol with glowing emerald eyes
        d.rectangle([8, 24, 24, 28], fill=rgba("b87b16"))
        d.polygon([(10, 24), (8, 11), (12, 5), (20, 5), (24, 11), (22, 24)], fill=rgba("f5c542"))
        d.rectangle([11, 8, 21, 12], fill=rgba("fff099"))
        d.rectangle([11, 12, 14, 15], fill=rgba("4cd964"))
        d.rectangle([18, 12, 21, 15], fill=rgba("4cd964"))
        d.rectangle([12, 19, 20, 21], fill=rgba("8c580a"))

    elif id_name == "healing_herb":
        # Lush emerald dungeon herb + glowing blossoms
        d.line([16, 27, 16, 9], fill=rgba("2f8f50"), width=2)
        for lx, ly in [(10, 19), (22, 19), (9, 13), (23, 13), (16, 8)]:
            d.ellipse([lx - 4, ly - 3, lx + 4, ly + 3], fill=rgba("4cd97b"))
            d.point((lx - 1, ly - 1), fill=rgba("b8ffd0"))
        for bx, by in [(12, 8), (20, 9), (16, 5)]:
            d.rectangle([bx, by, bx + 2, by + 2], fill=rgba("fff3b0"))

    elif id_name == "iron_boots":
        # Pair of steel medieval sabatons
        for ox in (5, 16):
            d.rectangle([ox, 8, ox + 7, 21], fill=rgba("7a859e"))
            d.rectangle([ox + 1, 9, ox + 4, 19], fill=rgba("b4bfd6"))
            d.rounded_rectangle([ox, 19, ox + 11, 25], radius=2, fill=rgba("5c657d"))
            d.line([ox + 1, 20, ox + 9, 20], fill=rgba("d4ddf0"))

    elif id_name == "sharp_sword":
        # Gleaming broadsword diagonal
        d.line([25, 6, 11, 20], fill=rgba("b5c4e8"), width=4)
        d.line([25, 6, 12, 19], fill=rgba("ffffff"), width=2)
        d.line([8, 15, 17, 24], fill=rgba("f5c542"), width=3)
        d.line([11, 21, 7, 25], fill=rgba("7a4928"), width=3)
        d.ellipse([4, 23, 9, 28], fill=rgba("f5c542"))

    elif id_name == "merchant_ledger":
        # Leather-bound medieval ledger with gold clasp
        d.rounded_rectangle([6, 5, 25, 27], radius=2, fill=rgba("8f3f2b"))
        d.rectangle([8, 6, 23, 25], fill=rgba("c25b38"))
        d.rectangle([8, 6, 11, 26], fill=rgba("63281b"))
        d.rectangle([13, 10, 21, 14], fill=rgba("f5c542"))
        d.rectangle([22, 14, 27, 19], fill=rgba("f5c542"))
        d.line([13, 19, 20, 19], fill=rgba("f7e4b5"), width=2)

    elif id_name == "golden_chalice":
        # Royal gold goblet brimming with coins
        d.polygon([(8, 8), (24, 8), (21, 18), (11, 18)], fill=rgba("f5c542"))
        d.rectangle([10, 9, 15, 16], fill=rgba("fff3a8"))
        d.rectangle([14, 18, 18, 24], fill=rgba("d99b1e"))
        d.rectangle([10, 24, 22, 27], fill=rgba("f5c542"))
        d.ellipse([13, 11, 19, 16], fill=rgba("fe4a49"))
        # Sparkling gold top
        for cx, cy in [(11, 6), (16, 5), (21, 6)]:
            d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=rgba("ffe66d"))

    elif id_name == "scanner":
        # Glowing arcane sapphire orb in brass cradle
        d.ellipse([7, 5, 25, 23], fill=rgba("1c7ed6"))
        d.ellipse([9, 7, 23, 21], fill=rgba("38b6ff"))
        d.ellipse([11, 8, 18, 15], fill=rgba("b8ecff"))
        d.point((12, 9), fill=rgba("ffffff"))
        d.rectangle([10, 23, 22, 27], fill=rgba("c98d28"))
        d.line([11, 23, 21, 23], fill=rgba("ffe07d"))

    elif id_name == "defuser":
        # Tinker's iron calipers / rune pliers
        d.line([9, 25, 16, 15], fill=rgba("8f9bb5"), width=3)
        d.line([23, 25, 16, 15], fill=rgba("8f9bb5"), width=3)
        d.arc([9, 5, 23, 18], 180, 360, fill=rgba("4fd6d6"), width=3)
        d.ellipse([13, 13, 19, 19], fill=rgba("f5c542"))
        d.point((16, 5), fill=rgba("ffffff"))

    elif id_name == "bandage":
        d.rounded_rectangle([6, 9, 26, 23], radius=4, fill=rgba("ede4d3"))
        d.rectangle([8, 10, 24, 14], fill=rgba("ffffff"))
        d.rectangle([14, 11, 18, 21], fill=rgba("fe4a49"))
        d.rectangle([11, 14, 21, 18], fill=rgba("fe4a49"))

    elif id_name == "gold_pouch":
        d.ellipse([7, 11, 25, 27], fill=rgba("9c6633"))
        d.ellipse([9, 13, 21, 24], fill=rgba("c28448"))
        d.polygon([(11, 6), (21, 6), (18, 12), (14, 12)], fill=rgba("9c6633"))
        d.line([11, 12, 21, 12], fill=rgba("f5c542"), width=2)
        d.ellipse([13, 16, 19, 22], fill=rgba("f5c542"))

    elif id_name == "crimson_tonic":
        d.rectangle([13, 5, 19, 9], fill=rgba("c98d42"))
        d.rectangle([12, 9, 20, 12], fill=rgba("b8d8e8"))
        d.ellipse([8, 12, 24, 27], fill=rgba("d92638"))
        d.ellipse([10, 14, 21, 24], fill=rgba("ff5964"))
        d.rectangle([11, 15, 14, 18], fill=rgba("ffc2c7"))

    elif id_name == "vitality_elixir":
        d.rectangle([13, 4, 19, 8], fill=rgba("f5c542"))
        d.polygon([(16, 27), (7, 17), (8, 11), (12, 9), (16, 12), (20, 9), (24, 11), (25, 17)], fill=rgba("ff4d79"))
        d.polygon([(16, 24), (10, 17), (10, 12), (16, 15), (22, 12), (22, 17)], fill=rgba("ff8fab"))
        d.point((12, 13), fill=rgba("ffffff"))

    elif id_name == "iron_key":
        d.ellipse([5, 9, 15, 19], fill=rgba("f5c542"))
        d.ellipse([8, 12, 12, 16], fill=(0, 0, 0, 0))
        d.rectangle([14, 12, 26, 16], fill=rgba("f5c542"))
        d.rectangle([20, 16, 22, 21], fill=rgba("d99b1e"))
        d.rectangle([24, 16, 26, 22], fill=rgba("d99b1e"))

    elif id_name == "map_scroll":
        d.rounded_rectangle([6, 8, 26, 24], radius=3, fill=rgba("ebd4a7"))
        d.rectangle([6, 8, 10, 24], fill=rgba("c9a66b"))
        d.rectangle([22, 8, 26, 24], fill=rgba("c9a66b"))
        d.line([12, 12, 19, 19], fill=rgba("8c5d30"))
        d.line([19, 12, 12, 19], fill=rgba("8c5d30"))
        d.ellipse([13, 13, 19, 19], fill=rgba("38b6ff"))

    elif id_name == "whetstone":
        d.polygon([(6, 20), (20, 8), (26, 13), (12, 25)], fill=rgba("8a96b3"))
        d.polygon([(8, 20), (20, 10), (23, 13), (11, 23)], fill=rgba("c9d6ff"))
        for px, py in [(14, 15), (17, 12), (11, 18)]:
            d.point((px, py), fill=rgba("7fd6ff"))
        d.point((22, 7), fill=rgba("fff3a8"))

    elif id_name == "arcane_battery":
        d.polygon([(16, 4), (23, 14), (16, 27), (9, 14)], fill=rgba("8b5cf6"))
        d.polygon([(16, 6), (20, 14), (16, 24), (12, 14)], fill=rgba("c4a6ff"))
        d.polygon([(16, 6), (13, 14), (16, 15)], fill=rgba("ffffff"))

    return add_outline(img)


def main() -> None:
    for v in range(4):
        save(f"tile_stone_{v}.png", make_stone_tile(v))
        save(f"tile_floor_{v}.png", make_floor_tile(v))
    save("mine.png", make_mine())
    save("trap.png", make_trap())
    save("flag.png", make_flag())
    save("vault.png", make_vault())
    save("slime_sleep.png", make_slime("sleep"))
    save("slime_awake.png", make_slime("awake"))
    save("slime_angry.png", make_slime("angry"))
    save("heart_full.png", make_heart(True))
    save("heart_empty.png", make_heart(False))
    save("icon_gold.png", make_icon_gold())
    save("icon_key.png", make_icon_key())
    save("icon_mine.png", make_icon_mine())
    save("icon_stairs.png", make_icon_stairs())

    relic_ids = [
        "heart_locket", "bomb_suit", "lucky_charm", "metal_detector",
        "skeleton_key", "vampire_fang", "thick_skin", "greed_idol",
        "healing_herb", "iron_boots", "sharp_sword", "merchant_ledger",
        "golden_chalice", "scanner", "defuser", "bandage", "gold_pouch",
    ]
    for rid in relic_ids:
        save(f"relic_{rid}.png", make_relic_icon(rid))

    supply_ids = [
        "crimson_tonic", "vitality_elixir", "iron_key",
        "map_scroll", "whetstone", "arcane_battery",
    ]
    for sid in supply_ids:
        save(f"supply_{sid}.png", make_relic_icon(sid))

    # Build a 4x upscaled contact sheet in /tmp to inspect visually
    names = sorted(os.listdir(OUT_DIR))
    cols = 8
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * 44 + 12, rows * 44 + 12), (24, 19, 34, 255))
    for i, fn in enumerate(names):
        im = Image.open(os.path.join(OUT_DIR, fn))
        cx = 12 + (i % cols) * 44
        cy = 12 + (i // cols) * 44
        sheet.paste(im, (cx, cy), im)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save("/tmp/sprite_sheet.png")
    print(f"Generated {len(names)} pixel-art sprites in {OUT_DIR}")


if __name__ == "__main__":
    main()
