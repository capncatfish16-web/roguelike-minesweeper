class_name Relics
extends RefCounted
## Static relic database. "active" relics are abilities with per-floor
## charges; "consumable" entries are one-shot rewards, not kept as relics.

const DEFS := {
	"heart_locket": {
		"name": "Heart Locket", "color": "e0445a",
		"desc": "+1 max HP and heal 1.",
	},
	"bomb_suit": {
		"name": "Bomb Suit", "color": "c9863a",
		"desc": "The first mine you hit each floor deals no damage.",
	},
	"lucky_charm": {
		"name": "Lucky Charm", "color": "6ad38a",
		"desc": "Your first click each floor opens a much larger safe area.",
	},
	"metal_detector": {
		"name": "Metal Detector", "color": "9fb4c7",
		"desc": "After your first click each floor, 2 random mines are exposed and defused.",
	},
	"skeleton_key": {
		"name": "Skeleton Key", "color": "e3b341",
		"desc": "Gain 2 keys now, plus 1 key at the start of every floor.",
	},
	"vampire_fang": {
		"name": "Vampire Fang", "color": "b03050",
		"desc": "Defeating a slime heals 1 HP.",
	},
	"thick_skin": {
		"name": "Thick Skin", "color": "8f7a5a",
		"desc": "Slimes take 5 more turns between attacks.",
	},
	"greed_idol": {
		"name": "Greed Idol", "color": "ffd166",
		"desc": "Treasure, slimes and floor clears give double gold.",
	},
	"healing_herb": {
		"name": "Healing Herb", "color": "4fbf7a",
		"desc": "Heal 1 HP at the start of every floor.",
	},
	"iron_boots": {
		"name": "Iron Boots", "color": "7a8496",
		"desc": "Traps no longer trigger when stepped on.",
	},
	"sharp_sword": {
		"name": "Sharp Sword", "color": "cfd8ff",
		"desc": "Your attacks deal 2 damage to slimes.",
	},
	"scanner": {
		"name": "Scanner Orb", "color": "7fd6ff", "active": true, "charges": 1,
		"desc": "ACTIVE, 1 per floor: safely reveal a 3x3 area. Dangers inside get flagged.",
	},
	"defuser": {
		"name": "Defuser Kit", "color": "4fd6d6", "active": true, "charges": 2,
		"desc": "ACTIVE, 2 per floor: probe a tile. A mine or trap there is defused instead of triggering.",
	},
	"bandage": {
		"name": "Bandage", "color": "9ad1a0", "consumable": true,
		"desc": "Heal 2 HP right now.",
	},
	"gold_pouch": {
		"name": "Gold Pouch", "color": "ffd166", "consumable": true,
		"desc": "Gain 30 gold right now.",
	},
}


static func is_active(id: String) -> bool:
	return DEFS[id].get("active", false)


static func is_consumable(id: String) -> bool:
	return DEFS[id].get("consumable", false)


static func color_of(id: String) -> Color:
	return Color.html(DEFS[id]["color"])
