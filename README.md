# Delvesweeper

A medieval dungeon roguelike take on Minesweeper, built with **Godot 4.8** (GDScript, Compatibility renderer) — combining **Balatro-inspired tactile juice & reactive dungeon shaders**, **custom pixel art**, **11 original Zelda-inspired modal OGG tracks** (unique music per floor + hushed Celtic harp when reading), a **6-shot dark-fantasy anime intro cutscene** with GPU cel-bloom & sakuga impact FX, **crash-proof atomic Auto-Save & Save/Resume**, **6 Slime variants**, **5 Goblin archetypes** (with escalating Flat + % heists, Relic Pilfering, Burrow Slink & Gilded Herald), **24 randomized illustrated Field Journal entries**, a **14-entry Monster Almanac (`[B]`)**, an **Item Vault Codex (`[I]`) with lore for all 25 Relics & 6 Supplies**, and **1-click Browser & Desktop builds**!

![Dark-Fantasy Anime Intro — Slash Impact](docs/screenshots/10_anime_intro_slash.png)

## Play Online (1-Click — No Install Needed!)

- **Play in Browser (GitHub Pages):** https://capncatfish16-web.github.io/roguelike-minesweeper/
- **Studio Boards (Live Online & Local in `docs/`):**
  - **Design & Proposal Board:** [`docs/design_board.html`](docs/design_board.html) (or `https://capncatfish16-web.github.io/roguelike-minesweeper/boards/design_board.html` online) — Storyboard, Mechanics Lab, **Visual Boss Fight Proposals (`V1/V2`, `S1/S2/S3`) with click-to-zoom mockups + playable 4-step Minesweeper turn simulators**, and **individual Before-vs-After UI Readability (`UI-1/2/3`) comparisons**
  - **Art Direction Board:** [`docs/art_board.html`](docs/art_board.html) (or `https://capncatfish16-web.github.io/roguelike-minesweeper/boards/art_board.html` online) — **105 assets**: 6 2D Cel-Shaded Anime Intro Keyframes, 12 Concept Art & Boss Mockups, Redone Relics & Journal Art, Enemy/Tile Spritesheets, and 8 Biome Palettes
  - **Sound Design Board:** [`docs/sound_board.html`](docs/sound_board.html) (or `https://capncatfish16-web.github.io/roguelike-minesweeper/boards/sound_board.html` online) — Web Audio API interactive studio for all **11 BGM loops + 44 SFX** (with recomposed Floor 1 D-Dorian OST, Floor 3 cavern water droplets, 3-strike Anvil Forge, Sukuna-tier Ambush & classic funny mine boom preserved in `assets/audio/archive/`)
- **Desktop Builds (Windows `.exe` & Linux):** Automatically built via GitHub Actions (`.github/workflows/deploy-web-and-releases.yml`) on every push to `main` (downloadable from the **Actions** tab or **Releases** on `v*` tags).

## How to Play (Desktop & Mobile Browser)

| Input | Action |
|---|---|
| Left-click / Tap | Reveal a tile, attack an enemy, open a vault (costs a key), chord a number, or re-read a trace |
| Right-click / Hold tile (`0.42s`) | Flag / unflag (draws from your finite Flag Quiver!) |
| **2-Finger Pinch** / Mouse Wheel / `+` `−` | **Zoom the board in & out (`100%` – `300%`)** anchored on your pinch midpoint |
| **1-Finger Drag (when zoomed)** | **Pan across the zoomed dungeon board** without accidentally revealing tiles |
| `⛏ Dig` / `🚩 Flag` toolbar button (or `F`) | One-tap Flag Mode toggle for mobile & desktop |
| `100%` button (or `0`) | Reset board zoom & pan to centered `1×` |
| `J` | Open **Illustrated Field Journal** (`This Run` & `Archive`, crossfades to calm harp music) |
| `B` | Open **Monster Almanac / Bestiary** (14 discovered enemies & hazards with lore, tactics & fun facts) |
| `I` | Open **Item Vault Codex** (all 25 Relics & 6 Supplies with Masterwork `+1` previews & lore!) |
| `M` | Toggle background music |
| `C` | Toggle CRT scanline overlay |
| `Esc` / right-click | Cancel an aimed ability, close Codex, or skip intro cutscene |

> **Mobile Optimized:** Responsive portrait & landscape HUD wrapping, comfortable touch targets, browser pinch-hijack lock (`touch-action: none` + Safari gesture lock), long-press radial flag progress ring, and crisp clipped zoom up to `300%`.

### Core Systems & Enemies
- **Crash-Proof Auto-Save & Manual Save (`Save` HUD button):** Atomically saves your exact board, timers, flags, relics, Masterwork `+1` upgrades, and Shop stock after every turn (`user://delvesweeper_save.json`). Re-open anytime and click **▶ Continue Run** right on the Title Screen!
- **8 Escalating Floors (each with its own unique OST theme & color palette):** *Amethyst Crypt → Mossy Catacomb → Flooded Vaults → Fungal Warren → Cinder Forge → Sunken Ossuary → Eclipse Gallery → Hollow Sanctum*.
- **Flag Quiver Cap (`A1`):** Finite iron-flag quiver each floor (`⌊0.75 × Mines⌋`, e.g. `7` flags for `10` mines on Floor 1). Unflag anytime to reclaim flags, or equip **Flagsmith's Belt** (`+3` quiver & bonus gold per unused flag!).
- **6 Slime Variants** *(hover any enemy to inspect stats & abilities in-game!)*:
  - **Emerald Ooze** *(2 HP, 10t, 1 dmg):* Classic sleeper. Corner to slay free.
  - **Frost Slime** *(2 HP, 12t, 1 dmg):* **Permafrost Seal** — refreezes 2 nearby revealed tiles into icy stone.
  - **Cinder Slime** *(2 HP, 8t, 2 dmg):* **Volatile Core** — explodes for 1 burn dmg if melee-slain; corner it safely.
  - **Venom Slime** *(2 HP, 9t, 1 dmg):* **Spore Cloud** — masks an adjacent revealed number as `?` (blocking chords).
  - **Bone Slime** *(3 HP, 11t, 1 dmg):* **Visor Shell** — armored! Crack visor with 1 melee hit before cornering.
  - **Gilded Mimic** *(3 HP, 7t, 0 dmg):* **Treasure Rush** — flees at 0t! Catch fast for a **25g + 1 Key** jackpot.
- **5 Goblin Archetypes (Escalating Flat + % Heists & Relic Pilfering!):**
  - Every raid escalates BOTH flat gold & purse percentage (`Steal = flat + round(gold × pct)`), and **pilfers an owned Relic** on Raid 3 (Raid 2 for Burrow Slinks)!
  - **Exiled Goblin (Floor 2):** `4g+10% → 7g+15% → 10g+20%`.
  - **Goblin Packs (Floors 3–8):** `5g+12% → 9g+18% → 13g+24%` (+ Pack Ambush `-5g & -1 HP` if packmates live).
  - **Goblin–Slime Symbiosis (Floors 4, 6 & 8):** Tethered **Goblin Tamer** + **Bonded Slime**.
  - **Burrow Slink (Floors 4, 6, 7 & 8):** Fast `8t` miner (`6g+15% → 11g+22% + Pilfers Relic → 16g+29%`). Escapes **PERMANENTLY** on Raid 3 with all loot & leaves a hidden Spike Trap!
  - **Gilded Herald (Floors 5, 7 & 8):** Every raid blows its **Greed Bribe** horn, waking 1 sleeper & slashing ALL awake Slime timers by **−2t**!
- **Unified Codex (`[J]` Journal • `[B]` Almanac • `[I]` Item Vault):**
  - 24 randomized illustrated lore fragments (zero floor/total spoilers), 14 Monster Almanac pages, and 31 Item Vault entries with Masterwork `+1` forge notes & medieval lore.

### Gold Economy, 25 Relics, Merchant's Anvil & Black Market
- **Tightened Floor 5–8 Economy (`C1`):** Tapered floor-clear payouts (`10g → 30g`) keep gold meaningful all 8 floors.
- **Merchant's Anvil (`C2`):** Spend `55g / 70g / 85g` in any Shop to forge ANY owned relic into a gleaming **Masterwork `+1`** edition!
- **Black Market Legendary Pedestal (`C3`):** Unlocks entering Floors 5–8 with mythic relics (**Eclipse Crown**, **Wyrmfang Greatsword**, **Sovereign's Hourglass**).

## Running & Testing Locally

1. Install [Godot 4.8](https://godotengine.org/download) (standard build, no .NET needed).
2. Import `project.godot` and press **F5**, or run `godot --path .`.

```bash
# Headless logic, economy, Goblin, Symbiosis, Relics, Auto-Save, Bestiary & Lore tests:
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd

# UI smoke test & screenshots (needs a display or xvfb-run):
godot --path . -s res://tests/ui_smoke.gd -- /tmp/shots

# Rebuild Art & Sound Studio Boards after adding new sprites or audio:
python3 tools/build_boards.py
```
