class_name Relics
extends RefCounted
## Static relic & shop supply database (22 Standard Relics + 3 Black Market Legendaries + 6 Supplies).
## Includes Masterwork +1 forge upgrades, icon-coded short_stats (UI-1), hover keywords (UI-2),
## and expanded boss-linked medieval dungeon lore for the Item Vault Codex [I]!

const KEYWORD_GLOSSARY := {
	"Corner-Kill": "Reveal every safe tile adjacent to an enemy to slay it cleanly for 0 damage.",
	"Masterwork": "Forged +1 at the Merchant's Anvil for a major permanent upgrade.",
	"Quiver": "Maximum flags you can place on a floor (75% of mines + bonuses). Cleared-tile flags draw from the same Quiver.",
	"Barrier": "Absorbs the next hit of damage from ANY source — mines, slimes, or Boss spells.",
	"Armor": "Blocks Corner-Kills and absorbs 1 melee hit until shattered (or smashed by Warhammer / Wyrmfang).",
	"Slime Shield": "Goblin Tamers deflect melee hits while their Bonded Slime lives.",
	"Permafrost": "Frost Slimes refreeze nearby revealed flagstones back into opaque icy stone.",
	"Spore Cloud": "Venom Slimes veil an adjacent revealed number as '?' and block chording.",
	"Volatile Core": "Cinder Slimes explode for 1 burn HP when slain by melee — corner them safely instead.",
	"Interest": "Bonus gold paid on floor clear for every step of unspent gold held in your purse.",
	"Black Market": "Hidden Legendary Pedestal unlocking in the Peddler's Camp from Floor 5 onward.",
	"Lore Trace": "Illustrated survivor relics buried on safe tiles revealing dungeon history & Boss clues.",
	"Soul-Vault": "Violet containment vault sealed by The Hollow Sovereign holding your captured relics or flags.",
}

const DEFS := {
	"heart_locket": {
		"name": "Heart Locket", "color": "fe5f55", "cost": 36, "rarity": "Uncommon",
		"desc": "+1 max HP and heal 1.",
		"up_desc": "+1: Gain an extra +2 max HP & heal 2 immediately on forge.",
		"short_stats": ["♥ +1 Max HP & Heal 1"],
		"up_short_stats": ["♥ +3 Max HP & Heal 3 Total"],
		"keywords": ["Masterwork"],
		"lore": "A hinged silver keepsake stamped with the Ironclad Vanguard crest. Captain Veyra carried its twin down to the twelfth vault; a warm pulse still ticks inside the clasp whenever the Hollow Sovereign's frost draws near.",
	},
	"bomb_suit": {
		"name": "Bomb Suit", "color": "e68a3e", "cost": 42, "rarity": "Rare",
		"desc": "The first mine you hit each floor deals no damage.",
		"up_desc": "+1: Absorbs the first 2 mines you hit each floor.",
		"short_stats": ["🛡 Block 1st Mine / Floor"],
		"up_short_stats": ["🛡 Block 2 Mines / Floor"],
		"keywords": ["Masterwork"],
		"lore": "Quilted dwarven blast-leather reinforced with riveted pyrite-iron plates mined above Kragmora's Quarry. Master Sapper Orin wore three layers while rigging Vaelkor's anchor chains — and still lost both eyebrows.",
	},
	"lucky_charm": {
		"name": "Lucky Charm", "color": "50d890", "cost": 30, "rarity": "Common",
		"desc": "Your first click each floor opens a much larger safe area.",
		"up_desc": "+1: Huge safe opening (radius 3) + exposes 1 random mine on first click.",
		"short_stats": ["✦ Radius-2 Safe Opening"],
		"up_short_stats": ["✦ Radius-3 Open  •  Reveal 1 Mine"],
		"keywords": ["Masterwork"],
		"lore": "A four-leaf clover pressed between two slivers of dungeon quartz. Veteran delvers swear mines quietly roll out of the way of whoever wears it.",
	},
	"metal_detector": {
		"name": "Metal Detector", "color": "8fb8de", "cost": 34, "rarity": "Common",
		"desc": "After your first click each floor, 2 random mines are exposed and defused.",
		"up_desc": "+1: Exposes & defuses 4 random mines on first click.",
		"short_stats": ["◎ Auto-Defuse 2 Mines / Floor"],
		"up_short_stats": ["◎ Auto-Defuse 4 Mines / Floor"],
		"keywords": ["Masterwork"],
		"lore": "A brass tuning fork magnetized with lodestone dust from the Harmonic Quarry. It hums a crisp F-sharp whenever black-iron shrapnel hides beneath a flagstone — the same pitch that makes Kragmora's crystals sing.",
	},
	"skeleton_key": {
		"name": "Skeleton Key", "color": "f5c542", "cost": 36, "rarity": "Uncommon",
		"desc": "Gain 2 keys now, plus 1 key at the start of every floor.",
		"up_desc": "+1: Gain +2 keys at the start of every floor.",
		"short_stats": ["🔑 +2 Keys Now  •  +1 / Floor"],
		"up_short_stats": ["🔑 +2 Keys Every Floor"],
		"keywords": ["Masterwork"],
		"lore": "Carved from an ancient vault-keeper's fingerbone and dipped in molten brass. Its teeth shift softly in your pocket to match whatever padlock lies ahead.",
	},
	"vampire_fang": {
		"name": "Vampire Fang", "color": "e04068", "cost": 38, "rarity": "Uncommon",
		"desc": "Defeating a slime heals 1 HP.",
		"up_desc": "+1: Defeating ANY slime OR goblin heals 1 HP.",
		"short_stats": ["♥ +1 HP on Slime Slay"],
		"up_short_stats": ["♥ +1 HP on Slime or Goblin Slay"],
		"keywords": ["Corner-Kill", "Masterwork"],
		"lore": "A needle-sharp crimson tooth recovered from the Sunken Ossuary. It drinks spilled essence from fallen monsters and knits the bearer's wounds shut.",
	},
	"thick_skin": {
		"name": "Thick Skin", "color": "b59268", "cost": 28, "rarity": "Common",
		"desc": "Slimes take 5 more turns (and goblins 4 more) between actions.",
		"up_desc": "+1: Slimes take +8 turns and goblins +6 turns between actions.",
		"short_stats": ["⏳ Slimes +5t  •  Goblins +4t"],
		"up_short_stats": ["⏳ Slimes +8t  •  Goblins +6t"],
		"keywords": ["Masterwork"],
		"lore": "A boiled-wyvern leather mantle smelling faintly of peat smoke and stubbornness. Monsters hesitate an extra beat before testing its scarred seams.",
	},
	"greed_idol": {
		"name": "Greed Idol", "color": "ffd166", "cost": 38, "rarity": "Uncommon",
		"desc": "Bonus gold from treasure, enemies & clears (2x Floors 1-4, 1.5x Floors 5-12).",
		"up_desc": "+1: Full 2x gold multiplier on ALL 12 floors!",
		"short_stats": ["🪙 2x Gold (F1-4)  •  1.5x (F5-12)"],
		"up_short_stats": ["🪙 2x Gold on ALL 12 Floors"],
		"keywords": ["Masterwork"],
		"lore": "A grinning solid-gold statuette worshipped by the Old Crown's mint-keepers. Every coin within twenty paces seems to roll downhill straight toward its smiling mouth.",
	},
	"healing_herb": {
		"name": "Healing Herb", "color": "4cd97b", "cost": 42, "rarity": "Rare",
		"desc": "Heal 1 HP at the start of every floor.",
		"up_desc": "+1: Heal 2 HP at the start of every floor.",
		"short_stats": ["♥ Heal +1 HP Each Floor"],
		"up_short_stats": ["♥ Heal +2 HP Each Floor"],
		"keywords": ["Masterwork"],
		"lore": "Luminous silver-mint harvested along the Fungal Warren's cold springs. Chewing a single leaf between stairwells turns aching ribs back to iron.",
	},
	"iron_boots": {
		"name": "Iron Boots", "color": "8e9bb0", "cost": 28, "rarity": "Common",
		"desc": "Traps no longer trigger when stepped on.",
		"up_desc": "+1: Traps ignored AND stepping on one awards +8g scrap gold.",
		"short_stats": ["🥾 Ignore All Alarm Traps"],
		"up_short_stats": ["🥾 Ignore Traps  •  +8g Scrap"],
		"keywords": ["Masterwork"],
		"lore": "Heavy sabatons cast with inch-thick sole plates. Spring-loaded crypt spikes simply bend flat beneath the heel with a dull metallic squeak.",
	},
	"sharp_sword": {
		"name": "Sharp Sword", "color": "c9d6ff", "cost": 32, "rarity": "Common",
		"desc": "Your attacks deal 2 damage to enemies.",
		"up_desc": "+1: Your attacks deal 3 damage to enemies!",
		"short_stats": ["⚔ +1 Melee DMG (2 Total)"],
		"up_short_stats": ["⚔ +2 Melee DMG (3 Total)"],
		"keywords": ["Masterwork"],
		"lore": "Sir Aldric's spare side-blade, honed on amethyst whetstones until the bevel sings in the dark. Clean steel for when deduction runs out of patience — though heed the M.E.G.A. automatons, who adapt against greedy swings.",
	},
	"merchant_ledger": {
		"name": "Merchant Ledger", "color": "f4a261", "cost": 34, "rarity": "Uncommon",
		"desc": "Shop items & Anvil are 25% off, and your first reroll each floor is free.",
		"up_desc": "+1: 35% off Shop & Anvil + first 2 rerolls free!",
		"short_stats": ["🏷 25% Off Shop  •  1 Free Reroll"],
		"up_short_stats": ["🏷 35% Off Shop  •  2 Free Rerolls"],
		"keywords": ["Masterwork", "Black Market"],
		"lore": "A leather-bound account book containing every secret discount code of the subterranean Peddler's Guild. Flashing its waxed seal makes even stingy merchants sweat.",
	},
	"golden_chalice": {
		"name": "Golden Chalice", "color": "ffda55", "cost": 40, "rarity": "Rare",
		"desc": "Earn +1g interest per 4g held (up to +15g cap instead of +8g).",
		"up_desc": "+1: Earn +1g per 3g held (up to +22g cap!).",
		"short_stats": ["🪙 +1g / 4g Interest (Cap 15g)"],
		"up_short_stats": ["🪙 +1g / 3g Interest (Cap 22g)"],
		"keywords": ["Interest", "Masterwork"],
		"lore": "An enchanted royal goblet from the castle treasury. Drop gold coins inside before descending the stairs and you'll wake to find fresh sovereigns minted at the bottom.",
	},
	"flagsmith_belt": {
		"name": "Flagsmith's Belt", "color": "fe6d73", "cost": 30, "rarity": "Common",
		"desc": "+3 Flag Quiver capacity per floor, and +2g per unused flag on floor clear.",
		"up_desc": "+1: +6 Flag Quiver capacity & +4g per unused flag on floor clear!",
		"short_stats": ["⚑ +3 Quiver Cap  •  +2g / Unused"],
		"up_short_stats": ["⚑ +6 Quiver Cap  •  +4g / Unused"],
		"keywords": ["Quiver", "Masterwork"],
		"lore": "A broad sapper's baldric stitched with brass pennant holsters. Quarry veterans prized extra iron flags above potions: four pennants planted around a Pyrite Shardling will silence its ticking jaws without waking Kragmora's fury.",
	},
	"goblin_snare": {
		"name": "Goblin Snare", "color": "9ee06e", "cost": 34, "rarity": "Uncommon",
		"desc": "Goblins steal 50% less gold, and slaying a goblin grants +12g bonus bounty.",
		"up_desc": "+1: Goblins steal 75% less gold & +22g bounty on goblin slay!",
		"short_stats": ["🪤 -50% Steal  •  +12g Bounty"],
		"up_short_stats": ["🪤 -75% Steal  •  +22g Bounty"],
		"keywords": ["Masterwork"],
		"lore": "A spring-loaded brass coin-pouch trap baited with painted pyrite doubloons from Kragmora's upper veins. Even the Hollow Sovereign's Eclipse Marshal sneers at the greedy raiders who still tumble straight into its jaws.",
	},
	"frostbite_charm": {
		"name": "Frostbite Charm", "color": "7fd6ff", "cost": 32, "rarity": "Uncommon",
		"desc": "Immune to Frost Slime Permafrost refreezing; Frost Slimes start +3t slower.",
		"up_desc": "+1: Immune to Frost refreeze & ALL slimes start +3t slower!",
		"short_stats": ["❄ Permafrost Immune  •  Frost +3t"],
		"up_short_stats": ["❄ Permafrost Immune  •  All Slimes +3t"],
		"keywords": ["Permafrost", "Masterwork"],
		"lore": "A tiny brazier-ember sealed forever inside glacial sapphire. It radiates dry forge-warmth across the stone grid, refusing to let permafrost seal your hard-won numbers.",
	},
	"antidote_vial": {
		"name": "Antidote Vial", "color": "66f092", "cost": 28, "rarity": "Common",
		"desc": "Venom Spore Clouds never hide numbers, and slaying a Venom Slime heals 1 HP.",
		"up_desc": "+1: Blocks spores & heals 2 HP on Venom Slime slay!",
		"short_stats": ["🧪 Block Spores  •  +1 HP on Venom"],
		"up_short_stats": ["🧪 Block Spores  •  +2 HP on Venom"],
		"keywords": ["Spore Cloud", "Masterwork"],
		"lore": "Arch-Apothecary Vess's prized emerald tincture. Tastes aggressively of crushed garlic and pine needles, yet cuts clean through toxic purple spore-fog.",
	},
	"warhammer": {
		"name": "Warhammer", "color": "d4ddf0", "cost": 44, "rarity": "Rare",
		"desc": "Melee attacks smash through Bone Slime visors AND Goblin Slime Shields!",
		"up_desc": "+1: Smashes armor/shields, deals +1 extra melee dmg & prevents Cinder burn!",
		"short_stats": ["🔨 Smash Armor & Slime Shields"],
		"up_short_stats": ["🔨 Smash Armor  •  +1 DMG  •  No Burn"],
		"keywords": ["Armor", "Slime Shield", "Volatile Core", "Masterwork"],
		"lore": "Bren Ironbeard's backup siege maul — forged to test Vaelkor's dwarven anchor bolts and crack M.E.G.A. chassis rivets. Too heavy for polite fencing, yet undefeated against stubborn bone visors and emerald slime-tethers.",
	},
	"lantern_echoes": {
		"name": "Lantern of Echoes", "color": "c78cff", "cost": 30, "rarity": "Uncommon",
		"desc": "Gain +10g whenever you uncover a Lore Trace; reveals 1 trace tile on first click.",
		"up_desc": "+1: +20g per Lore Trace & reveals 2 trace/safe tiles on first click!",
		"short_stats": ["🏮 +10g / Trace  •  Reveal 1 Trace"],
		"up_short_stats": ["🏮 +20g / Trace  •  Reveal 2 Traces"],
		"keywords": ["Lore Trace", "Masterwork"],
		"lore": "A violet-wick brass lantern once carried by Scout Torin. Its flame bends instinctively toward fallen warnings about Vaelkor's chains, Kragmora's crystal pit, and the Hollow Sovereign's mirror games.",
	},
	"scanner": {
		"name": "Scanner Orb", "color": "38b6ff", "active": true, "charges": 1, "cost": 44, "rarity": "Rare",
		"desc": "ACTIVE, 1/floor: safely reveal a 3x3 area. Dangers inside get flagged.",
		"up_desc": "+1: 2 charges per floor!",
		"short_stats": ["⚡ ACTIVE (1/fl): Safe 3×3 Reveal"],
		"up_short_stats": ["⚡ ACTIVE (2/fl): Safe 3×3 Reveal"],
		"keywords": ["Masterwork"],
		"lore": "Archmage Mira's pocket scrying sphere. One pulse sends silver ley-lines spiderwebbing across nine flagstones, exposing every safe step and marking hidden iron.",
	},
	"defuser": {
		"name": "Defuser Kit", "color": "4fd6d6", "active": true, "charges": 2, "cost": 40, "rarity": "Uncommon",
		"desc": "ACTIVE, 2/floor: probe a tile. A mine or trap there is defused safely.",
		"up_desc": "+1: 3 charges per floor!",
		"short_stats": ["⚡ ACTIVE (2/fl): Safe Tile Defuse"],
		"up_short_stats": ["⚡ ACTIVE (3/fl): Safe Tile Defuse"],
		"keywords": ["Masterwork"],
		"lore": "Fine copper pliers, a glass vial of fuse-oil, and a steady pair of sapper's tongs. Turns lethal black-iron spheres into harmless doorstops.",
	},
	"aegis_buckler": {
		"name": "Aegis Greatshield", "color": "f5c542", "active": true, "self_cast": true, "charges": 1, "cost": 42, "rarity": "Rare",
		"desc": "ACTIVE, 1/floor: raise a Barrier that blocks the next damage from ANY source.",
		"up_desc": "+1: 2 Barrier charges per floor!",
		"short_stats": ["⚡ ACTIVE (1/fl): +1 Barrier Block"],
		"up_short_stats": ["⚡ ACTIVE (2/fl): +1 Barrier Block"],
		"keywords": ["Barrier", "Masterwork"],
		"lore": "Captain Veyra's towering gilded greatshield, scarred straight down the boss by Vaelkor's amethyst deluge and the Hollow Sovereign's wrath. Plant its rim before a boss breath or lethal gamble and even catastrophe rebounds in golden sparks.",
	},
	# --- Black Market Legendary Relics (Floors 5-12 Shops!) ---
	"eclipse_crown": {
		"name": "Eclipse Crown", "color": "c78cff", "cost": 110, "rarity": "Legendary", "legendary": true,
		"desc": "LEGENDARY: All enemies start +4t slower; cornering ANY enemy triggers a free 3x3 safe shockwave reveal!",
		"up_desc": "+1: Enemies +6t slower, 3x3 corner shockwave, AND +10g per corner-kill!",
		"short_stats": ["👑 Enemies +4t  •  Corner 3×3 Burst"],
		"up_short_stats": ["👑 Enemies +6t  •  3×3 Burst & +10g"],
		"keywords": ["Corner-Kill", "Black Market", "Masterwork"],
		"lore": "A jagged circlet chipped from the Hollow Sovereign's own astral halo before it built the M.E.G.A. guardians. Time slows respectfully around its bearer — though Kragmora's seismic heartbeat refuses to bow to any crown.",
	},
	"wyrmfang_blade": {
		"name": "Wyrmfang Greatsword", "color": "e066ff", "cost": 95, "rarity": "Legendary", "legendary": true,
		"desc": "LEGENDARY: +2 melee damage, pierces Bone Visors & Goblin Shields, and blocks Cinder burn!",
		"up_desc": "+1: +3 melee damage, pierces armor/shields, blocks Cinder burn & heals +1 HP on melee kills!",
		"short_stats": ["⚔ +2 DMG  •  Pierce Armor & No Burn"],
		"up_short_stats": ["⚔ +3 DMG  •  Pierce & +1 HP / Kill"],
		"keywords": ["Armor", "Slime Shield", "Volatile Core", "Black Market", "Masterwork"],
		"lore": "Forged from a splinter of Vaelkor the Chained Colossus's dorsal crystal and quenched in the Cinder Forge. It cleaves bone armor and unchained wyrm-hide alike — yet strike a M.E.G.A. too greedily with it and the automaton will trigger Adaptive Override!",
	},
	"sovereign_hourglass": {
		"name": "Sovereign's Hourglass", "color": "7fd6ff", "active": true, "self_cast": true, "charges": 1, "cost": 125, "rarity": "Legendary", "legendary": true,
		"desc": "LEGENDARY ACTIVE, 1/floor: Freeze ALL awake enemies for +6 turns and heal +1 HP!",
		"up_desc": "+1: 2 charges per floor! Freezes ALL awake enemies +8t and heals +1 HP!",
		"short_stats": ["⚡ ACTIVE (1/fl): Freeze +6t & +1 HP"],
		"up_short_stats": ["⚡ ACTIVE (2/fl): Freeze +8t & +1 HP"],
		"keywords": ["Black Market", "Masterwork"],
		"lore": "Filled with luminescent sand scraped from the Hollow Sovereign's resetting flagstones on Floor 12. Flipping its obsidian frame stalls swarms and Eclipse Marshals mid-stride — only Kragmora's unstoppable quarry jaws ignore its pull.",
	},
	# --- Consumable Reward Fallbacks ---
	"bandage": {
		"name": "Bandage", "color": "6ad38a", "consumable": true, "cost": 18, "rarity": "Instant",
		"desc": "Heal 2 HP right now.",
		"short_stats": ["♥ Instant Heal +2 HP"],
		"keywords": [],
		"lore": "Clean linen soaked in warm clove oil. Simple, reliable, and worth more than rubies outside a Boss Sanctum.",
	},
	"gold_pouch": {
		"name": "Gold Pouch", "color": "ffd166", "consumable": true, "cost": 0, "rarity": "Instant",
		"desc": "Gain 25 gold right now.",
		"short_stats": ["🪙 Instant +25 Gold"],
		"keywords": [],
		"lore": "A heavy suede satchel stamped with the Old Crown's mint mark — just don't jingle it near a Burrow Slink.",
	},
}

const SUPPLIES := {
	"crimson_tonic": {
		"name": "Crimson Tonic", "color": "fe5f55", "cost": 14,
		"desc": "Heal 1 HP immediately.",
		"short_stats": ["♥ Instant Heal +1 HP"],
		"keywords": [],
		"lore": "A bitter ruby draught brewed by the Peddler over glowing coals. Burns going down, steadies shaking hands within seconds.",
	},
	"vitality_elixir": {
		"name": "Vitality Elixir", "color": "ff758f", "cost": 36,
		"desc": "+1 max HP and heal 1 immediately.",
		"short_stats": ["♥ +1 Max HP & Heal 1"],
		"keywords": [],
		"lore": "Distilled from deep-crypt heartroot and honeyed bone-marrow. Permanently tempers a delver's stamina for the deeper boss vaults.",
	},
	"iron_key": {
		"name": "Iron Key", "color": "f5c542", "cost": 16,
		"desc": "Gain +1 Key to unlock dungeon vaults.",
		"short_stats": ["🔑 +1 Dungeon Vault Key"],
		"keywords": [],
		"lore": "A heavy forged-iron master key salvaged from fallen treasury guards. Every locked strongbox hides a run-changing relic.",
	},
	"map_scroll": {
		"name": "Scout Scroll", "color": "7fd6ff", "cost": 18,
		"desc": "Exposes & defuses 2 random mines on the next floor.",
		"short_stats": ["◎ Next Floor: Defuse 2 Mines"],
		"keywords": [],
		"lore": "Charcoal floor-rubbings traded by surviving guild scouts, marking two guaranteed mine emplacements on the next landing.",
	},
	"whetstone": {
		"name": "Runed Whetstone", "color": "c9d6ff", "cost": 16,
		"desc": "+1 attack damage against enemies on the next floor.",
		"short_stats": ["⚔ Next Floor: +1 Melee DMG"],
		"keywords": [],
		"lore": "A chalky blue grinding stone etched with sharpening sigils. Keeps a blade razor-keen for one brutal floor before crumbling to dust.",
	},
	"arcane_battery": {
		"name": "Arcane Crystal", "color": "a675f5", "cost": 20,
		"desc": "+1 bonus charge to every active relic on the next floor.",
		"short_stats": ["⚡ Next Floor: +1 Active Charge"],
		"keywords": [],
		"lore": "A crackling amethyst splinter harvested from Vaelkor's chained vault. Overcharges orbs, kits, greatshields, and hourglasses alike.",
	},
}


static func get_short_lines(id: String, upgraded: bool = false) -> Array[String]:
	var out: Array[String] = []
	var def: Dictionary = DEFS[id] if DEFS.has(id) else (SUPPLIES[id] if SUPPLIES.has(id) else {})
	if def.is_empty():
		return out
	var key := "up_short_stats" if (upgraded and def.has("up_short_stats")) else "short_stats"
	if def.has(key):
		for line in def[key]:
			out.append(String(line))
	else:
		out.append(String(def.get("desc", "")))
	return out


static func get_keywords(id: String) -> Array[String]:
	var out: Array[String] = []
	var def: Dictionary = DEFS[id] if DEFS.has(id) else (SUPPLIES[id] if SUPPLIES.has(id) else {})
	if def.has("keywords"):
		for kw in def["keywords"]:
			out.append(String(kw))
	return out


static func get_keyword_desc(keyword: String) -> String:
	return String(KEYWORD_GLOSSARY.get(keyword, ""))


static func codex_relic_ids() -> Array[String]:
	var out: Array[String] = []
	for key in DEFS.keys():
		var id: String = String(key)
		if not is_consumable(id):
			out.append(id)
	return out


static func codex_supply_ids() -> Array[String]:
	var out: Array[String] = []
	for key in SUPPLIES.keys():
		out.append(String(key))
	return out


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
