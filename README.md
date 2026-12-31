# Delvesweeper

A roguelike take on Minesweeper, built with **Godot 4.8** (GDScript, Compatibility renderer).

Get through 5 floors of minefields. You have hit points, so a wrong click hurts but doesn't end the run on its own. Slimes, traps and locked vaults sit alongside the mines, and you collect relics between floors.

![Floor](docs/screenshots/03_floor.png)

## How to play

| Input | Action |
|---|---|
| Left-click | Reveal a tile, attack a slime, open a vault (costs a key), or chord a number |
| Right-click | Flag / unflag |
| `F` | Toggle flag mode (left-click places flags) |
| `Esc` / right-click | Cancel an aimed ability |

- **Numbers** count mines, traps **and** living slimes.
- **Mines**: hitting one costs 1 HP. Your first click on each floor is always safe.
- **Traps**: an alarm wakes every slime and cuts 4 turns off their timers. If no slimes are alive, the trap does 1 damage instead.
- **Slimes** are visible from the start. A slime sleeps until you reveal a tile next to it. Once awake, it attacks every 10 turns (flags are free and don't count as turns).
  - **Corner** a slime by revealing every safe tile around it. It dies at no cost to you.
  - **Attack** it directly. It hits back for 1 while it's still alive.
  - Slimes drop a key or gold.
- **Treasure** is hidden and gives a heal, a key or gold when revealed.
- **Vaults** (padlocks) need a key and hold a random relic.
- Reveal every safe tile to clear the floor. After that you pick a reward: relics, plus a Bandage if you're hurt.

## Relics

| Relic | Effect |
|---|---|
| Heart Locket | +1 max HP, heal 1 |
| Bomb Suit | First mine each floor deals no damage |
| Lucky Charm | Bigger safe opening on your first click |
| Metal Detector | 2 mines exposed and defused after your first click |
| Skeleton Key | +2 keys now, +1 per floor |
| Vampire Fang | Killing a slime heals 1 |
| Thick Skin | Slimes attack 5 turns slower |
| Greed Idol | Double gold |
| Healing Herb | Heal 1 at the start of each floor |
| Iron Boots | Traps don't trigger |
| Sharp Sword | Attacks deal 2 damage |
| Scanner Orb *(active, 1/floor)* | Safely reveal a 3x3 area; dangers get flagged |
| Defuser Kit *(active, 2/floor)* | Probe a tile; a mine there is defused |

## Running

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build; you don't need .NET).
2. Open `project.godot` in the editor and press **F5**, or run:
   ```bash
   godot --path .
   ```

## Project layout

```
scenes/main.tscn          root scene (UI is built in code)
scripts/cell.gd           tile data model
scripts/board.gd          board logic: generation, flood fill, chord, cornering
scripts/run_controller.gd run/turn rules: HP, slimes, loot, relics, floors
scripts/relics.gd         relic database
scripts/board_view.gd     procedural board rendering + input
scripts/hearts_bar.gd     HP widget
scripts/main.gd           HUD, overlays (title, relic pick, game over)
tests/run_tests.gd        headless logic tests + 100 simulated full runs
tests/ui_smoke.gd         boots the real scene, plays moves, optional screenshots
```

Game rules are kept separate from rendering (`Board` and `RunController` are plain `RefCounted` classes), so all the rules can be tested without a window.

## Tests

```bash
godot --headless --path . --import            # first time only (builds class cache)
godot --headless --path . -s res://tests/run_tests.gd
# Screenshots (needs a display, e.g. xvfb-run):
godot --path . -s res://tests/ui_smoke.gd -- /tmp/shots
```

## Tuning

You can change floor sizes, mine/trap/treasure/slime counts and slime HP in `RunController.FLOORS`. Starting HP is `START_HP` and the slime attack timer is `ENEMY_PERIOD`.
