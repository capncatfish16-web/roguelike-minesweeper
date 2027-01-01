#!/usr/bin/env python3
"""Generate detailed gothic pixel-art 2D articulated puppet rigs for IntroCutscene.
Every part is drawn with crisp pixel-art shading, rim highlights, and transparent
backgrounds so IntroCutscene can animate limbs, capes, wings, jaws, crowns,
and weapons smoothly at 60 FPS with TEXTURE_FILTER_NEAREST."""

import math
import os
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "cutscene_rig")
os.makedirs(OUT_DIR, exist_ok=True)


def new_img(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def px(img, x, y, col):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((int(x), int(y)), col)


def outline_sprite(img, col=(14, 10, 22, 255)):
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


def make_knight_body():
    img = new_img(44, 60)
    d = ImageDraw.Draw(img)
    # Boots & legs (dark iron greaves + steel highlight)
    d.rectangle([15, 44, 20, 56], fill=(58, 64, 82, 255))
    d.rectangle([23, 44, 28, 56], fill=(50, 55, 72, 255))
    d.rectangle([16, 45, 18, 54], fill=(120, 132, 160, 255))
    d.rectangle([24, 45, 26, 54], fill=(102, 114, 142, 255))
    # Knee guards (gold)
    d.rectangle([15, 47, 20, 49], fill=(230, 182, 72, 255))
    d.rectangle([23, 47, 28, 49], fill=(210, 162, 60, 255))
    # Tabard & leather belt
    d.polygon([(14, 34), (29, 34), (30, 46), (13, 46)], fill=(138, 34, 48, 255))
    d.rectangle([20, 35, 23, 45], fill=(240, 198, 84, 255))
    d.rectangle([13, 33, 30, 36], fill=(92, 54, 34, 255))
    d.rectangle([20, 33, 23, 36], fill=(245, 205, 88, 255))
    # Breastplate (layered gothic steel)
    d.polygon([(13, 20), (30, 20), (28, 33), (15, 33)], fill=(130, 142, 172, 255))
    d.polygon([(14, 21), (22, 21), (21, 32), (16, 32)], fill=(176, 190, 220, 255))
    d.line([(22, 21), (22, 32)], fill=(86, 96, 122, 255))
    # Pauldrons (layered steel + gold rim)
    d.ellipse([8, 18, 18, 28], fill=(148, 160, 192, 255))
    d.arc([8, 18, 18, 28], 180, 360, fill=(240, 198, 84, 255))
    d.ellipse([25, 18, 35, 28], fill=(118, 130, 162, 255))
    d.arc([25, 18, 35, 28], 180, 360, fill=(220, 176, 70, 255))
    # Helmet (great visored sallet + crimson plume)
    d.polygon([(14, 10), (19, 3), (27, 4), (30, 10), (28, 19), (15, 19)], fill=(145, 158, 188, 255))
    d.polygon([(15, 10), (20, 5), (23, 5), (22, 18), (16, 18)], fill=(192, 206, 232, 255))
    # Visor slit + glowing eye glint
    d.rectangle([18, 12, 28, 14], fill=(18, 16, 28, 255))
    d.rectangle([22, 12, 25, 13], fill=(248, 215, 110, 255))
    # Crimson helmet plume flowing left
    d.polygon([(18, 4), (10, 2), (5, 7), (9, 10), (16, 7)], fill=(212, 48, 62, 255))
    d.line([(17, 5), (8, 5)], fill=(255, 110, 105, 255))
    return outline_sprite(img)


def make_knight_cape():
    img = new_img(36, 48)
    d = ImageDraw.Draw(img)
    d.polygon([(26, 4), (30, 6), (22, 42), (6, 44), (4, 34), (15, 14)], fill=(158, 32, 48, 255))
    d.polygon([(26, 5), (18, 17), (10, 38), (6, 36), (16, 14)], fill=(208, 54, 68, 255))
    d.line([(7, 43), (21, 41)], fill=(240, 192, 74, 255))
    return outline_sprite(img)


def make_knight_sword():
    # Pivot near bottom-left hilt (x=10, y=54) pointing up-right
    img = new_img(54, 64)
    d = ImageDraw.Draw(img)
    # Gauntlet gripping hilt
    d.ellipse([6, 48, 15, 57], fill=(154, 168, 198, 255))
    # Pommel & leather grip
    d.ellipse([3, 55, 9, 61], fill=(245, 200, 74, 255))
    d.line([(7, 56), (14, 48)], fill=(96, 52, 34, 255), width=3)
    # Crossguard (ornate gold)
    d.line([(10, 41), (22, 51)], fill=(245, 202, 78, 255), width=4)
    d.line([(11, 42), (21, 50)], fill=(255, 236, 150, 255), width=1)
    # Broad greatsword blade
    d.polygon([(15, 44), (19, 47), (49, 8), (50, 4), (44, 6)], fill=(195, 210, 238, 255))
    d.polygon([(16, 44), (49, 5), (45, 6), (15, 43)], fill=(242, 248, 255, 255))
    # Golden fuller rune line
    d.line([(19, 43), (42, 14)], fill=(248, 206, 86, 255), width=1)
    return outline_sprite(img)


def make_mage_mira():
    img = new_img(48, 62)
    d = ImageDraw.Draw(img)
    # Indigo robe flowing down
    d.polygon([(15, 24), (29, 24), (34, 57), (10, 57)], fill=(48, 52, 114, 255))
    d.polygon([(18, 24), (26, 24), (28, 56), (16, 56)], fill=(68, 76, 152, 255))
    d.line([(11, 55), (33, 55)], fill=(245, 200, 76, 255), width=2)
    d.line([(22, 25), (22, 55)], fill=(245, 200, 76, 255), width=1)
    # Face & hood/hair
    d.ellipse([17, 13, 27, 23], fill=(238, 198, 168, 255))
    d.rectangle([23, 17, 25, 19], fill=(32, 26, 48, 255))
    # Pointed wizard hat with gold band
    d.polygon([(8, 15), (34, 15), (28, 12), (20, 1), (13, 12)], fill=(56, 62, 132, 255))
    d.polygon([(14, 12), (20, 2), (22, 12)], fill=(84, 94, 178, 255))
    d.line([(13, 13), (29, 13)], fill=(245, 200, 78, 255), width=2)
    # Staff in right hand with glowing cyan-gold orb
    d.line([(36, 12), (35, 57)], fill=(124, 82, 48, 255), width=3)
    d.ellipse([30, 4, 42, 16], fill=(120, 236, 255, 255))
    d.ellipse([33, 7, 39, 13], fill=(242, 254, 255, 255))
    return outline_sprite(img)


def make_bren_shield():
    img = new_img(52, 60)
    d = ImageDraw.Draw(img)
    # Heavy boots + dark cloak
    d.rectangle([14, 44, 20, 56], fill=(64, 52, 46, 255))
    d.rectangle([23, 44, 29, 56], fill=(54, 44, 38, 255))
    d.polygon([(10, 20), (26, 20), (24, 48), (6, 48)], fill=(116, 74, 40, 255))
    # Torso plate
    d.rectangle([13, 21, 29, 43], fill=(142, 96, 56, 255))
    d.rectangle([14, 22, 22, 42], fill=(176, 124, 72, 255))
    # Helmet + thick beard
    d.ellipse([15, 7, 29, 21], fill=(166, 152, 138, 255))
    d.polygon([(16, 16), (28, 16), (25, 26), (18, 26)], fill=(162, 86, 40, 255))
    d.rectangle([16, 12, 28, 14], fill=(28, 22, 34, 255))
    # Huge Kite Tower Shield on front!
    d.polygon([(27, 17), (45, 19), (44, 40), (36, 50), (27, 41)], fill=(130, 142, 170, 255))
    d.polygon([(29, 19), (43, 21), (42, 38), (36, 47), (29, 39)], fill=(72, 84, 118, 255))
    d.line([(36, 20), (36, 46)], fill=(245, 200, 76, 255), width=2)
    d.line([(29, 30), (43, 30)], fill=(245, 200, 76, 255), width=2)
    return outline_sprite(img)


def make_veyra_rogue():
    img = new_img(48, 58)
    d = ImageDraw.Draw(img)
    # Flowing crimson scarf/cloak behind
    d.polygon([(24, 18), (42, 24), (44, 38), (30, 44), (22, 34)], fill=(176, 36, 54, 255))
    d.polygon([(25, 19), (39, 25), (38, 33), (26, 28)], fill=(224, 62, 74, 255))
    # Legs & agile boots
    d.rectangle([15, 42, 20, 54], fill=(42, 48, 44, 255))
    d.rectangle([23, 42, 28, 54], fill=(34, 40, 36, 255))
    # Forest-green ranger coat + belt
    d.polygon([(13, 21), (28, 21), (29, 43), (12, 43)], fill=(54, 96, 72, 255))
    d.polygon([(14, 22), (21, 22), (20, 42), (14, 42)], fill=(78, 132, 98, 255))
    d.rectangle([12, 33, 29, 36], fill=(92, 54, 34, 255))
    # Hooded head facing left (to flank Wyrm!)
    d.ellipse([15, 9, 27, 21], fill=(232, 192, 160, 255))
    d.polygon([(14, 11), (21, 5), (29, 10), (28, 20), (22, 18), (22, 11)], fill=(154, 32, 48, 255))
    d.rectangle([16, 14, 18, 16], fill=(28, 20, 34, 255))
    # Gleaming twin daggers pointing left
    d.polygon([(14, 27), (2, 22), (4, 26), (14, 30)], fill=(224, 238, 255, 255))
    d.line([(13, 28), (15, 32)], fill=(245, 200, 76, 255), width=2)
    return outline_sprite(img)


def make_wyrm_body():
    img = new_img(150, 105)
    d = ImageDraw.Draw(img)
    # Massive coiled obsidian-violet serpent/dragon torso
    d.ellipse([26, 24, 128, 96], fill=(48, 36, 68, 255))
    d.ellipse([14, 36, 92, 98], fill=(62, 48, 86, 255))
    # Armored pale-lavender belly scales
    for i in range(6):
        bx = 26 + i * 13
        by = 68 + int(math.sin(i * 0.7) * 6)
        d.ellipse([bx, by, bx + 20, by + 22], fill=(96, 82, 124, 255))
        d.arc([bx, by, bx + 20, by + 22], 180, 360, fill=(140, 122, 174, 255))
    # Glowing amethyst crystal dorsal spines along the back!
    spines = [(32, 36, 18), (48, 24, 24), (68, 16, 28), (88, 18, 24), (108, 28, 20)]
    for sx, sy, sh in spines:
        d.polygon([(sx - 7, sy + 16), (sx, sy - sh + 12), (sx + 7, sy + 16)], fill=(176, 82, 255, 255))
        d.polygon([(sx - 3, sy + 14), (sx, sy - sh + 14), (sx + 2, sy + 14)], fill=(242, 188, 255, 255))
    # Foreclaw planted on dungeon floor
    d.polygon([(24, 78), (12, 96), (22, 98), (34, 88)], fill=(76, 62, 102, 255))
    d.polygon([(12, 95), (6, 98), (14, 99)], fill=(212, 186, 255, 255))
    return outline_sprite(img)


def make_wyrm_wing():
    img = new_img(110, 96)
    d = ImageDraw.Draw(img)
    # Tattered translucent obsidian-violet bat/dragon wing
    d.polygon(
        [(10, 82), (24, 16), (62, 8), (102, 24), (92, 56), (74, 48), (64, 72), (46, 62), (34, 84)],
        fill=(68, 44, 102, 225),
    )
    # Inner magenta membrane glow
    d.polygon([(22, 74), (30, 26), (58, 20), (88, 32), (80, 50), (50, 58)], fill=(104, 62, 154, 195))
    # Bony wing struts
    d.line([(10, 82), (24, 16), (62, 8), (102, 24)], fill=(138, 120, 168, 255), width=4)
    d.line([(24, 16), (64, 72)], fill=(122, 104, 152, 255), width=3)
    d.line([(24, 16), (92, 56)], fill=(122, 104, 152, 255), width=3)
    # Crystal claw at wing joint
    d.polygon([(21, 16), (17, 4), (28, 14)], fill=(220, 134, 255, 255))
    return outline_sprite(img)


def make_wyrm_head():
    # Facing left, neck pivot at right (x=76, y=42)
    img = new_img(88, 66)
    d = ImageDraw.Draw(img)
    # Muscular neck
    d.polygon([(46, 22), (82, 24), (82, 52), (44, 48)], fill=(64, 50, 90, 255))
    # Upper skull & snout
    d.polygon([(6, 28), (24, 16), (58, 16), (62, 34), (10, 36)], fill=(82, 66, 114, 255))
    d.polygon([(12, 26), (26, 18), (52, 18), (48, 28)], fill=(116, 98, 154, 255))
    # Roaring lower jaw + fangs
    d.polygon([(12, 44), (54, 38), (56, 50), (18, 52)], fill=(60, 46, 84, 255))
    # Glowing violet breath inside mouth!
    d.polygon([(16, 36), (50, 34), (48, 42), (18, 44)], fill=(196, 82, 255, 255))
    for fx in (16, 24, 32, 40):
        d.polygon([(fx, 35), (fx + 3, 41), (fx + 5, 35)], fill=(246, 242, 255, 255))
    # Huge sweeping Amethyst Horns!
    d.polygon([(42, 18), (62, 2), (76, 4), (54, 22)], fill=(182, 84, 255, 255))
    d.polygon([(46, 17), (64, 4), (69, 5), (52, 19)], fill=(242, 194, 255, 255))
    d.polygon([(28, 17), (40, 6), (48, 10), (36, 20)], fill=(166, 72, 240, 255))
    # Fierce glowing magenta-white eye
    d.ellipse([26, 22, 37, 30], fill=(255, 92, 204, 255))
    d.ellipse([29, 24, 34, 28], fill=(255, 240, 255, 255))
    return outline_sprite(img)


def make_sovereign_body():
    img = new_img(110, 140)
    d = ImageDraw.Draw(img)
    # Towering ragged eldritch cloak silhouette
    d.polygon([
        (55, 16), (76, 24), (92, 62), (102, 124),
        (84, 114), (74, 134), (60, 118), (50, 136),
        (36, 118), (22, 132), (10, 116), (20, 62), (34, 24)
    ], fill=(16, 10, 28, 255))
    # Inner mantle folds + violet arcane rim light
    d.polygon([(55, 22), (70, 32), (82, 92), (68, 112), (55, 98), (42, 112), (28, 92), (40, 32)], fill=(28, 16, 48, 255))
    d.polygon([(55, 24), (63, 38), (68, 86), (55, 96), (42, 86), (47, 38)], fill=(42, 22, 74, 255))
    # Glowing violet rune trim down center
    for ry in range(44, 92, 10):
        d.polygon([(55, ry), (60, ry + 4), (55, ry + 8), (50, ry + 4)], fill=(196, 124, 255, 255))
    # Deep shadow hood
    d.ellipse([36, 12, 74, 48], fill=(10, 6, 18, 255))
    d.arc([35, 11, 75, 49], 190, 350, fill=(184, 116, 255, 255), width=2)
    # Piercing twin pale-violet eyes staring out of the void!
    d.polygon([(44, 29), (52, 31), (49, 34), (43, 32)], fill=(246, 220, 255, 255))
    d.polygon([(66, 29), (58, 31), (61, 34), (67, 32)], fill=(246, 220, 255, 255))
    return outline_sprite(img, col=(142, 78, 224, 255))


def make_sovereign_crown():
    img = new_img(76, 36)
    d = ImageDraw.Draw(img)
    # Jagged floating obsidian eclipse crown
    d.polygon([
        (10, 30), (14, 14), (24, 22), (38, 4), (52, 22), (62, 14), (66, 30),
        (54, 26), (38, 28), (22, 26)
    ], fill=(28, 16, 48, 255))
    # Glowing eclipse diamond in center spire
    d.polygon([(38, 10), (43, 18), (38, 24), (33, 18)], fill=(232, 178, 255, 255))
    d.point((38, 17), fill=(255, 255, 255, 255))
    return outline_sprite(img, col=(198, 134, 255, 255))


def make_sovereign_hand():
    img = new_img(44, 44)
    d = ImageDraw.Draw(img)
    # Reaching skeletal obsidian gauntlet + 4 clawed fingers
    d.polygon([(14, 20), (30, 18), (32, 34), (16, 34)], fill=(34, 22, 58, 255))
    for fx, tip_y in [(12, 6), (19, 3), (26, 4), (33, 9)]:
        d.line([(fx + 3, 22), (fx, tip_y)], fill=(198, 142, 255, 255), width=2)
    d.ellipse([18, 22, 27, 30], fill=(224, 164, 255, 255))
    return outline_sprite(img, col=(128, 72, 210, 255))


def make_crypt_lantern():
    img = new_img(36, 48)
    d = ImageDraw.Draw(img)
    # Wrought-iron lantern frame
    d.arc([10, 4, 26, 16], 180, 360, fill=(136, 144, 168, 255), width=2)
    d.polygon([(8, 14), (28, 14), (24, 10), (12, 10)], fill=(74, 80, 102, 255))
    d.rectangle([10, 15, 26, 38], fill=(246, 176, 56, 255))
    d.rectangle([13, 18, 23, 35], fill=(255, 236, 142, 255))
    d.ellipse([15, 22, 21, 32], fill=(255, 254, 228, 255))
    # Iron cage bars
    d.line([(10, 15), (10, 38)], fill=(58, 64, 84, 255), width=2)
    d.line([(18, 15), (18, 38)], fill=(58, 64, 84, 255), width=1)
    d.line([(26, 15), (26, 38)], fill=(58, 64, 84, 255), width=2)
    d.rectangle([7, 38, 29, 44], fill=(74, 80, 102, 255))
    return outline_sprite(img)


def main():
    assets = {
        "knight_body.png": make_knight_body(),
        "knight_cape.png": make_knight_cape(),
        "knight_sword.png": make_knight_sword(),
        "mage_mira.png": make_mage_mira(),
        "bren_shield.png": make_bren_shield(),
        "veyra_rogue.png": make_veyra_rogue(),
        "wyrm_body.png": make_wyrm_body(),
        "wyrm_wing.png": make_wyrm_wing(),
        "wyrm_head.png": make_wyrm_head(),
        "sovereign_body.png": make_sovereign_body(),
        "sovereign_crown.png": make_sovereign_crown(),
        "sovereign_hand.png": make_sovereign_hand(),
        "crypt_lantern.png": make_crypt_lantern(),
    }
    for name, img in assets.items():
        path = os.path.join(OUT_DIR, name)
        img.save(path)
    print(f"Generated {len(assets)} 2D puppet rig sprites in {OUT_DIR}")


if __name__ == "__main__":
    main()
