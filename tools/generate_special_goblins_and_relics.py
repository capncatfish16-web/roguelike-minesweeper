#!/usr/bin/env python3
"""Generate crisp 32x32 pixel-art sprites for the 2 new special Goblins
(Burrow Slink & Gilded Herald) and 4 new Relics (Flagsmith's Belt + 3 Black
Market Legendary Relics)."""

import os
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
os.makedirs(OUT_DIR, exist_ok=True)


def new_icon():
    return Image.new("RGBA", (32, 32), (0, 0, 0, 0))


def outline(img, col=(16, 12, 24, 255)):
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
                        dst[x, y] = col
                        break
    return out


def make_goblin_burrower():
    # Burrow Slink (B2): Miner's iron helmet + glowing amber headlamp + mole claws + bulging loot sack!
    img = new_icon()
    d = ImageDraw.Draw(img)
    # Dirt-brown trench coat & bulging coin sack on back
    d.ellipse([20, 13, 30, 26], fill=(166, 114, 52, 255))
    d.ellipse([22, 15, 28, 22], fill=(214, 158, 72, 255))
    d.point((25, 17), fill=(255, 230, 110, 255))
    d.polygon([(8, 17), (22, 17), (23, 28), (7, 28)], fill=(104, 72, 46, 255))
    d.rectangle([10, 23, 20, 25], fill=(64, 42, 28, 255))
    d.rectangle([14, 23, 16, 25], fill=(245, 198, 72, 255))
    # Pointy goblin ears
    d.polygon([(4, 12), (9, 11), (9, 15)], fill=(86, 168, 74, 255))
    d.polygon([(25, 12), (20, 11), (20, 15)], fill=(86, 168, 74, 255))
    # Sooty goblin face
    d.ellipse([8, 9, 21, 19], fill=(92, 176, 78, 255))
    # Mischievous squinting amber eyes + toothy grin
    d.rectangle([10, 13, 13, 15], fill=(255, 212, 64, 255))
    d.rectangle([16, 13, 19, 15], fill=(255, 212, 64, 255))
    d.point((12, 14), fill=(26, 18, 28, 255))
    d.point((17, 14), fill=(26, 18, 28, 255))
    d.line([(11, 17), (18, 17)], fill=(255, 245, 224, 255))
    # Iron miner's helmet + glowing bright amber headlamp!
    d.pieslice([7, 4, 22, 16], 180, 360, fill=(104, 112, 134, 255))
    d.rectangle([6, 9, 23, 11], fill=(138, 148, 172, 255))
    d.ellipse([12, 5, 17, 10], fill=(255, 182, 42, 255))
    d.ellipse([13, 6, 16, 9], fill=(255, 250, 188, 255))
    # Digging iron pickaxe held on left!
    d.line([(5, 27), (9, 17)], fill=(132, 86, 48, 255), width=2)
    d.line([(3, 16), (11, 18)], fill=(192, 206, 230, 255), width=2)
    return outline(img)


def make_goblin_briber():
    # Gilded Herald / Briber (B3): Flashy purple-gold merchant cloak, jester/herald cap, brass war-horn & gold coins!
    img = new_icon()
    d = ImageDraw.Draw(img)
    # Gaudy royal-purple & gold-trimmed cloak
    d.polygon([(8, 16), (23, 16), (26, 29), (5, 29)], fill=(116, 42, 148, 255))
    d.polygon([(11, 17), (20, 17), (21, 28), (10, 28)], fill=(156, 62, 192, 255))
    d.line([(15, 17), (15, 28)], fill=(250, 208, 72, 255), width=2)
    d.line([(6, 28), (25, 28)], fill=(250, 208, 72, 255), width=1)
    # Pointy ears with gold earrings!
    d.polygon([(5, 11), (10, 10), (10, 14)], fill=(96, 188, 82, 255))
    d.polygon([(26, 11), (21, 10), (21, 14)], fill=(96, 188, 82, 255))
    d.point((6, 14), fill=(255, 218, 74, 255))
    d.point((25, 14), fill=(255, 218, 74, 255))
    # Smug goblin face
    d.ellipse([9, 8, 22, 18], fill=(104, 196, 88, 255))
    d.rectangle([11, 12, 14, 14], fill=(255, 96, 84, 255))
    d.rectangle([17, 12, 20, 14], fill=(255, 96, 84, 255))
    d.line([(12, 16), (19, 16)], fill=(255, 240, 180, 255))
    # Plumed merchant hat with gold medallion
    d.polygon([(8, 9), (15, 3), (23, 9)], fill=(138, 48, 172, 255))
    d.line([(8, 9), (23, 9)], fill=(252, 212, 74, 255), width=2)
    d.ellipse([14, 5, 17, 8], fill=(255, 232, 112, 255))
    # Brass Greed-Horn & scattering gold sparks on right!
    d.polygon([(20, 17), (28, 13), (29, 20), (20, 19)], fill=(246, 192, 58, 255))
    d.line([(28, 14), (29, 19)], fill=(255, 242, 164, 255))
    d.point((29, 10), fill=(255, 232, 92, 255))
    d.point((27, 8), fill=(255, 246, 150, 255))
    d.point((30, 22), fill=(255, 212, 64, 255))
    return outline(img)


def make_relic_flagsmith_belt():
    img = new_icon()
    d = ImageDraw.Draw(img)
    # Sturdy leather belt loop with brass buckle
    d.rectangle([4, 15, 27, 22], fill=(128, 76, 42, 255))
    d.rectangle([5, 16, 26, 20], fill=(158, 98, 56, 255))
    d.rectangle([12, 14, 19, 23], fill=(246, 198, 72, 255))
    d.rectangle([14, 16, 17, 21], fill=(74, 44, 28, 255))
    # Three crisp red iron pennants tucked into belt quiver!
    for x in (8, 16, 24):
        d.line([(x, 5), (x, 26)], fill=(196, 208, 228, 255), width=2)
        d.polygon([(x + 1, 5), (x + 7, 8), (x + 1, 12)], fill=(238, 66, 76, 255))
        d.line([(x + 1, 6), (x + 5, 8)], fill=(255, 144, 138, 255))
    return outline(img)


def make_relic_eclipse_crown():
    # Legendary: Unmistakable regal 5-spire dark-fantasy gold & obsidian eclipse crown!
    img = new_icon()
    px = img.load()

    def put(x, y, c):
        if 0 <= x < 32 and 0 <= y < 32:
            px[x, y] = c

    # Palette
    gold_hi = (255, 242, 166, 255)
    gold_lt = (248, 202, 72, 255)
    gold_md = (212, 148, 32, 255)
    gold_dk = (140, 88, 18, 255)
    gold_sh = (92, 54, 12, 255)

    velvet_hi = (224, 48, 86, 255)
    velvet_md = (168, 24, 62, 255)
    velvet_dk = (104, 14, 42, 255)

    obs_core = (16, 8, 30, 255)
    ame_hi = (250, 214, 255, 255)
    ame_md = (206, 102, 255, 255)
    ame_dk = (124, 40, 196, 255)

    # 1. Crimson velvet crown interior visible in the valleys between spires
    for y in range(13, 21):
        for x in range(7, 25):
            # Arch subtly higher toward center, lower at edges
            dx = abs(x - 15.5)
            top_y = 13 + int(dx * 0.35)
            if y >= top_y:
                if y == top_y and x < 17:
                    put(x, y, velvet_hi)
                elif x < 15:
                    put(x, y, velvet_md)
                else:
                    put(x, y, velvet_dk)

    # 2. Five sharp royal spires (tallest center + 2 medium inner + 2 flared outer)
    # Center spire (tallest: base x=13..18 at y=20, tip at y=5)
    center_rows = [
        (5, 15, 16),
        (6, 15, 16),
        (7, 15, 16),
        (8, 14, 17),
        (9, 14, 17),
        (10, 14, 17),
        (11, 14, 17),
        (12, 13, 18),
        (13, 13, 18),
        (14, 13, 18),
        (15, 13, 18),
        (16, 12, 19),
        (17, 12, 19),
        (18, 12, 19),
        (19, 12, 19),
    ]
    for y, x0, x1 in center_rows:
        for x in range(x0, x1 + 1):
            if y <= 6:
                put(x, y, gold_hi if x == x0 else gold_lt)
            elif x == x0:
                put(x, y, gold_hi)
            elif x == x1:
                put(x, y, gold_dk)
            elif x <= 15:
                put(x, y, gold_lt)
            else:
                put(x, y, gold_md)
    # Subtle dark-obsidian inset line inside center spire
    for y in range(10, 17):
        put(15, y, ame_dk)
        put(16, y, obs_core)
    put(15, 12, ame_md)
    put(15, 11, ame_hi)

    # Inner-left spire (peak at x=10, y=9)
    inner_left = [
        (9, 10, 10), (10, 9, 10), (11, 9, 11), (12, 9, 11),
        (13, 9, 11), (14, 9, 12), (15, 9, 12), (16, 8, 12),
        (17, 8, 12), (18, 8, 12), (19, 8, 12),
    ]
    for y, x0, x1 in inner_left:
        for x in range(x0, x1 + 1):
            if x == x0:
                put(x, y, gold_hi)
            elif x == x1:
                put(x, y, gold_dk)
            else:
                put(x, y, gold_lt)

    # Inner-right spire (peak at x=21, y=9)
    inner_right = [
        (9, 21, 21), (10, 21, 22), (11, 20, 22), (12, 20, 22),
        (13, 20, 22), (14, 19, 22), (15, 19, 22), (16, 19, 23),
        (17, 19, 23), (18, 19, 23), (19, 19, 23),
    ]
    for y, x0, x1 in inner_right:
        for x in range(x0, x1 + 1):
            if x == x0:
                put(x, y, gold_lt)
            elif x == x1:
                put(x, y, gold_sh)
            else:
                put(x, y, gold_md)

    # Outer-left flared point (tip at x=4, y=11)
    outer_left = [
        (11, 4, 4), (12, 4, 5), (13, 4, 6), (14, 5, 7),
        (15, 5, 7), (16, 5, 8), (17, 5, 8), (18, 5, 8), (19, 5, 8),
    ]
    for y, x0, x1 in outer_left:
        for x in range(x0, x1 + 1):
            if x == x0:
                put(x, y, gold_hi)
            elif x == x1:
                put(x, y, gold_dk)
            else:
                put(x, y, gold_lt)

    # Outer-right flared point (tip at x=27, y=11)
    outer_right = [
        (11, 27, 27), (12, 26, 27), (13, 25, 27), (14, 24, 26),
        (15, 24, 26), (16, 23, 26), (17, 23, 26), (18, 23, 26), (19, 23, 26),
    ]
    for y, x0, x1 in outer_right:
        for x in range(x0, x1 + 1):
            if x == x0:
                put(x, y, gold_lt)
            elif x == x1:
                put(x, y, gold_sh)
            else:
                put(x, y, gold_md)

    # 3. Burnished gold base band (x=5..26, y=20..26) with bevel & rivets
    for y in range(20, 27):
        x0 = 5 if y < 26 else 6
        x1 = 26 if y < 26 else 25
        for x in range(x0, x1 + 1):
            if y == 20:
                c = gold_hi if x < 17 else gold_lt
            elif y == 21:
                c = gold_lt if x < 18 else gold_md
            elif y == 25:
                c = gold_dk if x < 20 else gold_sh
            elif y == 26:
                c = gold_md if x < 15 else gold_dk
            else:
                # Middle recess band (y=22..24)
                if x < 12:
                    c = gold_md
                elif x < 20:
                    c = gold_dk
                else:
                    c = gold_sh
            put(x, y, c)

    # Gold bevel rivets & flanking amethyst studs along the band
    for rx in (7, 11, 20, 24):
        put(rx, 20, gold_hi)
        put(rx, 25, gold_hi if rx < 16 else gold_lt)
    # Side jewels at x=8..9 and x=22..23
    for sx in (8, 22):
        put(sx, 22, ame_hi if sx < 16 else ame_md)
        put(sx + 1, 22, ame_md)
        put(sx, 23, ame_md)
        put(sx + 1, 23, ame_dk)

    # 4. Eclipse obsidian-and-amethyst ring gem squarely on center band (x=13..18, y=19..25)
    # Gold bezel frame
    for x in range(13, 19):
        put(x, 19, gold_hi)
        put(x, 25, gold_dk)
    for y in range(20, 25):
        put(13, y, gold_hi)
        put(18, y, gold_dk)
    # Glowing amethyst eclipse ring
    ring_pts = [
        (14, 20), (15, 20), (16, 20), (17, 20),
        (14, 21), (17, 21),
        (14, 22), (17, 22),
        (14, 23), (17, 23),
        (14, 24), (15, 24), (16, 24), (17, 24),
    ]
    for rx, ry in ring_pts:
        if ry == 20 or rx == 14:
            put(rx, ry, ame_hi if (rx == 14 and ry <= 21) else ame_md)
        else:
            put(rx, ry, ame_dk if (rx == 17 and ry >= 23) else ame_md)
    # Pitch-black obsidian eclipse core
    for y in range(21, 24):
        for x in range(15, 17):
            put(x, y, obs_core)
    # Crisp white-lilac eclipse rim gleam
    put(14, 20, (255, 255, 255, 255))
    put(15, 20, ame_hi)

    # Crisp dark ink outline around crown body
    out = outline(img, col=(20, 12, 32, 255))
    opx = out.load()

    # 5. Tiny floating violet eclipse spark pixels above the spire tips (unoutlined!)
    sparks = [
        (15, 2, (255, 242, 255, 255)),
        (16, 2, (214, 134, 255, 255)),
        (15, 1, (196, 98, 255, 210)),
        (10, 6, (238, 186, 255, 255)),
        (10, 5, (180, 92, 255, 190)),
        (21, 6, (214, 134, 255, 255)),
        (21, 5, (180, 92, 255, 190)),
        (4, 8, (214, 134, 255, 220)),
        (27, 8, (214, 134, 255, 220)),
        (12, 4, (255, 224, 140, 220)),
        (19, 4, (255, 224, 140, 220)),
    ]
    for sx, sy, sc in sparks:
        if 0 <= sx < 32 and 0 <= sy < 32 and opx[sx, sy][3] == 0:
            opx[sx, sy] = sc

    return out


def make_relic_wyrmfang_blade():
    # Legendary: Mythic silver-obsidian jagged wyrm-bone greatsword with glowing runes,
    # crackling electric cyan-violet lightning arcs, embers, and white tip star-glint!
    img = new_icon()
    px = img.load()

    def put(x, y, c):
        if 0 <= x < 32 and 0 <= y < 32:
            px[x, y] = c

    # Palette
    gold_hi = (255, 244, 174, 255)
    gold_md = (246, 196, 62, 255)
    gold_dk = (158, 102, 22, 255)

    crim_hi = (224, 64, 84, 255)
    crim_md = (156, 32, 48, 255)
    crim_dk = (92, 18, 30, 255)

    obs_dk = (28, 14, 50, 255)
    obs_md = (58, 30, 98, 255)
    slv_hi = (244, 250, 255, 255)
    slv_md = (182, 198, 232, 255)
    bone_lt = (218, 196, 255, 255)
    bone_md = (146, 98, 214, 255)

    rune_core = (255, 248, 255, 255)
    rune_glow = (255, 84, 242, 255)

    # 1. Golden clawed pommel (bottom-left)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if abs(dx) + abs(dy) <= 2:
                x, y = 5 + dx, 26 + dy
                if dx < 0 or dy < 0:
                    put(x, y, gold_hi if (dx + dy) < -1 else gold_md)
                else:
                    put(x, y, gold_dk if (dx + dy) > 1 else gold_md)
    put(5, 26, (214, 88, 255, 255))
    put(4, 25, gold_hi)

    # 2. Crimson-wrapped hilt from (6,25) to (11,20)
    for i in range(6):
        x = 6 + i
        y = 25 - i
        put(x, y, crim_hi if i % 2 == 0 else crim_md)
        put(x + 1, y, crim_dk)
        put(x, y - 1, crim_hi if i % 2 == 0 else gold_md)

    # 3. Bold diagonal silver-obsidian jagged wyrm-bone greatsword blade (12,18) -> (27,4)
    for t in range(16):
        bx = 12 + t
        by = 19 - t
        # Clean continuous upper-left razor silver cutting edge!
        if t <= 14:
            put(bx - 1, by - 2, slv_hi)
            put(bx, by - 2, slv_hi)
            put(bx - 1, by - 1, slv_md)
        # Deep obsidian fuller core
        put(bx, by - 1, obs_dk)
        put(bx, by, obs_dk)
        # Lower-right jagged bone-obsidian bevel
        if t <= 13:
            put(bx + 1, by, obs_md)
            put(bx + 1, by + 1, bone_md if t % 2 == 0 else obs_md)
            put(bx + 2, by + 1, bone_lt if t in (2, 6, 10) else bone_md)

    # Sharp tapered blade tip at (27, 4)
    put(26, 4, slv_hi)
    put(27, 4, slv_hi)
    put(27, 5, slv_md)
    put(26, 5, obs_md)
    put(28, 3, (255, 255, 255, 255))

    # Jagged wyrm-fang serration teeth jutting along lower-right spine
    for tx, ty in [(16, 18), (20, 14), (24, 10)]:
        put(tx, ty, bone_lt)
        put(tx + 1, ty, bone_lt)
        put(tx, ty + 1, bone_md)

    # 3 crisp glowing magenta-white arcane runes cleanly spaced along the obsidian blade fuller!
    for rx, ry in [(15, 16), (19, 12), (23, 8)]:
        put(rx, ry, rune_core)
        put(rx, ry - 1, rune_glow)
        put(rx + 1, ry - 1, rune_core)
        put(rx - 1, ry, rune_glow)

    # 4. Ornate golden clawed crossguard (drawn over blade base)
    for k in range(-4, 5):
        gx = 12 + k
        gy = 19 + k
        put(gx, gy, gold_md)
        put(gx, gy - 1, gold_hi if k <= 1 else gold_md)
        put(gx - 1, gy, gold_hi if k < 0 else gold_dk)
        put(gx + 1, gy, gold_dk)
    # Clawed guard tips curving slightly toward blade!
    put(8, 13, gold_hi)
    put(9, 13, gold_md)
    put(8, 14, gold_hi)
    put(18, 23, gold_md)
    put(18, 22, gold_hi)
    put(17, 24, gold_dk)
    # Glowing gem set in crossguard center
    put(12, 19, (92, 248, 255, 255))
    put(11, 18, (255, 255, 255, 255))
    put(13, 20, (214, 96, 255, 255))

    # Crisp dark ink outline around blade & hilt
    out = outline(img, col=(20, 11, 34, 255))
    opx = out.load()

    def oput(x, y, c):
        if 0 <= x < 32 and 0 <= y < 32:
            opx[x, y] = c

    # 5. AFTER outline: Crackling electric cyan-violet lightning arcs spiraling cleanly around blade!
    cyan_hi = (224, 255, 255, 255)
    cyan_md = (58, 242, 255, 255)
    viol_glow = (196, 94, 255, 235)
    ember_gold = (255, 228, 112, 255)
    ember_pink = (255, 112, 248, 245)

    # Upper-left crackling lightning arc (clean 1-2px air gap from silver blade edge!)
    arc_top = [
        (9, 10, viol_glow), (10, 9, cyan_md), (11, 9, cyan_hi),
        (12, 8, cyan_md), (12, 7, viol_glow), (13, 7, cyan_md),
        (14, 8, cyan_hi), (15, 7, cyan_md), (16, 6, cyan_hi),
        (16, 5, viol_glow), (17, 4, cyan_md), (18, 4, cyan_hi),
        (19, 5, cyan_md), (20, 4, viol_glow),
    ]
    for x, y, c in arc_top:
        oput(x, y, c)

    # Lower-right crackling lightning arc (clean gap from serrated spine!)
    arc_bot = [
        (20, 22, viol_glow), (21, 21, cyan_md), (22, 21, cyan_hi),
        (23, 20, cyan_md), (23, 19, cyan_hi), (24, 18, cyan_md),
        (25, 18, viol_glow), (26, 17, cyan_md), (26, 16, cyan_hi),
        (27, 15, cyan_md), (28, 14, cyan_hi), (28, 13, viol_glow),
        (29, 12, cyan_md),
    ]
    for x, y, c in arc_bot:
        oput(x, y, c)

    # Crisp diagonal lightning tendril whipping across mid-blade!
    for x, y, c in [(16, 11, cyan_md), (17, 12, cyan_hi), (18, 13, (255, 255, 255, 255)), (19, 14, cyan_md), (20, 16, viol_glow)]:
        oput(x, y, c)

    # Floating crystal sparks & embers
    for x, y, c in [
        (5, 8, ember_pink), (8, 5, cyan_md), (13, 3, ember_gold),
        (24, 23, ember_gold), (29, 16, ember_pink), (30, 8, cyan_md),
        (9, 28, ember_gold), (23, 2, viol_glow),
    ]:
        oput(x, y, c)

    # Bright 4-point white star-glint at the blade tip (28, 3)
    oput(28, 3, (255, 255, 255, 255))
    for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        oput(28 + dx, 3 + dy, (255, 255, 255, 255))
    for dx, dy in [(-2, 0), (2, 0), (0, -2), (0, 2)]:
        oput(28 + dx, 3 + dy, cyan_hi)
    for dx, dy in [(-3, 0), (3, 0), (0, -3), (0, 3)]:
        oput(28 + dx, 3 + dy, cyan_md)
    for dx, dy in [(-1, -1), (1, -1), (-1, 1), (1, 1)]:
        oput(28 + dx, 3 + dy, (235, 200, 255, 235))

    return out



def make_relic_sovereign_hourglass():
    # Legendary: Obsidian & gold hourglass with glowing cyan-violet time sand!
    img = new_icon()
    d = ImageDraw.Draw(img)
    # Gold top & bottom caps + pillars
    d.rectangle([6, 4, 25, 7], fill=(248, 202, 72, 255))
    d.rectangle([6, 25, 25, 28], fill=(248, 202, 72, 255))
    d.line([(8, 7), (8, 25)], fill=(186, 146, 54, 255), width=2)
    d.line([(23, 7), (23, 25)], fill=(186, 146, 54, 255), width=2)
    # Glass bulbs
    d.polygon([(10, 7), (21, 7), (17, 16), (14, 16)], fill=(48, 42, 82, 235))
    d.polygon([(14, 16), (17, 16), (21, 25), (10, 25)], fill=(48, 42, 82, 235))
    # Glowing cyan-violet sands of time
    d.polygon([(11, 9), (20, 9), (16, 15), (15, 15)], fill=(122, 232, 255, 255))
    d.line([(16, 15), (16, 23)], fill=(236, 182, 255, 255))
    d.polygon([(11, 25), (20, 25), (16, 20)], fill=(198, 128, 255, 255))
    d.point((15, 11), fill=(255, 255, 255, 255))
    return outline(img, col=(24, 14, 42, 255))


def main():
    sprites = {
        "goblin_burrower.png": make_goblin_burrower(),
        "goblin_briber.png": make_goblin_briber(),
        "relic_flagsmith_belt.png": make_relic_flagsmith_belt(),
        "relic_eclipse_crown.png": make_relic_eclipse_crown(),
        "relic_wyrmfang_blade.png": make_relic_wyrmfang_blade(),
        "relic_sovereign_hourglass.png": make_relic_sovereign_hourglass(),
    }
    for name, img in sprites.items():
        img.save(os.path.join(OUT_DIR, name))
    print(f"Generated {len(sprites)} new sprites in {OUT_DIR}")


if __name__ == "__main__":
    main()
