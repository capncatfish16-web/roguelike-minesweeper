#!/usr/bin/env python3
"""Generates all 11 new Delvesweeper boss, enemy, Vanguard echo, and cleared-tile
marker sprites with crisp #140c1c dark ink outlines, high-contrast Balatro-grade
pixel-art shading, and transparent RGBA backgrounds:

  1. assets/sprites/boss_vaelkor.png     (64x64) - 2x2 Crystal-Horned Wyrm
  2. assets/sprites/boss_anchor.png      (32x32) - Dwarven Chain Anchor Pylon
  3. assets/sprites/boss_kragmora.png    (48x48) - Kragmora, the Pyrite Maw
  4. assets/sprites/enemy_shardling.png  (32x32) - Violet-Amber Crystalline Tick-Slime
  5. assets/sprites/boss_sovereign.png   (48x48) - The Hollow Sovereign (Overlord-style horned helm)
  6. assets/sprites/enemy_marshal.png    (32x32) - Eclipse Marshal (phantom halberd commander)
  7. assets/sprites/enemy_mega.png       (48x48) - M.E.G.A. Monolithic Eclipse-Gilded Automaton
  8. assets/sprites/echo_bren.png        (32x32) - Corrupted Vanguard Echo of Bren (dwarf shield-warden)
  9. assets/sprites/echo_mira.png        (32x32) - Corrupted Vanguard Echo of Mira (elf mage)
 10. assets/sprites/echo_veyra.png       (32x32) - Corrupted Vanguard Echo of Captain Veyra (twin-blade rogue)
 11. assets/sprites/flag_cleared.png     (32x32) - Silver-Cyan Stone-Pin Cleared-Tile Marker Flag
"""

import math
import os
from PIL import Image, ImageDraw

SPRITE_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
os.makedirs(SPRITE_DIR, exist_ok=True)

OUTLINE = (20, 12, 28, 255)  # #140c1c crisp dark ink outline


def rgba(h: str, a: int = 255) -> tuple:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def add_outline(img: Image.Image, color: tuple = OUTLINE, alpha_thresh: int = 140) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] < alpha_thresh:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= alpha_thresh:
                        dst[x, y] = color
                        break
    return out


def put_px(px, w: int, h: int, x: int, y: int, c: tuple) -> None:
    if 0 <= x < w and 0 <= y < h:
        px[x, y] = c


def fill_tapered_curve(
    px,
    w: int,
    h: int,
    pts: list,
    r0: float,
    r1: float,
    col_hi: tuple,
    col_md: tuple,
    col_dk: tuple,
    col_tip: tuple = None,
) -> None:
    """Rasterizes a smooth shaded tapered horn/spike/claw along a polyline."""
    if len(pts) < 2:
        return
    # Compute cumulative arc length
    seg_lens = []
    total_len = 0.0
    for i in range(len(pts) - 1):
        l = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
        seg_lens.append(l)
        total_len += l
    if total_len < 0.01:
        return

    acc = 0.0
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        l = seg_lens[i]
        steps = max(2, int(l * 3.0))
        dx, dy = (x1 - x0) / max(0.001, l), (y1 - y0) / max(0.001, l)
        # Normal pointing roughly up-left for top-left lighting
        nx, ny = -dy, dx
        if nx + ny > 0:
            nx, ny = -nx, -ny
        for s in range(steps + 1):
            frac = s / steps
            u = (acc + l * frac) / total_len
            cx = x0 + (x1 - x0) * frac
            cy = y0 + (y1 - y0) * frac
            rad = r0 * (1.0 - u) + r1 * u
            ir = int(math.ceil(rad)) + 1
            for oy in range(-ir, ir + 1):
                for ox in range(-ir, ir + 1):
                    px_i = int(round(cx + ox))
                    py_i = int(round(cy + oy))
                    dist = math.hypot(px_i - cx, py_i - cy)
                    if dist <= max(0.45, rad):
                        lit = (px_i - cx) * nx + (py_i - cy) * ny
                        if col_tip is not None and u > 0.78 and lit >= -0.2:
                            c = col_tip
                        elif lit > rad * 0.28:
                            c = col_hi
                        elif lit > -rad * 0.28:
                            c = col_md
                        else:
                            c = col_dk
                        put_px(px, w, h, px_i, py_i, c)
        acc += l


def shade_ellipse_3d(
    px,
    w: int,
    h: int,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    pal: tuple,
    light_dir: tuple = (-0.55, -0.65),
) -> None:
    """Shades an ellipsoid region with 4-stop spherical lighting (hi, lt, md, dk)."""
    hi, lt, md, dk = pal
    x0, x1 = max(1, int(cx - rx - 1)), min(w - 2, int(cx + rx + 1))
    y0, y1 = max(1, int(cy - ry - 1)), min(h - 2, int(cy + ry + 1))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            nx = (x - cx) / max(0.1, rx)
            ny = (y - cy) / max(0.1, ry)
            r2 = nx * nx + ny * ny
            if r2 <= 1.0:
                nz = math.sqrt(max(0.0, 1.0 - r2))
                ndotl = nx * light_dir[0] + ny * light_dir[1] + nz * 0.52
                if ndotl > 0.68:
                    c = hi
                elif ndotl > 0.34:
                    c = lt
                elif ndotl > -0.04:
                    c = md
                else:
                    c = dk
                px[x, y] = c


def draw_crystal_spike(
    img: Image.Image,
    base_l: tuple,
    base_r: tuple,
    tip: tuple,
    c_hi: tuple,
    c_lt: tuple,
    c_md: tuple,
    c_dk: tuple,
) -> None:
    """Draws a crisp two-facet crystalline horn/spike split along its centerline."""
    d = ImageDraw.Draw(img)
    mid_b = ((base_l[0] + base_r[0]) * 0.5, (base_l[1] + base_r[1]) * 0.5)
    # Lit facet (left/upper)
    d.polygon([base_l, mid_b, tip], fill=c_lt)
    # Shaded facet (right/lower)
    d.polygon([mid_b, base_r, tip], fill=c_dk)
    # Inner bright ridge line
    d.line([mid_b, tip], fill=c_hi, width=1)
    # Subtle facet edge
    d.line([base_l, tip], fill=c_hi if base_l[1] <= base_r[1] else c_md, width=1)


# =============================================================================
# 1. boss_vaelkor.png (64x64) — 2x2 Crystal-Horned Wyrm!
# =============================================================================

def make_boss_vaelkor() -> Image.Image:
    W, H = 64, 64
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    # Dragon scale & amethyst crystal palette matching cutscene 02_wyrm_leap.jpg
    sc_hi = rgba("9d6be8")
    sc_lt = rgba("733dc4")
    sc_md = rgba("4c228f")
    sc_dk = rgba("2d1259")
    sc_sh = rgba("1b0a38")

    belly_hi = rgba("cbb6f0")
    belly_md = rgba("8e70ba")
    belly_dk = rgba("533b7a")

    wing_hi = rgba("853cb8")
    wing_md = rgba("521e7d")
    wing_dk = rgba("2d0e4a")

    cr_wh = rgba("ffffff")
    cr_pk = rgba("ffadf7")
    cr_hi = rgba("e89eff")
    cr_lt = rgba("c75cff")
    cr_md = rgba("9426e8")
    cr_dk = rgba("59109c")

    eye_wh = rgba("ffffff")
    eye_gl = rgba("ff66e8")
    maw_gl = rgba("f5c2ff")
    maw_lt = rgba("d45cff")
    maw_dk = rgba("450c66")

    # 1. Swept Leathery Bat-Dragon Wings flaring dramatically outward with clean negative space behind head!
    # Left wing membrane (swept wide left & lower so crown-horns pop cleanly against transparent sky)
    d.polygon([(24, 37), (4, 21), (2, 33), (7, 44), (15, 51), (24, 49)], fill=wing_md)
    d.polygon([(23, 39), (7, 26), (6, 35), (12, 43), (22, 46)], fill=wing_hi)
    d.polygon([(15, 51), (7, 44), (16, 44), (24, 49)], fill=wing_dk)
    # Left wing bony fingers & crystal wing-claw
    for rib in [((23, 37), (4, 21)), ((23, 40), (3, 33)), ((22, 44), (8, 43)), ((23, 47), (15, 51))]:
        d.line(rib, fill=sc_dk, width=2)
        d.line([(rib[0][0], rib[0][1] - 1), (rib[1][0], rib[1][1] - 1)], fill=sc_lt, width=1)
    draw_crystal_spike(img, (4, 23), (8, 20), (2, 16), cr_wh, cr_pk, cr_lt, cr_md)

    # Right wing membrane
    d.polygon([(40, 36), (60, 20), (62, 32), (57, 43), (49, 51), (40, 49)], fill=wing_dk)
    d.polygon([(41, 38), (57, 25), (58, 34), (52, 43), (42, 46)], fill=wing_md)
    for rib in [((41, 36), (60, 20)), ((41, 40), (61, 32)), ((42, 44), (56, 43)), ((41, 47), (49, 51))]:
        d.line(rib, fill=sc_sh, width=2)
        d.line([(rib[0][0], rib[0][1] - 1), (rib[1][0], rib[1][1] - 1)], fill=sc_md, width=1)
    draw_crystal_spike(img, (56, 20), (60, 23), (62, 15), cr_wh, cr_hi, cr_md, cr_dk)

    # 2. Coiled Dragon Neck, Armored Chest & Ribbed Belly Plates (y=30..60)
    shade_ellipse_3d(px, W, H, 33.0, 48.0, 14.5, 12.5, (sc_hi, sc_lt, sc_md, sc_dk))
    shade_ellipse_3d(px, W, H, 39.5, 37.5, 9.0, 10.5, (sc_lt, sc_md, sc_dk, sc_sh))

    # Interlocking scale texture across body & neck
    for y in range(33, 58):
        for x in range(19, 49):
            if px[x, y][3] > 0:
                row = y // 4
                off = 2 if (row % 2 == 1) else 0
                if (y % 4 == 0) and ((x + off) % 4 != 0):
                    r0, g0, b0, _ = px[x, y]
                    px[x, y] = (max(0, r0 - 24), max(0, g0 - 18), max(0, b0 - 28), 255)

    # Ribbed lavender-slate belly scales sweeping down center chest
    for i, by in enumerate(range(39, 59, 4)):
        bw = 5 + min(4, i)
        bx = 32 - i // 3
        d.rounded_rectangle([bx - bw, by, bx + bw, by + 3], radius=1, fill=belly_md)
        d.line([(bx - bw + 1, by), (bx + bw - 1, by)], fill=belly_hi)
        d.line([(bx - bw + 1, by + 3), (bx + bw - 1, by + 3)], fill=belly_dk)

    # Glowing violet crystal-heart fissure veins pulsing across chest!
    for seg in [
        [(28, 44), (33, 48), (37, 46)],
        [(33, 48), (31, 54), (35, 57)],
        [(24, 49), (29, 51)],
    ]:
        d.line(seg, fill=cr_lt, width=2)
        d.line(seg, fill=cr_wh, width=1)

    # 3. Massive Anchoring Foreclaws gripping left & right at bottom (y=51..61)
    for side, cx0 in ((-1, 17), (1, 47)):
        shade_ellipse_3d(px, W, H, cx0, 54, 5.5, 4.5, (sc_lt, sc_md, sc_dk, sc_sh))
        for k, ox in enumerate((-4, 0, 4)):
            tip_x = cx0 + ox + side * 2
            d.polygon(
                [(cx0 + ox - 1, 56), (cx0 + ox + 1, 56), (tip_x, 61)],
                fill=cr_pk if k == 1 else cr_hi,
            )
            put_px(px, W, H, tip_x, 61, cr_wh)

    # Neck dorsal amethyst spines
    draw_crystal_spike(img, (44, 30), (49, 34), (55, 25), cr_wh, cr_pk, cr_lt, cr_dk)
    draw_crystal_spike(img, (46, 39), (50, 43), (56, 38), cr_wh, cr_hi, cr_md, cr_dk)

    # 4. Iconic Sweeping Jagged Amethyst Crystal Crown-Horns (popping sharply against open sky!)
    draw_crystal_spike(img, (24, 15), (30, 15), (15, 2), cr_wh, cr_pk, cr_lt, cr_md)
    draw_crystal_spike(img, (31, 13), (37, 15), (33, 2), cr_wh, cr_pk, cr_lt, cr_dk)
    draw_crystal_spike(img, (37, 15), (44, 19), (52, 3), cr_wh, cr_hi, cr_lt, cr_dk)
    draw_crystal_spike(img, (42, 20), (47, 25), (55, 14), cr_wh, cr_hi, cr_md, cr_dk)

    # 5. Sculpted Ferocious Dragon Head (classic tapered dragon snout, flared nostrils & blazing maw!)
    # Crisp dark separation border around head silhouette so it pops forward from neck/wings
    d.polygon([(11, 24), (17, 18), (23, 13), (36, 12), (46, 18), (46, 31), (36, 35), (14, 30)], fill=sc_sh)
    # Tapered angular dragon snout & upper skull
    d.polygon([(12, 24), (17, 19), (24, 14), (36, 13), (45, 19), (44, 29), (33, 29), (13, 27)], fill=sc_md)
    d.polygon([(14, 23), (20, 18), (26, 14), (36, 14), (41, 18), (35, 22), (18, 24)], fill=sc_hi)
    d.polygon([(13, 25), (24, 22), (35, 23), (32, 27), (14, 27)], fill=sc_lt)
    # Sculpted armored cheekbone & jaw hinge
    d.polygon([(36, 19), (45, 20), (45, 31), (35, 30)], fill=sc_dk)
    d.line([(36, 20), (43, 21)], fill=sc_lt)
    # Flared snarling dragon nostril on snout tip
    put_px(px, W, H, 15, 23, sc_sh)
    put_px(px, W, H, 16, 23, cr_pk)
    put_px(px, W, H, 16, 24, sc_sh)

    # Sharp Amethyst Nasal Horn thrusting cleanly off the snout tip!
    draw_crystal_spike(img, (13, 21), (18, 20), (10, 10), cr_wh, cr_pk, cr_lt, cr_md)

    # Wide Roaring Open Dragon Jaws & Blazing Crystalline Violet Breath Core!
    d.polygon([(14, 27), (35, 27), (38, 35), (27, 39), (16, 35)], fill=maw_dk)
    d.polygon([(19, 28), (34, 28), (33, 34), (21, 34)], fill=maw_lt)
    d.ellipse([22, 29, 32, 34], fill=maw_gl)
    put_px(px, W, H, 26, 31, cr_wh)
    put_px(px, W, H, 27, 31, cr_wh)
    put_px(px, W, H, 28, 31, cr_wh)

    # Sculpted Lower Jaw & Crystal Chin Spikes
    d.polygon([(15, 35), (28, 38), (38, 34), (42, 38), (30, 42), (17, 39)], fill=sc_dk)
    d.line([(17, 36), (29, 39), (38, 35)], fill=sc_lt, width=1)
    d.line([(16, 39), (30, 42), (41, 38)], fill=OUTLINE, width=1)
    draw_crystal_spike(img, (20, 40), (25, 41), (19, 47), cr_wh, cr_hi, cr_md, cr_dk)
    draw_crystal_spike(img, (27, 41), (32, 41), (29, 47), cr_wh, cr_hi, cr_md, cr_dk)

    # Razor-sharp white dragon fangs along upper & lower jaw!
    for fx, fy, fl in [(15, 27, 4), (19, 27, 3), (24, 27, 3), (29, 27, 3)]:
        d.polygon([(fx, fy), (fx + 2, fy), (fx + 1, fy + fl)], fill=cr_wh)
    for fx, fy in [(18, 36), (23, 37), (28, 37)]:
        d.polygon([(fx, fy), (fx + 2, fy), (fx + 1, fy - 3)], fill=cr_wh)

    # Fierce Glowing Magenta-White Slit Eyes under heavy furrowed brow ridges!
    # Left (near) eye
    d.polygon([(22, 20), (30, 19), (29, 23), (23, 23)], fill=sc_sh)
    d.polygon([(23, 20), (29, 20), (28, 22), (24, 22)], fill=eye_gl)
    put_px(px, W, H, 26, 21, eye_wh)
    put_px(px, W, H, 27, 21, eye_wh)
    # Right (far) eye
    d.polygon([(34, 20), (41, 19), (40, 23), (35, 23)], fill=sc_sh)
    d.polygon([(35, 20), (40, 20), (39, 22), (36, 22)], fill=eye_gl)
    put_px(px, W, H, 38, 21, eye_wh)
    # Angry furrowed brow ridges
    d.line([(21, 18), (30, 20)], fill=OUTLINE, width=1)
    d.line([(34, 20), (42, 18)], fill=OUTLINE, width=1)

    return add_outline(img)


# =============================================================================
# 2. boss_anchor.png (32x32) — Dwarven Chain Anchor Pylon!
# =============================================================================

def make_boss_anchor() -> Image.Image:
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    st_wh = rgba("e6f0ff")
    st_hi = rgba("a8b6d1")
    st_md = rgba("67728c")
    st_dk = rgba("3a4054")
    st_sh = rgba("222533")

    br_hi = rgba("ffe38a")
    br_lt = rgba("d99e38")
    br_md = rgba("9c661c")
    br_dk = rgba("5e3a0d")

    rock_hi = rgba("7c7894")
    rock_md = rgba("4f4b63")
    rock_dk = rgba("2e2b3d")

    ru_wh = rgba("ffffff")
    ru_cy = rgba("7df9ff")
    ru_vi = rgba("b86bff")

    # 1. Heavy Forged Iron Chain Links draping off left & right sides!
    def draw_chain_link(x0, y0, x1, y1, horizontal=True):
        d.rounded_rectangle([x0, y0, x1, y1], radius=2, outline=st_dk, width=2)
        d.line([(x0 + 1, y0), (x1 - 1, y0)], fill=st_hi, width=1)
        put_px(px, W, H, x0 + 1, y0 + 1, st_wh)

    # Left draping chain
    draw_chain_link(4, 11, 10, 15)
    draw_chain_link(2, 14, 7, 20)
    draw_chain_link(4, 19, 9, 24)
    # Right draping chain
    draw_chain_link(22, 11, 28, 15)
    draw_chain_link(25, 14, 30, 20)
    draw_chain_link(23, 19, 28, 24)

    # 2. Heavy Beveled Octagonal Dwarven Stone Plinth at Base (y=23..29)
    d.polygon([(5, 29), (7, 23), (25, 23), (27, 29)], fill=rock_md)
    d.line([(8, 23), (24, 23)], fill=rock_hi, width=1)
    d.line([(7, 24), (25, 24)], fill=rock_hi, width=1)
    d.rectangle([6, 27, 26, 29], fill=rock_dk)
    # Anchor bolts hammered into plinth corners
    for bx in (8, 23):
        put_px(px, W, H, bx, 25, st_wh)
        put_px(px, W, H, bx, 26, st_dk)

    # 3. Top Heavy Iron Shackle Ring (y=2..9)
    d.ellipse([11, 2, 21, 10], outline=st_md, width=2)
    d.arc([11, 2, 21, 10], 190, 340, fill=st_wh, width=1)

    # 4. Chamfered Dwarven Bronze-and-Steel Pylon Pillar (x=9..23, y=8..24)
    d.polygon([(11, 8), (21, 8), (23, 11), (23, 24), (9, 24), (9, 11)], fill=st_md)
    # Top-left metallic bevel vs right shadow
    d.rectangle([10, 10, 13, 23], fill=st_hi)
    d.line([(10, 10), (10, 23)], fill=st_wh)
    d.rectangle([19, 10, 22, 23], fill=st_dk)
    d.rectangle([21, 10, 22, 23], fill=st_sh)

    # Dwarven Riveted Gilded Bronze Collar Bands at top & bottom of pylon
    for by in (9, 20):
        d.rectangle([9, by, 23, by + 2], fill=br_md)
        d.rectangle([9, by, 17, by + 1], fill=br_lt)
        d.line([(10, by), (14, by)], fill=br_hi)
        d.rectangle([20, by, 23, by + 2], fill=br_dk)
        for rx in (11, 16, 21):
            put_px(px, W, H, rx, by + 1, br_hi if rx < 18 else br_md)

    # 5. Glowing Cyan-Violet Dwarven Binding Rune Core inlaid dead-center (x=13..19, y=12..19)
    d.polygon([(16, 12), (20, 16), (16, 20), (12, 16)], fill=st_sh)
    d.polygon([(16, 13), (19, 16), (16, 19), (13, 16)], fill=ru_vi)
    d.polygon([(16, 14), (18, 16), (16, 18), (14, 16)], fill=ru_cy)
    put_px(px, W, H, 16, 15, ru_wh)
    put_px(px, W, H, 16, 16, ru_wh)
    # Subtle rune glow sparks
    for sx, sy in [(15, 13), (17, 13), (16, 19)]:
        put_px(px, W, H, sx, sy, ru_cy)

    return add_outline(img)


# =============================================================================
# 3. boss_kragmora.png (48x48) — Kragmora, the Pyrite Maw!
# =============================================================================

def make_boss_kragmora() -> Image.Image:
    W, H = 48, 48
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    # Bedrock armor & fool's-gold pyrite crystal palette
    rk_hi = rgba("9594b0")
    rk_lt = rgba("6a6985")
    rk_md = rgba("48475e")
    rk_dk = rgba("2d2c3d")
    rk_sh = rgba("1b1a26")

    py_wh = rgba("fffce0")
    py_hi = rgba("ffe678")
    py_lt = rgba("f5c542")
    py_md = rgba("c78318")
    py_dk = rgba("7d4708")

    am_hi = rgba("f0a8ff")
    am_md = rgba("a842f5")
    am_dk = rgba("5b1699")

    maw_wh = rgba("fff9cc")
    maw_or = rgba("ff9c24")
    maw_rd = rgba("b52b1d")
    maw_dp = rgba("2b0d1e")

    # 1. Dorsal Jagged Pyrite Crystal Spires & Cubic Fool's-Gold Clusters erupting from back!
    draw_crystal_spike(img, (11, 16), (17, 15), (9, 4), py_wh, py_hi, py_lt, py_md)
    draw_crystal_spike(img, (19, 13), (26, 13), (22, 2), py_wh, py_hi, py_lt, py_dk)
    draw_crystal_spike(img, (29, 14), (36, 16), (38, 4), py_wh, py_hi, py_md, py_dk)
    # Chunky metallic cubic pyrite blocks flanking shoulders
    d.polygon([(5, 19), (12, 16), (15, 22), (8, 26)], fill=py_lt)
    d.polygon([(5, 19), (12, 16), (12, 21), (6, 23)], fill=py_hi)
    d.line([(6, 19), (11, 17)], fill=py_wh)
    d.polygon([(35, 16), (42, 19), (40, 26), (33, 22)], fill=py_md)
    d.polygon([(35, 16), (42, 19), (38, 21), (34, 19)], fill=py_lt)
    # Harmonic violet crystal accents nestled beside the gold pyrite
    draw_crystal_spike(img, (15, 15), (20, 15), (16, 7), am_hi, am_hi, am_md, am_dk)
    draw_crystal_spike(img, (28, 15), (33, 15), (32, 7), am_hi, am_md, am_md, am_dk)

    # 2. Colossal Armored Geode-Wyrm Carapace Body (x=7..41, y=13..42)
    shade_ellipse_3d(px, W, H, 24.0, 27.5, 17.5, 14.5, (rk_hi, rk_lt, rk_md, rk_dk))

    # Heavy Overlapping Segmented Bedrock Armor Plates across brow & shoulders
    # Upper armored crest plate
    d.polygon([(10, 22), (17, 13), (31, 13), (38, 22), (33, 25), (15, 25)], fill=rk_lt)
    d.polygon([(12, 20), (18, 14), (28, 14), (32, 18), (24, 21), (14, 21)], fill=rk_hi)
    # Chiseled plate seams & cracks
    d.line([(17, 14), (15, 23)], fill=rk_sh, width=1)
    d.line([(31, 14), (33, 23)], fill=rk_sh, width=1)
    d.line([(11, 23), (24, 26), (37, 23)], fill=rk_sh, width=2)

    # Glowing pyrite veins running through the dark stone shell
    for seg in [[(12, 19), (16, 21)], [(32, 20), (36, 18)], [(8, 29), (12, 31)], [(36, 30), (40, 28)]]:
        d.line(seg, fill=py_lt, width=1)

    # 3. Massive Armored Digging Foreclaws braced wide on left & right (y=34..45)
    for side, cx0 in ((-1, 9), (1, 39)):
        shade_ellipse_3d(px, W, H, cx0, 38.0, 6.0, 5.0, (rk_lt, rk_md, rk_dk, rk_sh))
        # Thick golden pyrite digging claws!
        for ox in (-3, 0, 3):
            tx = cx0 + ox + side
            d.polygon([(cx0 + ox - 1, 41), (cx0 + ox + 1, 41), (tx, 46)], fill=py_lt)
            put_px(px, W, H, tx, 45, py_wh)

    # 4. Gaping Harmonic Geode Maw dead-center (x=13..35, y=26..42)!
    # Outer dark stone lower jaw framing the maw
    d.polygon([(11, 29), (14, 41), (24, 44), (34, 41), (37, 29), (33, 33), (24, 36), (15, 33)], fill=rk_dk)
    d.line([(14, 41), (24, 43), (34, 41)], fill=rk_lt, width=1)
    # Deep glowing harmonic molten-amber & violet interior!
    d.ellipse([13, 27, 35, 40], fill=maw_dp)
    d.ellipse([16, 29, 32, 39], fill=maw_rd)
    d.ellipse([19, 31, 29, 37], fill=maw_or)
    d.ellipse([21, 32, 27, 36], fill=maw_wh)
    # Harmonic violet resonance arcs framing the throat
    d.arc([16, 29, 32, 39], 195, 345, fill=am_hi, width=1)

    # Interlocking Jagged Golden Pyrite & Amethyst Teeth lining the maw!
    for idx, tx in enumerate((15, 19, 23, 27, 31)):
        c_tooth = py_hi if idx % 2 == 0 else am_hi
        d.polygon([(tx, 27), (tx + 3, 27), (tx + 1, 32)], fill=c_tooth)
        put_px(px, W, H, tx + 1, 31, py_wh)
    for idx, tx in enumerate((16, 20, 25, 29)):
        c_tooth = py_lt if idx % 2 == 0 else am_hi
        d.polygon([(tx, 40), (tx + 3, 40), (tx + 1, 35)], fill=c_tooth)
        put_px(px, W, H, tx + 1, 36, py_wh)

    # 5. Fierce Glowing Amber Eyes tucked under heavy jagged stone brow-plates!
    # Left eye
    d.polygon([(14, 21), (21, 23), (20, 26), (14, 25)], fill=rk_sh)
    d.polygon([(15, 22), (20, 23), (19, 25), (15, 24)], fill=maw_or)
    put_px(px, W, H, 17, 23, py_wh)
    put_px(px, W, H, 18, 24, py_hi)
    # Right eye
    d.polygon([(34, 21), (27, 23), (28, 26), (34, 25)], fill=rk_sh)
    d.polygon([(33, 22), (28, 23), (29, 25), (33, 24)], fill=maw_or)
    put_px(px, W, H, 31, 23, py_wh)
    put_px(px, W, H, 30, 24, py_hi)

    return add_outline(img)


# =============================================================================
# 4. enemy_shardling.png (32x32) — Spiky Violet-Amber Crystalline Tick-Slime!
# =============================================================================

def make_enemy_shardling() -> Image.Image:
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    vi_hi = rgba("e8b0ff")
    vi_lt = rgba("b55cff")
    vi_md = rgba("7c28cc")
    vi_dk = rgba("481185")
    vi_sh = rgba("2a0852")

    am_wh = rgba("fffbe0")
    am_hi = rgba("ffe066")
    am_lt = rgba("ff9f1c")
    am_dk = rgba("b84b0b")

    # 1. Four Sharp Skittering Crystalline Tick Legs on Left & Right (agile insectoid stance!)
    legs = [
        [(9, 21), (4, 19), (2, 26)],
        [(11, 24), (7, 25), (6, 29)],
        [(23, 21), (28, 19), (30, 26)],
        [(21, 24), (25, 25), (26, 29)],
    ]
    for leg in legs:
        d.line([leg[0], leg[1]], fill=vi_md, width=2)
        d.line([leg[1], leg[2]], fill=vi_dk, width=2)
        put_px(px, W, H, leg[1][0], leg[1][1] - 1, vi_hi)
        put_px(px, W, H, leg[2][0], leg[2][1], am_hi)

    # 2. Jagged Protruding Amethyst & Amber Crystal Spikes erupting across its back!
    draw_crystal_spike(img, (8, 14), (12, 11), (6, 5), am_wh, am_hi, am_lt, am_dk)
    draw_crystal_spike(img, (13, 11), (18, 11), (16, 2), am_wh, vi_hi, vi_lt, vi_dk)
    draw_crystal_spike(img, (19, 11), (24, 14), (26, 5), am_wh, am_hi, am_lt, am_dk)
    draw_crystal_spike(img, (11, 13), (15, 11), (11, 6), am_wh, vi_hi, vi_lt, vi_md)
    draw_crystal_spike(img, (18, 11), (21, 13), (22, 7), am_wh, vi_hi, vi_md, vi_dk)

    # 3. Compact Translucent Violet-Magenta Jelly-Crystal Body (x=7..25, y=11..26)
    shade_ellipse_3d(px, W, H, 16.0, 19.0, 9.0, 7.2, (vi_hi, vi_lt, vi_md, vi_dk))
    # Glossy jelly rim highlight on upper-left dome
    d.arc([9, 13, 21, 21], 195, 280, fill=vi_hi, width=1)
    put_px(px, W, H, 11, 14, am_wh)

    # 4. Glowing Warm Amber-Gold Crystalline Core shining inside its translucent body!
    d.polygon([(16, 14), (20, 18), (16, 22), (12, 18)], fill=am_lt)
    d.polygon([(16, 15), (18, 18), (16, 20), (14, 18)], fill=am_hi)
    put_px(px, W, H, 16, 17, am_wh)

    # 5. Two Fierce Glowing Amber-White Angry Slit Eyes with furrowed brows!
    # Left eye
    d.rectangle([10, 18, 14, 22], fill=vi_sh)
    d.rectangle([11, 19, 13, 21], fill=am_lt)
    put_px(px, W, H, 12, 20, am_wh)
    # Right eye
    d.rectangle([18, 18, 22, 22], fill=vi_sh)
    d.rectangle([19, 19, 21, 21], fill=am_lt)
    put_px(px, W, H, 20, 20, am_wh)
    # Angry V-shaped brows
    d.line([(10, 17), (14, 19)], fill=OUTLINE, width=1)
    d.line([(22, 17), (18, 19)], fill=OUTLINE, width=1)

    return add_outline(img)


# =============================================================================
# 5. boss_sovereign.png (48x48) — The Hollow Sovereign!
#    Codemasters Overlord 1/2 style jagged black-iron HORNED helmet, glowing
#    pale-violet slit eyes, tattered eclipse cloak & astral crown halo!
# =============================================================================

def make_boss_sovereign() -> Image.Image:
    W, H = 48, 48
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    # Black-iron Overlord armor, eclipse void & glowing pale-violet astral palette
    ir_wh = rgba("cfd0eb")
    ir_hi = rgba("7c759e")
    ir_lt = rgba("4f486b")
    ir_md = rgba("312b45")
    ir_dk = rgba("1c1829")
    ir_bk = rgba("110d1a")

    cl_hi = rgba("5b349e")
    cl_md = rgba("321a5e")
    cl_dk = rgba("1c0e38")
    cl_sh = rgba("120824")

    ha_wh = rgba("fff6d6")
    ha_hi = rgba("e8b8ff")
    ha_md = rgba("a84dff")
    ha_dk = rgba("5c19a8")

    eye_wh = rgba("ffffff")
    eye_hi = rgba("ebd0ff")
    eye_gl = rgba("b86bff")

    # 1. Astral Eclipse Crown Halo floating behind the horned helm! (centered at 24, 13)
    # Dark eclipse void ring + radiant spiky violet-gold corona
    for deg in range(0, 360, 3):
        rad = math.radians(deg)
        r_outer = 14.5 + (2.5 if (deg % 45 == 0) else 0.0)
        hx = int(round(24 + math.cos(rad) * 13.0))
        hy = int(round(13 + math.sin(rad) * 10.5))
        if hy <= 21:
            put_px(px, W, H, hx, hy, ha_hi if hy < 11 else ha_md)
            hx2 = int(round(24 + math.cos(rad) * 12.0))
            hy2 = int(round(13 + math.sin(rad) * 9.6))
            put_px(px, W, H, hx2, hy2, ha_wh if (deg % 30 < 12 and hy < 10) else ha_dk)
    # Jagged eclipse crown rays flaring off upper halo
    for ang_deg in (-140, -110, -90, -70, -40):
        r = math.radians(ang_deg)
        x0, y0 = 24 + math.cos(r) * 12.5, 13 + math.sin(r) * 10.0
        x1, y1 = 24 + math.cos(r) * 16.5, 13 + math.sin(r) * 13.0
        d.line([(int(x0), int(y0)), (int(x1), int(y1))], fill=ha_hi, width=1)

    # 2. Billowing Tattered Eclipse Cloak & Floating Shadow Tendrils (y=21..46)
    cloak_poly = [
        (12, 23), (36, 23), (44, 38), (41, 43), (37, 39), (35, 45),
        (30, 40), (26, 46), (24, 42), (20, 46), (16, 40), (12, 45),
        (10, 39), (6, 43), (4, 38),
    ]
    d.polygon(cloak_poly, fill=cl_dk)
    # Deep sculpted cloak folds & inner void robes
    d.polygon([(14, 24), (20, 24), (14, 41), (7, 38)], fill=cl_md)
    d.polygon([(28, 24), (34, 24), (41, 38), (34, 41)], fill=cl_sh)
    d.polygon([(19, 25), (29, 25), (28, 43), (20, 43)], fill=ir_bk)
    # Ethereal violet edge glow along tattered cloak ribs
    d.line([(13, 25), (6, 38)], fill=cl_hi, width=1)
    d.line([(18, 27), (14, 41)], fill=cl_hi, width=1)
    d.line([(35, 25), (42, 38)], fill=cl_md, width=1)
    # Glowing arcane eclipse sigil down center chest sash
    d.line([(24, 26), (24, 40)], fill=ha_dk, width=2)
    d.polygon([(24, 28), (27, 32), (24, 36), (21, 32)], fill=ha_md)
    d.polygon([(24, 29), (26, 32), (24, 35), (22, 32)], fill=ha_hi)
    put_px(px, W, H, 24, 31, eye_wh)
    # Floating dark-violet shadow wisps rising off the cloak edges
    for wx, wy in [(5, 31), (42, 30), (8, 45), (39, 45), (24, 46)]:
        put_px(px, W, H, wx, wy, ha_md)
        put_px(px, W, H, wx, wy - 1, ha_hi)

    # 3. Menacing Jagged Black-Iron Spiked Overlord Pauldrons (y=20..30)
    # Left pauldron (lit top-left)
    d.polygon([(10, 22), (18, 21), (20, 28), (11, 29), (7, 25)], fill=ir_md)
    d.polygon([(10, 22), (18, 21), (17, 24), (9, 24)], fill=ir_hi)
    d.line([(10, 22), (17, 21)], fill=ir_wh)
    # Left shoulder spikes jutting outward-up!
    fill_tapered_curve(px, W, H, [(10, 23), (5, 19), (2, 16)], 2.0, 0.3, ir_wh, ir_lt, ir_dk)
    fill_tapered_curve(px, W, H, [(13, 22), (10, 17)], 1.6, 0.3, ir_hi, ir_md, ir_dk)

    # Right pauldron (deeper shadow)
    d.polygon([(38, 22), (30, 21), (28, 28), (37, 29), (41, 25)], fill=ir_dk)
    d.polygon([(38, 22), (30, 21), (31, 24), (39, 24)], fill=ir_lt)
    # Right shoulder spikes jutting outward-up!
    fill_tapered_curve(px, W, H, [(38, 23), (43, 19), (46, 16)], 2.0, 0.3, ir_hi, ir_md, ir_bk)
    fill_tapered_curve(px, W, H, [(35, 22), (38, 17)], 1.6, 0.3, ir_lt, ir_dk, ir_bk)

    # 4. Iconic CODEMASTERS OVERLORD 1/2 Style Jagged Black-Iron HORNED Helmet! (x=15..33, y=5..24)
    # Sweeping twin jagged Overlord war-horns curving out and sharply UP from the temples!
    # Left horn (sweeping out to x=5, curving fiercely upward to x=7, y=2)
    fill_tapered_curve(
        px, W, H,
        [(18, 14), (11, 13), (7, 9), (6, 3)],
        2.9, 0.4, ir_wh, ir_lt, ir_dk, col_tip=ha_hi,
    )
    # Lower jagged barb spur on left horn (classic Overlord 2 jagged steel silhouette!)
    fill_tapered_curve(px, W, H, [(12, 13), (8, 16)], 1.2, 0.2, ir_hi, ir_md, ir_bk)

    # Right horn (sweeping out to x=43, curving fiercely upward to x=41, y=2)
    fill_tapered_curve(
        px, W, H,
        [(30, 14), (37, 13), (41, 9), (42, 3)],
        2.9, 0.4, ir_hi, ir_md, ir_bk, col_tip=ha_hi,
    )
    # Lower jagged barb spur on right horn
    fill_tapered_curve(px, W, H, [(36, 13), (40, 16)], 1.2, 0.2, ir_lt, ir_dk, ir_bk)

    # Central jagged steel crown-crest spikes rising from the helmet crown!
    draw_crystal_spike(img, (21, 10), (27, 10), (24, 3), ir_wh, ir_hi, ir_md, ir_dk)
    draw_crystal_spike(img, (18, 11), (22, 10), (18, 5), ir_wh, ir_lt, ir_md, ir_dk)
    draw_crystal_spike(img, (26, 10), (30, 11), (30, 5), ir_hi, ir_md, ir_dk, ir_bk)

    # Angular Black-Iron Greathelm Dome & Swept Cheek-Guards
    d.polygon([
        (17, 11), (24, 9), (31, 11), (33, 18), (30, 24), (24, 26), (18, 24), (15, 18)
    ], fill=ir_md)
    # Top-left metallic reflection on black-iron helm
    d.polygon([(17, 11), (24, 9), (24, 15), (16, 16)], fill=ir_hi)
    d.line([(18, 11), (24, 10)], fill=ir_wh)
    # Deep shadow on right helm cheek
    d.polygon([(25, 10), (31, 11), (33, 18), (30, 24), (25, 25)], fill=ir_dk)

    # Pitch-black hollowed Overlord Visor Recess (deep menacing T/V-shaped void!)
    d.polygon([(17, 16), (24, 18), (31, 16), (30, 22), (24, 24), (18, 22)], fill=ir_bk)

    # Razor-sharp V-shaped Overlord Brow-Plate & Vertical Steel Nasal Bar!
    d.line([(16, 15), (24, 18), (32, 15)], fill=ir_hi, width=2)
    d.line([(17, 14), (24, 17)], fill=ir_wh, width=1)
    # Sharp vertical nasal ridge splitting the dark visor
    d.rectangle([23, 16, 25, 24], fill=ir_md)
    d.line([(23, 16), (23, 24)], fill=ir_wh)
    # Jagged lower cheek-guard teeth framing the dark jaw
    d.line([(16, 21), (21, 24)], fill=ir_lt, width=1)
    d.line([(32, 21), (27, 24)], fill=ir_md, width=1)

    # 5. Piercing Glowing Pale-Violet Slit Eyes blazing from inside the dark visor!
    # Left angled slit eye
    d.line([(18, 18), (22, 19)], fill=eye_gl, width=2)
    d.line([(19, 18), (22, 19)], fill=eye_hi, width=1)
    put_px(px, W, H, 20, 18, eye_wh)
    # Right angled slit eye
    d.line([(30, 18), (26, 19)], fill=eye_gl, width=2)
    d.line([(29, 18), (26, 19)], fill=eye_hi, width=1)
    put_px(px, W, H, 28, 18, eye_wh)

    return add_outline(img)


# =============================================================================
# 6. enemy_marshal.png (32x32) — Eclipse Marshal (Spectral Hooded Commander)!
# =============================================================================

def make_enemy_marshal() -> Image.Image:
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    hood_hi = rgba("7d4cd1")
    hood_md = rgba("482387")
    hood_dk = rgba("26114d")
    void_bk = rgba("110821")

    gd_hi = rgba("ffe68a")
    gd_md = rgba("c98d28")
    gd_dk = rgba("7a4c0e")

    gl_wh = rgba("ffffff")
    gl_hi = rgba("e8bdff")
    gl_md = rgba("b05cff")
    gl_dk = rgba("6a22b8")

    # 1. Glowing Amethyst-Edged Spectral Halberd & Command Banner on Right (x=21..30, y=2..30)
    # Halberd shaft
    d.line([(24, 5), (24, 29)], fill=rgba("594c73"), width=2)
    d.line([(24, 5), (24, 29)], fill=rgba("9c8eb8"), width=1)
    # Spear tip at top of halberd
    d.polygon([(24, 2), (26, 6), (22, 6)], fill=gl_hi)
    put_px(px, W, H, 24, 2, gl_wh)
    # Gleaming crescent axe-blade facing right + back spike
    d.polygon([(25, 6), (30, 8), (30, 13), (25, 14)], fill=gl_md)
    d.line([(29, 8), (30, 10), (29, 13)], fill=gl_wh, width=1)
    d.polygon([(23, 9), (20, 10), (23, 11)], fill=gl_hi)
    # Tattered violet-gold command banner streaming beneath the halberd head
    d.polygon([(25, 14), (30, 16), (28, 22), (25, 20)], fill=hood_md)
    d.line([(25, 14), (29, 16)], fill=gd_hi, width=1)
    put_px(px, W, H, 27, 18, gd_md)

    # 2. Spectral Hooded Phantom Commander Body & Floating Tattered Robes (x=4..22, y=14..29)
    d.polygon([
        (7, 15), (20, 15), (22, 26), (18, 29), (15, 26), (12, 29), (9, 26), (5, 28)
    ], fill=hood_dk)
    d.polygon([(7, 16), (14, 16), (11, 26), (6, 26)], fill=hood_md)
    # Gilded commander pauldrons & chest sash
    d.polygon([(5, 15), (10, 14), (10, 18), (5, 19)], fill=gd_md)
    d.line([(6, 15), (9, 15)], fill=gd_hi)
    d.polygon([(17, 14), (22, 15), (22, 19), (17, 18)], fill=gd_dk)
    d.line([(18, 15), (21, 15)], fill=gd_md)
    # Vertical spectral stole with glowing violet sigil
    d.rectangle([12, 17, 15, 26], fill=gl_dk)
    d.line([(13, 18), (13, 25)], fill=gl_hi)
    # Ghostly ethereal glow along floating tattered hem
    for hx, hy in [(6, 28), (12, 29), (18, 29), (21, 27)]:
        put_px(px, W, H, hx, hy, gl_md)

    # 3. Tall Pointed Dark-Violet Cowl / Hood & Piercing Glowing Eyes (x=6..21, y=3..16)
    d.polygon([(13, 3), (19, 8), (20, 15), (7, 15), (8, 8)], fill=hood_md)
    d.polygon([(13, 3), (15, 7), (10, 14), (7, 14), (8, 8)], fill=hood_hi)
    d.polygon([(14, 4), (19, 8), (20, 15), (16, 15)], fill=hood_dk)
    # Deep shadowed face void inside hood
    d.polygon([(13, 7), (18, 10), (17, 15), (10, 15), (9, 10)], fill=void_bk)
    # Twin piercing glowing pale-violet phantom eyes!
    d.line([(10, 11), (12, 12)], fill=gl_md, width=1)
    put_px(px, W, H, 11, 11, gl_wh)
    d.line([(16, 11), (14, 12)], fill=gl_md, width=1)
    put_px(px, W, H, 15, 11, gl_wh)

    # Spectral hand gripping halberd shaft
    d.rectangle([21, 16, 24, 19], fill=gl_hi)
    put_px(px, W, H, 22, 17, gl_wh)

    return add_outline(img)


# =============================================================================
# 7. enemy_mega.png (48x48) — M.E.G.A. Monolithic Eclipse-Gilded Automaton!
#    Clash P.E.K.K.A.-inspired colossal horned obsidian-and-violet samurai-golem
#    armor with glowing magenta eyes, spiked pauldrons & colossal crystal cleaver!
# =============================================================================

def make_enemy_mega() -> Image.Image:
    W, H = 48, 48
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    # Obsidian-steel, eclipse gold, and neon-magenta crystal palette
    ob_hi = rgba("7c78a6")
    ob_lt = rgba("504b75")
    ob_md = rgba("312d4d")
    ob_dk = rgba("1d1a30")
    ob_bk = rgba("120f21")

    gd_wh = rgba("fff6bd")
    gd_hi = rgba("f7c948")
    gd_md = rgba("bf8219")
    gd_dk = rgba("784a0b")

    mg_wh = rgba("ffffff")
    mg_pk = rgba("ff9ef2")
    mg_hi = rgba("ff45db")
    mg_md = rgba("b81ce8")
    mg_dk = rgba("630d8a")

    # 1. Colossal Crystal-Edged Buster Cleaver held massively on Right (x=34..46, y=3..41)!
    # Heavy obsidian blade core
    d.polygon([(36, 8), (43, 3), (45, 7), (43, 32), (37, 32)], fill=ob_md)
    d.polygon([(36, 8), (41, 4), (40, 31), (37, 31)], fill=ob_lt)
    # Blazing faceted magenta-violet crystal cutting edge along outer right side!
    d.polygon([(41, 4), (44, 3), (46, 8), (45, 31), (42, 31)], fill=mg_md)
    d.line([(43, 4), (45, 8), (44, 30)], fill=mg_pk, width=2)
    d.line([(44, 5), (45, 9), (44, 28)], fill=mg_wh, width=1)
    # Golden crossguard & heavy pommel
    d.rectangle([34, 31, 45, 34], fill=gd_hi)
    d.line([(34, 31), (44, 31)], fill=gd_wh)
    d.rectangle([38, 34, 41, 40], fill=ob_dk)
    d.rectangle([37, 40, 42, 42], fill=gd_md)
    put_px(px, W, H, 38, 40, gd_wh)

    # 2. Heavy Armored Samurai-Golem Legs & Greaves planted solidly (y=34..45)
    for lx0, lit in ((11, True), (24, False)):
        d.polygon([(lx0, 34), (lx0 + 8, 34), (lx0 + 9, 45), (lx0 - 1, 45)], fill=ob_md if lit else ob_dk)
        d.rectangle([lx0, 35, lx0 + 3, 44], fill=ob_lt if lit else ob_md)
        d.line([(lx0, 35), (lx0, 44)], fill=ob_hi if lit else ob_lt)
        # Golden knee guard & boot trim
        d.rectangle([lx0 + 1, 36, lx0 + 6, 38], fill=gd_hi if lit else gd_md)
        d.line([(lx0, 44), (lx0 + 8, 44)], fill=gd_md)

    # 3. Broad Armored Torso & Tiered Samurai Kusazuri Waist Plates (x=10..33, y=18..36)
    d.polygon([(10, 19), (33, 19), (31, 35), (12, 35)], fill=ob_md)
    # Lit left breastplate bevel vs shadowed right
    d.polygon([(11, 20), (21, 20), (21, 32), (13, 32)], fill=ob_lt)
    d.line([(12, 20), (19, 20)], fill=ob_hi)
    d.polygon([(22, 20), (32, 20), (30, 32), (22, 32)], fill=ob_dk)
    # Eclipse-gilded gold chest trim & heavy samurai belt
    d.line([(11, 20), (21, 25), (32, 20)], fill=gd_hi, width=2)
    d.rectangle([12, 31, 31, 34], fill=gd_md)
    d.rectangle([13, 31, 22, 32], fill=gd_hi)
    d.rectangle([19, 30, 24, 35], fill=gd_wh)  # central gold belt buckle
    d.rectangle([20, 31, 23, 34], fill=mg_hi)  # magenta gem in buckle

    # Glowing Neon-Magenta Arcane Reactor Core etched in chest center!
    d.polygon([(21, 22), (25, 26), (21, 30), (17, 26)], fill=ob_bk)
    d.polygon([(21, 23), (24, 26), (21, 29), (18, 26)], fill=mg_md)
    d.polygon([(21, 24), (23, 26), (21, 28), (19, 26)], fill=mg_pk)
    put_px(px, W, H, 21, 25, mg_wh)

    # 4. MASSIVE Spiked Obsidian-and-Gold Samurai Pauldrons & Gauntlets! (x=2..38, y=15..33)
    # Left colossal pauldron (lit)
    d.polygon([(4, 22), (9, 16), (16, 17), (15, 26), (5, 27)], fill=ob_lt)
    d.polygon([(5, 21), (9, 17), (14, 18), (13, 22), (6, 22)], fill=ob_hi)
    d.line([(5, 25), (14, 25)], fill=gd_hi, width=2)
    # Left heavy gauntlet clenched
    d.rounded_rectangle([4, 27, 11, 35], radius=2, fill=ob_md)
    d.rectangle([5, 28, 8, 33], fill=ob_lt)
    d.line([(5, 33), (10, 33)], fill=gd_md)
    # Upward magenta-crystal pauldron spikes on left shoulder!
    draw_crystal_spike(img, (5, 19), (10, 17), (3, 10), mg_wh, mg_pk, mg_hi, mg_dk)
    draw_crystal_spike(img, (9, 17), (13, 17), (9, 11), mg_wh, mg_pk, mg_md, mg_dk)

    # Right colossal pauldron (holding cleaver)
    d.polygon([(38, 22), (34, 16), (27, 17), (28, 26), (37, 27)], fill=ob_dk)
    d.polygon([(37, 21), (34, 17), (29, 18), (30, 22), (36, 22)], fill=ob_md)
    d.line([(29, 25), (37, 25)], fill=gd_md, width=2)
    # Right armored gauntlet gripping cleaver handle
    d.rounded_rectangle([32, 27, 39, 34], radius=2, fill=ob_dk)
    d.rectangle([33, 28, 37, 32], fill=ob_md)
    # Upward magenta-crystal pauldron spikes on right shoulder!
    draw_crystal_spike(img, (33, 17), (37, 19), (38, 10), mg_wh, mg_hi, mg_md, mg_dk)
    draw_crystal_spike(img, (30, 17), (34, 17), (32, 11), mg_pk, mg_hi, mg_md, mg_dk)

    # 5. Iconic P.E.K.K.A.-Inspired Horned Obsidian-Samurai Helm! (x=12..31, y=2..21)
    # Two MASSIVE broad curving glowing magenta-violet crystal horns jutting cleanly upward-outward!
    fill_tapered_curve(
        px, W, H,
        [(16, 11), (10, 8), (8, 3)],
        3.4, 0.5, mg_wh, mg_pk, mg_dk, col_tip=mg_wh,
    )
    fill_tapered_curve(
        px, W, H,
        [(27, 11), (33, 8), (35, 3)],
        3.4, 0.5, mg_pk, mg_hi, mg_dk, col_tip=mg_wh,
    )
    # Golden horn-base collars
    d.rectangle([13, 9, 17, 12], fill=gd_hi)
    d.rectangle([26, 9, 30, 12], fill=gd_md)

    # Heavy chunky kabuto / P.E.K.K.A. obsidian dome & face-mask
    d.polygon([(14, 9), (21, 6), (29, 9), (30, 18), (26, 21), (17, 21), (13, 18)], fill=ob_md)
    d.polygon([(15, 9), (21, 7), (22, 14), (14, 14)], fill=ob_hi)
    d.polygon([(22, 7), (28, 9), (29, 18), (22, 20)], fill=ob_dk)
    # Gilded samurai crest V-emblem on forehead!
    d.polygon([(21, 7), (24, 11), (21, 13), (18, 11)], fill=gd_hi)
    put_px(px, W, H, 21, 9, gd_wh)

    # Dark horizontal iron visor slit + PIERCING GLOWING MAGENTA EYES!
    d.rectangle([14, 13, 29, 18], fill=ob_bk)
    # Central iron mask nose-bar
    d.rectangle([20, 14, 22, 20], fill=ob_lt)
    # Left glowing neon-magenta eye
    d.polygon([(15, 14), (19, 15), (19, 17), (16, 17)], fill=mg_hi)
    put_px(px, W, H, 17, 15, mg_wh)
    put_px(px, W, H, 18, 16, mg_pk)
    # Right glowing neon-magenta eye
    d.polygon([(28, 14), (24, 15), (24, 17), (27, 17)], fill=mg_hi)
    put_px(px, W, H, 26, 15, mg_wh)
    put_px(px, W, H, 25, 16, mg_pk)
    # Gilded lower jaw-plate rivets
    d.line([(16, 19), (27, 19)], fill=gd_md, width=1)

    return add_outline(img)


# =============================================================================
# 8. echo_bren.png (32x32) — Corrupted Vanguard Echo of Bren (Dwarf Shield-Warden)!
# =============================================================================

def make_echo_bren() -> Image.Image:
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    # Spectral Vanguard Violet-Cyan Ghost Palette
    sp_wh = rgba("f5f0ff")
    sp_cy = rgba("9bf0ff")
    sp_hi = rgba("d6b3ff")
    sp_lt = rgba("a56eff")
    sp_md = rgba("6e35c9")
    sp_dk = rgba("3e1980")
    sp_sh = rgba("220c4d")

    # 1. Ghostly Raised Dwarf Warhammer clearly separated on Left (x=2..8, y=4..18)
    d.line([(5, 10), (5, 22)], fill=sp_md, width=2)
    d.line([(5, 10), (5, 21)], fill=sp_hi, width=1)
    # Chunky beveled spectral hammer head raised high
    d.rectangle([2, 5, 9, 10], fill=sp_lt)
    d.rectangle([2, 5, 6, 7], fill=sp_hi)
    put_px(px, W, H, 3, 6, sp_wh)
    d.line([(2, 10), (9, 10)], fill=sp_dk)
    put_px(px, W, H, 5, 4, sp_cy)  # top hammer spike

    # 2. Compact Broad-Shouldered Spectral Dwarf Body & Ethereal Wispy Base (x=8..23, y=14..29)
    d.polygon([
        (8, 15), (22, 15), (23, 25), (19, 29), (16, 26), (13, 29), (10, 26), (8, 28)
    ], fill=sp_dk)
    d.polygon([(9, 16), (15, 16), (15, 25), (9, 25)], fill=sp_md)
    # Heavy Dwarf Armored Pauldrons & left gauntlet gripping hammer haft
    d.rounded_rectangle([7, 14, 11, 19], radius=1, fill=sp_lt)
    d.line([(8, 14), (10, 14)], fill=sp_wh)
    d.rectangle([4, 17, 7, 20], fill=sp_hi)  # hand gripping haft
    d.rounded_rectangle([19, 14, 24, 19], radius=1, fill=sp_md)
    d.line([(20, 14), (23, 14)], fill=sp_hi)

    # 3. Stocky Dwarf Head, Ridged Helm-Brow & Thick Braided Spectral Beard! (x=9..21, y=5..24)
    d.rounded_rectangle([10, 5, 20, 13], radius=3, fill=sp_md)
    d.rectangle([11, 6, 17, 8], fill=sp_hi)
    d.rectangle([10, 8, 20, 10], fill=sp_dk)  # dwarf iron brow band
    put_px(px, W, H, 15, 9, sp_cy)  # brow rune
    # Shadowed spectral face + glowing cyan-white fierce eyes
    d.rectangle([11, 10, 19, 14], fill=sp_sh)
    put_px(px, W, H, 13, 11, sp_cy)
    put_px(px, W, H, 14, 11, sp_wh)
    put_px(px, W, H, 17, 11, sp_cy)
    put_px(px, W, H, 16, 11, sp_wh)
    # Iconic Thick Braided Dwarf Beard cascading down chest! (x=10..20, y=13..25)
    d.polygon([(10, 13), (20, 13), (19, 22), (17, 25), (15, 22), (13, 25), (11, 22)], fill=sp_lt)
    d.polygon([(11, 14), (15, 14), (14, 23), (12, 21)], fill=sp_hi)
    # Beard braid grooves & mustache highlight
    d.line([(13, 15), (13, 23)], fill=sp_dk)
    d.line([(17, 15), (17, 23)], fill=sp_dk)
    d.line([(11, 14), (19, 14)], fill=sp_wh)

    # 4. Heavy Spectral Dwarf Tower/Heater Shield held on Right/Front! (x=19..30, y=12..28)
    d.polygon([(19, 12), (29, 12), (29, 22), (24, 28), (19, 22)], fill=sp_md)
    d.polygon([(20, 13), (28, 13), (28, 21), (24, 26), (20, 21)], fill=sp_dk)
    d.line([(19, 12), (29, 12)], fill=sp_wh)
    d.line([(19, 12), (19, 22), (24, 28)], fill=sp_cy)
    d.line([(29, 12), (29, 22), (24, 28)], fill=sp_lt)
    # Central glowing Vanguard shield boss
    d.polygon([(24, 16), (26, 19), (24, 22), (22, 19)], fill=sp_cy)
    put_px(px, W, H, 24, 18, sp_wh)

    # Ethereal spectral wisps beneath
    for wx, wy in [(9, 29), (15, 29), (21, 28)]:
        put_px(px, W, H, wx, wy, sp_cy)

    return add_outline(img)


# =============================================================================
# 9. echo_mira.png (32x32) — Corrupted Vanguard Echo of Mira (Elf Mage)!
# =============================================================================

def make_echo_mira() -> Image.Image:
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    sp_wh = rgba("ffffff")
    sp_cy = rgba("7df9ff")
    sp_pk = rgba("ffa3f5")
    sp_hi = rgba("d6b3ff")
    sp_lt = rgba("9d63ff")
    sp_md = rgba("632ec4")
    sp_dk = rgba("371478")
    sp_sh = rgba("1e0945")

    # 1. Gnarled Arcane Staff topped with Blazing Cyan-Magenta Crystal on Left! (x=3..11, y=2..29)
    d.line([(7, 10), (7, 29)], fill=sp_md, width=2)
    d.line([(7, 10), (7, 28)], fill=sp_hi, width=1)
    # Gnarled cradle prongs holding crystal orb
    d.line([(4, 7), (7, 11), (10, 7)], fill=sp_lt, width=1)
    # Glowing cyan-magenta arcane crystal focus!
    d.polygon([(7, 2), (10, 6), (7, 10), (4, 6)], fill=sp_cy)
    d.polygon([(7, 3), (9, 6), (7, 9), (5, 6)], fill=sp_pk)
    put_px(px, W, H, 7, 5, sp_wh)
    put_px(px, W, H, 7, 6, sp_wh)
    # Little arcane sparkles orbiting crystal
    put_px(px, W, H, 3, 4, sp_cy)
    put_px(px, W, H, 11, 3, sp_pk)

    # 2. Flowing Spectral Mage Robes & Floating Ethereal Hem (x=10..27, y=14..29)
    d.polygon([
        (12, 15), (23, 15), (27, 27), (23, 29), (20, 26), (17, 29), (14, 26), (10, 28)
    ], fill=sp_dk)
    d.polygon([(12, 16), (18, 16), (16, 27), (11, 27)], fill=sp_md)
    # Mage shawl & glowing cyan-violet arcane trim
    d.polygon([(11, 15), (24, 15), (22, 19), (13, 19)], fill=sp_lt)
    d.line([(13, 19), (18, 21), (22, 19)], fill=sp_cy, width=1)
    d.line([(18, 21), (18, 27)], fill=sp_hi, width=1)
    # Left sleeve reaching out to grip staff
    d.line([(13, 17), (8, 18)], fill=sp_lt, width=3)
    put_px(px, W, H, 7, 18, sp_wh)
    # Right hand casting violet wisp
    d.line([(23, 17), (27, 19)], fill=sp_md, width=2)
    put_px(px, W, H, 28, 18, sp_cy)
    put_px(px, W, H, 29, 17, sp_wh)

    # 3. Graceful Hooded Elf Silhouette + Iconic Pointed Elf Ears! (x=10..26, y=4..16)
    # Pointed spectral mage hood
    d.polygon([(18, 4), (24, 9), (24, 15), (12, 15), (12, 9)], fill=sp_md)
    d.polygon([(18, 4), (19, 8), (14, 14), (12, 14), (12, 9)], fill=sp_lt)
    d.line([(17, 5), (13, 9)], fill=sp_hi)
    # Shadowed ghostly face inside hood + pale spectral hair locks framing cheeks!
    d.polygon([(18, 7), (22, 10), (21, 15), (15, 15), (14, 10)], fill=sp_sh)
    # Blonde-turned-pale-lavender elf hair locks inside hood rim
    d.line([(14, 9), (14, 14)], fill=sp_hi, width=1)
    d.line([(22, 9), (22, 14)], fill=sp_lt, width=1)
    d.line([(15, 8), (20, 8)], fill=sp_wh, width=1)
    # Unmistakable Glowing Pointed ELF EARS poking neatly out from both sides of the hood!
    d.polygon([(13, 11), (9, 10), (13, 13)], fill=sp_hi)
    put_px(px, W, H, 9, 10, sp_wh)
    d.polygon([(23, 11), (27, 10), (23, 13)], fill=sp_hi)
    put_px(px, W, H, 27, 10, sp_wh)

    # Piercing Glowing Cyan-Magenta Eyes!
    put_px(px, W, H, 16, 11, sp_cy)
    put_px(px, W, H, 16, 12, sp_wh)
    put_px(px, W, H, 20, 11, sp_cy)
    put_px(px, W, H, 20, 12, sp_wh)

    # Floating spectral motes beneath hem
    for wx, wy in [(12, 29), (17, 30), (23, 29)]:
        put_px(px, W, H, wx, wy, sp_cy)

    return add_outline(img)


# =============================================================================
# 10. echo_veyra.png (32x32) — Corrupted Vanguard Echo of Captain Veyra!
#     Spectral violet rogue/captain with twin curved blades & crimson-violet ribbon!
# =============================================================================

def make_echo_veyra() -> Image.Image:
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    sp_wh = rgba("ffffff")
    sp_hi = rgba("dcbaff")
    sp_lt = rgba("9b5eff")
    sp_md = rgba("5b27b5")
    sp_dk = rgba("2e1166")
    sp_sh = rgba("170838")

    # Iconic Crimson-Violet Ribbon palette (callback to Lore Trace #1!)
    rb_hi = rgba("ff70a6")
    rb_lt = rgba("e63973")
    rb_dk = rgba("8f1847")

    # 1. Iconic Fluttering Crimson-Violet Captain's Ribbon streaming gracefully upper-right!
    d.polygon([(19, 11), (25, 6), (30, 6), (29, 9), (24, 9), (20, 13)], fill=rb_lt)
    d.line([(20, 11), (25, 6), (29, 6)], fill=rb_hi, width=1)
    d.polygon([(21, 12), (27, 11), (29, 13), (23, 14)], fill=rb_dk)
    d.line([(22, 12), (27, 12)], fill=rb_lt, width=1)

    # 2. Agile Spectral Rogue Body & Billowing Split Cloak (x=9..23, y=13..29)
    d.polygon([
        (10, 14), (22, 14), (23, 25), (20, 29), (16, 25), (12, 29), (9, 25)
    ], fill=sp_dk)
    d.polygon([(10, 15), (16, 15), (14, 26), (9, 25)], fill=sp_md)
    # Crossed rogue chest straps & crimson-violet collar ribbon knot
    d.line([(11, 15), (20, 23)], fill=sp_lt, width=1)
    d.line([(21, 15), (12, 23)], fill=sp_lt, width=1)
    d.rectangle([14, 14, 19, 16], fill=rb_lt)
    put_px(px, W, H, 16, 14, rb_hi)

    # 3. Sleek Hooded & Face-Masked Rogue Captain Head! (x=9..23, y=4..15)
    d.polygon([(16, 4), (22, 8), (22, 14), (10, 14), (10, 8)], fill=sp_md)
    d.polygon([(16, 4), (17, 7), (12, 13), (10, 13), (10, 8)], fill=sp_lt)
    d.line([(15, 5), (11, 8)], fill=sp_hi)
    # Deep shadowed eye slit + high face-mask covering nose/mouth!
    d.rectangle([12, 8, 20, 11], fill=sp_sh)
    d.polygon([(12, 11), (20, 11), (19, 14), (13, 14)], fill=sp_dk)
    d.line([(13, 11), (19, 11)], fill=sp_lt)
    # Fierce Glowing Crimson-Violet Eyes peering over mask!
    d.line([(13, 9), (15, 10)], fill=rb_lt, width=1)
    put_px(px, W, H, 14, 9, sp_wh)
    d.line([(19, 9), (17, 10)], fill=rb_lt, width=1)
    put_px(px, W, H, 18, 9, sp_wh)

    # 4. Twin Curved Gleaming Spectral Blades held wide and sweeping UP-OUTWARD in BOTH hands!
    # Left curved dagger sweeping up-left
    fill_tapered_curve(
        px, W, H,
        [(10, 20), (6, 20), (3, 16), (2, 11)],
        1.6, 0.3, sp_wh, sp_hi, sp_lt, col_tip=sp_wh,
    )
    put_px(px, W, H, 10, 20, rb_hi)  # crimson hilt wrap
    # Right curved dagger sweeping up-right (clearly separated beneath ribbon!)
    fill_tapered_curve(
        px, W, H,
        [(22, 21), (26, 22), (29, 19), (30, 15)],
        1.6, 0.3, sp_wh, sp_hi, sp_lt, col_tip=sp_wh,
    )
    put_px(px, W, H, 22, 21, rb_hi)  # crimson hilt wrap

    # Ethereal motes at ghostly base
    for wx, wy in [(12, 29), (20, 29), (16, 27)]:
        put_px(px, W, H, wx, wy, rb_hi if wx == 16 else sp_hi)

    return add_outline(img)


# =============================================================================
# 11. flag_cleared.png (32x32) — Distinct Silver-Cyan Stone-Pin Marker Flag!
#     Immediately distinguishable from red hazard flag.png in BOTH color & shape:
#     silver-cyan hexagonal stone pin, cyan diamond crystal finial, crisp
#     silver-trimmed ice-cyan triangular pennant with a bright white checkmark!
# =============================================================================

def make_flag_cleared() -> Image.Image:
    W, H = 32, 32
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    sl_wh = rgba("ffffff")
    sl_hi = rgba("dcebfa")
    sl_md = rgba("98b0c9")
    sl_dk = rgba("546982")

    cy_wh = rgba("e0ffff")
    cy_hi = rgba("7df9ff")
    cy_lt = rgba("2ccce8")
    cy_md = rgba("148fb3")
    cy_dk = rgba("0b5878")

    # 1. Clean Beveled Hexagonal Silver-Stone Pin Socket at Base (y=24..29)
    d.polygon([(8, 28), (10, 24), (18, 24), (20, 28), (18, 29), (10, 29)], fill=sl_md)
    d.polygon([(10, 24), (18, 24), (19, 26), (9, 26)], fill=sl_hi)
    d.line([(10, 24), (17, 24)], fill=sl_wh)
    d.line([(9, 28), (19, 28)], fill=sl_dk)
    # Subtle cyan survey-ring etched on stone base
    d.line([(11, 26), (17, 26)], fill=cy_hi)

    # 2. Polished Silver Surveyor Pin Shaft (x=12..14, y=7..25)
    d.rectangle([12, 7, 14, 25], fill=sl_md)
    d.line([(12, 7), (12, 25)], fill=sl_wh)
    d.line([(13, 7), (13, 25)], fill=sl_hi)

    # 3. Crisp Faceted Cyan Crystal Diamond Finial at Top (y=2..8) — distinct from gold box finial!
    d.polygon([(13, 2), (16, 5), (13, 8), (10, 5)], fill=cy_lt)
    d.polygon([(13, 2), (13, 7), (11, 5)], fill=cy_hi)
    put_px(px, W, H, 13, 3, sl_wh)
    put_px(px, W, H, 12, 4, cy_wh)

    # 4. Crisp Silver-Trimmed Ice-Cyan Triangular Marker Pennant (x=15..28, y=7..19)
    # Distinct crisp right-pointing triangle (NOT a crimson swallowtail!)
    d.polygon([(15, 7), (28, 13), (15, 19)], fill=cy_md)
    d.polygon([(15, 8), (26, 13), (15, 13)], fill=cy_lt)
    # Silver metallic border trim framing top & bottom pennant edges
    d.line([(15, 7), (28, 13)], fill=sl_wh, width=1)
    d.line([(15, 19), (28, 13)], fill=sl_md, width=1)
    d.line([(15, 8), (15, 18)], fill=sl_hi, width=1)

    # 5. Bold Bright White Checkmark Emblem right on the cyan pennant (instant "CLEARED" read!)
    d.line([(17, 13), (19, 15)], fill=cy_dk, width=2)
    d.line([(19, 15), (23, 11)], fill=cy_dk, width=2)
    # Crisp bright white check over subtle shadow
    for cx0, cy0 in [(17, 13), (18, 14), (19, 15), (20, 14), (21, 13), (22, 12), (23, 11)]:
        put_px(px, W, H, cx0, cy0, sl_wh)
        put_px(px, W, H, cx0, cy0 - 1, cy_wh if cx0 >= 20 else sl_wh)

    return add_outline(img)


# =============================================================================
# 12. enemy_mini_mega.png (36x36) — Proto-M.E.G.A. Scout Automaton!
#     Compact mini-P.E.K.K.A.-style horned obsidian-and-gold samurai scout
#     with glowing magenta visor eyes, reactor core & mini crystal cleaver!
# =============================================================================

def make_enemy_mini_mega() -> Image.Image:
    W, H = 36, 36
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    d = ImageDraw.Draw(img)

    # Obsidian-steel, eclipse gold, and neon-magenta crystal palette
    ob_hi = rgba("7c78a6")
    ob_lt = rgba("504b75")
    ob_md = rgba("312d4d")
    ob_dk = rgba("1d1a30")
    ob_bk = rgba("120f21")

    gd_wh = rgba("fff6bd")
    gd_hi = rgba("f7c948")
    gd_md = rgba("bf8219")
    gd_dk = rgba("784a0b")

    mg_wh = rgba("ffffff")
    mg_pk = rgba("ff9ef2")
    mg_hi = rgba("ff45db")
    mg_md = rgba("b81ce8")
    mg_dk = rgba("630d8a")

    # 1. Mini Crystal-Edged Cleaver held upright on Right (x=25..34, y=5..31)
    d.polygon([(27, 9), (32, 5), (34, 8), (32, 24), (27, 24)], fill=ob_md)
    d.polygon([(27, 9), (30, 6), (30, 23), (27, 23)], fill=ob_lt)
    # Blazing faceted magenta crystal cutting edge along outer right edge
    d.polygon([(30, 6), (33, 5), (34, 9), (33, 23), (31, 23)], fill=mg_md)
    d.line([(32, 6), (33, 9), (32, 22)], fill=mg_pk, width=1)
    put_px(px, W, H, 32, 7, mg_wh)
    put_px(px, W, H, 33, 10, mg_wh)
    put_px(px, W, H, 32, 14, mg_wh)
    # Golden crossguard & stubby pommel
    d.rectangle([25, 23, 33, 25], fill=gd_hi)
    d.line([(25, 23), (32, 23)], fill=gd_wh)
    d.rectangle([28, 25, 30, 30], fill=ob_dk)
    d.rectangle([27, 30, 31, 31], fill=gd_md)
    put_px(px, W, H, 28, 30, gd_wh)

    # 2. Stubby Armored Samurai Greaves planted solidly (y=26..33)
    for lx0, lit in ((9, True), (18, False)):
        d.polygon([(lx0, 26), (lx0 + 5, 26), (lx0 + 6, 33), (lx0 - 1, 33)], fill=ob_md if lit else ob_dk)
        d.rectangle([lx0, 27, lx0 + 2, 32], fill=ob_lt if lit else ob_md)
        d.line([(lx0, 27), (lx0, 32)], fill=ob_hi if lit else ob_lt)
        # Golden knee trim
        d.rectangle([lx0 + 1, 28, lx0 + 4, 29], fill=gd_hi if lit else gd_md)
        d.line([(lx0, 32), (lx0 + 5, 32)], fill=gd_md)

    # 3. Compact Armored Torso & Gold Samurai Belt (x=8..24, y=16..27)
    d.polygon([(8, 17), (24, 17), (23, 27), (9, 27)], fill=ob_md)
    d.polygon([(9, 17), (16, 17), (16, 25), (10, 25)], fill=ob_lt)
    d.line([(10, 17), (15, 17)], fill=ob_hi)
    d.polygon([(16, 17), (23, 17), (22, 25), (16, 25)], fill=ob_dk)
    # Gold chest V-trim & belt
    d.line([(9, 18), (16, 21), (23, 18)], fill=gd_hi, width=1)
    d.rectangle([9, 24, 23, 26], fill=gd_md)
    d.rectangle([10, 24, 16, 25], fill=gd_hi)
    d.rectangle([14, 23, 18, 27], fill=gd_wh)
    d.rectangle([15, 24, 17, 26], fill=mg_hi)

    # Compact Glowing Magenta Core in chest center
    d.polygon([(16, 19), (19, 21), (16, 23), (13, 21)], fill=ob_bk)
    d.polygon([(16, 20), (18, 21), (16, 22), (14, 21)], fill=mg_pk)
    put_px(px, W, H, 16, 21, mg_wh)

    # 4. Compact Spiked Obsidian-and-Gold Pauldrons & Gauntlets (x=3..29, y=14..26)
    # Left pauldron (lit) + single crystal spike
    d.polygon([(4, 19), (7, 15), (12, 16), (11, 22), (4, 22)], fill=ob_lt)
    d.line([(5, 18), (11, 17)], fill=ob_hi)
    d.line([(5, 21), (11, 21)], fill=gd_hi)
    d.rounded_rectangle([4, 22, 9, 27], radius=1, fill=ob_md)
    d.rectangle([5, 23, 7, 26], fill=ob_lt)
    draw_crystal_spike(img, (5, 16), (9, 15), (3, 10), mg_wh, mg_pk, mg_hi, mg_dk)

    # Right pauldron + gauntlet gripping cleaver
    d.polygon([(28, 19), (25, 15), (20, 16), (21, 22), (28, 22)], fill=ob_dk)
    d.line([(21, 21), (27, 21)], fill=gd_md)
    d.rounded_rectangle([23, 22, 29, 26], radius=1, fill=ob_dk)
    d.rectangle([24, 23, 27, 25], fill=ob_md)
    draw_crystal_spike(img, (23, 15), (27, 16), (28, 10), mg_wh, mg_hi, mg_md, mg_dk)

    # 5. Oversized Compact Mini-P.E.K.K.A. Horned Obsidian Kabuto Helm! (x=9..23, y=2..18)
    # Twin stubby upward-curving magenta crystal horns
    fill_tapered_curve(
        px, W, H,
        [(12, 9), (8, 7), (7, 3)],
        2.4, 0.4, mg_wh, mg_pk, mg_dk, col_tip=mg_wh,
    )
    fill_tapered_curve(
        px, W, H,
        [(20, 9), (24, 7), (25, 3)],
        2.4, 0.4, mg_pk, mg_hi, mg_dk, col_tip=mg_wh,
    )
    # Gold horn-base collars
    d.rectangle([10, 8, 13, 10], fill=gd_hi)
    d.rectangle([19, 8, 22, 10], fill=gd_md)

    # Chunky obsidian kabuto dome & mask
    d.polygon([(10, 8), (16, 5), (22, 8), (23, 15), (20, 18), (12, 18), (9, 15)], fill=ob_md)
    d.polygon([(11, 8), (16, 6), (16, 12), (10, 12)], fill=ob_hi)
    d.polygon([(17, 6), (21, 8), (22, 15), (17, 17)], fill=ob_dk)
    # Gilded forehead crest diamond
    d.polygon([(16, 6), (18, 9), (16, 11), (14, 9)], fill=gd_hi)
    put_px(px, W, H, 16, 8, gd_wh)

    # Dark horizontal visor slit + PIERCING GLOWING MAGENTA EYES!
    d.rectangle([10, 11, 22, 15], fill=ob_bk)
    # Central iron nose bar
    d.rectangle([15, 12, 17, 17], fill=ob_lt)
    # Left glowing neon-magenta eye
    d.polygon([(11, 12), (14, 13), (14, 14), (11, 14)], fill=mg_hi)
    put_px(px, W, H, 12, 13, mg_wh)
    put_px(px, W, H, 13, 13, mg_pk)
    # Right glowing neon-magenta eye
    d.polygon([(21, 12), (18, 13), (18, 14), (21, 14)], fill=mg_hi)
    put_px(px, W, H, 20, 13, mg_wh)
    put_px(px, W, H, 19, 13, mg_pk)
    # Lower jaw gold trim
    d.line([(12, 16), (20, 16)], fill=gd_md, width=1)

    return add_outline(img)


def main() -> None:
    import sys

    only_filter = None
    if "--only" in sys.argv:
        idx = sys.argv.index("--only")
        if idx + 1 < len(sys.argv):
            only_filter = sys.argv[idx + 1].strip().lower()

    generators = [
        ("boss_vaelkor.png", make_boss_vaelkor),
        ("boss_anchor.png", make_boss_anchor),
        ("boss_kragmora.png", make_boss_kragmora),
        ("enemy_shardling.png", make_enemy_shardling),
        ("boss_sovereign.png", make_boss_sovereign),
        ("enemy_marshal.png", make_enemy_marshal),
        ("enemy_mega.png", make_enemy_mega),
        ("enemy_mini_mega.png", make_enemy_mini_mega),
        ("echo_bren.png", make_echo_bren),
        ("echo_mira.png", make_echo_mira),
        ("echo_veyra.png", make_echo_veyra),
        ("flag_cleared.png", make_flag_cleared),
    ]
    for fname, fn in generators:
        if only_filter is not None and only_filter not in fname.lower():
            continue
        img = fn()
        out_path = os.path.join(SPRITE_DIR, fname)
        img.save(out_path)
        print(f"Saved {out_path} ({img.size[0]}x{img.size[1]})")


if __name__ == "__main__":
    main()
