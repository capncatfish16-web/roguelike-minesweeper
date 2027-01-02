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
        # Heavy armored sapper juggernaut suit: visored helmet + blast collar + bulky pauldrons + breastplate + hazard sash!
        px = img.load()
        def put(x, y, c):
            if 0 <= x < 32 and 0 <= y < 32:
                px[x, y] = c

        st_hi = rgba("d4def2")
        st_lt = rgba("98a6c4")
        st_md = rgba("68748f")
        st_dk = rgba("454e66")
        st_sh = rgba("2d3345")
        visor_bg = rgba("161221")
        amber_hi = rgba("fff08a")
        amber_md = rgba("ff9e1b")
        haz_y = rgba("f5c542")
        haz_hi = rgba("fff299")
        haz_k = rgba("1e1a29")
        brass_hi = rgba("ffe380")
        brass_md = rgba("c98d28")

        # 1. Domed knight-sapper helmet (x=11..20, y=3..11)
        helm_rows = [
            (3, 13, 18), (4, 12, 19), (5, 11, 20), (6, 11, 20),
            (7, 11, 20), (8, 11, 20), (9, 11, 20), (10, 12, 19),
        ]
        for y, x0, x1 in helm_rows:
            for x in range(x0, x1 + 1):
                if y <= 4 or (x <= 13 and y <= 6):
                    put(x, y, st_hi if x <= 15 else st_lt)
                elif x <= 16:
                    put(x, y, st_lt if y < 9 else st_md)
                elif x <= 18:
                    put(x, y, st_md)
                else:
                    put(x, y, st_dk)
        # Reinforced brow crest & top vent ridge
        put(15, 2, st_lt)
        put(16, 2, st_md)
        for x in range(11, 21):
            put(x, 6, st_hi if x < 16 else st_md)
        # Narrow amber-glowing slit visor (y=7..8)
        for x in range(12, 20):
            put(x, 7, visor_bg)
            put(x, 8, visor_bg)
        for x in range(13, 19):
            put(x, 7, amber_hi if x in (14, 15, 16) else amber_md)
        put(15, 8, amber_md)
        put(16, 8, amber_md)
        # Chin breather grill
        put(14, 10, st_sh)
        put(16, 10, st_sh)
        put(17, 10, st_sh)

        # 2. Heavy blast collar / gorget (x=9..22, y=11..13)
        for y in range(11, 14):
            for x in range(9, 23):
                if y == 11:
                    put(x, y, st_hi if x < 16 else st_lt)
                elif y == 12:
                    put(x, y, st_md if x < 18 else st_dk)
                else:
                    put(x, y, st_sh)
        for bx in (11, 15, 16, 20):
            put(bx, 12, brass_hi if bx < 16 else brass_md)

        # 3. Bulky layered bolted shoulder pauldrons (left x=3..9, right x=22..28, y=12..20)
        for y in range(12, 21):
            # Left pauldron
            lx0 = 5 if y == 12 else (4 if y in (13, 19, 20) else 3)
            lx1 = 9 if y < 19 else 8
            for x in range(lx0, lx1 + 1):
                if y in (12, 13):
                    put(x, y, st_hi if x <= 6 else st_lt)
                elif y == 16:
                    put(x, y, st_sh)  # layered plate seam
                elif y == 17:
                    put(x, y, st_lt if x <= 6 else st_md)
                elif y >= 19:
                    put(x, y, st_dk)
                else:
                    put(x, y, st_lt if x <= 5 else st_md)
            # Right pauldron
            rx0 = 22 if y < 19 else 23
            rx1 = 26 if y == 12 else (27 if y in (13, 19, 20) else 28)
            for x in range(rx0, rx1 + 1):
                if y in (12, 13):
                    put(x, y, st_lt if x <= 25 else st_md)
                elif y == 16:
                    put(x, y, st_sh)  # layered plate seam
                elif y == 17:
                    put(x, y, st_md if x <= 25 else st_dk)
                elif y >= 19:
                    put(x, y, st_sh)
                else:
                    put(x, y, st_md if x <= 25 else st_dk)
        # Pauldron rivets
        put(5, 14, brass_hi)
        put(5, 18, brass_hi)
        put(26, 14, brass_md)
        put(26, 18, brass_md)

        # 4. Heavy layered steel breastplate & tasset skirt (x=8..23, y=13..28)
        for y in range(13, 29):
            if y <= 21:
                x0, x1 = 8, 23
            elif y <= 24:
                x0, x1 = 9, 22  # armored waist taper
            else:
                x0, x1 = 8, 23  # armored hip tassets
            for x in range(x0, x1 + 1):
                if y == 28 and x in (15, 16):
                    continue  # tasset center split
                if y >= 25 and x in (15, 16):
                    put(x, y, st_sh)
                elif x <= 11:
                    put(x, y, st_lt if y < 22 else st_md)
                elif x <= 17:
                    put(x, y, st_md)
                elif x <= 21:
                    put(x, y, st_dk)
                else:
                    put(x, y, st_sh)

        # Breastplate pectoral highlights & center ridge
        for x in range(10, 15):
            put(x, 14, st_hi)
            put(x, 15, st_lt)
        for x in range(17, 22):
            put(x, 14, st_lt)
        for y in range(14, 22):
            put(15, y, st_hi if y < 18 else st_lt)
            put(16, y, st_dk)
        # Tasset upper trim highlight
        for x in range(9, 23):
            if x not in (15, 16):
                put(x, 25, st_lt if x < 15 else st_md)

        # 5. Diagonal yellow-black hazard sash across chestplate (top-left to bottom-right)
        for y in range(14, 23):
            cx = 10 + int((y - 14) * 1.35)
            for dx in (-1, 0, 1):
                x = cx + dx
                if 9 <= x <= 22:
                    stripe = ((x + y) // 2) % 2 == 0
                    if stripe:
                        put(x, y, haz_hi if x < 15 else haz_y)
                    else:
                        put(x, y, haz_k)

        # 6. Heavy armored hazard belt & brass buckle (y=22..24)
        for x in range(9, 23):
            put(x, 22, haz_k)
            put(x, 23, haz_y if (x % 3 != 0) else haz_k)
            put(x, 24, haz_k)
        # Bold brass buckle dead center (x=13..18, y=21..24)
        for y in range(21, 25):
            for x in range(13, 19):
                if y in (21, 24) or x in (13, 18):
                    put(x, y, brass_hi if (x <= 15 and y <= 22) else brass_md)
                else:
                    put(x, y, st_sh)
        put(15, 22, amber_hi)
        put(16, 22, amber_md)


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
        # Authentic tied medieval apothecary herb sprig: curving woody stem, twine bow,
        # asymmetrical feathery sage/rosemary leaf pairs, tiny golden-white blossoms & sparkles!
        px = img.load()
        def put(x, y, c):
            if 0 <= x < 32 and 0 <= y < 32:
                px[x, y] = c

        stem_dk = rgba("4d3624")
        stem_md = rgba("6e5230")
        stem_gn = rgba("357548")
        leaf_dk = rgba("1e633b")
        leaf_md = rgba("36a65c")
        leaf_lt = rgba("6be088")
        leaf_hi = rgba("c4ffd4")
        twine_dk = rgba("8f2820")
        twine_md = rgba("d64937")
        twine_hi = rgba("ff8c69")
        blos_w = rgba("fffbe0")
        blos_y = rgba("ffd95e")
        blos_c = rgba("ff9e3b")

        def draw_leaf(pts, flip_light=False):
            # pts: list of (x, y, tone) where tone in ('dk','md','lt','hi')
            tones = {"dk": leaf_dk, "md": leaf_md, "lt": leaf_lt, "hi": leaf_hi}
            for x, y, t in pts:
                put(x, y, tones[t])

        # 1. Curving woody-green main stalk from bottom-left (9,28) to upper-right (22,5)
        main_stem = [
            (9, 28, stem_dk), (10, 27, stem_dk), (10, 26, stem_md), (11, 25, stem_md),
            (11, 24, stem_md), (12, 23, stem_md), (12, 22, stem_md), (13, 21, stem_gn),
            (13, 20, stem_gn), (14, 19, stem_gn), (14, 18, stem_gn), (15, 17, stem_gn),
            (15, 16, stem_gn), (16, 15, stem_gn), (17, 14, stem_gn), (17, 13, stem_gn),
            (18, 12, stem_gn), (19, 11, stem_gn), (19, 10, stem_gn), (20, 9, stem_gn),
            (20, 8, stem_gn), (21, 7, leaf_dk), (21, 6, leaf_md),
        ]
        for x, y, c in main_stem:
            put(x, y, c)

        # Secondary slender sprig branching left-upward from the tie (12,22) -> (8,10)
        sub_stem = [
            (11, 22, stem_dk), (11, 21, stem_md), (10, 20, stem_gn), (10, 19, stem_gn),
            (9, 18, stem_gn), (9, 17, stem_gn), (8, 16, stem_gn), (8, 15, stem_gn),
            (8, 14, stem_gn), (8, 13, leaf_dk), (8, 12, leaf_md),
        ]
        for x, y, c in sub_stem:
            put(x, y, c)

        # 2. Asymmetrical feathery sage/rosemary leaf pairs branching along both stalks!
        # Helper to draw a crisp pointed narrow herbal leaf from (x0,y0) in direction (dx,dy)
        def sprig_leaf(x0, y0, dx, dy, length=5):
            for i in range(1, length + 1):
                lx = int(round(x0 + dx * i))
                ly = int(round(y0 + dy * i))
                # Core spine
                tone = leaf_hi if i == length else (leaf_lt if i >= length - 1 else leaf_md)
                put(lx, ly, tone)
                # Width on middle segments
                if 1 <= i <= length - 1:
                    # perpendicular offset
                    px1, py1 = lx, ly - 1
                    px2, py2 = lx, ly + 1
                    if abs(dy) > abs(dx):
                        px1, py1 = lx - 1, ly
                        px2, py2 = lx + 1, ly
                    put(px1, py1, leaf_hi if i == length - 1 else leaf_lt)
                    put(px2, py2, leaf_dk if i <= 2 else leaf_md)

        # Main stalk asymmetrical pairs (feathery rosemary/sage leaves angling upward!)
        sprig_leaf(13, 20, -1.0, -0.7, 5)   # lower-left frond
        sprig_leaf(14, 19, 1.0, -0.25, 6)   # lower-right frond
        sprig_leaf(15, 16, -0.85, -0.95, 6) # mid-left frond
        sprig_leaf(16, 15, 1.0, -0.45, 6)   # mid-right frond
        sprig_leaf(18, 12, -0.7, -1.0, 5)   # upper-left frond
        sprig_leaf(19, 11, 1.0, -0.6, 5)    # upper-right frond
        sprig_leaf(20, 8, -0.45, -1.0, 4)   # crown-left tip
        sprig_leaf(21, 7, 0.75, -0.85, 4)   # crown-right tip

        # Secondary left sprig leaves
        sprig_leaf(9, 18, -1.0, -0.45, 4)
        sprig_leaf(8, 15, -0.95, -0.75, 4)
        sprig_leaf(8, 13, 0.4, -1.0, 4)
        sprig_leaf(8, 12, -0.6, -1.0, 3)

        # 3. Tiny warm terracotta/crimson apothecary twine wrap & bow near base (x=10..15, y=21..25)
        for bx in (10, 11, 12, 13):
            put(bx, 22, twine_hi if bx <= 11 else twine_md)
            put(bx, 23, twine_md if bx <= 11 else twine_dk)
        # Cute tied bow loop & trailing ribbons on the right
        put(14, 21, twine_hi)
        put(15, 22, twine_md)
        put(14, 22, twine_dk)
        put(14, 23, twine_md)
        put(15, 24, twine_md)
        put(16, 25, twine_dk)
        put(9, 24, twine_md)
        put(8, 25, twine_dk)

        # 4. 3 delicate tiny golden-white healing blossoms tucked near the upper tips
        for bx, by in [(22, 5), (14, 8), (7, 10)]:
            put(bx, by, blos_c)
            put(bx - 1, by, blos_w)
            put(bx + 1, by, blos_y)
            put(bx, by - 1, blos_w)
            put(bx, by + 1, blos_y)

        # Outline the botanical sprig cleanly, THEN add warm emerald/gold sparkle motes!
        out = add_outline(img)
        opx = out.load()
        for sx, sy, sc in [
            (26, 4, rgba("fff6b8")),
            (27, 9, rgba("80ffaa")),
            (18, 3, rgba("ffffff")),
            (18, 2, rgba("80ffaa", 200)),
            (4, 13, rgba("fff6b8")),
            (25, 16, rgba("6bf096", 220)),
        ]:
            if 0 <= sx < 32 and 0 <= sy < 32 and opx[sx, sy][3] == 0:
                opx[sx, sy] = sc
        return out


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
        # Iconic glowing cyan crystal orb in ornate brass tripod/ring mount
        # + crisp concentric emerald-cyan radar/sonar echo arcs, diagonal sweep wedge, & green ping blips!
        import math
        px = img.load()
        def put(x, y, c):
            if 0 <= x < 32 and 0 <= y < 32:
                px[x, y] = c

        orb_cx, orb_cy, orb_r = 13.5, 16.5, 7.2
        glass_dk = rgba("0c3d66")
        glass_md = rgba("146ea8")
        glass_lt = rgba("32b8f0")
        glass_hi = rgba("b5f2ff")
        sweep_md = rgba("2ce8b5")
        sweep_hi = rgba("9effe6")
        grid_c = rgba("1c8ec2")
        brass_hi = rgba("fff099")
        brass_lt = rgba("f2bc3d")
        brass_md = rgba("b87b1a")
        brass_dk = rgba("78490c")

        # 1. Crystal orb interior with radar reticle & diagonal sweep wedge
        for y in range(9, 25):
            for x in range(6, 22):
                dx = x - orb_cx
                dy = y - orb_cy
                dist = math.hypot(dx, dy)
                if dist <= orb_r:
                    ang = math.degrees(math.atan2(dy, dx))  # -180..180, upper-right is -75..-15
                    if dist > orb_r - 1.1:
                        c = glass_lt if (dx < 0 and dy < 0) else glass_dk
                    elif -72 <= ang <= -18:
                        # Bright emerald-cyan radar sweep wedge!
                        if -34 <= ang <= -18:
                            c = sweep_hi if dist > 2.2 else rgba("ffffff")
                        else:
                            c = sweep_md
                    elif abs(dist - 4.0) < 0.65 or (abs(dx) < 0.6 and dist < 6.0) or (abs(dy) < 0.6 and dist < 6.0):
                        c = grid_c
                    elif dx < -1.0 and dy < -1.0 and dist < 5.2:
                        c = glass_lt
                    else:
                        c = glass_md if (dx + dy) < 2.0 else glass_dk
                    put(x, y, c)

        # Specular glass crescent on upper-left of orb
        for sx, sy in [(9, 12), (10, 11), (11, 11), (9, 13)]:
            put(sx, sy, glass_hi)
        put(10, 12, rgba("ffffff"))

        # Center emitter node + 2 bright green ping blips inside the orb!
        put(13, 16, rgba("d6fff5"))
        put(14, 16, sweep_hi)
        # Ping blip 1 (upper-right in sweep)
        put(16, 13, rgba("ffffff"))
        put(17, 13, rgba("6bff7a"))
        put(16, 14, rgba("6bff7a"))
        # Ping blip 2 (lower-left)
        put(10, 19, rgba("6bff7a"))
        put(11, 19, rgba("c9ffd0"))

        # 2. Ornate brass ring cradle & tripod mount gripping bottom of orb (y=20..28)
        # Brass collar ring hugging orb sides
        for x in range(7, 21):
            put(x, 22, brass_hi if x < 13 else brass_lt)
            put(x, 23, brass_md if x < 16 else brass_dk)
        # Side claw prongs cradling the orb
        put(6, 20, brass_hi); put(6, 21, brass_lt); put(7, 21, brass_md)
        put(20, 20, brass_lt); put(21, 20, brass_md); put(20, 21, brass_dk)
        # Central stem & tripod feet
        for y in range(24, 27):
            put(13, y, brass_lt)
            put(14, y, brass_md)
        # Left foot, center foot, right foot
        for fx, fy, fc in [
            (9, 25, brass_lt), (8, 26, brass_hi), (7, 27, brass_lt), (8, 27, brass_md), (9, 27, brass_dk),
            (12, 26, brass_hi), (13, 27, brass_lt), (14, 27, brass_md), (15, 26, brass_dk),
            (18, 25, brass_md), (19, 26, brass_lt), (20, 27, brass_md), (19, 27, brass_dk), (18, 27, brass_dk),
        ]:
            put(fx, fy, fc)
        # Ornate bottom brass base bar
        for x in range(8, 20):
            put(x, 27, brass_hi if x < 12 else (brass_lt if x < 16 else brass_md))
            put(x, 28, brass_md if x < 15 else brass_dk)

        # Outline the orb & brass mount cleanly first
        out = add_outline(img)
        opx = out.load()
        def oput(x, y, c):
            if 0 <= x < 32 and 0 <= y < 32:
                opx[x, y] = c

        # 3. AFTER outline: Glowing radar sweep beam & concentric emerald-cyan sonar echo arcs!
        # Subtle beam ray projecting out upper-right from orb
        for bx, by, bc in [
            (19, 10, rgba("a8fff0", 230)), (20, 9, rgba("5ef5d0", 210)),
            (21, 8, rgba("5ef5d0", 180)), (22, 7, rgba("38e8bd", 145)),
        ]:
            if opx[bx, by][3] == 0:
                oput(bx, by, bc)

        # Concentric radar/sonar echo arcs radiating upper-right & around orb!
        arc_specs = [
            (10.5, -88, 6, rgba("48f5c8", 245), rgba("b8fff0", 255)),
            (13.8, -82, 12, rgba("32e6be", 225), rgba("8cffdf", 245)),
            (17.0, -72, 4, rgba("28c9b0", 180), rgba("6bffdc", 210)),
            # Subtle counter-echo wave on upper-left to frame the scan!
            (10.5, -162, -122, rgba("38d9f0", 190), rgba("a6f2ff", 220)),
        ]
        for rad, a0, a1, col_edge, col_mid in arc_specs:
            amid = (a0 + a1) * 0.5
            for deg in range(a0, a1 + 1, 2):
                r = math.radians(deg)
                ax = int(round(orb_cx + math.cos(r) * rad))
                ay = int(round(orb_cy + math.sin(r) * rad))
                if 0 <= ax < 32 and 0 <= ay < 32 and opx[ax, ay][3] == 0:
                    c = col_mid if abs(deg - amid) < 18 else col_edge
                    oput(ax, ay, c)

        # Glowing green ping blip caught on the outer sonar arc!
        oput(26, 10, rgba("ffffff"))
        oput(25, 10, rgba("6bff7a"))
        oput(27, 10, rgba("6bff7a"))
        oput(26, 9, rgba("6bff7a"))
        oput(26, 11, rgba("42d964"))
        # Second smaller ping blip near top wave
        oput(18, 4, rgba("d9ffe0"))
        oput(19, 4, rgba("6bff7a"))

        return out


    elif id_name == "defuser":
        # Tinker's iron calipers / rune pliers
        d.line([9, 25, 16, 15], fill=rgba("8f9bb5"), width=3)
        d.line([23, 25, 16, 15], fill=rgba("8f9bb5"), width=3)
        d.arc([9, 5, 23, 18], 180, 360, fill=rgba("4fd6d6"), width=3)
        d.ellipse([13, 13, 19, 19], fill=rgba("f5c542"))
        d.point((16, 5), fill=rgba("ffffff"))

    elif id_name == "bandage":
        # Classic unrolling spiral spool of cream-white linen gauze bandage
        # with spiral top rings, folded cylinder shading, wavy trailing strip, & subtle crimson end-stitch!
        import math
        px = img.load()
        def put(x, y, c):
            if 0 <= x < 32 and 0 <= y < 32:
                px[x, y] = c

        lin_hi = rgba("fffdf7")
        lin_lt = rgba("f5ecda")
        lin_md = rgba("dfd0b6")
        lin_dk = rgba("bda98a")
        lin_sh = rgba("8f7a5e")
        stitch = rgba("d9454e")
        stitch_dk = rgba("9e2832")

        # 1. Cylindrical vertical spool body on the left (x=5..17, y=13..24)
        for y in range(13, 25):
            for x in range(5, 18):
                # Gently rounded bottom rim of cylinder
                if y == 24 and (x <= 6 or x >= 16):
                    continue
                if y == 23 and (x == 5 or x == 17):
                    continue
                # Smooth cylindrical shading left-lit -> right-shadowed
                if x <= 7:
                    c = lin_hi if y < 22 else lin_lt
                elif x <= 10:
                    c = lin_lt if y < 22 else lin_md
                elif x <= 13:
                    c = lin_md
                elif x <= 15:
                    c = lin_dk
                else:
                    c = lin_sh
                # Subtle woven linen horizontal gauze texture & fold line
                if y in (17, 20) and 6 <= x <= 15 and x % 2 == 0:
                    c = lin_md if x < 11 else lin_dk
                if y == 23 and 7 <= x <= 15:
                    c = lin_dk if x < 13 else lin_sh
                put(x, y, c)

        # 2. Elliptical top face of the linen roll (cx=11, cy=12, rx=6, ry=3.5) with unmistakable SPIRAL rings!
        for y in range(8, 17):
            for x in range(5, 18):
                nx = (x - 11.0) / 6.2
                ny = (y - 12.2) / 3.6
                r2 = nx * nx + ny * ny
                if r2 <= 1.0:
                    put(x, y, lin_hi if y < 12 else lin_lt)
        # Draw crisp concentric spiral crease on the top face!
        spiral_crease = [
            # Outer spiral ring
            (7, 11), (8, 10), (9, 10), (10, 10), (11, 10), (12, 10), (13, 10), (14, 11),
            (15, 12), (14, 13), (13, 14), (12, 14), (11, 14), (10, 14), (9, 14), (8, 13),
            # Inner spiral turn curving into center core
            (7, 12), (8, 11), (9, 11), (10, 11), (11, 11), (12, 11), (13, 12),
            (12, 13), (11, 13), (10, 13), (9, 12), (10, 12), (11, 12),
        ]
        for idx, (sx, sy) in enumerate(spiral_crease):
            # Core center is deepest shadow; outer spiral is crisp warm taupe crease
            if (sx, sy) in ((10, 12), (11, 12), (12, 13), (11, 13), (13, 12)):
                put(sx, sy, rgba("6e5a42"))
            elif sy <= 11:
                put(sx, sy, lin_sh)
            else:
                put(sx, sy, lin_sh)
        # Bright cream spiral ridge highlights between creases
        for hx, hy in [(6, 11), (6, 12), (7, 10), (9, 9), (11, 9), (13, 9), (15, 11), (16, 12), (11, 15), (9, 15)]:
            put(hx, hy, lin_hi)

        # 3. Wavy trailing strip of wrapped linen bandage unrolling cleanly to the right (x=14..28, y=15..24)
        # Smooth organic wave profile: y_top(x) undulates cleanly!
        for x in range(14, 29):
            t = (x - 14) / 14.0
            # Wave rises gently in middle then curls down at cut edge
            wave_y = 18.2 - 2.3 * math.sin(t * math.pi * 1.15)
            y0 = int(round(wave_y))
            band_h = 6 if x < 27 else 5
            for dy in range(band_h):
                y = y0 + dy
                if x <= 16 and dy < 4:
                    # Slight tucked shadow where strip leaves the spool
                    c = lin_dk if x == 14 else (lin_md if dy > 0 else lin_lt)
                elif dy == 0:
                    c = lin_hi  # crisp top lit fold edge
                elif dy <= 2:
                    c = lin_hi if (18 <= x <= 23) else lin_lt
                elif dy == 3:
                    c = lin_lt if (18 <= x <= 23) else lin_md
                elif dy == 4:
                    c = lin_md if (19 <= x <= 24) else lin_dk
                else:
                    c = lin_dk if x < 25 else lin_sh  # soft underside curl shadow
                # Subtle woven gauze weave dots
                if dy in (2, 3) and x in (19, 21, 23, 25):
                    c = lin_md if dy == 3 else lin_lt
                put(x, y, c)

        # 4. Tiny subtle crimson woven edge-stitch near right cut edge (clean 2px linen hem!)
        end_y = int(round(18.2 - 2.3 * math.sin((26 - 14) / 14.0 * math.pi * 1.15)))
        put(26, end_y + 1, stitch)
        put(26, end_y + 3, stitch_dk)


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
