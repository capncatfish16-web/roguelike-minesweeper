# Delvesweeper

A medieval dungeon roguelike take on Minesweeper, built with **Godot 4.8** (GDScript, Compatibility renderer) — combining **Balatro-inspired tactile juice & reactive dungeon shaders**, **custom pixel art**, **11 original Zelda-inspired modal OGG tracks** (unique music per floor + hushed Celtic harp when reading), a **real-time 60 FPS 2D puppet-rigged animated intro cutscene**, **6 Slime variants**, **Goblin packs & Slime symbiosis**, **24 randomized illustrated Field Journal entries**, a **Monster Almanac (`[B]`)**, and **21 Relics**.

![Floor 6 HUD & Reactive Dungeon](docs/screenshots/03_hud_stress_1059x662.png)

> **Design & Storyboard Board (outside the game):** Open `docs/design_board.html` in a browser to inspect concept art, the intro storyboard, the Mechanics Lab proposals, Goblin pack designs, and the 8-floor progression table.

## How to play

| Input | Action |
|---|---|
| Left-click | Reveal a tile, attack an enemy, open a vault (costs a key), chord a number, or re-read a trace |
| Right-click | Flag / unflag |
| `F` | Toggle flag mode (left-click places flags) |
| `J` | Open Illustrated Field Journal (`This Run` & `Archive`, crossfades to calm harp music) |
| `B` | Open Monster Almanac / Bestiary (discovered enemies, lore, counterplay tips & weird field notes) |
| `M` | Toggle background music |
| `C` | Toggle CRT scanline overlay |
| `Esc` / right-click | Cancel an aimed ability, close Codex, or skip intro cutscene |

### Core Rules & Enemies
- **8 Escalating Floors (each with its own unique OST theme & color palette):** *Amethyst Crypt → Mossy Catacomb → Flooded Vaults → Fungal Warren → Cinder Forge → Sunken Ossuary → Eclipse Gallery → Hollow Sanctum*.
- **Numbers** count mines, traps, living slimes **and** living goblins. Your first click each floor is always safe.
- **Reactive Dungeon Backdrop:** Opening big cascades, slaying enemies, looting vaults, triggering mines/traps, or discovering traces sends dynamic color shockwaves and swirl surges across the background shader.
- **6 Slime Variants** *(hover any enemy to inspect stats & abilities in-game!)*:
  - **Emerald Ooze** *(2 HP, 10t, 1 dmg):* Classic sleeper. Corner by revealing all safe neighbours to slay free.
  - **Frost Slime** *(2 HP, 12t, 1 dmg):* **Permafrost Seal** — attacks and refreezes 2 nearby revealed tiles into icy stone.
  - **Cinder Slime** *(2 HP, 8t, 2 dmg):* **Volatile Core** — fast & heavy! Explodes for 1 burn dmg if melee-slain; corner it safely.
  - **Venom Slime** *(2 HP, 9t, 1 dmg):* **Spore Cloud** — masks an adjacent revealed number as `?` (blocking chords) until slain.
  - **Bone Slime** *(3 HP, 11t, 1 dmg):* **Visor Shell** — armored! First melee hit shatters its visor (0 dmg); cannot be corner-killed until cracked.
  - **Gilded Mimic** *(3 HP, 7t, 0 dmg):* **Treasure Rush** — flees if its timer hits 0! Slay or corner it fast for a **25g + 1 Key** jackpot.
- **Goblins (Gold Raiders):**
  - **Exiled Goblin (Floor 2 solo intro):** Steals `6g` into its loot sack every 9 turns (slashes for 1 HP if you have `0g`). Slaying or cornering it recovers **100% of stolen gold + bounty**!
  - **Goblin Packs (Floors 3–8):** Spawn in tight groups of 2–3. Waking one alerts the whole pack, and attacking a goblin with living packmates triggers a Pack Ambush (`-5g` & `-1 HP`). Corner pack members cleanly — the last remaining goblin panics and loses its counter-attack!
  - **Goblin–Slime Symbiosis (Floors 4, 6 & 8):** A **Goblin Tamer** is tethered by a glowing emerald link to a **Bonded Slime**. While the Slime lives, it shields the Tamer from direct melee hits; while the Tamer lives, the Slime ticks faster and regenerates HP. Corner the Slime first — or corner the Tamer to break the tether and stun the Slime (`+4` turns)!
- **Illustrated Field Journal (`[J]`) & Monster Almanac (`[B]`):**
  - Each run randomly places **1–3 hidden traces per floor** drawn from a **24-entry illustrated pool** (no fixed spoilers!). Click any compact card to unfold a full two-column parchment journal page with bespoke ink art and multi-paragraph prose, toggleable between **This Run** and **Archive (All Runs)**.
  - Every enemy and hazard you encounter unlocks an expandable **Monster Almanac** page with lifetime stats, ecology lore, tactical counterplay tips, and weird field notes.

## Gold Economy, 21 Relics & Peddler's Shop

- **21 Relics & Equipment:** Including *Goblin Snare*, *Frostbite Charm*, *Antidote Vial*, *Warhammer* (cracks Bone armor & deals damage in one blow), *Lantern of Echoes*, and active self-cast *Aegis Buckler* alongside *Bomb Suit*, *Golden Chalice*, *Scanner Orb*, *Defuser Kit*, and more.
- **Interest Breakpoints:** Start with `10g` and earn **+1g per 5g held** at floor clear (capped at **+8g** at `40g`; **Golden Chalice** raises it to `+1g` per `4g`, cap `+15g`).
- **Flawless Bonus & Skip Spoils:** Clear a floor without damage for **+10g**, or skip free spoils for **+12g** before visiting the shop.
- **The Peddler's Camp (between floors):** Buy 2 Relics & 2 Dungeon Supplies, **Reroll** wares (`10g`, `+5g` per reroll), or click any owned relic in the scrollable bottom bar to sell it for 50% gold. Prices scale gently with depth (`+10%` per 2 floors).

## Running & Testing

1. Install [Godot 4.8](https://godotengine.org/download) (standard build, no .NET needed).
2. Import `project.godot` and press **F5**, or run `godot --path .`.

```bash
# Headless logic, economy, Goblin, Symbiosis, Relics, Bestiary & Lore tests:
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd

# UI smoke test & screenshots (needs a display or xvfb-run):
godot --path . -s res://tests/ui_smoke.gd -- /tmp/shots
```
