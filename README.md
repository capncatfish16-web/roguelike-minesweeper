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
- **Flag Quiver Cap (`A1`):** You carry a finite quiver of iron flags each floor (`~75%` of mine count, e.g. `7` flags for `10` mines on Floor 1) so you must combine flags with spatial memorization. Unflag anytime to reclaim a flag, or grab **Flagsmith's Belt** (`+3` quiver & bonus gold for unused flags!).
- **Numbers** count mines, traps, living slimes **and** living goblins. Your first click each floor is always safe.
- **Reactive Dungeon Backdrop:** Opening big cascades, slaying enemies, looting vaults, triggering mines/traps, or discovering traces sends dynamic color shockwaves and swirl surges across the background shader.
- **6 Slime Variants** *(hover any enemy to inspect stats & abilities in-game!)*:
  - **Emerald Ooze** *(2 HP, 10t, 1 dmg):* Classic sleeper. Corner by revealing all safe neighbours to slay free.
  - **Frost Slime** *(2 HP, 12t, 1 dmg):* **Permafrost Seal** — attacks and refreezes 2 nearby revealed tiles into icy stone.
  - **Cinder Slime** *(2 HP, 8t, 2 dmg):* **Volatile Core** — fast & heavy! Explodes for 1 burn dmg if melee-slain; corner it safely.
  - **Venom Slime** *(2 HP, 9t, 1 dmg):* **Spore Cloud** — masks an adjacent revealed number as `?` (blocking chords) until slain.
  - **Bone Slime** *(3 HP, 11t, 1 dmg):* **Visor Shell** — armored! First melee hit shatters its visor (0 dmg); cannot be corner-killed until cracked.
  - **Gilded Mimic** *(3 HP, 7t, 0 dmg):* **Treasure Rush** — flees if its timer hits 0! Slay or corner it fast for a **25g + 1 Key** jackpot.
- **5 Goblin Archetypes (Escalating Flat + % Heists & Relic Pilfering!):**
  - Every uncontested Goblin raid escalates BOTH its flat steal AND purse percentage (`Steal = flat + round(gold × pct)`), and on **Raid 3** (Raid 2 for Burrow Slinks!) it **pilfers an owned Relic** into its sack until slain!
  - **Exiled Goblin (Floor 2 solo intro):** `4g+10% → 7g+15% → 10g+20%`. Slaying or cornering recovers 100% of stolen gold + pilfered relic + bounty.
  - **Goblin Packs (Floors 3–8):** `5g+12% → 9g+18% → 13g+24%`. Waking one alerts the pack; meleeing while packmates live triggers Pack Ambush (`-5g` & `-1 HP`).
  - **Goblin–Slime Symbiosis (Floors 4, 6 & 8):** Tethered **Goblin Tamer** + **Bonded Slime** (`Slime Shield` + `Tamer Surge`).
  - **Burrow Slink (NEW — Floors 4, 6, 7 & 8):** Fast `8t` miner-goblin (`6g+15% → 11g+22% + Pilfers Relic → 16g+29%`). On **Raid 3**, it **tunnels away PERMANENTLY** with all stolen gold & your relic, leaving a hidden Spike Trap!
  - **Gilded Herald (NEW — Floors 5, 7 & 8):** `4g+10% → 7g+15% → 10g+20%`. Every raid blows its **Greed Bribe** brass horn, waking 1 sleeping monster and **slashing ALL awake Slime timers by −2t**!
- **Illustrated Field Journal (`[J]`) & Monster Almanac (`[B]`):**
  - Each run randomly places **1–3 hidden traces per floor** drawn from a **24-entry illustrated pool** (no fixed spoilers!). Click any compact card to unfold a full two-column parchment journal page (`This Run` & `Archive`).
  - Every enemy and hazard unlocks an expandable **Monster Almanac** page (14 entries) with lifetime stats, ecology lore, tactical counterplay tips, and weird field notes.

## Gold Economy, 25 Relics, Merchant's Anvil & Black Market

- **25 Relics (22 Standard + 3 Black Market Legendaries):** Including *Flagsmith's Belt*, *Goblin Snare*, *Frostbite Charm*, *Antidote Vial*, *Warhammer*, *Lantern of Echoes*, active *Aegis Buckler*, and mythic Black Market Legendaries (**Eclipse Crown**, **Wyrmfang Greatsword**, **Sovereign's Hourglass**).
- **Tightened Floor 5–8 Economy (`C1`):** Tapered floor-clear payouts (`10g → 30g`) and tuned late treasure drops keep every coin meaningful from Floor 1 to Floor 8.
- **Merchant's Anvil (`C2`):** Spend `55g / 70g / 85g` in any Peddler's Shop to forge ANY owned relic into a gleaming **Masterwork `+1`** version with upgraded powers!
- **Black Market Legendary Pedestal (`C3`):** Starting when entering Floor 5 through Floor 8, the Peddler's Shop opens a 5th glowing violet-gold pedestal offering run-defining Legendary Relics (`95g–125g`).
- **Interest & Shop:** Start with `10g`, earn **+1g per 5g held** (capped at `+8g`, or `+15g`/`+22g` with *Golden Chalice* / *+1*), reroll stock (`10g`, `+5g`/reroll), or sell owned relics in the bottom dock for 50% value.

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
