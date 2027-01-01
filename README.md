# Delvesweeper

A medieval dungeon roguelike take on Minesweeper, built with **Godot 4.8** (GDScript, Compatibility renderer) — combining **Balatro-inspired tactile juice & economy**, **custom pixel art & shaders**, and **original Zelda-inspired modal music & crunchy SFX**.

![Floor](docs/screenshots/03_floor.png)

## How to play

| Input | Action |
|---|---|
| Left-click | Reveal a tile, attack a slime, open a vault (costs a key), or chord a number |
| Right-click | Flag / unflag |
| `F` | Toggle flag mode (left-click places flags) |
| `M` | Toggle background music |
| `C` | Toggle CRT scanline overlay |
| `Esc` / right-click | Cancel an aimed ability |

### Core Rules
- **Numbers** count mines, traps **and** living slimes.
- **Mines:** hitting one costs 1 HP (starts at 3 HP). Your first click on each floor is always safe.
- **Traps:** an alarm wakes every slime and cuts 4 turns off their timers. If no slimes are alive, the trap deals 1 damage instead.
- **Slimes** are visible from the start. A slime sleeps until you reveal a tile next to it. Once awake, it strikes every 10 turns (flags are free).
  - **Corner** a slime by revealing every safe tile around it to slay it for free.
  - **Attack** it directly (it hits back while alive). Slimes drop gold and keys.
- **Treasure** is hidden and grants a heal, a key, or gold when revealed.
- **Vaults** (gilded padlocks) need a key and hold a random relic.
- Clear every safe tile to descend. Survive all 5 floors (*Amethyst Crypt → Mossy Catacomb → Flooded Vaults → Cinder Forge → Obsidian Keep*) to win.

## Gold Economy & Peddler's Shop

Inspired by *Balatro*, *Slay the Spire*, and *Hades* (see [DESIGN_RESEARCH.md](docs/DESIGN_RESEARCH.md)):

- **Interest Breakpoints:** Hold gold between floors to earn **+1g per 5g held** (capped at **+10g** at 50g; **Golden Chalice** raises it to +1g per 4g, cap +20g).
- **Flawless Bonus:** Clear a floor without taking damage for **+12g** extra.
- **Skip Spoils:** After clearing a floor, pick 1 of 3 free spoils — or skip them to pocket **+15g** before visiting the shop.
- **The Peddler's Camp (Between-Floor Shop):**
  - Buy **2 Relics** and **2 Dungeon Supplies** (Crimson Tonic, Vitality Elixir, Iron Key, Scout Scroll, Runed Whetstone, Arcane Crystal).
  - **Reroll Wares:** Starts at `8g`, rises `+4g` per reroll in the same shop, resets next floor.
  - **Relic Salvage:** Click any owned relic in the bottom bar while in the shop to sell it for 50% gold.

## Relics (15)

| Relic | Effect |
|---|---|
| Heart Locket | +1 max HP, heal 1 |
| Bomb Suit | First mine each floor deals no damage |
| Lucky Charm | Bigger safe opening on your first click |
| Metal Detector | 2 mines exposed and defused after your first click |
| Skeleton Key | +2 keys now, +1 per floor |
| Vampire Fang | Killing a slime heals 1 |
| Thick Skin | Slimes attack 5 turns slower |
| Greed Idol | Double gold from treasure, slimes, floor clears & flawless bonuses |
| Healing Herb | Heal 1 at the start of each floor |
| Iron Boots | Traps don't trigger |
| Sharp Sword | Attacks deal 2 damage |
| Merchant Ledger | Shop items 25% off, first reroll each shop is free |
| Golden Chalice | +1g interest per 4g held, cap raised to +20g |
| Scanner Orb *(active, 1/floor)* | Safely reveal a 3×3 area; dangers get flagged |
| Defuser Kit *(active, 2/floor)* | Probe a tile; a mine or trap there is defused safely |

## Audio & Visual Craft

- **Zelda-Inspired Modal OST (`assets/audio/`):** Two seamless hardware-looping tracks synthesized via physical modeling (Karplus-Strong Celtic harp & lute, breathy wooden ocarina with vibrato, bowed cello, frame drum, stereo cavern reverb) — a **D Dorian** dungeon delve theme that crossfades into a cozy **G Major** tavern waltz in the Peddler's Shop.
- **Crunchy, Pitch-Escalating SFX:** 26 layered sound effects including Dorian-scale pitch-escalating stone tile reveals, flood-fill cascade arpeggios, rupee-style coin shimmers, Joker-style relic trigger pops, iron lock tumblers, wooden dice rerolls, and weighty dungeon explosions.
- **Medieval Fantasy × Balatro Aesthetics:** 44 custom 32×32/24×24 pixel-art sprites, animated hypnotic dungeon swirl shader (unique color palette per floor + warm tavern shop), toggleable CRT scanline/vignette shader, foil card shimmer shader, rolling gold counter, relic trigger bounces, and particle bursts.

## Running

1. Install [Godot 4.8](https://godotengine.org/download) (standard build, no .NET needed).
2. Download or clone this repository, click **Import** in the Godot Project Manager, select `project.godot`, and press **F5** — or run:
   ```bash
   godot --path .
   ```

## Regenerating Assets & Running Tests

```bash
# Regenerate sprites or audio (requires Python 3 + Pillow + NumPy):
python3 tools/generate_art.py
python3 tools/generate_audio.py

# Headless logic & economy tests (includes 100 full simulated runs):
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd

# UI smoke test & screenshots (needs a display or xvfb-run):
godot --path . -s res://tests/ui_smoke.gd -- /tmp/shots
```
