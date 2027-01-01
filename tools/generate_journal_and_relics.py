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

    # 4. Warhammer: heavy gilded iron maul
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.line([(8, 26), (22, 12)], fill=rgba("8c5633"), width=4)
    d.polygon([(12, 6), (26, 20), (20, 25), (7, 11)], fill=rgba("7a859e"))
    d.polygon([(13, 7), (22, 16), (19, 19), (10, 10)], fill=rgba("c9d6ff"))
    d.line([(16, 10), (19, 13)], fill=rgba("f5c542"), width=2)
    add_outline(img).save(os.path.join(SPRITE_DIR, "relic_warhammer.png"))

    # 5. Lantern of Echoes: arcane violet-gold ghost lantern
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.arc([11, 3, 21, 11], 180, 360, fill=rgba("f5c542"), width=2)
    d.rectangle([9, 9, 23, 25], fill=rgba("c98d28"))
    d.rectangle([11, 11, 21, 23], fill=rgba("b86bff"))
    d.ellipse([13, 13, 19, 21], fill=rgba("f5e0ff"))
    d.rectangle([8, 24, 24, 27], fill=rgba("8f5c14"))
    add_outline(img).save(os.path.join(SPRITE_DIR, "relic_lantern_echoes.png"))

    # 6. Aegis Buckler: gleaming gold-and-sapphire knight's buckler
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([5, 5, 27, 27], fill=rgba("c98d28"))
    d.ellipse([7, 7, 25, 25], fill=rgba("f5c542"))
    d.ellipse([10, 10, 22, 22], fill=rgba("38b6ff"))
    d.ellipse([13, 13, 19, 19], fill=rgba("e0f8ff"))
    add_outline(img).save(os.path.join(SPRITE_DIR, "relic_aegis_buckler.png"))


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

    # 12. Carved Bone Tablet & Wyrm Lock
    img, d = parchment_canvas("8a8099")
    d.polygon([(38, 22), (120, 20), (126, 82), (34, 80)], fill=rgba("ded6c5"), outline=ink)
    d.ellipse([60, 32, 100, 72], outline=ink, width=3)
    d.line([(80, 26), (80, 76)], fill=rgba("7832a8"), width=3)
    d.line([(52, 52), (108, 52)], fill=rgba("7832a8"), width=3)
    save_j("tablet", img)

    # 13. Humming Obsidian Sliver
    img, d = parchment_canvas("8b42d6")
    d.ellipse([48, 18, 112, 86], fill=rgba("b86bff", 75))
    d.polygon([(80, 16), (104, 50), (84, 86), (56, 54)], fill=rgba("241538"), outline=ink)
    d.polygon([(80, 20), (96, 50), (82, 80), (66, 52)], fill=rgba("4e287a"))
    d.line([(80, 24), (80, 78)], fill=rgba("e5b8ff"), width=3)
    d.ellipse([70, 42, 90, 62], outline=rgba("ffffff"), width=2)
    save_j("obsidian", img)

    # 14. Rusted Gauntlet & Broken Sword
    img, d = parchment_canvas("7a859e")
    d.line([(34, 76), (86, 30)], fill=rgba("8c96b0"), width=8)
    d.line([(98, 24), (122, 40)], fill=rgba("b8c2d9"), width=6) # snapped blade tip
    d.line([(44, 54), (66, 74)], fill=rgba("b8823c"), width=5)
    # Rusted steel gauntlet
    d.rounded_rectangle([88, 50, 124, 78], radius=6, fill=rgba("6e7487"), outline=ink, width=2)
    d.rectangle([94, 54, 118, 62], fill=rgba("995a38"))
    save_j("sword_broken", img)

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

    # 16. Crystal Wyrm Scale & Sovereign Sigil
    img, d = parchment_canvas("a675f5")
    d.polygon([(80, 18), (114, 40), (102, 82), (58, 82), (46, 40)], fill=rgba("9d4edd"), outline=ink)
    d.polygon([(80, 22), (104, 42), (94, 76), (66, 76), (56, 42)], fill=rgba("c77dff"))
    d.ellipse([66, 38, 94, 66], outline=rgba("fff8cc"), width=3)
    d.ellipse([74, 38, 98, 66], fill=rgba("241538"))
    save_j("wyrm_scale", img)


if __name__ == "__main__":
    make_new_relics()
    make_journal_art()
    print("Generated 6 new relic icons + 16 illustrated journal sketches!")
