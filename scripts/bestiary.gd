class_name Bestiary
extends RefCounted
## Monster Almanac / Codex documenting every Slime variant, Goblin archetype,
## and Dungeon Hazard encountered across delves: lore, tactical tips, and weird fun facts!

const ORDER := [
	"slime_emerald", "slime_frost", "slime_venom", "slime_cinder", "slime_bone", "slime_gilded",
	"goblin_exile", "goblin_raider", "goblin_tamer", "goblin_burrower", "goblin_briber",
	"hazard_mine", "hazard_trap", "hazard_vault",
	"boss_vaelkor", "boss_kragmora", "boss_shardling",
	"boss_sovereign", "boss_eclipse_marshal", "boss_mini_mega", "boss_mega", "boss_vanguard_echo",
]

const ENTRIES := {
	"slime_emerald": {
		"name": "Emerald Ooze", "category": "SLIME", "sprite": "slime_awake.png", "color": "3ec464",
		"stats": "2–3 HP  •  10t Timer  •  1 DMG",
		"lore": "The oldest resident of the Amethyst Crypt. Born from mineral runoff and stray alchemical spills, these gelatinous blobs nap peacefully on carved flagstones until footsteps disturb an adjacent tile.",
		"tips": "Reveal every safe tile around an Emerald Ooze to corner and slay it for zero damage! Remember that living slimes add +1 to neighbouring stone numbers.",
		"fun_fact": "Tastes faintly like sour green apples and wet pennies. Three guild apprentices proved this; two regretted it.",
	},
	"slime_frost": {
		"name": "Frost Slime", "category": "SLIME", "sprite": "slime_frost.png", "color": "58c4ff",
		"stats": "2 HP  •  12t Timer  •  1 DMG  •  Permafrost Seal",
		"lore": "Crystalline slimes that drink straight from the Flooded Vaults' glacial aquifer. Their translucent cores chime softly like wind-blown icicles whenever they prepare to strike.",
		"tips": "Its attacks refreeze up to 2 nearby revealed tiles back into opaque icy stone! Mental-map its surroundings fast, or equip the Frostbite Charm to ignore Permafrost completely.",
		"fun_fact": "Frost Slimes hum at an exact 432 Hz pitch right before freezing flagstones — dwarven sappers used to tune their lutes to them.",
	},
	"slime_venom": {
		"name": "Venom Slime", "category": "SLIME", "sprite": "slime_venom.png", "color": "c466ff",
		"stats": "2 HP  •  9t Timer  •  1 DMG  •  Spore Cloud",
		"lore": "Fed on luminous warren mushrooms and stagnant crypt water, Venom Slimes belch drifting violet spore clouds that cling to nearby stone numbers.",
		"tips": "While awake, it masks an adjacent revealed number with '?' and prevents chording that tile. Kill or corner it quickly to clear the fog — or bring an Antidote Vial!",
		"fun_fact": "The little skull-shaped bubbles floating inside a Venom Slime aren't bones at all — just pockets of fermented mushroom gas with dramatic flair.",
	},
	"slime_cinder": {
		"name": "Cinder Slime", "category": "SLIME", "sprite": "slime_cinder.png", "color": "ff7b29",
		"stats": "2 HP  •  8t Timer (Fast!)  •  2 DMG!  •  Volatile Core",
		"lore": "Crusty basalt shells barely containing incandescent forge-magma. Cinder Slimes hiss with impatience and strike faster and twice as hard as ordinary oozes.",
		"tips": "NEVER finish a Cinder Slime with a melee attack if you can help it — its Volatile Core explodes for 1 burn damage! Corner it cleanly through deduction to smother its core safely.",
		"fun_fact": "Goblin raiders sometimes roast stolen chestnuts on sleeping Cinder Slimes, though they lose roughly two eyebrows per winter doing so.",
	},
	"slime_bone": {
		"name": "Bone Slime", "category": "SLIME", "sprite": "slime_bone_armored.png", "color": "c8c2d6",
		"stats": "3 HP  •  11t Timer  •  1 DMG  •  Visor Shell",
		"lore": "Resourceful ossuary oozes that crawled inside fallen knights' rusted steel helmets and ribcages, wearing ancient plate like oversized hermit crabs.",
		"tips": "Armored! It CANNOT be corner-killed until its visor is shattered by 1 melee hit (which deals 0 HP dmg). Pro tip: clear all safe tiles around it FIRST, then tap once to crack the visor — it collapses instantly with zero retaliation! Or bring a Warhammer.",
		"fun_fact": "Bone Slimes are fiercely proud of their visors and will spend hours polishing rust patches against damp dungeon pillars.",
	},
	"slime_gilded": {
		"name": "Gilded Mimic Slime", "category": "SLIME", "sprite": "slime_gilded.png", "color": "f5c542",
		"stats": "3 HP  •  7t Timer (Flees!)  •  0 DMG  •  Treasure Rush",
		"lore": "Shimmering royal-gold oozes sporting tiny scavenged crowns and bellies clinking with ancient mint coins. Easily startled and notoriously slippery.",
		"tips": "It never attacks your HP, but if its 7-turn timer hits 0, it tunnels away forever! Drop everything and corner or burst it down for a massive 25g + 1 Key jackpot.",
		"fun_fact": "They aren't actually greedy — gold coins just settle in their stomachs like chicken gizzard stones to help grind up crunchy cavern moss.",
	},
	"goblin_exile": {
		"name": "Exiled Goblin", "category": "GOBLIN", "sprite": "goblin_exile.png", "color": "9ee06e",
		"stats": "2 HP  •  9t Timer  •  Escalating Heist (4g+10% -> 7g+15% -> 10g+20%)  •  Pilfers Relic on Raid 3",
		"lore": "A ragged loner cast out from the underground mint-tribes. Wanders the upper catacombs clutching a rusty dirk, getting bolder and greedier with every uncontested raid.",
		"tips": "Every ignored raid raises BOTH its flat steal and purse percentage, and on Raid 3 it snatches one of your Relics! Corner or slay it to recover 100% of stolen gold + pilfered gear + bounty.",
		"fun_fact": "Tribal law banishes any young goblin who fails to steal at least one shiny brass button before its third winter.",
	},
	"goblin_raider": {
		"name": "Goblin Raider Pack", "category": "GOBLIN", "sprite": "goblin_raider.png", "color": "f5c542",
		"stats": "2 HP  •  9t Timer  •  Escalating Heist (5g+12% -> 9g+18% -> 13g+24%)  •  Pack Ambush & Raid 3 Pilfer",
		"lore": "Descendants of the Old Crown's forgotten mint-workers. Clad in dented iron caps, raiders hunt in tight clusters of two or three and share a sharp ear for jingling purses.",
		"tips": "Waking one alerts the whole pack! Attacking while packmates live triggers Pack Ambush (-5g & -1 HP). Corner them via deduction — the LAST lone raider panics and loses its counter-attack!",
		"fun_fact": "Pack raiders rank seniority strictly by how loudly their sacks jingle when they jump up and down.",
	},
	"goblin_tamer": {
		"name": "Goblin Slime-Tamer", "category": "GOBLIN", "sprite": "goblin_tamer.png", "color": "4be89c",
		"stats": "2 HP  •  9t Timer  •  Escalating Heist (5g+12% -> +4g/+6% per raid)  •  Symbiosis",
		"lore": "Clever goggle-wearing dungeon tinkers who bribe wild slimes with lantern tallow and mineral salts, forging an eerie glowing emerald tether of mutual protection.",
		"tips": "While its Bonded Slime lives, the Tamer has a Slime Shield blocking melee hits, and the Slime ticks faster & heals! Corner the Slime first — OR corner the Tamer to snap the tether and stun the Slime (+4t)!",
		"fun_fact": "Every Tamer gives their bonded slime an overly grand noble name like 'Sir Wobbles of the Third Cistern.'",
	},
	"goblin_burrower": {
		"name": "Burrow Slink", "category": "SPECIAL GOBLIN", "sprite": "goblin_burrower.png", "color": "ff9e42",
		"stats": "2 HP  •  8t Fast!  •  6g+15% -> 11g+22% (Pilfers Relic!) -> 16g+29% & PERMANENT ESCAPE!",
		"lore": "Soot-streaked goblin sappers wearing glowing amber mining headlamps and iron mole-picks. Unlike ordinary raiders, Burrow Slinks dig pre-rigged escape shafts straight beneath the dungeon masonry.",
		"tips": "TOP PRIORITY! On Raid 2 it pilfers one of your Relics and flashes a red ESC! warning. On Raid 3 it burrows away FOREVER with EVERY stolen coin and pilfered Relic, collapsing its tile into a Spike Trap! Hunt it down before Raid 3!",
		"fun_fact": "Burrow Slinks refuse to work without a lucky pebble tucked inside their left boot; without one, they insist the ceiling smells 'too crunchy.'",
	},
	"goblin_briber": {
		"name": "Gilded Herald", "category": "SPECIAL GOBLIN", "sprite": "goblin_briber.png", "color": "d580ff",
		"stats": "2 HP  •  9t Timer  •  4g+10% -> 7g+15% -> 10g+20%  •  Greed Bribe (Wakes 1 & Slimes -2t!)",
		"lore": "Swaggering court-criers of the subterranean mint-tribes draped in stolen purple velvet. They blow tarnished brass greed-horns and fling cursed coin-dust across the flagstones to whip dungeon monsters into a frenzy.",
		"tips": "Ignoring a Gilded Herald is lethal even if you don't care about gold: EVERY raid wakes a sleeping monster and slashes ALL awake Slime timers by -2 turns! Silence the Herald before Cinder and Frost Slimes swarm you!",
		"fun_fact": "Every Gilded Herald carries a miniature velvet pillow exclusively for resting their brass horn between raids.",
	},
	"hazard_mine": {
		"name": "Black-Iron Mine", "category": "HAZARD", "sprite": "mine.png", "color": "fe5f55",
		"stats": "1 HP Blast  •  Hidden",
		"lore": "Riveted black-iron spheres sown by Master Sapper Orin four centuries ago to seal the Geode Wyrm beneath the keep — and mysteriously re-armed every time a knight wakes.",
		"tips": "Your first click on every floor is always safe. Flag confirmed mines with right-click to chord adjacent numbers cleanly — and remember: clicking a flagged tile removes the flag and reveals it immediately!",
		"fun_fact": "The fuse sparks never actually go out — dwarven alchemists braided slow-burning glow-moss straight into the hemp cord.",
	},
	"hazard_trap": {
		"name": "Alarm Spike Trap", "category": "HAZARD", "sprite": "trap.png", "color": "ff6b6b",
		"stats": "Enrages Enemies (-4t)  •  1 DMG if empty",
		"lore": "Spring-loaded iron spikes coupled to a hollow brass clamor-bell buried beneath loose flagstones. Designed to alert every sentinel in the chamber.",
		"tips": "Counts toward stone numbers just like mines! Stepping on one wakes every monster on the floor and cuts 4 turns off their timers. Iron Boots render traps completely harmless.",
		"fun_fact": "The warning chimes are tuned to an eerie tritone interval specifically engineered to ruin a knight's concentration.",
	},
	"hazard_vault": {
		"name": "Gilded Dungeon Vault", "category": "HAZARD", "sprite": "vault.png", "color": "f5c542",
		"stats": "Requires 1 Key  •  Holds a Relic!",
		"lore": "Heavy brass-riveted treasury strongboxes bolted flush into the crypt floor. They do not count as dangers on neighbouring tiles — only pure locked opportunity.",
		"tips": "Save keys dropped by slimes, treasure, or the Peddler's Shop! Unlocking a vault awards a free random Relic right in the middle of the floor.",
		"fun_fact": "Nobody knows how full-sized knight's broadswords and iron boots fit inside a padlock box the width of a flagstone.",
	},
	# --- 12-Floor Boss Expansion Entries ---
	"boss_vaelkor": {
		"name": "Vaelkor, the Chained Colossus", "category": "BOSS", "sprite": "boss_vaelkor.png", "color": "c78cff",
		"requires_boss_defeat": "vaelkor",
		"shrouded_lore": "An immense amethyst geode wyrm bolted to the fourth vault's bedrock by colossal dwarven mooring chains. Its luminous ribs heave with an ancient breath that swallows entire corridors.",
		"stats": "6 HP  •  3 Chain Shields  •  3-Lane Amethyst Breath (7t->4t, 2 DMG)  •  Floor 4 Boss",
		"lore": "Once sealed as a living vault-door by Master Sapper Orin, Vaelkor has been stitched back together over and over by the Hollow Sovereign to test every knight who descends past the Flooded Vaults.",
		"tips": "Invulnerable while any Dwarven Anchor Pylon stands! Surround each Anchor orthogonally (open safe sides + flag any adjacent mines) to snap its chain, trigger a 3x3 safe burst, and prepare for Vaelkor to redirect its 3-lane breath onto the next Anchor and summon 2 reinforcements. Once all 3 chains snap, strike Vaelkor or reveal adjacent tiles to finish the Colossus!",
		"fun_fact": "Its three dwarven anchor chains are tuned a major third apart — when one snaps, the remaining two ring like cathedral bells for three floors up.",
	},
	"boss_kragmora": {
		"name": "Kragmora, the Pyrite Maw", "category": "BOSS", "sprite": "boss_kragmora.png", "color": "f5c542",
		"requires_boss_defeat": "kragmora",
		"shrouded_lore": "A titanic crystalline subterranean horror coiled inside the eighth floor's Harmonic Quarry. Swords glance helplessly off its fool's-gold carapace while the bedrock shudders on a relentless beat.",
		"stats": "8 HP  •  Unstoppable 9t Maw (2 DMG)  •  Melee Immune  •  5x5 Harmonic Zone  •  Floor 8 Boss",
		"lore": "Born where gold-vein pyrite fused with ancient sapper mines, Kragmora feeds on tremor and greed alike. Its internal harmonic chamber resonates violently whenever iron markers ring its buried explosives.",
		"tips": "100% immune to melee attacks and ALL timer slowdowns/freezes! Flag 3 true mines inside its 5x5 Harmonic Crystal Zone to trigger HARMONIC SHATTER (-2 Boss HP, reforms the 5x5 zone, and spawns 2 Shardlings). Never recklessly melee Shardlings — surround each with 4 orthogonal flags (including cleared-tile flags!) and keep all 4 flags in place to pin them down without accelerating Kragmora's 9t bite!",
		"fun_fact": "Miners swore Kragmora's jaws keep more accurate time than the Royal Observatory clock in the capital.",
	},
	"boss_shardling": {
		"name": "Pyrite Shardling", "category": "BOSS MINION", "sprite": "enemy_shardling.png", "color": "ffd166",
		"stats": "2 HP  •  4t VERY FAST!  •  1 DMG  •  Melee-Only  •  Flag-Lockable",
		"lore": "Skittering crystalline splinters shed by Kragmora whenever its Harmonic Zone shatters. Too dense to suffocate via cornering, their death-rattle vibrates straight through bedrock into the Maw.",
		"tips": "Immune to Corner-Kills, and killing one with melee slashes -3t off Kragmora's unstoppable attack timer! Instead, place flags (normal OR cleared-tile flags!) on all 4 orthogonal sides around a Shardling to PIN IT IN PLACE with zero penalty -- just keep all 4 flags planted, or it breaks free immediately!",
		"fun_fact": "When boxed in by four iron pennants, a Shardling simply tucks its crystalline legs underneath and hums a disappointed B-flat.",
	},
	"boss_sovereign": {
		"name": "The Hollow Sovereign", "category": "FINAL BOSS", "sprite": "boss_sovereign.png", "color": "b892ff",
		"requires_boss_defeat": "sovereign",
		"shrouded_lore": "Twin pale eyes floating above an obsidian throne at the bottom of the twelfth sanctum. The collector of unfinished heroes, architect of resetting mines, and warden of an endless dungeon loop.",
		"stats": "12 HP  •  3 Phases  •  10t->6t Wrath (2 DMG)  •  Shrouds, Mirror Rings, Soul-Vaults & Execution  •  Floor 12 Final Boss",
		"lore": "For centuries the Hollow Sovereign harvested every Vanguard sent to slay Vaelkor, resetting the flagstones and hanging fallen banners along the dark pillars — until one stubborn knight learned to read every number through shadow and mirror alike.",
		"tips": "NEVER melee the Sovereign before Execution (-2 HP, -2 Flags & retaliatory Shroud!). Phase 1 (12->8 HP): clear 80% of safe tiles twice while rescuing relics from Violet Soul-Vaults. Phase 2 (8->4 HP): clear 80% OR flag 2 mines inside a Mirror Ring (+1 Mirage / ODD-EVEN Parity), and manage the Eclipse Marshal wave. Phase 3 (4->1 HP): destroy both Adaptive M.E.G.A. juggernauts & corner-free your fallen Vanguard Echoes — then strike the broken Sovereign for the final EXECUTION!",
		"fun_fact": "Even with forty-two stolen knight helmets stacked in its gallery, the Sovereign could never figure out how to remove the dwarven stone numbers without collapsing its own sanctum.",
	},
	"boss_eclipse_marshal": {
		"name": "Eclipse Marshal", "category": "BOSS MINION", "sprite": "enemy_marshal.png", "color": "9b5de5",
		"stats": "3 HP  •  7t Timer  •  2 DMG  •  Leads 3-Monster Wave  •  10t Respawn",
		"lore": "A towering violet-armored lieutenant conjured during the Hollow Sovereign's second phase, rallying dungeon oozes and raiders in disciplined formation.",
		"tips": "Slaying or cornering the Eclipse Marshal INSTANTLY wipes every remaining wave monster on the board and grants +20g & +2 Flags — but ENRAGES the Sovereign (-2t timer)! It respawns every 10 turns until Phase 3.",
		"fun_fact": "Its plumed helmet is completely hollow — just swirling eclipse-ash shaped to look dignified.",
	},
	"boss_mini_mega": {
		"name": "Proto-M.E.G.A.", "category": "ELITE AUTOMATON", "sprite": "enemy_mini_mega.png", "color": "ff8a4c",
		"stats": "3 HP | 8t | 2 DMG | Anti-One-Shot Adapt & 3x3 Leap",
		"lore": "Compact obsidian-and-gold scout automatons forged by the Hollow Sovereign to patrol Floors 9 through 11. Built as nimble proving units before the Sanctum's towering twin M.E.G.A. juggernauts.",
		"tips": "Cannot be one-shot (max 2 DMG per hit)! Dealing 3+ raw DMG triggers Mini Adaptive Override (caps hit to 1 DMG, +1 Armor, -1t timer!). Every surviving hit triggers a Kinetic Leap that repositions it and scrambles a 3x3 patch of tiles. Corner it twice via deduction for a clean +14g bounty with zero retaliation!",
		"fun_fact": "Despite standing half the height of a Floor 12 M.E.G.A., every prototype carries a full-sized brass boiler whistle that squeaks like a kettle whenever it leaps.",
	},
	"boss_mega": {
		"name": "M.E.G.A. Automaton", "category": "BOSS JUGGERNAUT", "sprite": "enemy_mega.png", "color": "ff9e42",
		"stats": "5 HP  •  9t Timer  •  3 DMG!  •  2 DMG Cap  •  Adaptive Override & 5x5 Kinetic Leap",
		"lore": "Monolithic Eclipse-Gilded Automatons — twin clockwork titans forged from salvaged Vanguard armor and Sovereign obsidian to guard the final crucible.",
		"tips": "Cannot be one-shot (max 2 DMG per hit)! Striking for 3+ raw DMG triggers ADAPTIVE OVERRIDE (caps hit to 1 DMG, +1 permanent Armor, -2t timer!). Every surviving hit makes it KINETIC LEAP across the arena and scramble a 5x5 block of tiles! Killing one damages the Sovereign (-2 HP) and sends the surviving twin into Overdrive (+2 HP, +1 DMG, 7t). Destroy both to expose the Sovereign for Execution!",
		"fun_fact": "The acronym M.E.G.A. was stamped onto its chestplate by dwarven engineers who genuinely couldn't agree on whether the 'G' stood for Gilded or Gargantuan.",
	},
	"boss_vanguard_echo": {
		"name": "Corrupted Vanguard Echo", "category": "BOSS ECHO", "sprite": "echo_veyra.png", "color": "fe5f55",
		"stats": "2 HP  •  8t Timer  •  1 DMG  •  Bren / Mira / Veyra  •  Corner to FREE!",
		"lore": "Spectral reflections of your fallen Ironclad Vanguard companions — Bren Ironbeard, Archmage Mira, and Captain Veyra — bound into service by the Sovereign's final crucible.",
		"tips": "CORNER-KILL (Free via Minesweeper logic!) for massive Heroic Boons: Bren grants +2 Barrier & full Quiver; Mira dispels ALL Shrouds/Mirrors & unlocks ALL Sealed Relics; Veyra heals +2 HP & +1 permanent Sword DMG! Slaying them with melee gives only +15g/+1 Flag and inflicts a PERMANENT GUILT CURSE!",
		"fun_fact": "When freed by deduction instead of steel, each Echo snaps a crisp Ironclad Vanguard salute before dissolving into warm dawn-light.",
	},
}


static func is_boss_entry(id: String) -> bool:
	return ENTRIES.has(id) and String(ENTRIES[id].get("requires_boss_defeat", "")) != ""


static func required_boss_id(id: String) -> String:
	if not ENTRIES.has(id):
		return ""
	return String(ENTRIES[id].get("requires_boss_defeat", ""))


## Returns a display-safe copy of a Bestiary entry.
## For Boss entries (`requires_boss_defeat`), hides tactical tips & exact mechanics
## until `boss_defeated` is true (checked via `SaveManager.is_boss_defeated(boss_id)`).
static func get_display_entry(id: String, boss_defeated: bool = false) -> Dictionary:
	if not ENTRIES.has(id):
		return {}
	var e: Dictionary = ENTRIES[id].duplicate(true)
	var req := String(e.get("requires_boss_defeat", ""))
	if req != "" and not boss_defeated:
		e["mechanics_hidden"] = true
		e["stats"] = "??? HP  •  ??? Timer  •  Defeat to Reveal"
		e["lore"] = String(e.get("shrouded_lore", e.get("lore", "")))
		e["tips"] = "Defeat this Boss to record its weaknesses in the Almanac."
		e["fun_fact"] = "Records sealed until the Boss falls."
	else:
		e["mechanics_hidden"] = false
	return e


static func color_of(id: String) -> Color:
	if ENTRIES.has(id):
		return Color.html(String(ENTRIES[id]["color"]))
	return Color.WHITE
