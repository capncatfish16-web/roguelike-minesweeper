class_name Relics
extends RefCounted
## Static relic & shop supply database (21 Relics + 6 Supplies!).

const DEFS := {
	"heart_locket": {
		"name": "Heart Locket", "color": "fe5f55", "cost": 36, "rarity": "Uncommon",
		"desc": "+1 max HP and heal 1.",
	},
	"bomb_suit": {
		"name": "Bomb Suit", "color": "e68a3e", "cost": 42, "rarity": "Rare",
		"desc": "The first mine you hit each floor deals no damage.",
	},
	"lucky_charm": {
		"name": "Lucky Charm", "color": "50d890", "cost": 30, "rarity": "Common",
		"desc": "Your first click each floor opens a much larger safe area.",
	},
	"metal_detector": {
		"name": "Metal Detector", "color": "8fb8de", "cost": 34, "rarity": "Common",
		"desc": "After your first click each floor, 2 random mines are exposed and defused.",
	},
	"skeleton_key": {
		"name": "Skeleton Key", "color": "f5c542", "cost": 36, "rarity": "Uncommon",
		"desc": "Gain 2 keys now, plus 1 key at the start of every floor.",
	},
	"vampire_fang": {
		"name": "Vampire Fang", "color": "e04068", "cost": 38, "rarity": "Uncommon",
		"desc": "Defeating a slime heals 1 HP.",
	},
	"thick_skin": {
		"name": "Thick Skin", "color": "b59268", "cost": 28, "rarity": "Common",
		"desc": "Slimes take 5 more turns (and goblins 4 more) between actions.",
	},
	"greed_idol": {
		"name": "Greed Idol", "color": "ffd166", "cost": 38, "rarity": "Uncommon",
		"desc": "Treasure, enemies, floor clears & flawless bonuses give double gold.",
	},
	"healing_herb": {
		"name": "Healing Herb", "color": "4cd97b", "cost": 42, "rarity": "Rare",
		"desc": "Heal 1 HP at the start of every floor.",
	},
	"iron_boots": {
		"name": "Iron Boots", "color": "8e9bb0", "cost": 28, "rarity": "Common",
		"desc": "Traps no longer trigger when stepped on.",
	},
	"sharp_sword": {
		"name": "Sharp Sword", "color": "c9d6ff", "cost": 32, "rarity": "Common",
		"desc": "Your attacks deal 2 damage to enemies.",
	},
	"merchant_ledger": {
		"name": "Merchant Ledger", "color": "f4a261", "cost": 34, "rarity": "Uncommon",
		"desc": "Shop items are 25% off, and your first shop reroll each floor is free.",
	},
	"golden_chalice": {
		"name": "Golden Chalice", "color": "ffda55", "cost": 40, "rarity": "Rare",
		"desc": "Earn +1g interest per 4g held (up to +15g cap instead of +8g).",
	},
	"goblin_snare": {
		"name": "Goblin Snare", "color": "9ee06e", "cost": 34, "rarity": "Uncommon",
		"desc": "Goblins steal 50% less gold, and slaying a goblin grants +12g bonus bounty.",
	},
	"frostbite_charm": {
		"name": "Frostbite Charm", "color": "7fd6ff", "cost": 32, "rarity": "Uncommon",
		"desc": "Immune to Frost Slime Permafrost refreezing; Frost Slimes start +3t slower.",
	},
	"antidote_vial": {
		"name": "Antidote Vial", "color": "66f092", "cost": 28, "rarity": "Common",
		"desc": "Venom Spore Clouds never hide numbers, and slaying a Venom Slime heals 1 HP.",
	},
	"warhammer": {
		"name": "Warhammer", "color": "d4ddf0", "cost": 44, "rarity": "Rare",
		"desc": "Melee attacks smash through Bone Slime visors AND Goblin Slime Shields!",
	},
	"lantern_echoes": {
		"name": "Lantern of Echoes", "color": "c78cff", "cost": 30, "rarity": "Uncommon",
		"desc": "Gain +10g whenever you uncover a Lore Trace; reveals 1 safe tile on first click.",
	},
	"scanner": {
		"name": "Scanner Orb", "color": "38b6ff", "active": true, "charges": 1, "cost": 44, "rarity": "Rare",
		"desc": "ACTIVE, 1/floor: safely reveal a 3x3 area. Dangers inside get flagged.",
	},
	"defuser": {
		"name": "Defuser Kit", "color": "4fd6d6", "active": true, "charges": 2, "cost": 40, "rarity": "Uncommon",
		"desc": "ACTIVE, 2/floor: probe a tile. A mine or trap there is defused safely.",
	},
	"aegis_buckler": {
		"name": "Aegis Buckler", "color": "f5c542", "active": true, "self_cast": true, "charges": 1, "cost": 42, "rarity": "Rare",
		"desc": "ACTIVE, 1/floor: raise a Barrier that blocks the next damage from ANY source.",
	},
	"bandage": {
		"name": "Bandage", "color": "6ad38a", "consumable": true, "cost": 18, "rarity": "Instant",
		"desc": "Heal 2 HP right now.",
	},
	"gold_pouch": {
		"name": "Gold Pouch", "color": "ffd166", "consumable": true, "cost": 0, "rarity": "Instant",
		"desc": "Gain 25 gold right now.",
	},
}

const SUPPLIES := {
	"crimson_tonic": {
		"name": "Crimson Tonic", "color": "fe5f55", "cost": 14,
		"desc": "Heal 1 HP immediately.",
	},
	"vitality_elixir": {
		"name": "Vitality Elixir", "color": "ff758f", "cost": 36,
		"desc": "+1 max HP and heal 1 immediately.",
	},
	"iron_key": {
		"name": "Iron Key", "color": "f5c542", "cost": 16,
		"desc": "Gain +1 Key to unlock dungeon vaults.",
	},
	"map_scroll": {
		"name": "Scout Scroll", "color": "7fd6ff", "cost": 18,
		"desc": "Exposes & defuses 2 random mines on the next floor.",
	},
	"whetstone": {
		"name": "Runed Whetstone", "color": "c9d6ff", "cost": 16,
		"desc": "+1 attack damage against enemies on the next floor.",
	},
	"arcane_battery": {
		"name": "Arcane Crystal", "color": "a675f5", "cost": 20,
		"desc": "+1 bonus charge to every active relic on the next floor.",
	},
}


static func is_active(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("active", false)


static func is_self_cast(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("self_cast", false)


static func is_consumable(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("consumable", false)


static func color_of(id: String) -> Color:
	if DEFS.has(id):
		return Color.html(DEFS[id]["color"])
	if SUPPLIES.has(id):
		return Color.html(SUPPLIES[id]["color"])
	return Color.WHITE


static func base_cost(id: String) -> int:
	if DEFS.has(id):
		return int(DEFS[id].get("cost", 30))
	if SUPPLIES.has(id):
		return int(SUPPLIES[id].get("cost", 16))
	return 20


static func sell_value(id: String) -> int:
	return maxi(10, int(round(base_cost(id) * 0.5)))
