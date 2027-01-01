class_name Slimes
extends RefCounted
## Database of all 6 approved Slime variants: colors, stats, timers, and abilities.

const DEFS := {
	"emerald": {
		"name": "Emerald Ooze", "color": "3ec464",
		"hp": 2, "period": 10, "damage": 1, "armor": false, "flees": false,
		"ability": "Sleeper",
		"desc": "Sleeps until disturbed. Corner it by revealing all safe neighbours to slay free.",
	},
	"frost": {
		"name": "Frost Slime", "color": "58c4ff",
		"hp": 2, "period": 12, "damage": 1, "armor": false, "flees": false,
		"ability": "Permafrost Seal",
		"desc": "Attacks for 1 HP and refreezes 2 nearby revealed tiles back into icy stone.",
	},
	"cinder": {
		"name": "Cinder Slime", "color": "ff7b29",
		"hp": 2, "period": 8, "damage": 2, "armor": false, "flees": false,
		"ability": "Volatile Core",
		"desc": "Fast & deals 2 HP! Explodes for 1 burn dmg if melee-slain — corner it safely!",
	},
	"venom": {
		"name": "Venom Slime", "color": "c466ff",
		"hp": 2, "period": 9, "damage": 1, "armor": false, "flees": false,
		"ability": "Spore Cloud",
		"desc": "While awake, obscures an adjacent number with a toxic '?' mist until slain.",
	},
	"bone": {
		"name": "Bone Slime", "color": "c8c2d6",
		"hp": 3, "period": 11, "damage": 1, "armor": true, "flees": false,
		"ability": "Visor Shell",
		"desc": "Armored! First melee hit cracks its visor (0 dmg); cannot be corner-killed until cracked.",
	},
	"gilded": {
		"name": "Gilded Mimic", "color": "f5c542",
		"hp": 3, "period": 7, "damage": 0, "armor": false, "flees": true,
		"ability": "Treasure Rush",
		"desc": "Flees in 7 turns! Slay or corner it before 0t for a 25g + 1 Key jackpot.",
	},
}


static func get_def(stype: String) -> Dictionary:
	return DEFS[stype] if DEFS.has(stype) else DEFS["emerald"]


static func color_of(stype: String) -> Color:
	return Color.html(String(get_def(stype)["color"]))
