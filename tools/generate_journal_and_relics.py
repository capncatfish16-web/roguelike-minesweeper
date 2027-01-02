#!/usr/bin/env python3
"""Generates:
1. 6 new 32x32 pixel-art relic icons (Goblin Snare, Frostbite Charm,
   Antidote Vial, Warhammer, Lantern of Echoes, Aegis Buckler).
2. 16 atmospheric 160x104 illustrated medieval field-journal sketches
   (assets/journal/art_*.png) drawn in warm parchment, iron ink, and
   accent watercolor tints so every Lore Trace feels like a real journal page!
"""

import os
import math
from PIL import Image, ImageDraw

SPRITE_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
JOURNAL_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "journal")
os.makedirs(JOURNAL_DIR, exist_ok=True)
OUTLINE = (18, 13, 26, 255)


def rgba(h: str, a: int = 255) -> tuple:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def add_outline(img: Image.Image) -> Image.Image:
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
                        dst[x, y] = OUTLINE
                        break
    return out


# --- 6 New 32x32 Relic Icons -------------------------------------------------

def make_new_relics() -> None:
    # 1. Goblin Snare: iron jaws & golden bait coin
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.arc([5, 8, 27, 26], 0, 360, fill=rgba("7a859e"), width=3)
    for tx in (8, 13, 18, 23):
        d.polygon([(tx, 11), (tx + 2, 11), (tx + 1, 7)], fill=rgba("d4ddf0"))
        d.polygon([(tx, 23), (tx + 2, 23), (tx + 1, 27)], fill=rgba("d4ddf0"))
    d.ellipse([12, 13, 20, 21], fill=rgba("f5c542"))
    d.point((15, 15), fill=rgba("fff8cc"))
    add_outline(img).save(os.path.join(SPRITE_DIR, "relic_goblin_snare.png"))

    # 2. Frostbite Charm: glowing sapphire snowflake talisman
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for ang in range(0, 180, 60):
        r = math.radians(ang)
        x0, y0 = int(16 - math.cos(r) * 10), int(16 - math.sin(r) * 10)
        x1, y1 = int(16 + math.cos(r) * 10), int(16 + math.sin(r) * 10)
        d.line([(x0, y0), (x1, y1)], fill=rgba("7fd6ff"), width=3)
    d.ellipse([11, 11, 21, 21], fill=rgba("38b6ff"))
    d.ellipse([13, 13, 19, 19], fill=rgba("e0f8ff"))
    add_outline(img).save(os.path.join(SPRITE_DIR, "relic_frostbite_charm.png"))

    # 3. Antidote Vial: emerald-silver apothecary vial
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([13, 4, 19, 8], fill=rgba("b8823c"))
    d.rectangle([12, 8, 20, 11], fill=rgba("cfd8e8"))
    d.polygon([(12, 11), (20, 11), (24, 24), (20, 27), (12, 27), (8, 24)], fill=rgba("2ca85c"))
    d.polygon([(11, 15), (21, 15), (22, 24), (10, 24)], fill=rgba("66f092"))
    d.rectangle([12, 16, 15, 21], fill=rgba("d4ffe0"))
    add_outline(img).save(os.path.join(SPRITE_DIR, "relic_antidote_vial.png"))

    # 4. Warhammer: brutal medieval Gothic flanged/spiked warhammer
    make_relic_warhammer().save(os.path.join(SPRITE_DIR, "relic_warhammer.png"))

    # 5. Lantern of Echoes: arcane violet-gold ghost lantern
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.arc([11, 3, 21, 11], 180, 360, fill=rgba("f5c542"), width=2)
    d.rectangle([9, 9, 23, 25], fill=rgba("c98d28"))
    d.rectangle([11, 11, 21, 23], fill=rgba("b86bff"))
    d.ellipse([13, 13, 19, 21], fill=rgba("f5e0ff"))
    d.rectangle([8, 24, 24, 27], fill=rgba("8f5c14"))
    add_outline(img).save(os.path.join(SPRITE_DIR, "relic_lantern_echoes.png"))

    # 6. Aegis Buckler: crisp iconic knight's heraldic heater/buckler shield
    make_relic_aegis_buckler().save(os.path.join(SPRITE_DIR, "relic_aegis_buckler.png"))


def make_relic_aegis_buckler() -> Image.Image:
    # Crisp iconic knight's heraldic heater shield:
    # thick polished gold-and-steel rim with corner rivets, rich royal-cobalt & deep-sapphire enamel,
    # bold symmetrical golden winged-cross / radiant sunburst emblem, & diagonal specular sheen!
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = img.load()

    def put(x, y, c):
        if 0 <= x < 32 and 0 <= y < 32:
            px[x, y] = c

    gold_hi = rgba("fff6b8")
    gold_lt = rgba("f7c948")
    gold_md = rgba("cf8d22")
    gold_dk = rgba("8c5510")
    steel_hi = rgba("eef5ff")
    steel_md = rgba("98a8c7")
    steel_dk = rgba("353f59")

    sap_dk = rgba("102963")
    sap_md = rgba("1c4ba3")
    sap_lt = rgba("2d72db")
    sheen_lt = rgba("63b3ff")
    sheen_hi = rgba("b5e2ff")

    def half_width(y: int) -> int:
        # Classic medieval heater shield profile (y=4..27)
        if y < 4 or y > 27:
            return -1
        if y == 4:
            return 9
        if y <= 13:
            return 10
        # Smooth gothic taper from y=14 down to sharp point at y=27
        t = (y - 13) / 14.0
        return max(0, int(round(10.0 * (1.0 - t * t * 0.96))))

    # 1. Fill shield body: outer gold-and-steel rim + inner sapphire enamel face
    for y in range(4, 28):
        hw = half_width(y)
        x0 = 15 - hw
        x1 = 16 + hw
        for x in range(x0, x1 + 1):
            dist_edge = min(x - x0, x1 - x)
            top_dist = y - 4
            bot_dist = 27 - y
            # Outer gold rim (2px thick, bevel-lit top-left to bottom-right)
            is_outer_rim = (top_dist <= 1) or (dist_edge <= 1) or (bot_dist <= 1)
            is_inner_bevel = (not is_outer_rim) and (top_dist == 2 or dist_edge == 2 or bot_dist == 2)
            if is_outer_rim:
                if top_dist == 0 or x == x0:
                    c = gold_hi if (x + y < 29) else gold_lt
                elif x == x1 or bot_dist == 0:
                    c = gold_dk if (x + y > 36) else gold_md
                else:
                    c = gold_lt if (x + y < 32) else gold_md
            elif is_inner_bevel:
                # Polished steel inner fillet framing the enamel
                c = steel_hi if (x < 16 and y < 15) else (steel_md if (x + y < 34) else steel_dk)
            else:
                # Rich royal-cobalt & deep-sapphire enameled face
                diag = x + y
                if 18 <= diag <= 23 and y <= 17:
                    # Sharp diagonal specular sheen across upper-left enamel!
                    c = sheen_hi if diag in (20, 21) else sheen_lt
                elif diag < 26:
                    c = sap_lt
                elif diag < 35:
                    c = sap_md
                else:
                    c = sap_dk
            put(x, y, c)

    # Subtle royal crown bevel along top edge (x=11..20, y=3)
    for x in range(11, 21):
        put(x, 3, gold_hi if x <= 15 else gold_lt)

    # Crisp corner & perimeter rivets along the gold rim
    for rx, ry in [(7, 6), (24, 6), (6, 14), (25, 14), (10, 22), (21, 22), (15, 25), (16, 25)]:
        put(rx, ry, steel_hi if rx < 16 else steel_md)

    # 2. Clean symmetrical golden winged-cross / radiant sunburst emblem centered at (15.5, 14.5)
    # Soft dark-sapphire halo behind cross arms so emblem pops sharply against upper-left sheen!
    for y in range(8, 23):
        put(14, y, sap_dk)
        put(17, y, sap_dk)
    for x in range(9, 23):
        put(x, 13, sap_dk)
        put(x, 16, sap_dk)

    # 4 diagonal sunburst rays radiating cleanly between the cross arms
    ray_pts = [
        # Upper-left & upper-right rays
        (12, 11, gold_hi), (11, 10, gold_lt),
        (19, 11, gold_lt), (20, 10, gold_md),
        # Lower-left & lower-right rays
        (12, 18, gold_lt), (11, 19, gold_md),
        (19, 18, gold_md), (20, 19, gold_dk),
    ]
    for rx, ry, rc in ray_pts:
        put(rx, ry, rc)

    # Vertical cross shaft (x=15..16, y=8..22) with flared heraldic north/south tips
    for y in range(8, 23):
        put(15, y, gold_hi if y < 16 else gold_lt)
        put(16, y, gold_lt if y < 16 else gold_md)
    # Flared top & bottom cross tips
    for fx in (14, 17):
        put(fx, 8, gold_hi if fx == 14 else gold_lt)
        put(fx, 9, gold_lt if fx == 14 else gold_md)
        put(fx, 21, gold_lt if fx == 14 else gold_md)
        put(fx, 22, gold_md if fx == 14 else gold_dk)

    # Horizontal winged cross arms (y=14..15, x=9..22) with flared heraldic wings!
    for x in range(9, 23):
        put(x, 14, gold_hi if x < 17 else gold_lt)
        put(x, 15, gold_lt if x < 16 else gold_md)
    # Winged tips on left (x=9..10) and right (x=21..22)
    for wy in (13, 16):
        put(9, wy, gold_hi if wy == 13 else gold_lt)
        put(10, wy, gold_lt if wy == 13 else gold_md)
        put(21, wy, gold_lt if wy == 13 else gold_md)
        put(22, wy, gold_md if wy == 13 else gold_dk)

    # Central raised diamond boss with crisp specular core (x=14..17, y=13..16)
    for y in range(13, 17):
        for x in range(14, 18):
            if (x in (14, 17)) and (y in (13, 16)):
                put(x, y, gold_dk if x == 17 else gold_md)
            elif x <= 15 and y <= 14:
                put(x, y, rgba("ffffff") if (x == 15 and y == 14) else gold_hi)
            else:
                put(x, y, gold_lt if y == 14 else gold_md)

    return add_outline(img)


def make_relic_warhammer() -> Image.Image:
    """Brutal medieval Gothic flanged & spiked WARHAMMER (32x32):
    long diagonal dark-iron haft wrapped in crimson leather with a spiked pommel,
    heavy sculpted steel crushing face with 3 forged flanges, vicious curved
    armor-piercing war-pick beak on the back, sharp top thrusting spear-spike,
    golden rune collar, and gleaming metallic specular highlights."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = img.load()

    def put(x: int, y: int, c: tuple) -> None:
        if 1 <= x <= 30 and 1 <= y <= 30:
            px[x, y] = c

    # Metallic steel, iron, gold, and crimson leather palettes
    st_wh = rgba("f5f9ff")
    st_hi = rgba("cdd9f2")
    st_lt = rgba("95a4c4")
    st_md = rgba("63708f")
    st_dk = rgba("3a4259")
    st_sh = rgba("222738")

    haft_hi = rgba("6c748c")
    haft_md = rgba("43495c")
    haft_dk = rgba("262a38")

    red_hi = rgba("ff6b78")
    red_lt = rgba("d93848")
    red_md = rgba("9e1b2a")
    red_dk = rgba("5e0e18")

    gold_hi = rgba("fff6b8")
    gold_lt = rgba("f7c948")
    gold_md = rgba("cf8d22")
    gold_dk = rgba("854e0d")

    # Rotated weapon coordinate system centered at head socket (19.0, 12.6)
    # u = along haft toward top spear-spike (+x, -y)
    # n = perpendicular toward upper-left crushing face (-x, -y)
    cx, cy = 19.0, 12.6
    inv_sqrt2 = 0.70710678
    ux, uy = inv_sqrt2, -inv_sqrt2
    nx, ny = -inv_sqrt2, -inv_sqrt2

    for y in range(1, 31):
        for x in range(1, 31):
            dx = x - cx
            dy = y - cy
            s = dx * ux + dy * uy  # along haft (-19 pommel .. 0 socket .. +11 spear tip)
            t = dx * nx + dy * ny  # +t = upper-left crushing face, -t = lower-right war-pick beak

            c = None

            # 1. Spiked octagonal pommel at bottom-left (s in [-20.5 .. -15.0])
            if -20.5 <= s <= -15.0:
                if s < -17.6:
                    # Sharp forged pommel spike
                    half_w = max(0.0, (s + 20.5) * 0.62)
                    if abs(t) <= half_w:
                        c = st_wh if t >= 0.2 else (st_lt if t >= -0.4 else st_dk)
                else:
                    # Heavy flanged steel & gold pommel knob
                    half_w = 2.45 if -17.0 <= s <= -15.8 else 1.75
                    if abs(t) <= half_w:
                        if -15.8 < s <= -15.0:
                            c = gold_hi if t > 0.3 else (gold_lt if t > -0.6 else gold_dk)
                        else:
                            c = st_wh if t > 0.9 else (st_lt if t > -0.4 else st_sh)

            # 2. Long diagonal dark-iron haft + crimson leather grip wrap (s in [-15.0 .. -2.5])
            if c is None and -15.0 < s <= -2.5:
                if abs(t) <= 1.38:
                    if -14.8 <= s <= -6.8:
                        # Diagonal crimson leather grip wraps with bright highlight on top edge
                        stripe = ((s * 1.15 + t * 0.65) % 2.4)
                        if stripe < 0.55:
                            c = red_dk
                        elif t > 0.45:
                            c = red_hi
                        elif t > -0.25:
                            c = red_lt
                        else:
                            c = red_md
                    else:
                        # Upper forged dark-iron haft with metallic steel langets
                        if abs(t) <= 0.45 and -5.6 <= s <= -3.0:
                            c = st_hi if t >= 0 else st_md
                        elif t > 0.4:
                            c = haft_hi
                        elif t > -0.4:
                            c = haft_md
                        else:
                            c = haft_dk

            # 3. Golden Rune Collar & Socket Bands (s in [-3.4 .. -1.8] and [2.2 .. 3.4])
            if c is None and (-3.4 <= s <= -1.8 or 2.2 <= s <= 3.4):
                half_w = 2.45 if -3.0 <= s <= -2.0 else 2.15
                if abs(t) <= half_w:
                    if t > 0.9:
                        c = gold_hi
                    elif t > -0.2:
                        c = gold_lt
                    elif t > -1.2:
                        c = gold_md
                    else:
                        c = gold_dk

            # 4. Top Thrusting Diamond Spear-Spike (s in [3.2 .. 11.4])
            if c is None and 3.2 < s <= 11.4:
                prog = (s - 3.2) / 8.2
                # Slight Gothic leaf-bulge near base then razor taper to tip
                half_w = (1.0 - prog) * (1.85 + 0.45 * math.sin(prog * math.pi))
                if abs(t) <= max(0.35 if prog < 0.94 else 0.0, half_w):
                    if t > 0.15:
                        c = st_wh if (prog < 0.72 and t > half_w * 0.25) else st_hi
                    elif t > -0.25:
                        c = st_lt
                    else:
                        c = st_dk if prog < 0.75 else st_sh

            # 5. Heavy Sculpted Steel Crushing Head + 3 Forged Flanges (t in [1.4 .. 11.2])
            if c is None and t >= 1.4 and -4.6 <= s <= 4.6:
                # Neck flares outward from socket (t=1.4..4.5) into heavy flanged anvil block (t=4.5..9.0)
                if t <= 4.5:
                    neck_w = 2.2 + ((t - 1.4) / 3.1) * 1.45
                    if abs(s) <= neck_w:
                        if s > neck_w - 0.9:
                            c = st_hi
                        elif s > -0.3:
                            c = st_lt
                        elif s > -neck_w + 1.0:
                            c = st_md
                        else:
                            c = st_sh
                elif t <= 8.6:
                    # Heavy beveled Gothic hammer block
                    block_w = 3.85 + 0.35 * ((t - 4.5) / 4.1)
                    if abs(s) <= block_w:
                        if t >= 7.7:
                            # Gleaming beveled impact rim
                            c = st_wh if s >= -1.0 else st_lt
                        elif s >= 2.2:
                            c = st_wh if t > 5.8 else st_hi
                        elif s >= 0.0:
                            c = st_hi if t > 6.2 else st_lt
                        elif s >= -2.1:
                            c = st_md
                        else:
                            c = st_dk if s > -3.1 else st_sh
                elif t <= 11.3:
                    # THREE ferocious protruding forged armor-crushing flanges / prongs!
                    # Center prong (s=0) + outer corner prongs (s=-3.2, s=+3.2)
                    in_prong = False
                    prong_s_local = 0.0
                    for p_center, p_len, p_base_w in ((-3.25, 2.35, 1.15), (0.0, 2.65, 1.25), (3.25, 2.35, 1.15)):
                        pt = (t - 8.6) / p_len
                        if 0.0 <= pt <= 1.0:
                            pw = p_base_w * (1.0 - 0.72 * pt)
                            if abs(s - p_center) <= pw:
                                in_prong = True
                                prong_s_local = s - p_center
                                break
                    if in_prong:
                        if prong_s_local >= 0.05 or t > 10.2:
                            c = st_wh if s >= -0.8 else st_hi
                        else:
                            c = st_md if s >= -1.5 else st_dk

            # 6. Central Socket Block with Gold Rune Boss (|s| <= 2.3, |t| <= 2.1)
            if c is None and abs(s) <= 2.35 and abs(t) <= 2.15:
                if abs(s) <= 1.1 and abs(t) <= 1.05:
                    # Raised gilded rune emblem right on the steel socket!
                    c = gold_hi if (s + t > 0.2) else (gold_lt if (s + t > -0.6) else gold_dk)
                else:
                    c = st_hi if (t > 0.4 and s > -0.5) else (st_md if s > -1.2 else st_sh)

            # 7. Vicious Curved Armor-Piercing War-Pick Beak on Back (t in [-12.6 .. -1.4])
            if c is None and -12.6 <= t <= -1.4:
                bt = (-t - 1.4) / 11.2  # 0 at socket -> 1 at deadly beak tip
                # Graceful wicked downward-sweeping crow's-beak curve!
                s_mid = -4.2 * (bt ** 1.75)
                half_w = (1.0 - bt) * 2.15 + 0.22 * (1.0 - bt * bt)
                # Keep razor point crisp at the very tip
                if bt > 0.92:
                    half_w *= (1.0 - bt) / 0.08
                ds = s - s_mid
                if abs(ds) <= max(0.32 if bt < 0.95 else 0.0, half_w):
                    # Razor ridge along the upper-outer curve catches bright steel glint!
                    if ds > half_w * 0.25:
                        c = st_wh if bt > 0.25 else st_hi
                    elif ds > -half_w * 0.15:
                        c = st_lt
                    elif ds > -half_w * 0.65:
                        c = st_md
                    else:
                        c = st_sh

            if c is not None:
                put(x, y, c)

    # Crisp gold rivet accents on the hammer block & pommel
    put(16, 10, gold_hi)
    put(17, 11, gold_md)
    put(7, 25, gold_hi)

    return add_outline(img)



# --- 16 Illustrated Medieval Field-Journal Sketches (160x104) ----------------

def parchment_canvas(accent: str) -> tuple:
    img = Image.new("RGBA", (160, 104), rgba("211a2e"))
    d = ImageDraw.Draw(img)
    # Warm aged parchment page with deckled corners
    d.rounded_rectangle([4, 4, 155, 99], radius=6, fill=rgba("e6d4b1"))
    d.rounded_rectangle([7, 7, 152, 96], radius=4, fill=rgba("f0e2c4"))
    # Subtle tea-stain vignette corners
    d.rectangle([7, 7, 152, 12], fill=rgba("d9c39a"))
    d.rectangle([7, 91, 152, 96], fill=rgba("d4bc8e"))
    # Ornamental double ink frame
    d.rectangle([10, 10, 149, 93], outline=rgba("594433"), width=1)
    d.rectangle([13, 13, 146, 90], outline=rgba(accent, 140), width=1)
    # Tiny corner flourishes
    for cx, cy in [(14, 14), (145, 14), (14, 89), (145, 89)]:
        d.rectangle([cx - 2, cy - 2, cx + 2, cy + 2], fill=rgba(accent))
    return img, d


def make_journal_art() -> None:
    ink = rgba("2e2018")
    ink_soft = rgba("6e543f")

    def save_j(name: str, img: Image.Image) -> None:
        img.save(os.path.join(JOURNAL_DIR, f"art_{name}.png"))

    # 1. Tattered Crimson Ribbon
    img, d = parchment_canvas("d93848")
    d.polygon([(28, 72), (56, 38), (94, 52), (134, 28), (126, 48), (92, 68), (58, 56), (34, 84)], fill=rgba("c92a38"), outline=ink)
    d.ellipse([66, 44, 88, 66], fill=rgba("e63946"), outline=ink)
    d.ellipse([71, 49, 83, 61], fill=rgba("a81826"))
    d.line([(24, 24), (58, 24)], fill=ink_soft)
    d.line([(24, 30), (48, 30)], fill=ink_soft)
    save_j("ribbon", img)

    # 2. Shattered Dawn Lantern
    img, d = parchment_canvas("e68a3e")
    d.arc([64, 18, 96, 42], 180, 360, fill=ink, width=3)
    d.rectangle([58, 32, 102, 78], fill=rgba("c99138"), outline=ink, width=2)
    d.rectangle([64, 38, 96, 72], fill=rgba("fff2a6"), outline=ink)
    # Crack lines across glass + scattered shards
    d.line([(65, 42), (79, 55), (94, 48)], fill=ink, width=2)
    d.line([(79, 55), (72, 71)], fill=ink, width=2)
    for sx, sy in [(42, 76), (112, 74), (122, 66), (48, 68)]:
        d.polygon([(sx, sy), (sx + 9, sy - 4), (sx + 6, sy + 6)], fill=rgba("d4edf7"), outline=ink)
    save_j("lantern_broken", img)

    # 3. Torn Sapper Mine-Chart
    img, d = parchment_canvas("594433")
    for gx in range(36, 126, 18):
        d.line([(gx, 22), (gx, 82)], fill=ink_soft)
    for gy in range(22, 84, 15):
        d.line([(36, gy), (126, gy)], fill=ink_soft)
    # Marked X mines & circled safe path!
    for mx, my in [(45, 30), (81, 45), (117, 60), (63, 74)]:
        d.line([(mx - 5, my - 5), (mx + 5, my + 5)], fill=rgba("c92a38"), width=2)
        d.line([(mx + 5, my - 5), (mx - 5, my + 5)], fill=rgba("c92a38"), width=2)
    d.ellipse([90, 26, 108, 42], outline=rgba("2b78b8"), width=2)
    d.line([(44, 60), (64, 60), (64, 36), (96, 36)], fill=rgba("2b78b8"), width=2)
    save_j("chart", img)

    # 4. Splintered Company Banner
    img, d = parchment_canvas("c92a38")
    d.line([(42, 84), (118, 22)], fill=rgba("6e472b"), width=5)
    d.polygon([(62, 66), (112, 26), (128, 56), (98, 64), (108, 78), (76, 78)], fill=rgba("b82534"), outline=ink)
    d.polygon([(86, 46), (100, 46), (93, 62)], fill=rgba("f5c542"), outline=ink)
    save_j("banner", img)

    # 5. Chalk Arrows on Flagstones
    img, d = parchment_canvas("6e778f")
    d.rectangle([24, 22, 136, 82], fill=rgba("433c52"), outline=ink, width=2)
    d.line([(24, 52), (136, 52)], fill=ink, width=2)
    d.line([(80, 22), (80, 82)], fill=ink, width=2)
    # Urgent chalk arrows
    d.line([(38, 38), (118, 38)], fill=rgba("f7f3eb"), width=4)
    d.line([(104, 28), (120, 38), (104, 48)], fill=rgba("f7f3eb"), width=4)
    d.line([(44, 68), (68, 68)], fill=rgba("d9d2c5"), width=2)
    save_j("chalk", img)

    # 6. Brass Search Lantern (lit!)
    img, d = parchment_canvas("d99b1e")
    d.ellipse([48, 22, 112, 86], fill=rgba("ffe680", 120))
    d.arc([68, 18, 92, 36], 180, 360, fill=ink, width=3)
    d.rectangle([62, 30, 98, 74], fill=rgba("b87d1e"), outline=ink, width=2)
    d.rectangle([68, 36, 92, 68], fill=rgba("fff8cc"), outline=ink)
    d.polygon([(80, 42), (74, 58), (86, 58)], fill=rgba("ff8c29"))
    d.rectangle([58, 74, 102, 82], fill=rgba("8f5c14"), outline=ink, width=2)
    save_j("lantern_lit", img)

    # 7. Scratched Ration Tin & Goblin Sketch
    img, d = parchment_canvas("50a868")
    d.rounded_rectangle([32, 30, 94, 78], radius=6, fill=rgba("9ca6bf"), outline=ink, width=2)
    d.rounded_rectangle([38, 36, 88, 72], radius=4, fill=rgba("b8c2d9"), outline=ink_soft)
    # Tally marks scratched into tin
    for tx in range(46, 80, 6):
        d.line([(tx, 46), (tx, 64)], fill=ink, width=2)
    d.line([(44, 62), (78, 48)], fill=ink, width=2)
    # Little doodle of a slime-tamer goblin on the right
    d.ellipse([104, 42, 134, 70], fill=rgba("68b85c"), outline=ink, width=2)
    d.polygon([(96, 50), (106, 48), (106, 56)], fill=rgba("68b85c"), outline=ink)
    d.polygon([(142, 50), (132, 48), (132, 56)], fill=rgba("68b85c"), outline=ink)
    save_j("tin", img)

    # 8. Rusted Rescue Signal Bell
    img, d = parchment_canvas("b87333")
    d.polygon([(80, 22), (54, 46), (46, 74), (114, 74), (106, 46)], fill=rgba("b87d38"), outline=ink)
    d.ellipse([72, 68, 88, 82], fill=rgba("594433"), outline=ink)
    d.arc([70, 14, 90, 28], 180, 360, fill=ink, width=3)
    # Sound ripples
    d.arc([24, 34, 52, 74], 120, 240, fill=rgba("c92a38"), width=2)
    d.arc([108, 34, 136, 74], -60, 60, fill=rgba("c92a38"), width=2)
    save_j("bell", img)

    # 9. Royal Brass Sapper Plaque
    img, d = parchment_canvas("c98d28")
    d.rounded_rectangle([28, 22, 132, 82], radius=4, fill=rgba("d9a441"), outline=ink, width=2)
    d.rounded_rectangle([34, 28, 126, 76], radius=2, fill=rgba("ebd07a"), outline=ink_soft)
    # Crown & iron bomb emblem
    d.polygon([(66, 44), (64, 32), (74, 38), (80, 30), (86, 38), (96, 32), (94, 44)], fill=rgba("b87614"), outline=ink)
    d.ellipse([68, 48, 92, 70], fill=rgba("3b364d"), outline=ink, width=2)
    save_j("plaque", img)

    # 10. Moss-Eaten Field Journal & Skeleton Hand
    img, d = parchment_canvas("3e8f5c")
    d.rounded_rectangle([54, 22, 124, 82], radius=4, fill=rgba("854f2b"), outline=ink, width=2)
    d.rectangle([58, 24, 68, 80], fill=rgba("543018"))
    d.rectangle([76, 34, 114, 46], fill=rgba("d9a441"), outline=ink)
    # Moss patches
    for mx, my, mr in [(62, 74, 8), (118, 28, 7), (112, 76, 6)]:
        d.ellipse([mx - mr, my - mr, mx + mr, my + mr], fill=rgba("4aa865"))
    # Bony skeleton fingers gripping left edge
    for fy in (36, 48, 60):
        d.line([(28, fy + 6), (58, fy)], fill=rgba("f5efe0"), width=5)
        d.line([(28, fy + 6), (58, fy)], fill=ink, width=1)
    save_j("skeleton_book", img)

    # 11. Peddler's Ledger & Gold Scale
    img, d = parchment_canvas("d99b1e")
    d.line([(80, 22), (80, 78)], fill=ink, width=3)
    d.line([(44, 34), (116, 42)], fill=ink, width=3)
    d.line([(44, 34), (36, 60)], fill=ink_soft)
    d.line([(44, 34), (52, 60)], fill=ink_soft)
    d.pieslice([30, 52, 58, 70], 0, 180, fill=rgba("d9a441"), outline=ink)
    d.line([(116, 42), (108, 68)], fill=ink_soft)
    d.line([(116, 42), (124, 68)], fill=ink_soft)
    d.pieslice([102, 60, 130, 78], 0, 180, fill=rgba("d9a441"), outline=ink)
    d.ellipse([108, 56, 124, 68], fill=rgba("f5c542"), outline=ink)
    save_j("ledger", img)

    # 12. Carved Bone Tablet: Spiral Lock & Seven Crossed Swords
    save_j("tablet", make_journal_tablet())

    # 13. Humming Obsidian Sliver
    img, d = parchment_canvas("8b42d6")
    d.ellipse([48, 18, 112, 86], fill=rgba("b86bff", 75))
    d.polygon([(80, 16), (104, 50), (84, 86), (56, 54)], fill=rgba("241538"), outline=ink)
    d.polygon([(80, 20), (96, 50), (82, 80), (66, 52)], fill=rgba("4e287a"))
    d.line([(80, 24), (80, 78)], fill=rgba("e5b8ff"), width=3)
    d.ellipse([70, 42, 90, 62], outline=rgba("ffffff"), width=2)
    save_j("obsidian", img)

    # 14. Aldric's Missing Left Gauntlet on dark cracked crypt flagstones
    save_j("sword_broken", make_journal_sword_broken())

    # 15. Cracked Eclipse Mirror (Twin Pale Eyes!)
    img, d = parchment_canvas("9d4edd")
    d.ellipse([46, 18, 114, 86], fill=rgba("b88228"), outline=ink, width=2)
    d.ellipse([52, 24, 108, 80], fill=rgba("160e26"), outline=ink)
    # Crack + twin pale glowing eyes staring back!
    d.line([(56, 34), (82, 54), (104, 44)], fill=rgba("a88cc4"), width=2)
    d.line([(82, 54), (74, 78)], fill=rgba("a88cc4"), width=2)
    d.polygon([(64, 46), (72, 42), (78, 46), (72, 50)], fill=rgba("f0d9ff"))
    d.polygon([(82, 46), (88, 42), (96, 46), (88, 50)], fill=rgba("f0d9ff"))
    save_j("mirror", img)

    # 16. Shed Crystal Scale of Vaelkor resting on cracked crypt stone
    save_j("wyrm_scale", make_journal_wyrm_scale())


def make_journal_tablet() -> Image.Image:
    """Carved Bone Tablet (160x104): weathered cracked ivory bone slab in shadow,
    etched with a crisp concentric spiral-lock sigil dead center and SEVEN distinct
    crossed medieval swords carved in dark sepia/obsidian with ghostly gold dust!"""
    img, d = parchment_canvas("8a8099")
    px = img.load()

    def put(x: int, y: int, c: tuple) -> None:
        if 17 <= x <= 142 and 17 <= y <= 86:
            px[x, y] = c

    # 1. Moody dark crypt shadow panel inside parchment frame (x=17..142, y=17..86)
    d.rectangle([17, 17, 142, 86], fill=rgba("1c1726"), outline=rgba("3b2c22"), width=1)
    # Subtle radial vignette stone shadow behind tablet
    for y in range(18, 86):
        for x in range(18, 142):
            dist = math.hypot((x - 80) / 62.0, (y - 52) / 34.0)
            if dist < 0.92:
                # Subtle dark stone noise
                n = ((x * 37 + y * 91) % 13) == 0
                c = rgba("2a2338") if (dist < 0.72 and n) else (rgba("241e30") if dist < 0.78 else rgba("1c1726"))
                px[x, y] = c

    # Cast drop shadow under bone tablet
    d.polygon([(27, 23), (136, 22), (139, 85), (25, 85)], fill=rgba("120e1a"))

    # 2. Ancient weathered ivory bone tablet (x=24..135, y=20..83)
    bone_hi = rgba("f7f1e1")
    bone_lt = rgba("ebe2cd")
    bone_md = rgba("dcd0b4")
    bone_dk = rgba("bfa988")
    bone_sh = rgba("87745b")
    bone_ink = rgba("2b1f1a")

    # Organic hand-hewn bone slab outline with subtle edge notches/chips
    def slab_bounds(y: int):
        # Taper slightly wider toward bottom like a real carved ossuary tablet
        t = (y - 20) / 63.0
        lx = 26 - int(round(2.5 * t))
        rx = 133 + int(round(2.5 * t))
        # Subtle ancient edge chips
        if 31 <= y <= 34:
            lx += 2
        if 64 <= y <= 67:
            rx -= 2
        if y == 20:
            lx += 2; rx -= 2
        elif y == 21:
            lx += 1; rx -= 1
        elif y == 83:
            lx += 2; rx -= 2
        return lx, rx

    # Fill bone tablet with aged ivory mottling, chiseled 3D bevel, and dark ink border
    for y in range(20, 84):
        lx, rx = slab_bounds(y)
        for x in range(lx, rx + 1):
            if y == 20 or y == 83 or x == lx or x == rx:
                c = bone_ink
            elif y <= 22 or x <= lx + 2:
                c = bone_hi if (y == 21 or x == lx + 1) else bone_lt
            elif y >= 80 or x >= rx - 2:
                c = bone_sh if (y >= 82 or x >= rx - 1) else bone_dk
            else:
                # Subtle organic bone grain & edge weathering
                grain = ((x * 19 + y * 53) ^ (x * 7)) % 29
                edge_dist = min(x - lx, rx - x, y - 20, 83 - y)
                if edge_dist <= 4:
                    c = bone_md if grain > 6 else bone_dk
                elif grain < 4:
                    c = bone_hi
                elif grain < 16:
                    c = bone_lt
                else:
                    c = bone_md
            put(x, y, c)

    # Subtle recessed decorative carved border frame on the tablet face
    d.rectangle([28, 24, 131, 79], outline=rgba("b5a080"), width=1)
    # 2–3 weathered hairline cracks from the outer edges (kept clear of carvings)
    for crack in [
        [(26, 33), (30, 35), (33, 34), (35, 37)],
        [(134, 65), (129, 64), (126, 67)],
        [(59, 21), (61, 25), (60, 28)],
        [(102, 82), (100, 78), (102, 75)],
    ]:
        for i in range(len(crack) - 1):
            d.line([crack[i], crack[i + 1]], fill=bone_sh, width=1)
            # tiny bone highlight beside crack
            p0, p1 = crack[i], crack[i + 1]
            put(p0[0] + 1, p0[1], bone_hi)

    # Etching colors: deep obsidian-sepia groove + ghostly gold dust highlight!
    etch_dk = rgba("261914")
    etch_md = rgba("543d30")
    gold_dust = rgba("e8c460")
    gold_hi = rgba("fff2b0")

    def carve_px(x: int, y: int, gold_edge: bool = True):
        put(x, y, etch_dk)
        if gold_edge and 25 <= x + 1 <= 132 and 22 <= y + 1 <= 80:
            # Ghostly gold dust glint tucked on lower-right bevel of groove
            cur = px[x + 1, y + 1]
            if cur != etch_dk:
                px[x + 1, y + 1] = gold_dust if ((x + y) % 3 != 0) else gold_hi

    def carve_line(x0: float, y0: float, x1: float, y1: float, thickness: int = 1, gold: bool = True):
        steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
        for i in range(steps + 1):
            t = i / steps
            x = int(round(x0 + (x1 - x0) * t))
            y = int(round(y0 + (y1 - y0) * t))
            carve_px(x, y, gold_edge=gold)
            if thickness >= 2:
                put(x + 1, y, etch_dk)
                if gold and px[x + 2, y + 1] != etch_dk:
                    put(x + 2, y + 1, gold_dust)

    def draw_etched_sword(hx: float, hy: float, tx: float, ty: float, blade_w: int = 2, guard_half: float = 4.5):
        """Draw a razor-crisp carved medieval sword from pommel (hx,hy) to tip (tx,ty)."""
        dx = tx - hx
        dy = ty - hy
        L = math.hypot(dx, dy)
        ux, uy = dx / L, dy / L
        # Perpendicular unit vector
        nx, ny = -uy, ux

        # Key stations along sword axis
        grip_end = 0.20 * L
        blade_start = 0.23 * L
        taper_start = 0.80 * L

        # 1. Pommel (crisp small diamond/ball at hilt end)
        px0, py0 = int(round(hx)), int(round(hy))
        for oy in (-1, 0, 1):
            for ox in (-1, 0, 1):
                if abs(ox) + abs(oy) <= 1:
                    carve_px(px0 + ox, py0 + oy, gold_edge=True)

        # 2. Grip (narrow handle from pommel to crossguard)
        gx1, gy1 = hx + ux * grip_end, hy + uy * grip_end
        carve_line(hx, hy, gx1, gy1, thickness=1, gold=False)

        # 3. Bold medieval Crossguard perpendicular to blade!
        cx, cy = hx + ux * blade_start, hy + uy * blade_start
        carve_line(cx - nx * guard_half, cy - ny * guard_half,
                   cx + nx * guard_half, cy + ny * guard_half, thickness=1, gold=True)
        # Slightly thicker guard center + flared tips
        put(int(round(cx - nx * guard_half)), int(round(cy - ny * guard_half)) - 1, etch_md)
        put(int(round(cx + nx * guard_half)), int(round(cy + ny * guard_half)) - 1, etch_md)

        # 4. Tapered pointed medieval blade from crossguard to tip!
        steps = max(1, int(L * 2.2))
        for i in range(int(steps * 0.23), steps + 1):
            dist = (i / steps) * L
            bx = hx + ux * dist
            by = hy + uy * dist
            # Taper width near tip
            if dist < taper_start:
                half_w = 0.9 if blade_w >= 2 else 0.5
            else:
                half_w = max(0.0, 0.9 * (1.0 - (dist - taper_start) / (L - taper_start)))
            ix, iy = int(round(bx)), int(round(by))
            put(ix, iy, etch_dk)
            if half_w >= 0.45:
                put(int(round(bx - nx * half_w)), int(round(by - ny * half_w)), etch_dk)
                put(int(round(bx + nx * half_w)), int(round(by + ny * half_w)), etch_dk)
                # Ghostly gold edge along one side of carved blade fuller!
                gx = int(round(bx + nx * (half_w + 1.0)))
                gy = int(round(by + ny * (half_w + 1.0)))
                if px[gx, gy] != etch_dk:
                    put(gx, gy, gold_dust if (i % 4 != 0) else gold_hi)
            # Subtle inner gold fuller highlight line down blade center
            if blade_start + 3 < dist < taper_start - 2 and i % 3 == 0:
                put(ix, iy, etch_md)

    # 3. Draw the 7th Sovereign Sword vertically through the dead center (behind the spiral lock!)
    # Pommel at top (80, 25), crossguard at y=31, sharp tip emerging below lock at (80, 79)!
    draw_etched_sword(80, 25, 80, 79, blade_w=2, guard_half=6.0)

    # 4. Left Cluster: THREE unmistakable crossed medieval swords centered at (44, 52)!
    # Hilts cleanly fanned at bottom, blades crossing at center, 3 crisp tips fanned at top!
    draw_etched_sword(34, 71, 55, 34, blade_w=2, guard_half=4.2)  # Sword 1: /
    draw_etched_sword(54, 71, 33, 34, blade_w=2, guard_half=4.2)  # Sword 2: \
    draw_etched_sword(44, 74, 44, 29, blade_w=2, guard_half=4.8)  # Sword 3: |

    # 5. Right Cluster: THREE unmistakable crossed medieval swords centered at (116, 52)! (mirror)
    draw_etched_sword(106, 71, 127, 34, blade_w=2, guard_half=4.2)  # Sword 4: /
    draw_etched_sword(126, 71, 105, 34, blade_w=2, guard_half=4.2)  # Sword 5: \
    draw_etched_sword(116, 74, 116, 29, blade_w=2, guard_half=4.8)  # Sword 6: |

    # 6. Central Medallion Clearing & Geometric Concentric Spiral-Lock Sigil at (80, 52)!
    cx, cy = 80, 52
    lock_r = 16
    # Clear the bone face cleanly inside the spiral medallion so the lock sits OVER sword #7
    for y in range(cy - lock_r, cy + lock_r + 1):
        for x in range(cx - lock_r, cx + lock_r + 1):
            dist = math.hypot(x - cx, y - cy)
            if dist <= lock_r - 0.5:
                put(x, y, bone_lt if (x + y < cx + cy) else bone_md)

    # Outer carved circular lock bezel with 4 cardinal warden lock-notches
    for deg in range(0, 360, 2):
        r = math.radians(deg)
        rx = int(round(cx + math.cos(r) * (lock_r - 1.0)))
        ry = int(round(cy + math.sin(r) * (lock_r - 1.0)))
        carve_px(rx, ry, gold_edge=True)
        rx2 = int(round(cx + math.cos(r) * (lock_r - 2.0)))
        ry2 = int(round(cy + math.sin(r) * (lock_r - 2.0)))
        put(rx2, ry2, etch_md)

    # Four cardinal lock-key teeth pointing slightly inward at N, S, E, W
    for nx, ny in [(cx, cy - lock_r + 1), (cx, cy + lock_r - 1), (cx - lock_r + 1, cy), (cx + lock_r - 1, cy)]:
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if abs(dx) + abs(dy) <= 1:
                    put(nx + dx, ny + dy, etch_dk)
        put(nx, ny, gold_hi)

    # Crisp geometric 2.75-turn Archimedean Spiral Lock winding tightly into central keyhole!
    turns = 2.65
    steps = 260
    for i in range(steps + 1):
        t = i / steps
        theta = t * turns * 2.0 * math.pi - math.pi * 0.5
        rad = 1.6 + t * (lock_r - 4.2)
        sx = int(round(cx + math.cos(theta) * rad))
        sy = int(round(cy + math.sin(theta) * rad))
        put(sx, sy, etch_dk)
        # Ghostly gold dust highlight hugging inner edge of spiral groove!
        gx = int(round(cx + math.cos(theta) * max(0.0, rad - 1.1)))
        gy = int(round(cy + math.sin(theta) * max(0.0, rad - 1.1)))
        if px[gx, gy] != etch_dk:
            put(gx, gy, gold_hi if (i % 7 < 2) else gold_dust)

    # Deep central keyhole / lock-core pin dead center
    for dy in (-2, -1, 0, 1, 2):
        for dx in (-2, -1, 0, 1, 2):
            if dx * dx + dy * dy <= 3:
                put(cx + dx, cy + dy, etch_dk)
    put(cx, cy, gold_hi)
    put(cx - 1, cy - 1, gold_dust)

    # Tiny scattered ghostly gold dust motes in the carvings
    for gx, gy in [(44, 52), (116, 52), (80, 31), (80, 74), (44, 34), (116, 34)]:
        put(gx, gy, gold_hi)

    return img


def make_journal_sword_broken() -> Image.Image:
    """Aldric's Missing Left Gauntlet (160x104): battered, articulated silver-steel
    medieval knight's left gauntlet lying on dark cracked crypt flagstone, with
    5 segmented metal finger plates, brass knuckle studs, flared vambrace cuff,
    torn blue-and-gold Ironclad Vanguard cloth sleeve, faint violet scorch marks,
    and warm golden rim highlight!"""
    img, d = parchment_canvas("7a859e")
    px = img.load()

    def put(x: int, y: int, c: tuple) -> None:
        if 18 <= x <= 141 and 18 <= y <= 85:
            px[x, y] = c

    # 1. Moody dark cracked crypt flagstone vignette (x=17..142, y=17..86)
    d.rectangle([17, 17, 142, 86], fill=rgba("1b1826"), outline=rgba("3b2c22"), width=1)

    stone_dk = rgba("1b1826")
    stone_md = rgba("272436")
    stone_lt = rgba("343047")
    stone_hi = rgba("45405c")
    mortar = rgba("110e1a")

    # Fill flagstone floor with subtle masonry blocks & textured stone grain
    for y in range(18, 86):
        for x in range(18, 142):
            row = (y - 18) // 17
            col_off = 22 if (row % 2 == 1) else 0
            in_mortar = ((y - 18) % 17 == 0) or ((x - 18 + col_off) % 38 == 0)
            if in_mortar:
                c = mortar
            else:
                # Subtle stone block tone variation + pixel texture
                block_id = row * 7 + ((x - 18 + col_off) // 38)
                base = stone_lt if (block_id % 3 == 0) else stone_md
                n = (x * 41 + y * 73 + block_id * 17) % 19
                if (y - 18) % 17 == 1 and n > 5:
                    c = stone_hi  # top bevel catch on flagstone block
                elif n == 0:
                    c = stone_hi
                elif n <= 3:
                    c = stone_dk
                else:
                    c = base
            px[x, y] = c

    # Jagged impact cracks in the flagstones around where the gauntlet fell
    for crack in [
        [(62, 68), (54, 77), (46, 83)],
        [(92, 64), (104, 74), (118, 79), (128, 84)],
        [(108, 34), (120, 27), (132, 22)],
        [(48, 36), (36, 28), (24, 24)],
    ]:
        for i in range(len(crack) - 1):
            d.line([crack[i], crack[i + 1]], fill=mortar, width=1)

    # Subtle eerie violet arcane scorch glow pooling around the stone cracks near knuckles
    scorch_cx, scorch_cy = 90, 42
    for y in range(22, 68):
        for x in range(66, 120):
            dist = math.hypot((x - scorch_cx) / 24.0, (y - scorch_cy) / 18.0)
            if dist < 1.0 and ((x + y) % 2 == 0 or dist < 0.55):
                r0, g0, b0, _ = px[x, y]
                mix = (1.0 - dist) * 0.42
                px[x, y] = (
                    min(255, int(r0 + (140 - r0) * mix)),
                    min(255, int(g0 + (58 - g0) * mix)),
                    min(255, int(b0 + (210 - b0) * mix)),
                    255,
                )

    # Tiny emerald dungeon moss tufts peeking from flagstone mortar cracks
    for mx, my in [(29, 35), (31, 35), (30, 34), (58, 69), (59, 70), (118, 69), (119, 68), (120, 69)]:
        put(mx, my, rgba("488f59") if (mx + my) % 2 == 0 else rgba("2c633b"))

    # Deep ground shadow under the gauntlet so it sits heavily on the flagstones
    d.polygon([
        (24, 67), (46, 76), (86, 72), (116, 76), (132, 54), (128, 38), (94, 40), (42, 49)
    ], fill=rgba("100d18"))

    # --- Build the Gauntlet on a clean transparent layer so we get a crisp dark ink outline! ---
    g_img = Image.new("RGBA", (160, 104), (0, 0, 0, 0))
    gpx = g_img.load()
    gd = ImageDraw.Draw(g_img)

    def gput(x: int, y: int, c: tuple) -> None:
        if 18 <= x <= 141 and 18 <= y <= 85:
            gpx[x, y] = c

    # Metallic & cloth palettes
    st_wh = rgba("f5f8ff")
    st_hi = rgba("c7d4ed")
    st_lt = rgba("92a1bf")
    st_md = rgba("626f8c")
    st_dk = rgba("3e475e")
    st_sh = rgba("252b3b")
    ink_dk = rgba("14101c")

    rim_gold = rgba("ffe078")
    rim_warm = rgba("e8b238")
    brass_hi = rgba("fff2a6")
    brass_md = rgba("d99b26")
    brass_dk = rgba("8a5512")

    blu_hi = rgba("5c9cf0")
    blu_lt = rgba("346dc7")
    blu_md = rgba("1f498f")
    blu_dk = rgba("142c5c")
    cloth_gold = rgba("f5c542")
    cloth_gold_dk = rgba("b57c18")

    vio_dk = rgba("4b2078")
    vio_md = rgba("8b42d6")
    vio_hi = rgba("d49eff")

    # 2. Torn Blue-and-Gold Ironclad Vanguard Cloth Sleeve emerging from wrist cuff (left: x=21..48, y=49..73)
    sleeve_poly = [
        (46, 48), (33, 51), (24, 54), (28, 57), (21, 61),
        (29, 64), (23, 69), (32, 70), (36, 74), (49, 71),
    ]
    gd.polygon(sleeve_poly, fill=blu_md)
    # Cloth folds & shading inside sleeve
    for y in range(48, 75):
        for x in range(21, 50):
            if gpx[x, y][3] > 0:
                fold = math.sin((y - 48) * 0.48 + (x - 21) * 0.12)
                if y <= 53:
                    gput(x, y, blu_hi if fold > -0.2 else blu_lt)
                elif y >= 68:
                    gput(x, y, blu_dk)
                elif fold > 0.35:
                    gput(x, y, blu_lt)
                elif fold < -0.45:
                    gput(x, y, blu_dk)
    # Frayed golden Vanguard stripe & trim embroidered on sleeve!
    gd.line([(30, 53), (44, 51)], fill=cloth_gold, width=2)
    gd.line([(28, 66), (45, 65)], fill=cloth_gold_dk, width=2)
    gd.line([(29, 65), (44, 64)], fill=cloth_gold, width=1)
    # Dark hollow interior inside the flared steel wrist cuff
    gd.ellipse([38, 46, 51, 72], fill=rgba("161221"))
    # Four tiny dagger-scratched tally marks inside the inner cuff lip (lore detail!)
    for tx in (41, 43, 45, 47):
        gput(tx, 57, rgba("9ca8c4"))
        gput(tx, 58, rgba("c4d0e8"))
        gput(tx, 59, rgba("6e7a96"))

    # 3. Flared Silver-Steel Vambrace Cuff (x=42..72, y=42..72)
    # Sweeps from wide flared mouth at left (x=44) narrowing slightly toward wrist (x=71)
    for x in range(43, 73):
        t = (x - 43) / 29.0  # 0 at cuff rim -> 1 at wrist joint
        y_top = int(round(44 - 2.0 * (1.0 - t) + 1.5 * t))
        y_bot = int(round(72 - 5.0 * t))
        span = max(1, y_bot - y_top)
        for y in range(y_top, y_bot + 1):
            # Keep cuff opening arch on far left (x=43..48) showing hollow interior in middle
            if x <= 47 and y_top + 3 < y < y_bot - 3:
                continue
            v = (y - y_top) / span  # 0 top -> 1 bottom (cylindrical metallic reflection!)
            if v < 0.08:
                c = rim_gold if x % 3 != 0 else st_wh  # warm golden rim highlight on upper silhouette!
            elif v < 0.22:
                c = st_wh if t < 0.7 else st_hi
            elif v < 0.38:
                c = st_hi
            elif v < 0.56:
                c = st_lt
            elif v < 0.74:
                c = st_md
            elif v < 0.88:
                c = st_dk
            else:
                c = st_sh
            # Raised rolled lip along far left edge of vambrace
            if x in (43, 44, 45) and (y <= y_top + 4 or y >= y_bot - 4):
                c = st_wh if y < 56 else st_lt
            if x == 46:
                c = st_sh
            gput(x, y, c)

    # Rivets along the flared cuff rim
    for rx, ry in [(48, 45), (48, 52), (48, 60), (48, 67)]:
        gput(rx, ry, brass_hi)
        gput(rx + 1, ry + 1, brass_dk)

    # Dry-rotted leather wrist strap & tarnished brass buckle (x=63..68)
    for y in range(44, 68):
        for x in range(63, 68):
            if gpx[x, y][3] > 0:
                if x == 63 or x == 67:
                    gput(x, y, rgba("2b190f"))
                else:
                    gput(x, y, rgba("784a2a") if y < 54 else rgba("4f2f1a"))
    # Brass wrist buckle at center of strap
    gd.rectangle([62, 52, 68, 59], fill=brass_md, outline=ink_dk)
    gd.rectangle([64, 54, 66, 57], fill=rgba("3b2214"))
    gput(63, 53, brass_hi); gput(64, 53, brass_hi)

    # 4. Articulated Steel Metacarpal Hand Plate (x=70..98, y=38..66)
    # 3 overlapping articulated steel lames stepping smoothly from wrist to knuckles!
    lames = [
        (69, 77, 42, 66),
        (76, 86, 40, 65),
        (85, 97, 38, 63),
    ]
    for idx, (lx0, lx1, yt0, yb0) in enumerate(lames):
        for x in range(lx0, lx1 + 1):
            lt = (x - lx0) / max(1, lx1 - lx0)
            yt = int(round(yt0 - lt * 1.5))
            yb = int(round(yb0 - lt * 1.0))
            span = max(1, yb - yt)
            for y in range(yt, yb + 1):
                v = (y - yt) / span
                if x == lx0 and idx > 0:
                    c = ink_dk  # crisp articulated plate overlap seam!
                elif x == lx0 + 1 and idx > 0:
                    c = st_wh if v < 0.45 else st_lt
                elif v < 0.09:
                    c = rim_gold if (x % 2 == 0) else st_wh
                elif v < 0.28:
                    c = st_hi
                elif v < 0.52:
                    c = st_lt
                elif v < 0.74:
                    c = st_md
                elif v < 0.90:
                    c = st_dk
                else:
                    c = st_sh
                gput(x, y, c)

    # Diagonal battle dent & sword gouge across metacarpal plate
    gd.line([(76, 50), (88, 44)], fill=ink_dk, width=1)
    gd.line([(76, 51), (88, 45)], fill=st_wh, width=1)
    gd.line([(80, 56), (91, 52)], fill=st_sh, width=1)
    gd.line([(80, 57), (91, 53)], fill=st_hi, width=1)

    # Faint eerie violet scorch marks & pitting on upper knuckle plate!
    scorch_pts = [
        (82, 41, vio_dk), (83, 41, vio_md), (84, 42, vio_dk), (85, 42, vio_md),
        (86, 40, vio_md), (87, 41, vio_hi), (88, 42, vio_md), (89, 43, vio_dk),
        (87, 43, vio_dk), (90, 41, vio_md), (91, 40, vio_hi), (92, 42, vio_dk),
        (85, 44, vio_dk), (88, 45, vio_dk),
    ]
    for sx, sy, sc in scorch_pts:
        gput(sx, sy, sc)

    # Raised steel knuckle ridge & FOUR gleaming brass knuckle studs! (x=94..97)
    for y in range(37, 63):
        gput(94, y, st_dk)
        gput(95, y, st_hi if y < 50 else st_lt)
        gput(96, y, st_wh if y < 48 else st_md)
        gput(97, y, st_dk)
    for ky in (40, 46, 53, 59):
        gput(95, ky, brass_hi)
        gput(96, ky, brass_md)
        gput(95, ky + 1, brass_md)
        gput(96, ky + 1, brass_dk)
        gput(94, ky, ink_dk)

    # 5. FIVE Articulated Segmented Metal Fingers (anatomical LEFT hand resting palm-down!)
    # Helper to draw a crisp 3-segment articulated armored finger from (x0,y0) through 3 joints
    def draw_articulated_finger(joints, half_w=2.4, gold_top=True):
        """joints: list of 4 (x,y) points defining 3 articulated steel finger plates."""
        for seg in range(3):
            p0 = joints[seg]
            p1 = joints[seg + 1]
            dx, dy = p1[0] - p0[0], p1[1] - p0[1]
            L = max(1.0, math.hypot(dx, dy))
            ux, uy = dx / L, dy / L
            nx, ny = -uy, ux  # points "upward" when finger points right
            if ny > 0:
                nx, ny = -nx, -ny
            w_seg = half_w * (1.0 - seg * 0.16)
            steps = int(L * 2.5)
            for i in range(steps + 1):
                t = i / max(1, steps)
                # Taper fingertip cleanly on distal segment
                w_cur = w_seg * (1.0 - 0.55 * t) if seg == 2 else w_seg
                cx = p0[0] + dx * t
                cy = p0[1] + dy * t
                for s in range(-int(math.ceil(w_cur)) - 1, int(math.ceil(w_cur)) + 2):
                    if abs(s) > w_cur + 0.35:
                        continue
                    px_i = int(round(cx + nx * s))
                    py_i = int(round(cy + ny * s))
                    if i <= 1 and seg > 0:
                        c = ink_dk  # dark plate joint articulation crease!
                    elif s >= w_cur - 0.65:
                        c = rim_gold if (gold_top and seg < 2 and i % 2 == 0) else st_wh
                    elif s >= 0.2:
                        c = st_hi
                    elif s >= -0.6:
                        c = st_lt
                    elif s >= -w_cur + 0.6:
                        c = st_md
                    else:
                        c = st_sh
                    gput(px_i, py_i, c)
            # Tiny brass knuckle rivet at joint
            jx, jy = int(round(p0[0])), int(round(p0[1]))
            gput(jx, jy, brass_hi if seg == 1 else st_hi)

    # Four main fingers fanning naturally upper-right (Pinky top -> Ring -> Middle longest -> Index)
    # 1. Pinky finger (top, shorter, slightly curled up-right)
    draw_articulated_finger([(96, 39), (105, 34), (112, 32), (118, 33)], half_w=2.0, gold_top=True)
    # 2. Ring finger
    draw_articulated_finger([(97, 45), (108, 41), (118, 39), (126, 41)], half_w=2.2, gold_top=True)
    # 3. Middle finger (longest, commanding silhouette!)
    draw_articulated_finger([(97, 52), (110, 49), (122, 48), (132, 51)], half_w=2.4, gold_top=True)
    # 4. Index finger (slightly curved down-right)
    draw_articulated_finger([(96, 59), (108, 57), (119, 58), (128, 62)], half_w=2.3, gold_top=False)
    # 5. Articulated Armored THUMB (splaying downward-right from lower left palm — unmistakable LEFT gauntlet!)
    draw_articulated_finger([(83, 63), (92, 69), (102, 73), (112, 74)], half_w=2.6, gold_top=False)
    # Thumb base hinged plate & brass rivet
    gd.ellipse([78, 59, 88, 67], fill=st_md, outline=ink_dk)
    gput(82, 61, st_hi); gput(83, 62, brass_hi); gput(84, 63, brass_dk)

    # 6. Add crisp 1px dark iron-ink outline around the entire gauntlet & sleeve, then composite onto flagstones!
    g_out = add_outline(g_img)
    img.alpha_composite(g_out)

    return img


def make_journal_wyrm_scale() -> Image.Image:
    """Shed Crystal Scale of Vaelkor (160x104): an unmistakable curved teardrop/leaf-shield
    reptilian dragon crystal scale resting dramatically on cracked dark crypt flagstones,
    with a sharp raised central dorsal keel ridge, fine concentric organic scale growth-lines,
    jagged cracked root edge where it tore loose, faceted iridescent violet-magenta crystal
    shimmer highlights, tiny hammered dwarven lock-runes along the inner ridge, and smaller
    chipped purple crystal slivers scattered beside it."""
    img, d = parchment_canvas("a675f5")
    px = img.load()

    def put(x: int, y: int, c: tuple) -> None:
        if 18 <= x <= 141 and 18 <= y <= 85:
            px[x, y] = c

    # 1. Moody dark cracked crypt flagstones inside parchment frame (x=17..142, y=17..86)
    d.rectangle([17, 17, 142, 86], fill=rgba("191524"), outline=rgba("3b2c22"), width=1)
    stone_dk = rgba("191524")
    stone_md = rgba("252036")
    stone_lt = rgba("322c47")
    stone_hi = rgba("453e61")
    mortar = rgba("100d1a")

    for y in range(18, 86):
        for x in range(18, 142):
            row = (y - 18) // 17
            col_off = 19 if (row % 2 == 1) else 0
            in_mortar = ((y - 18) % 17 == 0) or ((x - 18 + col_off) % 36 == 0)
            if in_mortar:
                c = mortar
            else:
                block_id = row * 7 + ((x - 18 + col_off) // 36)
                base = stone_lt if (block_id % 3 == 0) else stone_md
                n = (x * 37 + y * 67 + block_id * 13) % 21
                if (y - 18) % 17 == 1 and n > 6:
                    c = stone_hi
                elif n == 0:
                    c = stone_hi
                elif n <= 3:
                    c = stone_dk
                else:
                    c = base
            px[x, y] = c

    # Impact cracks radiating across the crypt flagstones where the scale landed
    for crack in [
        [(52, 66), (40, 75), (27, 82)],
        [(98, 68), (112, 76), (128, 83)],
        [(102, 34), (118, 26), (134, 21)],
        [(46, 36), (34, 27), (22, 22)],
        [(74, 72), (70, 81), (63, 85)],
    ]:
        for i in range(len(crack) - 1):
            d.line([crack[i], crack[i + 1]], fill=mortar, width=1)

    # Soft iridescent amethyst ambient glow pooling on the dark stone beneath the scale
    for y in range(20, 84):
        for x in range(24, 138):
            dist = math.hypot((x - 79) / 48.0, (y - 52) / 26.0)
            if dist < 1.0 and ((x + y) % 2 == 0 or dist < 0.62):
                r0, g0, b0, _ = px[x, y]
                mix = (1.0 - dist) * 0.48
                px[x, y] = (
                    min(255, int(r0 + (152 - r0) * mix)),
                    min(255, int(g0 + (58 - g0) * mix)),
                    min(255, int(b0 + (225 - b0) * mix)),
                    255,
                )

    # --- Build the Shed Dragon Crystal Scale on a clean RGBA layer for crisp dark outline ---
    s_img = Image.new("RGBA", (160, 104), (0, 0, 0, 0))
    spx = s_img.load()
    sd = ImageDraw.Draw(s_img)

    # Rich crystalline amethyst / iridescent orchid / deep royal-violet palette
    cr_wh = rgba("ffffff")
    cr_cyan = rgba("c7f5ff")
    cr_pink = rgba("ffb8f5")
    cr_hi = rgba("ebd0ff")
    cr_lt = rgba("cc80ff")
    cr_md = rgba("9d4edd")
    cr_dk = rgba("6a24b3")
    cr_sh = rgba("3d1273")
    cr_dp = rgba("220947")
    root_hi = rgba("f3e8ff")
    root_md = rgba("b58ae0")
    rune_gold = rgba("ffe68a")
    rune_dk = rgba("a8741c")

    # Parametric curved teardrop/shield-leaf dragon scale resting diagonally on the stone!
    # Centerline sweeps from torn root (38, 48) -> graceful arch -> sharp curved dragon tip (123, 64)
    def centerline(u: float) -> tuple:
        cx = 38.0 + 85.0 * u
        cy = 48.0 + 16.0 * u - 7.5 * math.sin(u * math.pi)
        return cx, cy

    def scale_half_width(u: float) -> float:
        # Organic reptilian teardrop/shield-leaf profile: swells smoothly near u=0.28..0.42
        # then curves gracefully down to a sharp curved dragon-scale point at u=1.0!
        if u < 0.0 or u > 1.0:
            return 0.0
        bulge = math.sin(math.pow(u, 0.68) * math.pi)
        taper = math.pow(1.0 - u, 0.58)
        root_shoulder = 1.0 + 0.14 * math.exp(-((u - 0.22) / 0.15) ** 2)
        return 22.0 * bulge * taper * root_shoulder + 1.8 * (1.0 - u) * math.sin(u * math.pi)

    def root_jagged_u(vn: float) -> float:
        # Cracked, chipped/torn root edge where scale ripped loose from Vaelkor's hide!
        j = 0.05 + 0.028 * math.sin(vn * 8.5 + 0.4) + 0.018 * math.cos(vn * 15.0)
        if -0.55 < vn < -0.18:
            j += 0.042 * (1.0 - abs(vn + 0.36) / 0.19)
        return max(0.02, j)

    # Precompute centerline samples & normals so every pixel gets exact smooth (u, v) coordinates!
    SAMPLES = 240
    cl_pts = []
    for i in range(SAMPLES + 1):
        u = i / SAMPLES
        x0, y0 = centerline(u)
        du = 0.004
        xa, ya = centerline(max(0.0, u - du))
        xb, yb = centerline(min(1.0, u + du))
        tx, ty = xb - xa, yb - ya
        tl = math.hypot(tx, ty)
        tx /= tl
        ty /= tl
        # Normal pointing roughly "down-left" so v < 0 is upper lit facet, v > 0 is lower shaded facet
        nx, ny = -ty, tx
        if ny < 0:
            nx, ny = -nx, -ny
        cl_pts.append((u, x0, y0, nx, ny))

    # Ground drop shadow directly beneath the scale on flagstones
    shadow_pts_top = []
    shadow_pts_bot = []
    for i in range(0, SAMPLES + 1, 6):
        u, cx0, cy0, nx, ny = cl_pts[i]
        hw = scale_half_width(u)
        if u >= 0.05 and hw > 0.5:
            shadow_pts_top.append((int(round(cx0 - nx * hw + 3)), int(round(cy0 - ny * hw + 4))))
            shadow_pts_bot.append((int(round(cx0 + nx * hw + 3)), int(round(cy0 + ny * hw + 4))))
    if len(shadow_pts_top) >= 3:
        d.polygon(shadow_pts_top + list(reversed(shadow_pts_bot)), fill=rgba("100b1a"))

    # Rasterize every pixel of the dragon scale with rich organic shading!
    for y in range(20, 84):
        for x in range(24, 136):
            best_d2 = 1e9
            best_idx = 0
            for i in range(0, SAMPLES + 1, 4):
                _, cx0, cy0, _, _ = cl_pts[i]
                d2 = (x - cx0) * (x - cx0) + (y - cy0) * (y - cy0)
                if d2 < best_d2:
                    best_d2 = d2
                    best_idx = i
            lo = max(0, best_idx - 4)
            hi = min(SAMPLES, best_idx + 4)
            for i in range(lo, hi + 1):
                _, cx0, cy0, _, _ = cl_pts[i]
                d2 = (x - cx0) * (x - cx0) + (y - cy0) * (y - cy0)
                if d2 < best_d2:
                    best_d2 = d2
                    best_idx = i

            u, cx0, cy0, nx, ny = cl_pts[best_idx]
            v = (x - cx0) * nx + (y - cy0) * ny
            hw = scale_half_width(u)
            if hw < 0.6 or abs(v) > hw:
                continue

            vn = v / max(0.01, hw)
            rj = root_jagged_u(vn)
            if u < rj:
                continue

            edge_d = hw - abs(v)
            root_d = u - rj

            # Fine concentric organic reptilian scale growth-lines curving softly parallel to outer contour!
            ring_coord = u * 11.5 + (vn * vn) * 2.2
            ring_phase = ring_coord % 1.0
            is_ring_groove = (ring_phase < 0.13) and (root_d > 0.08) and (abs(v) > 2.2) and (u < 0.90)
            is_ring_glint = (0.13 <= ring_phase < 0.22) and (root_d > 0.08) and (abs(v) > 2.4) and (u < 0.86)

            # Broad crystalline prismatic shimmer waves across facets
            prism = math.sin(x * 0.14 - y * 0.12 + u * 2.0)
            facet = math.sin(u * 14.0 - abs(vn) * 3.5)

            # 1. Cracked/chipped quartz-amethyst root fracture bevel
            if root_d < 0.040:
                c = root_hi if (v < 2.0 or ((x + y) % 3 == 0)) else root_md
            elif root_d < 0.070:
                c = cr_hi if v < 0 else cr_md

            # 2. Sharp raised central dorsal keel ridge running root-to-tip!
            elif -1.9 <= v <= 1.8:
                if -0.8 <= v <= 0.45:
                    if prism > 0.45 or (u > 0.78 and (x % 2 == 0)):
                        c = cr_wh
                    elif prism > -0.15:
                        c = cr_cyan if u > 0.45 else cr_hi
                    else:
                        c = cr_pink
                elif v < -0.8:
                    c = cr_hi if u < 0.75 else cr_pink
                else:
                    c = cr_dp if v <= 1.25 else cr_sh

            # 3. Upper-Left Illuminated Facet (v < 0): rich amethyst-orchid with subtle concentric scale rings!
            elif v < 0:
                if edge_d <= 1.5:
                    c = cr_wh if (prism > 0.35 and u < 0.80) else (cr_cyan if u > 0.58 else cr_hi)
                elif is_ring_groove:
                    c = cr_dk if abs(vn) > 0.35 else cr_md
                elif is_ring_glint:
                    c = cr_hi if (prism > 0.20 and abs(vn) < 0.65) else cr_lt
                else:
                    if prism > 0.65 and facet > 0.1 and u < 0.82:
                        c = cr_pink
                    elif abs(vn) < 0.42:
                        c = cr_lt if prism > -0.25 else cr_md
                    elif abs(vn) < 0.74:
                        c = cr_md if prism > -0.35 else cr_dk
                    else:
                        c = cr_dk

            # 4. Lower-Right Shadowed Facet (v > 0): deep royal amethyst & obsidian-violet with crystal rim bounce!
            else:
                if edge_d <= 1.4:
                    c = cr_lt if (u > 0.48 and prism > 0.05) else cr_md
                elif is_ring_groove:
                    c = cr_dp
                elif is_ring_glint:
                    c = cr_md if abs(vn) < 0.55 else cr_dk
                else:
                    if abs(vn) < 0.38:
                        c = cr_dk if prism > -0.25 else cr_sh
                    elif abs(vn) < 0.72:
                        c = cr_sh if prism > -0.4 else cr_dp
                    else:
                        c = cr_dp

            spx[x, y] = c

    # Fine crystal stress fracture line starting from the chipped root notch
    for fx, fy in [(45, 39), (48, 40), (51, 41), (54, 42), (57, 44)]:
        if spx[fx, fy][3] > 0:
            spx[fx, fy] = cr_dp
            if spx[fx, fy - 1][3] > 0:
                spx[fx, fy - 1] = cr_wh

    # Lore Detail: tiny hammered dwarven lock-smithing runes glinting delicately along the inner ridge!
    rune_glyphs = [
        [(52, 44), (52, 46), (53, 45), (54, 44)],
        [(57, 43), (58, 44), (57, 45), (58, 46)],
        [(62, 43), (63, 43), (62, 44), (62, 45), (63, 46)],
        [(67, 44), (68, 45), (67, 46), (69, 45)],
    ]
    for glyph in rune_glyphs:
        for rx, ry in glyph:
            if spx[rx, ry][3] > 0:
                spx[rx, ry] = rune_gold if (rx + ry) % 2 == 0 else rune_dk

    # Crisp specular prismatic star-glint on the upper crystal ridge!
    for gx, gy, gc in [
        (76, 46, cr_wh), (75, 46, cr_cyan), (77, 46, cr_cyan), (76, 45, cr_cyan), (76, 47, cr_hi),
        (104, 54, cr_wh), (103, 54, cr_pink), (105, 54, cr_pink), (104, 53, cr_hi),
        (122, 63, cr_wh),
    ]:
        if spx[gx, gy][3] > 0:
            spx[gx, gy] = gc

    # 5. Scattered chipped purple crystal slivers resting beside the shed scale!
    slivers = [
        # (polygon points, lit color, shade color, glint pixel)
        ([(25, 47), (32, 43), (33, 49), (26, 52)], cr_lt, cr_dk, (29, 46)),
        ([(28, 63), (38, 59), (41, 65), (31, 68)], cr_md, cr_sh, (33, 62)),
        ([(55, 73), (65, 71), (62, 77), (52, 76)], cr_lt, cr_sh, (58, 73)),
        ([(94, 74), (103, 71), (106, 76), (97, 78)], cr_md, cr_dp, (99, 73)),
        ([(116, 40), (125, 36), (123, 43), (114, 43)], cr_pink, cr_dk, (120, 39)),
    ]
    for pts, c_lit, c_sh, (gx, gy) in slivers:
        # Tiny shadow on flagstones under each sliver
        d.polygon([(px0 + 1, py0 + 2) for px0, py0 in pts], fill=rgba("100b1a"))
        sd.polygon(pts, fill=c_sh)
        # Lit upper-left edge
        sd.line([pts[0], pts[1]], fill=c_lit, width=2)
        spx[gx, gy] = cr_wh

    # Tiny glowing purple crystal dust motes around the torn root & slivers
    for dx0, dy0, dc in [
        (36, 56, cr_pink), (43, 69, cr_hi), (72, 77, cr_lt),
        (110, 45, cr_cyan), (128, 56, cr_pink), (30, 36, cr_hi),
    ]:
        put(dx0, dy0, dc)

    # 6. Apply crisp 1px dark outline to the scale & slivers layer and composite over flagstones!
    s_out = add_outline(s_img)
    img.alpha_composite(s_out)
    return img


if __name__ == "__main__":
    import sys
    if "--only" in sys.argv:
        targets = set(sys.argv[sys.argv.index("--only") + 1 :])
        if "warhammer" in targets:
            make_relic_warhammer().save(os.path.join(SPRITE_DIR, "relic_warhammer.png"))
            print("Regenerated relic_warhammer.png")
        if "wyrm_scale" in targets:
            make_journal_wyrm_scale().save(os.path.join(JOURNAL_DIR, "art_wyrm_scale.png"))
            print("Regenerated art_wyrm_scale.png")
    else:
        make_new_relics()
        make_journal_art()
        print("Generated 6 new relic icons + 16 illustrated journal sketches!")


