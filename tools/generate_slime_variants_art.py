#!/usr/bin/env python3
"""Generates crisp 32x32 pixel-art sprites for the 5 new Slime variants
(Frost, Cinder, Venom, Bone armored/cracked, Gilded Mimic) plus icy frosted
tile overlay and toxic spore-cloud overlay.
"""

import os
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")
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


def make_frost_slime() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Jagged crystal horns
    d.polygon([(7, 13), (5, 4), (13, 9)], fill=rgba("7cd9ff"))
    d.polygon([(25, 13), (27, 4), (19, 9)], fill=rgba("7cd9ff"))
    d.line([(6, 5), (10, 10)], fill=rgba("e0f8ff"))
    d.line([(26, 5), (22, 10)], fill=rgba("e0f8ff"))
    # Faceted ice body
    d.polygon([(4, 24), (6, 12), (16, 8), (26, 12), (28, 24), (24, 27), (8, 27)], fill=rgba("2b78b8"))
    d.polygon([(6, 23), (8, 13), (16, 9), (24, 13), (26, 23), (22, 26), (10, 26)], fill=rgba("54b8f5"))
    d.polygon([(8, 19), (10, 12), (16, 10), (20, 13), (16, 18)], fill=rgba("a8e6ff"))
    d.rectangle([10, 12, 13, 14], fill=rgba("ffffff"))
    # Glowing icy eyes
    for ex in (10, 19):
        d.rectangle([ex, 17, ex + 3, 21], fill=rgba("e8fbff"))
        d.rectangle([ex + 1, 18, ex + 2, 20], fill=rgba("1c5fa8"))
    # Side ice shards
    d.polygon([(3, 22), (6, 19), (7, 25)], fill=rgba("9ce3ff"))
    d.polygon([(29, 22), (26, 19), (25, 25)], fill=rgba("9ce3ff"))
    return add_outline(img)


def make_cinder_slime() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Molten magma body
    d.ellipse([4, 9, 28, 28], fill=rgba("9e2112"))
    d.ellipse([5, 10, 27, 26], fill=rgba("e84a1c"))
    d.ellipse([7, 13, 25, 25], fill=rgba("ff8224"))
    # Cracked dark basalt crust on crown with glowing lava veins
    d.pieslice([6, 8, 26, 22], 190, 350, fill=rgba("3b2422"))
    d.line([(12, 10), (15, 14), (19, 10)], fill=rgba("ffd147"), width=2)
    d.line([(15, 14), (16, 17)], fill=rgba("ff9d2e"), width=2)
    # Blazing yellow eyes + furious mouth
    for ex in (10, 19):
        d.rectangle([ex, 17, ex + 3, 21], fill=rgba("fff699"))
        d.point((ex + 1, 19), fill=rgba("ff5500"))
    d.arc([13, 21, 19, 26], 180, 360, fill=rgba("fff3a1"), width=2)
    # Floating ember sparks
    for px, py in [(6, 6), (25, 5), (15, 4), (27, 11)]:
        d.rectangle([px, py, px + 1, py + 1], fill=rgba("ffcf40"))
    return add_outline(img)


def make_venom_slime() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Bubbling violet-toxic ooze
    d.ellipse([4, 10, 28, 28], fill=rgba("591e78"))
    d.ellipse([5, 10, 27, 26], fill=rgba("9b3ec9"))
    d.ellipse([7, 12, 22, 20], fill=rgba("c86ef2"))
    # Acid green oozing drips & bubbles
    for bx, by, br in [(9, 10, 3), (22, 8, 3), (16, 12, 2)]:
        d.ellipse([bx - br, by - br, bx + br, by + br], fill=rgba("74eb52"))
        d.point((bx - 1, by - 1), fill=rgba("d8ffc9"))
    # Glowing acid eyes
    for ex in (10, 19):
        d.rectangle([ex, 17, ex + 3, 21], fill=rgba("a6ff4d"))
        d.rectangle([ex + 1, 18, ex + 2, 20], fill=rgba("245916"))
    # Dripping jagged maw
    d.rectangle([11, 22, 21, 25], fill=rgba("2e0f40"))
    for tx in (12, 15, 18):
        d.point((tx, 22), fill=rgba("9cff66"))
    return add_outline(img)


def make_bone_slime(armored: bool) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Bone-grey ooze & ribcage
    d.ellipse([5, 11, 28, 28], fill=rgba("61584f"))
    d.ellipse([6, 11, 27, 26], fill=rgba("94887c"))
    # Rib bones curving over back
    for ry in (13, 17, 21):
        d.line([(18, ry), (24, ry + 1), (25, ry + 3)], fill=rgba("ede4d3"), width=2)
    if armored:
        # Intact medieval steel knight visor on the front!
        d.rounded_rectangle([5, 9, 21, 24], radius=5, fill=rgba("5f6880"))
        d.rounded_rectangle([6, 10, 19, 17], radius=4, fill=rgba("9ca6bf"))
        d.rectangle([7, 16, 19, 20], fill=rgba("1c1826"))
        # Visor vertical slits + glowing eyes inside
        d.rectangle([9, 17, 11, 19], fill=rgba("fff0a8"))
        d.rectangle([15, 17, 17, 19], fill=rgba("fff0a8"))
        d.line([(13, 10), (13, 24)], fill=rgba("d9a441"), width=2)
    else:
        # Cracked/shattered visor revealing vulnerable glowing eyes!
        d.polygon([(6, 19), (12, 24), (6, 25)], fill=rgba("7a849c"))
        d.polygon([(17, 11), (22, 13), (19, 16)], fill=rgba("7a849c"))
        for ex in (9, 16):
            d.rectangle([ex, 16, ex + 3, 20], fill=rgba("fff3a8"))
            d.point((ex + 1, 18), fill=rgba("d9483b"))
    return add_outline(img)


def make_gilded_slime() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Royal golden translucent body
    d.ellipse([4, 11, 28, 28], fill=rgba("a86f0f"))
    d.ellipse([5, 11, 27, 26], fill=rgba("f5c542"))
    d.ellipse([7, 13, 23, 22], fill=rgba("ffe67a"))
    # Sparkling coins inside its belly
    for cx, cy in [(10, 22), (16, 23), (22, 22), (13, 24), (19, 24)]:
        d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=rgba("d99114"))
        d.point((cx - 1, cy - 1), fill=rgba("fff8cc"))
    # Ruby eyes
    for ex in (10, 19):
        d.rectangle([ex, 16, ex + 3, 20], fill=rgba("e62239"))
        d.point((ex, 16), fill=rgba("ffadb6"))
    # Tiny royal golden crown perched on top!
    d.polygon([(10, 11), (9, 4), (13, 8), (16, 3), (19, 8), (23, 4), (22, 11)], fill=rgba("ffd147"))
    d.rectangle([10, 10, 22, 12], fill=rgba("c98114"))
    d.point((16, 9), fill=rgba("fe4a49"))
    # Sparkle glints
    for sx, sy in [(5, 8), (26, 7)]:
        d.point((sx, sy), fill=rgba("ffffff"))
    return add_outline(img)


def make_frost_overlay() -> Image.Image:
    """Crystalline ice glaze drawn over Permafrost-refrozen stone tiles."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([1, 1, 30, 30], fill=rgba("54c2ff", 78))
    d.rectangle([2, 2, 29, 29], outline=rgba("b8f0ff", 210), width=2)
    # Corner frost crystals
    d.polygon([(2, 2), (11, 2), (2, 11)], fill=rgba("d4f7ff", 175))
    d.polygon([(29, 29), (20, 29), (29, 20)], fill=rgba("8ee0ff", 160))
    d.line([(6, 25), (14, 17), (18, 21), (25, 10)], fill=rgba("ffffff", 165))
    return img


def make_spore_overlay() -> Image.Image:
    """Swirling toxic purple-green spore mist drawn over Venom-obscured tiles."""
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([3, 4, 29, 28], fill=rgba("7828a8", 165))
    d.ellipse([6, 7, 26, 25], fill=rgba("a84ae0", 175))
    for bx, by, br in [(9, 10, 4), (22, 12, 4), (15, 22, 5), (21, 21, 3)]:
        d.ellipse([bx - br, by - br, bx + br, by + br], fill=rgba("6be34b", 135))
    return img


if __name__ == "__main__":
    make_frost_slime().save(os.path.join(OUT_DIR, "slime_frost.png"))
    make_cinder_slime().save(os.path.join(OUT_DIR, "slime_cinder.png"))
    make_venom_slime().save(os.path.join(OUT_DIR, "slime_venom.png"))
    make_bone_slime(True).save(os.path.join(OUT_DIR, "slime_bone_armored.png"))
    make_bone_slime(False).save(os.path.join(OUT_DIR, "slime_bone_cracked.png"))
    make_gilded_slime().save(os.path.join(OUT_DIR, "slime_gilded.png"))
    make_frost_overlay().save(os.path.join(OUT_DIR, "overlay_frost.png"))
    make_spore_overlay().save(os.path.join(OUT_DIR, "overlay_spore.png"))
    print("Generated 8 new Slime variant & overlay sprites!")
