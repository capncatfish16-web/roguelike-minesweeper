# Delvesweeper — v2.0.2 *The Sovereign's Crucible*

A medieval dungeon roguelike take on Minesweeper, built with **Godot 4.8** (GDScript, Compatibility renderer) — featuring a **12-Floor Campaign with 3 Hard, Multi-Mechanic Boss Arenas**, **Proto-M.E.G.A.** scouts on Floors 9–11, **18 original Zelda/Castlevania-inspired modal OGG tracks** (unique music per floor + **3 custom Boss OSTs** + emotional **Game Ending Theme** + hushed Celtic harp when reading), **6 helmeted dark-fantasy 2D cel-shaded anime intro keyframes** & a **3-shot anime victory outro**, **Sekiro/DOOM-style Execution Finisher**, **UI-1/2/3 Icon Cards, Floating Keyword Popover, Right-Click Inspector & Compact 40×40 Relic Dock**, **1-Tap Recall All Flags (`[R]`)**, **Mobile Thermal Eco Mode**, **2-Finger Pinch-to-Zoom & Pan**, **In-Game Versioned Changelog**, **crash-proof atomic Auto-Save**, **6 Slime variants**, **5 Goblin archetypes**, **33 randomized illustrated Field Journal entries** (with 9 Boss foreshadowing clues), a **22-entry Monster Almanac (`[B]`) with hidden Boss mechanics until defeated**, an **Item Vault Codex (`[I]`)**, and **1-click Browser & Desktop builds**!

![Dark-Fantasy Anime Outro — Execution Cleave](docs/screenshots/21_outro_cutscene.png)

## Play Online (1-Click — No Install Needed!)

- **Play in Browser (GitHub Pages):** https://capncatfish16-web.github.io/roguelike-minesweeper/
- **Studio Boards (Live Online & Local in `docs/`):**
  - **Design Board & Release Log:** [`docs/design_board.html`](docs/design_board.html) (or `https://capncatfish16-web.github.io/roguelike-minesweeper/boards/design_board.html` online) — **Tab 10: v2.1 Visual Proposals (`F1/F2` Flag Enemies, `M1/M2/M3` Marshal Rewards, 12 New Relic Archetypes & Heart Locket Rework)**, **Tab 9: Versioned Changelog (`v1.0.0` → `v2.0.2`)**, **Visual Boss Simulators**, and **UI-1/2/3 Before-vs-After Mockups**
  - **Art Direction Board:** [`docs/art_board.html`](docs/art_board.html) (or `https://capncatfish16-web.github.io/roguelike-minesweeper/boards/art_board.html` online) — **127 assets**: **Full Boss, M.E.G.A. & Creature Concept Art Gallery**, 6 Helmeted/Overlord Anime Intro Keyframes, 3 Anime Outro Keyframes, 12 Boss/M.E.G.A./Proto-M.E.G.A./Echo/Flag Sprites, Slimes, Goblins, 27 Relics + 6 Supplies, 16 Journal Arts & 12 Biome Palettes
  - **Sound Design Board:** [`docs/sound_board.html`](docs/sound_board.html) (or `https://capncatfish16-web.github.io/roguelike-minesweeper/boards/sound_board.html` online) — Web Audio API interactive studio for all **70 playable tracks** (**18 BGM loops + 52 SFX**, including 3 Boss OSTs, Ending Theme, Execution Finisher, Cleared-Tile Flag SFX & classic funny mine boom preserved in `assets/audio/archive/`)
- **Desktop Builds (Windows `.exe` & Linux):** Automatically built via GitHub Actions (`.github/workflows/deploy-web-and-releases.yml`) on every push to `main` (downloadable from the **Actions** tab or **Releases** on `v*` tags).

## How to Play (Desktop & Mobile Browser)

| Input | Action |
|---|---|
| Left-click / Tap | Reveal a tile, attack an enemy, open a vault (costs a key), chord a number, or re-read a trace. **Warning:** Tapping a flagged tile now removes the flag and **immediately reveals/triggers it**! |
| Right-click / Hold tile (`0.42s`) | Place/remove a red hazard flag on unrevealed tiles, OR place/remove a **silver-cyan tactical marker flag** on already-cleared tiles (distinct audio!) |
| `Recall` toolbar button (or `R`) | **Retrieve All Flags** back into your Flag Quiver in one tap (note: also unlocks any flag-pinned Shardlings!) |
| Right-click card / relic (or `i` button) | Open the **Expanded Item Inspector** with Base vs Masterwork `+1` diff, keyword definitions & full Item Lore |
| **2-Finger Pinch** / Mouse Wheel / `+` `−` | **Zoom the board in & out (`100%` – `300%`)** anchored on your pinch midpoint |
| **1-Finger Drag (when zoomed)** | **Pan across the zoomed dungeon board** without accidentally revealing tiles |
| `DIG` / `FLAG` toolbar button (or `F`) | One-tap Flag Mode toggle for mobile & desktop |
| `ECO 30` / `60 FPS` HUD button | Toggle **Mobile Thermal Eco Mode** (auto-enabled on mobile/web: `1.5×` DPR clamp, `30 FPS` cap, low-ALU backdrop shader, CRT off by default, `12 Hz` idle redraws & `5 FPS` background tab pause) |
| `J` / `B` / `I` | Open **Unified Codex**: Illustrated Field Journal (`33` traces), Monster Almanac (`22` entries — Boss weaknesses stay hidden until defeated!), Item Vault (`33` entries) |
| `M` / `C` / `Esc` | Toggle Music / Toggle CRT overlay / Close modals or skip cutscenes |

### 12-Floor Campaign & 3 Hard Boss Arenas
- **Floors 1–3:** *Amethyst Crypt* → *Mossy Catacomb* → *Flooded Vaults*
- **🔥 Floor 4 — BOSS 1 (`13×13`):** **Vaelkor, the Chained Colossus** (*Shattered Vault of Chains*) — custom OST `bgm_boss_vaelkor.ogg`
- **Floors 5–7:** *Fungal Warren* → *Cinder Forge* → *Sunken Ossuary*
- **🔥 Floor 8 — BOSS 2 (`14×14`):** **Kragmora, the Pyrite Maw** (*The Harmonic Quarry*) — custom OST `bgm_boss_kragmora.ogg`
- **Floors 9–11:** *Eclipse Gallery* → *Shattered Bastion* → *Threshold of the Hollow* — introduces **Proto-M.E.G.A.** armored scouts (anti-one-shot Adapt + `3×3` Kinetic Leap) preparing you for Floor 12!
- **🔥 Floor 12 — FINAL BOSS (`15×15`):** **The Hollow Sovereign** (*The Hollow Sanctum*) — 3-Phase endgame crucible with custom OST `bgm_boss_sovereign.ogg`, **M.E.G.A.** juggernauts, **Corrupted Vanguard Echoes**, **Execution Finisher**, and **3-Shot Anime Outro** (`bgm_ending.ogg`)!
- *(Exact Boss mechanics are deliberately unspoiled here & in-game — discover survivor foreshadowing traces on pre-boss floors and defeat each Boss to unlock its full entry in the Monster Almanac!)*

### Core Systems, UI-1/2/3 & Economy
- **In-Game Versioned Changelog:** Automatically displays a **"What's New"** modal on first launch of every update across Web, Mobile, and Desktop (re-open anytime from the Title Screen).
- **UI-1 / UI-2 / UI-3 Readability Overhaul:** 14px icon-coded Shop & Spoils cards, floating Hover Popover with auto-attached Keyword boxes, Right-Click Expanded Inspector, and a sleek **Compact 40×40 Framed Pixel-Icon Relic Dock** (with `+1` Masterwork badges, charge pips & Soul-Vault lock indicators).
- **Crash-Proof Auto-Save & Manual Save (`Save` HUD button):** Atomically saves boards, boss phases, anchors/zones/shrouds/mirrors, cleared-tile flags, relics, Masterwork `+1` upgrades, and Shop stock (`user://delvesweeper_save.json`).
- **Flag Quiver Cap (`A1`), 6 Slime Variants, 5 Goblin Archetypes, Merchant's Anvil (`+1` Forge) & Black Market Legendaries** (including the renamed **Aegis Greatshield**, **Wyrmfang Greatsword**, **Eclipse Crown**, and **Sovereign's Hourglass**).

## Running & Testing Locally

1. Install [Godot 4.8](https://godotengine.org/download) (standard build, no .NET needed).
2. Import `project.godot` and press **F5**, or run `godot --path .`.

```bash
# Headless logic, 12-Floor Bosses, Flag Overhaul, Eco/Changelog, Relics, Auto-Save & Lore tests:
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd

# UI smoke test & screenshots (needs a display or xvfb-run):
godot --path . -s res://tests/ui_smoke.gd -- /tmp/shots

# Rebuild Design, Art & Sound Studio Boards after adding new sprites or audio:
python3 tools/build_boards.py
```
