# Delvesweeper

A medieval dungeon roguelike take on Minesweeper, built with **Godot 4.8** (GDScript, Compatibility renderer) — combining **Balatro-inspired tactile juice & economy**, **custom pixel art & shaders**, **original Zelda-inspired modal music & crunchy SFX**, an **animated intro story cutscene**, **Goblin packs & Slime symbiosis**, and **16 worldbuilding dungeon traces**.

![Floor 4 Symbiosis](docs/screenshots/04_floor4_symbiosis.png)

> **Design & Storyboard Board (outside the game):** Open `docs/design_board.html` in a browser to inspect concept art, the 4-panel intro storyboard, proposed Slime variants, Goblin pack designs, and the 8-floor progression table.

## How to play

| Input | Action |
|---|---|
| Left-click | Reveal a tile, attack an enemy, open a vault (costs a key), chord a number, or re-read a trace |
| Right-click | Flag / unflag |
| `F` | Toggle flag mode (left-click places flags) |
| `J` | Open Dungeon Journal Codex (fallen traces & lore) |
| `M` | Toggle background music |
| `C` | Toggle CRT scanline overlay |
| `Esc` / right-click | Cancel an aimed ability (or skip intro cutscene) |

### Core Rules & Enemies
- **8 Escalating Floors:** *Amethyst Crypt → Mossy Catacomb → Flooded Vaults → Fungal Warren → Cinder Forge → Sunken Ossuary → Eclipse Gallery → Hollow Sanctum*.
- **Numbers** count mines, traps, living slimes **and** living goblins. Your first click each floor is always safe.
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
- **Lore Traces & Journal (`[J]`):** Uncover 16 hidden traces left by your missing **Ironclad Company**, the **Search Party**, **Long-Lost Delvers**, and **Victims of the Hollow Sovereign** — persisted in your Journal across runs.

## Gold Economy & Peddler's Shop

- **Interest Breakpoints:** Start with `10g` and earn **+1g per 5g held** at floor clear (capped at **+8g** at `40g`; **Golden Chalice** raises it to `+1g` per `4g`, cap `+15g`).
- **Flawless Bonus & Skip Spoils:** Clear a floor without damage for **+10g**, or skip free spoils for **+12g** before visiting the shop.
- **The Peddler's Camp (between floors):** Buy 2 Relics & 2 Dungeon Supplies, **Reroll** wares (`10g`, `+5g` per reroll), or click any owned relic in the bottom bar to sell it for 50% gold. Prices scale gently with depth (`+10%` per 2 floors).

## Running & Testing

1. Install [Godot 4.8](https://godotengine.org/download) (standard build, no .NET needed).
2. Import `project.godot` and press **F5**, or run `godot --path .`.

```bash
# Headless logic, economy, Goblin, Symbiosis & Lore tests:
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd

# UI smoke test & screenshots (needs a display or xvfb-run):
godot --path . -s res://tests/ui_smoke.gd -- /tmp/shots
```
