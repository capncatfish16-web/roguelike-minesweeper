# Design Research & Inspiration Notes

Notes synthesized from modern indie Game of the Year / roguelike benchmarks (**Balatro**, **Slay the Spire**, **Hades**, **The Legend of Zelda: Ocarina of Time / A Link to the Past**) and adapted into **Delvesweeper**.

## 1. Roguelike Currency & Economy
- **Interest Breakpoints (Balatro):** Holding gold earns passive interest at floor clear (`+1g` per `5g` held, capped at `+10g` at `50g`; upgradeable via **Golden Chalice** to `+1g` per `4g`, cap `+20g`). Every shop purchase now carries a crisp strategic trade-off: *"Do I buy this now, or stay above the next interest tier?"*
- **Skill Cash-Out Bonus (Balatro / Hades):** Clearing a floor with zero damage taken awards a **+12g Flawless Bonus** on top of the escalating floor-clear payout.
- **Skip-for-Gold (Slay the Spire / Balatro):** Between-floor relic spoils include a **"Skip (+15g)"** option when none of the 3 picks fit your build, converting unwanted RNG directly into shop purchasing power and interest.
- **Between-Floor Merchant Shop + Escalating Rerolls + Salvage:**
  - 2 relics + 2 dungeon supplies (healing tonics, max-HP elixir, keys, single-floor scrolls/whetstones/arcane crystals).
  - Balatro-style reroll button starting at `8g` (`+4g` per reroll within the same shop, resetting next floor; first reroll free with **Merchant's Ledger**).
  - Click any owned relic in the shop to salvage/sell it for 50% value when chasing a synergy or interest breakpoint.

## 2. Zelda-Inspired Dungeon & Shop Music
- **Modal Harmony (Koji Kondo / Ocarina of Time):**
  - The dungeon theme is written in **D Dorian** (`D–E–F–G–A–B–C`), the signature mode of *Song of Time* and *Serenade of Water*. The raised 6th (`B natural`) gives a mysterious, ancient, adventurous feel rather than flat despair.
  - Floor-clear fanfares resolve with a **Picardy third** (`D minor → D major`), echoing classic Zelda resolution cadences.
  - The merchant shop theme crossfades into a cozy, buoyant **G Mixolydian / D Major** tavern waltz (evoking *Kakariko Village* / *Beedle's Shop*).
- **Physical-Modeling Synthesis:** Karplus-Strong plucked Celtic harp and lute arpeggios, breathy wooden ocarina with delayed vibrato and attack chiff, deep cello fifths, hand drum, and stereo stone-cavern reverb.

## 3. Crunchy, Addictive Sound Effects
- **Layered Transients + Pitch Escalation (Balatro / Hades):**
  - Every tile reveal combines a dry slate/ceramic click with a resonant modal ping. Rapid clicks and flood-fill cascades step upward along a **D Dorian scale**, turning safe board openings into tactile musical runs.
  - Relic triggers play a snappy *pop-ting* paired with a physical bounce on the relic's HUD badge so synergies are heard and seen in sequence.
  - Distinct acoustic signatures for flags (cloth snap + pin clink), coins (metallic rupee shimmer), slimes (wet bubbly squelch + sword crunch), mines (sub-bass thump + stone crumble), and locks (iron tumbler clack + chord).

## 4. Visual Identity: Medieval Dungeon × Balatro Juice
- **Constraint-Driven Cohesion:** Crisp 32×32 pixel art rendered nearest-neighbor over an animated Balatro-inspired hypnotic dungeon swirl shader that shifts palette per floor (Amethyst Crypt → Mossy Catacomb → Flooded Vault → Cinder Forge → Obsidian Keep, plus warm Tavern Amber in the Shop).
- **Subtle CRT & Foil Shaders:** Always-on gentle scanline + vignette overlay (toggleable with `[C]`) and diagonal metallic foil shimmer on relic and shop cards.
- **Color-as-Label Language:** Ruby Red (HP/Danger), Royal Gold (Economy/Keys/Interest), Arcane Cyan (Active Tools), Emerald (Safe/Heal), Amethyst (Relics).
- **Juice Stack:** Radial cascade tile pop-in, spring-animated cards, hit-stop/screen-shake scaled to damage, rolling gold counter, relic trigger bounces, and particle bursts (stone crumbs, gold coins, slime droplets, fire sparks, arcane rings).
