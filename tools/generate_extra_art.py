#!/usr/bin/env python3
"""Appends Goblin sprites (exile, raider, tamer) and 4 Lore Trace sprites
to assets/sprites/ matching the exact pixel-art style of generate_art.py.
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


def make_goblin(role: str) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    skin = rgba("76b852")
    skin_hi = rgba("9ee06e")
    skin_dk = rgba("487832")

    # Pointy goblin ears
    d.polygon([(3, 13), (10, 12), (10, 17)], fill=skin)
    d.polygon([(29, 13), (22, 12), (22, 17)], fill=skin)
    d.line([(4, 13), (9, 13)], fill=skin_hi)
    d.line([(23, 13), (28, 13)], fill=skin_hi)

    # Body / cloak
    if role == "exile":
        d.polygon([(9, 19), (23, 19), (25, 29), (7, 29)], fill=rgba("594a3f"))
        d.polygon([(11, 20), (21, 20), (22, 28), (10, 28)], fill=rgba("786454"))
    elif role == "tamer":
        d.polygon([(9, 19), (23, 19), (25, 29), (7, 29)], fill=rgba("2f5c52"))
        d.polygon([(11, 20), (21, 20), (22, 28), (10, 28)], fill=rgba("468778"))
    else:
        d.polygon([(9, 19), (23, 19), (25, 29), (7, 29)], fill=rgba("783232"))
        d.polygon([(11, 20), (21, 20), (22, 28), (10, 28)], fill=rgba("a8433b"))

    # Head
    d.ellipse([9, 8, 23, 21], fill=skin_dk)
    d.ellipse([10, 9, 22, 20], fill=skin)
    d.ellipse([11, 9, 20, 15], fill=skin_hi)

    # Headgear per archetype
    if role == "exile":
        # Tattered dark hood
        d.polygon([(8, 13), (12, 5), (20, 5), (24, 13), (22, 11), (10, 11)], fill=rgba("403745"))
        d.line([(12, 6), (20, 6)], fill=rgba("66586e"))
    elif role == "raider":
        # Iron spiked cap
        d.pieslice([8, 4, 24, 16], 180, 360, fill=rgba("6e778f"))
        d.arc([9, 5, 23, 15], 195, 345, fill=rgba("b4bfd6"), width=2)
        d.rectangle([15, 2, 17, 5], fill=rgba("d4ddf0"))
    elif role == "tamer":
        # Brass alchemy goggles!
        d.rectangle([9, 9, 23, 14], fill=rgba("c98d28"))
        d.ellipse([10, 9, 15, 14], fill=rgba("4be89c"))
        d.ellipse([17, 9, 22, 14], fill=rgba("4be89c"))
        d.point((11, 10), fill=rgba("ffffff"))
        d.point((18, 10), fill=rgba("ffffff"))

    # Mischievous yellow eyes (under goggles for tamer)
    if role != "tamer":
        d.rectangle([11, 13, 14, 15], fill=rgba("ffe66d"))
        d.rectangle([18, 13, 21, 15], fill=rgba("ffe66d"))
        d.point((13, 14), fill=OUTLINE)
        d.point((19, 14), fill=OUTLINE)

    # Grin / fangs
    d.line([(13, 18), (19, 18)], fill=OUTLINE)
    d.point((14, 18), fill=rgba("ffffff"))
    d.point((18, 18), fill=rgba("ffffff"))

    # Prop in hand
    if role == "raider":
        # Gold coin sack!
        d.ellipse([20, 19, 29, 28], fill=rgba("b57e38"))
        d.ellipse([21, 20, 27, 26], fill=rgba("d99e4e"))
        d.rectangle([22, 18, 26, 20], fill=rgba("f5c542"))
    elif role == "tamer":
        # Glowing green slime lantern
        d.rectangle([23, 17, 28, 24], fill=rgba("c98d28"))
        d.rectangle([24, 18, 27, 23], fill=rgba("74ff9e"))
        d.point((25, 19), fill=rgba("ffffff"))
    else:
        # Little rusty dagger
        d.line([(5, 24), (9, 18)], fill=rgba("b8c4d9"), width=2)
        d.point((4, 25), fill=rgba("a86832"))

    return add_outline(img)


def make_trace_icon(faction: str) -> Image.Image:
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if faction == "company":
        # Wax-sealed crimson company note
        d.rectangle([4, 6, 20, 18], fill=rgba("ebd9b5"))
        d.line([(4, 6), (12, 13), (20, 6)], fill=rgba("bfa375"))
        d.ellipse([9, 10, 15, 16], fill=rgba("e63946"))
        d.point((11, 12), fill=rgba("ff99a2"))
    elif faction == "search":
        # Brass search lantern
        d.arc([8, 3, 16, 9], 180, 360, fill=rgba("c98d28"), width=2)
        d.rectangle([7, 7, 17, 19], fill=rgba("b57b24"))
        d.rectangle([9, 9, 15, 17], fill=rgba("ffe680"))
        d.rectangle([10, 10, 14, 14], fill=rgba("ffffff"))
        d.rectangle([6, 18, 18, 20], fill=rgba("8c5a14"))
    elif faction == "ancient":
        # Weathered leather journal
        d.rounded_rectangle([5, 4, 19, 20], radius=2, fill=rgba("7d4e2d"))
        d.rectangle([7, 5, 18, 19], fill=rgba("a66b3c"))
        d.rectangle([7, 5, 9, 19], fill=rgba("54331c"))
        d.rectangle([11, 8, 16, 11], fill=rgba("50d890"))
    else:
        # Violet obsidian eclipse shard
        d.polygon([(12, 3), (18, 11), (13, 21), (6, 13)], fill=rgba("2d1b46"))
        d.polygon([(12, 5), (16, 11), (12, 19), (8, 13)], fill=rgba("59328c"))
        d.line([(12, 6), (12, 17)], fill=rgba("e0b3ff"), width=2)
        d.ellipse([10, 10, 14, 14], outline=rgba("ffffff"))
    return add_outline(img)


if __name__ == "__main__":
    for r in ("exile", "raider", "tamer"):
        make_goblin(r).save(os.path.join(OUT_DIR, f"goblin_{r}.png"))
    for f in ("company", "search", "ancient", "shadow"):
        make_trace_icon(f).save(os.path.join(OUT_DIR, f"trace_{f}.png"))
    print("Generated 7 new Goblin & Lore Trace sprites!")
