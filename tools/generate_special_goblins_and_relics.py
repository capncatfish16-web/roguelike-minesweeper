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
    # Legendary: Jagged obsidian-gold Hollow Sovereign crown with glowing eclipse halo!
    img = new_icon()
    d = ImageDraw.Draw(img)
    # Radiant violet aura ring behind
    d.ellipse([5, 4, 26, 25], fill=(156, 68, 242, 90))
    d.ellipse([9, 8, 22, 21], fill=(22, 12, 38, 255))
    d.arc([8, 7, 23, 22], 0, 360, fill=(234, 186, 255, 255), width=2)
    # Crown spires
    d.polygon([
        (4, 25), (6, 12), (11, 18), (16, 6), (21, 18), (26, 12), (28, 25)
    ], fill=(42, 24, 72, 255))
    # Gold base trim & amethyst jewel
    d.rectangle([5, 22, 27, 26], fill=(246, 198, 68, 255))
    d.polygon([(16, 11), (19, 17), (16, 22), (13, 17)], fill=(214, 126, 255, 255))
    d.point((16, 16), fill=(255, 255, 255, 255))
    return outline(img, col=(188, 124, 255, 255))


def make_relic_wyrmfang_blade():
    # Legendary: Amethyst-crystal dragon-fang greatsword!
    img = new_icon()
    d = ImageDraw.Draw(img)
    # Pommel & grip (bottom-left)
    d.ellipse([3, 24, 8, 29], fill=(250, 206, 76, 255))
    d.line([(6, 25), (12, 19)], fill=(116, 52, 42, 255), width=3)
    # Winged gold crossguard
    d.line([(8, 14), (18, 24)], fill=(250, 206, 76, 255), width=3)
    # Jagged violet crystal greatsword blade
    d.polygon([(11, 16), (15, 20), (28, 6), (28, 3), (24, 4)], fill=(182, 86, 255, 255))
    d.polygon([(12, 16), (27, 4), (25, 4), (11, 15)], fill=(242, 206, 255, 255))
    d.line([(14, 17), (25, 6)], fill=(255, 246, 180, 255))
    # Sparkle motes
    d.point((22, 14), fill=(255, 228, 120, 255))
    d.point((10, 8), fill=(224, 166, 255, 255))
    return outline(img, col=(34, 14, 58, 255))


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
