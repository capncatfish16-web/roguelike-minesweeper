class_name Bestiary
extends RefCounted
## Monster Almanac / Codex documenting every Slime variant, Goblin archetype,
## and Dungeon Hazard encountered across delves: lore, tactical tips, and weird fun facts!

const ORDER := [
	"slime_emerald", "slime_frost", "slime_venom", "slime_cinder", "slime_bone", "slime_gilded",
	"goblin_exile", "goblin_raider", "goblin_tamer", "goblin_burrower", "goblin_briber",
	"hazard_mine", "hazard_trap", "hazard_vault",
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
		"stats": "2 HP  •  9t Timer  •  Escalating Heist (4g+10% → 7g+15% → 10g+20%)  •  Pilfers Relic on Raid 3",
		"lore": "A ragged loner cast out from the underground mint-tribes. Wanders the upper catacombs clutching a rusty dirk, getting bolder and greedier with every uncontested raid.",
		"tips": "Every ignored raid raises BOTH its flat steal and purse percentage, and on Raid 3 it snatches one of your Relics! Corner or slay it to recover 100% of stolen gold + pilfered gear + bounty.",
		"fun_fact": "Tribal law banishes any young goblin who fails to steal at least one shiny brass button before its third winter.",
	},
	"goblin_raider": {
		"name": "Goblin Raider Pack", "category": "GOBLIN", "sprite": "goblin_raider.png", "color": "f5c542",
		"stats": "2 HP  •  9t Timer  •  Escalating Heist (5g+12% → 9g+18% → 13g+24%)  •  Pack Ambush & Raid 3 Pilfer",
		"lore": "Descendants of the Old Crown's forgotten mint-workers. Clad in dented iron caps, raiders hunt in tight clusters of two or three and share a sharp ear for jingling purses.",
		"tips": "Waking one alerts the whole pack! Attacking while packmates live triggers Pack Ambush (-5g & -1 HP). Corner them via deduction — the LAST lone raider panics and loses its counter-attack!",
		"fun_fact": "Pack raiders rank seniority strictly by how loudly their sacks jingle when they jump up and down.",
	},
	"goblin_tamer": {
		"name": "Goblin Slime-Tamer", "category": "GOBLIN", "sprite": "goblin_tamer.png", "color": "4be89c",
		"stats": "2 HP  •  9t Timer  •  Escalating Heist (5g+12% → +4g/+6% per raid)  •  Symbiosis",
		"lore": "Clever goggle-wearing dungeon tinkers who bribe wild slimes with lantern tallow and mineral salts, forging an eerie glowing emerald tether of mutual protection.",
		"tips": "While its Bonded Slime lives, the Tamer has a Slime Shield blocking melee hits, and the Slime ticks faster & heals! Corner the Slime first — OR corner the Tamer to snap the tether and stun the Slime (+4t)!",
		"fun_fact": "Every Tamer gives their bonded slime an overly grand noble name like 'Sir Wobbles of the Third Cistern.'",
	},
	"goblin_burrower": {
		"name": "Burrow Slink", "category": "SPECIAL GOBLIN", "sprite": "goblin_burrower.png", "color": "ff9e42",
		"stats": "2 HP  •  8t Fast!  •  6g+15% → 11g+22% (Pilfers Relic!) → 16g+29% & PERMANENT ESCAPE!",
		"lore": "Soot-streaked goblin sappers wearing glowing amber mining headlamps and iron mole-picks. Unlike ordinary raiders, Burrow Slinks dig pre-rigged escape shafts straight beneath the dungeon masonry.",
		"tips": "TOP PRIORITY! On Raid 2 it pilfers one of your Relics and flashes a red ESC! warning. On Raid 3 it burrows away FOREVER with EVERY stolen coin and pilfered Relic, collapsing its tile into a Spike Trap! Hunt it down before Raid 3!",
		"fun_fact": "Burrow Slinks refuse to work without a lucky pebble tucked inside their left boot; without one, they insist the ceiling smells 'too crunchy.'",
	},
	"goblin_briber": {
		"name": "Gilded Herald", "category": "SPECIAL GOBLIN", "sprite": "goblin_briber.png", "color": "d580ff",
		"stats": "2 HP  •  9t Timer  •  4g+10% → 7g+15% → 10g+20%  •  Greed Bribe (Wakes 1 & Slimes -2t!)",
		"lore": "Swaggering court-criers of the subterranean mint-tribes draped in stolen purple velvet. They blow tarnished brass greed-horns and fling cursed coin-dust across the flagstones to whip dungeon monsters into a frenzy.",
		"tips": "Ignoring a Gilded Herald is lethal even if you don't care about gold: EVERY raid wakes a sleeping monster and slashes ALL awake Slime timers by -2 turns! Silence the Herald before Cinder and Frost Slimes swarm you!",
		"fun_fact": "Every Gilded Herald carries a miniature velvet pillow exclusively for resting their brass horn between raids.",
	},
	"hazard_mine": {
		"name": "Black-Iron Mine", "category": "HAZARD", "sprite": "mine.png", "color": "fe5f55",
		"stats": "1 HP Blast  •  Hidden",
		"lore": "Riveted black-iron spheres sown by Master Sapper Orin four centuries ago to seal the Geode Wyrm beneath the keep — and mysteriously re-armed every time a knight wakes.",
		"tips": "Your first click on every floor is always safe. Flag confirmed mines with right-click to chord adjacent numbers cleanly, or disarm suspects with the Defuser Kit & Bomb Suit.",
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
}


static func color_of(id: String) -> Color:
	if ENTRIES.has(id):
		return Color.html(String(ENTRIES[id]["color"]))
	return Color.WHITE
