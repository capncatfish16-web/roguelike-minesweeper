class_name Relics
extends RefCounted
## Static relic & shop supply database (22 Standard Relics + 3 Black Market Legendaries + 6 Supplies).
## Supports Masterwork +1 forging at the Peddler's Merchant Anvil!

const DEFS := {
	"heart_locket": {
		"name": "Heart Locket", "color": "fe5f55", "cost": 36, "rarity": "Uncommon",
		"desc": "+1 max HP and heal 1.",
		"up_desc": "+1: Gain an extra +2 max HP & heal 2 immediately on forge.",
	},
	"bomb_suit": {
		"name": "Bomb Suit", "color": "e68a3e", "cost": 42, "rarity": "Rare",
		"desc": "The first mine you hit each floor deals no damage.",
		"up_desc": "+1: Absorbs the first 2 mines you hit each floor.",
	},
	"lucky_charm": {
		"name": "Lucky Charm", "color": "50d890", "cost": 30, "rarity": "Common",
		"desc": "Your first click each floor opens a much larger safe area.",
		"up_desc": "+1: Huge safe opening (radius 3) + exposes 1 random mine on first click.",
	},
	"metal_detector": {
		"name": "Metal Detector", "color": "8fb8de", "cost": 34, "rarity": "Common",
		"desc": "After your first click each floor, 2 random mines are exposed and defused.",
		"up_desc": "+1: Exposes & defuses 4 random mines on first click.",
	},
	"skeleton_key": {
		"name": "Skeleton Key", "color": "f5c542", "cost": 36, "rarity": "Uncommon",
		"desc": "Gain 2 keys now, plus 1 key at the start of every floor.",
		"up_desc": "+1: Gain +2 keys at the start of every floor.",
	},
	"vampire_fang": {
		"name": "Vampire Fang", "color": "e04068", "cost": 38, "rarity": "Uncommon",
		"desc": "Defeating a slime heals 1 HP.",
		"up_desc": "+1: Defeating ANY slime OR goblin heals 1 HP.",
	},
	"thick_skin": {
		"name": "Thick Skin", "color": "b59268", "cost": 28, "rarity": "Common",
		"desc": "Slimes take 5 more turns (and goblins 4 more) between actions.",
		"up_desc": "+1: Slimes take +8 turns and goblins +6 turns between actions.",
	},
	"greed_idol": {
		"name": "Greed Idol", "color": "ffd166", "cost": 38, "rarity": "Uncommon",
		"desc": "Bonus gold from treasure, enemies & clears (2x Floors 1-4, 1.5x Floors 5-8).",
		"up_desc": "+1: Full 2x gold multiplier on ALL 8 floors!",
	},
	"healing_herb": {
		"name": "Healing Herb", "color": "4cd97b", "cost": 42, "rarity": "Rare",
		"desc": "Heal 1 HP at the start of every floor.",
		"up_desc": "+1: Heal 2 HP at the start of every floor.",
	},
	"iron_boots": {
		"name": "Iron Boots", "color": "8e9bb0", "cost": 28, "rarity": "Common",
		"desc": "Traps no longer trigger when stepped on.",
		"up_desc": "+1: Traps ignored AND stepping on one awards +8g scrap gold.",
	},
	"sharp_sword": {
		"name": "Sharp Sword", "color": "c9d6ff", "cost": 32, "rarity": "Common",
		"desc": "Your attacks deal 2 damage to enemies.",
		"up_desc": "+1: Your attacks deal 3 damage to enemies!",
	},
	"merchant_ledger": {
		"name": "Merchant Ledger", "color": "f4a261", "cost": 34, "rarity": "Uncommon",
		"desc": "Shop items & Anvil are 25% off, and your first reroll each floor is free.",
		"up_desc": "+1: 35% off Shop & Anvil + first 2 rerolls free!",
	},
	"golden_chalice": {
		"name": "Golden Chalice", "color": "ffda55", "cost": 40, "rarity": "Rare",
		"desc": "Earn +1g interest per 4g held (up to +15g cap instead of +8g).",
		"up_desc": "+1: Earn +1g per 3g held (up to +22g cap!).",
	},
	"flagsmith_belt": {
		"name": "Flagsmith's Belt", "color": "fe6d73", "cost": 30, "rarity": "Common",
		"desc": "+3 Flag Quiver capacity per floor, and +2g per unused flag on floor clear.",
		"up_desc": "+1: +6 Flag Quiver capacity & +4g per unused flag on floor clear!",
	},
	"goblin_snare": {
		"name": "Goblin Snare", "color": "9ee06e", "cost": 34, "rarity": "Uncommon",
		"desc": "Goblins steal 50% less gold, and slaying a goblin grants +12g bonus bounty.",
		"up_desc": "+1: Goblins steal 75% less gold & +22g bounty on goblin slay!",
	},
	"frostbite_charm": {
		"name": "Frostbite Charm", "color": "7fd6ff", "cost": 32, "rarity": "Uncommon",
		"desc": "Immune to Frost Slime Permafrost refreezing; Frost Slimes start +3t slower.",
		"up_desc": "+1: Immune to Frost refreeze & ALL slimes start +3t slower!",
	},
	"antidote_vial": {
		"name": "Antidote Vial", "color": "66f092", "cost": 28, "rarity": "Common",
		"desc": "Venom Spore Clouds never hide numbers, and slaying a Venom Slime heals 1 HP.",
		"up_desc": "+1: Blocks spores & heals 2 HP on Venom Slime slay!",
	},
	"warhammer": {
		"name": "Warhammer", "color": "d4ddf0", "cost": 44, "rarity": "Rare",
		"desc": "Melee attacks smash through Bone Slime visors AND Goblin Slime Shields!",
		"up_desc": "+1: Smashes armor/shields, deals +1 extra melee dmg & prevents Cinder burn!",
	},
	"lantern_echoes": {
		"name": "Lantern of Echoes", "color": "c78cff", "cost": 30, "rarity": "Uncommon",
		"desc": "Gain +10g whenever you uncover a Lore Trace; reveals 1 trace tile on first click.",
		"up_desc": "+1: +20g per Lore Trace & reveals 2 trace/safe tiles on first click!",
	},
	"scanner": {
		"name": "Scanner Orb", "color": "38b6ff", "active": true, "charges": 1, "cost": 44, "rarity": "Rare",
		"desc": "ACTIVE, 1/floor: safely reveal a 3x3 area. Dangers inside get flagged.",
		"up_desc": "+1: 2 charges per floor!",
	},
	"defuser": {
		"name": "Defuser Kit", "color": "4fd6d6", "active": true, "charges": 2, "cost": 40, "rarity": "Uncommon",
		"desc": "ACTIVE, 2/floor: probe a tile. A mine or trap there is defused safely.",
		"up_desc": "+1: 3 charges per floor!",
	},
	"aegis_buckler": {
		"name": "Aegis Buckler", "color": "f5c542", "active": true, "self_cast": true, "charges": 1, "cost": 42, "rarity": "Rare",
		"desc": "ACTIVE, 1/floor: raise a Barrier that blocks the next damage from ANY source.",
		"up_desc": "+1: 2 Barrier charges per floor!",
	},
	# --- Black Market Legendary Relics (Floors 5-8 Shops only!) ---
	"eclipse_crown": {
		"name": "Eclipse Crown", "color": "c78cff", "cost": 110, "rarity": "Legendary", "legendary": true,
		"desc": "LEGENDARY: All enemies start +4t slower; cornering ANY enemy triggers a free 3x3 safe shockwave reveal!",
		"up_desc": "+1: Enemies +6t slower, 3x3 corner shockwave, AND +10g per corner-kill!",
	},
	"wyrmfang_blade": {
		"name": "Wyrmfang Greatsword", "color": "e066ff", "cost": 95, "rarity": "Legendary", "legendary": true,
		"desc": "LEGENDARY: +2 melee damage, pierces Bone Visors & Goblin Shields, and blocks Cinder burn!",
		"up_desc": "+1: +3 melee damage, pierces armor/shields, blocks Cinder burn & heals +1 HP on melee kills!",
	},
	"sovereign_hourglass": {
		"name": "Sovereign's Hourglass", "color": "7fd6ff", "active": true, "self_cast": true, "charges": 1, "cost": 125, "rarity": "Legendary", "legendary": true,
		"desc": "LEGENDARY ACTIVE, 1/floor: Freeze ALL awake enemies for +6 turns and heal +1 HP!",
		"up_desc": "+1: 2 charges per floor! Freezes ALL awake enemies +8t and heals +1 HP!",
	},
	# --- Consumable Reward Fallbacks ---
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


static func is_legendary(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("legendary", false)


static func anvil_base_cost(id: String) -> int:
	if not DEFS.has(id):
		return 60
	var r: String = String(DEFS[id].get("rarity", "Common"))
	match r:
		"Legendary": return 85
		"Rare": return 70
		_: return 55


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


static func sell_value(id: String, upgraded: bool = false) -> int:
	var base := base_cost(id) + (anvil_base_cost(id) if upgraded else 0)
	return maxi(10, int(round(base * 0.5)))
