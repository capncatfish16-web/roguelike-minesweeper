class_name Lore
extends RefCounted
## Worldbuilding notes and physical traces left across the dungeon by four groups:
## 1. "company"  - The Ironclad Vanguard (your own missing team)
## 2. "search"   - The Search Party sent after you vanished too long
## 3. "ancient"  - Long-lost delvers & original builders of the mines
## 4. "shadow"   - Other victims of the unknown shadowy third party (Hollow Sovereign)

const FACTIONS := {
	"company": {"label": "IRONCLAD COMPANY", "color": "fe5f55", "icon": "trace_company.png"},
	"search": {"label": "SEARCH PARTY", "color": "f5c542", "icon": "trace_search.png"},
	"ancient": {"label": "LONG-LOST DELVERS", "color": "50d890", "icon": "trace_ancient.png"},
	"shadow": {"label": "HOLLOW SOVEREIGN VICTIMS", "color": "b892ff", "icon": "trace_shadow.png"},
}

const TRACES := {
	"company_veyra_ribbon": {
		"faction": "company", "min_floor": 0, "max_floor": 2,
		"title": "Captain Veyra's Red Ribbon",
		"author": "Captain Veyra — Ironclad Vanguard",
		"text": "Aldric — if you wake, follow the red cloth downward. Whatever shattered the ceiling took Vaelkor's crystal heart while we bled. I dragged Mira toward the catacomb stairs. Stay alive.",
	},
	"company_mira_prayer": {
		"faction": "company", "min_floor": 1, "max_floor": 4,
		"title": "Shattered Lantern Glass",
		"author": "Mira, Cleric of the Dawn",
		"text": "My healing oil is spent. Veyra thinks the hooded stranger spared us by accident — I don't. It stood over Aldric for ten heartbeats, listening, as if measuring his breath.",
	},
	"company_bren_chart": {
		"faction": "company", "min_floor": 2, "max_floor": 5,
		"title": "Bren's Torn Sapper Chart",
		"author": "Bren Ironbeard — Company Sapper",
		"text": "Blasted traps! Half these iron mines weren't here when we marched down! Somebody re-armed the whole cathedral overnight. Mark every number twice, lad — and watch your coin purse around the green-skins.",
	},
	"company_standard": {
		"faction": "company", "min_floor": 5, "max_floor": 7,
		"title": "Splintered Vanguard Standard",
		"author": "Captain Veyra — Final Note",
		"text": "We reached the Obsidian Gallery, just Bren and I. The shadowy figure isn't guarding the Wyrm's corpse... it's feeding the dungeon to grow something worse. If you read this, don't avenge us. Escape.",
	},
	"search_torin_chalk": {
		"faction": "search", "min_floor": 0, "max_floor": 2,
		"title": "Fresh White Chalk Arrow",
		"author": "Scout Torin — Guild Rescue Squad",
		"text": "Day 14 since the Ironclad Vanguard missed muster. The Guildmaster thinks they took the Wyrm's hoard and bolted. Not a chance — I found Aldric's cracked pauldron at the gate. We're going in.",
	},
	"search_kael_lantern": {
		"faction": "search", "min_floor": 1, "max_floor": 4,
		"title": "Cracked Brass Search Lantern",
		"author": "Warden Kael — Rescue Captain",
		"text": "Day 19. We painted chalk arrows at every landing so we could retreat fast. Tonight the staircase behind us was solid stone. The crypt is herding us downward like sheep.",
	},
	"search_lin_tally": {
		"faction": "search", "min_floor": 3, "max_floor": 6,
		"title": "Scratch-Marked Ration Tin",
		"author": "Lin — Lantern Bearer",
		"text": "Counted four goblins sharing a single mossy room. One of them fed a cave slime scraps of lantern wick — and the slime wrapped around his chest like armor! Kill the slime cleanly or the little devils won't fall.",
	},
	"search_final_bell": {
		"faction": "search", "min_floor": 5, "max_floor": 7,
		"title": "Rusted Rescue Signal Bell",
		"author": "Scout Torin — Last Entry",
		"text": "No one else is coming for us. Two tall pale eyes watched from the archway while Kael's torch died. It never stepped into the light. It just waited for the mines to do the work.",
	},
	"ancient_orin_seal": {
		"faction": "ancient", "min_floor": 0, "max_floor": 3,
		"title": "Master Sapper's Brass Plaque",
		"author": "Master Sapper Orin, Year 412",
		"text": "By decree of the Old Crown, we sowed twelve hundred iron mines across these vaults to keep the Geode Wyrm entombed. Only a mind calm enough to read the stone numbers may pass unharmed.",
	},
	"ancient_cartographer": {
		"faction": "ancient", "min_floor": 2, "max_floor": 5,
		"title": "Moss-Eaten Field Journal",
		"author": "Cartographer Mael — 3rd Expedition",
		"text": "The goblins down here were once royal mint-slaves locked beneath the keep. Cast out one by one, they formed packs that still crave bright gold above meat. They even bribe the cave slimes to guard them.",
	},
	"ancient_peddler_rumor": {
		"faction": "ancient", "min_floor": 3, "max_floor": 6,
		"title": "Grease-Stained Ledger Page",
		"author": "Unknown Delver",
		"text": "Don't ask how the Camp Peddler slips between sealed floors with fresh tonics and relics. Pay his price, guard your interest coin, and never look beneath his hood.",
	},
	"ancient_ossuary_oath": {
		"faction": "ancient", "min_floor": 5, "max_floor": 7,
		"title": "Carved Bone Tablet",
		"author": "Oath of the Vault Wardens",
		"text": "The Wyrm was never the master of these depths — it was the lock. Whoever shatters the Wyrm wakes the Sovereign sleeping beneath its scales.",
	},
	"shadow_shard_1": {
		"faction": "shadow", "min_floor": 1, "max_floor": 3,
		"title": "Humming Obsidian Sliver",
		"author": "Scratched by a Shaking Hand",
		"text": "It never strikes a healthy party. It follows from the dark, silent as dust, until you spend your last potion on the boss. Then the ceiling cracks violet.",
	},
	"shadow_shard_2": {
		"faction": "shadow", "min_floor": 3, "max_floor": 5,
		"title": "Scorched Velvet Scrap",
		"author": "Sir Gareth of the Silver Pike",
		"text": "My company felled the Wyrm three winters ago — or so we swore. Then those twin pale eyes opened above us. Wait... if we slew it then, how was it alive when YOU arrived?",
	},
	"shadow_shard_3": {
		"faction": "shadow", "min_floor": 4, "max_floor": 7,
		"title": "Cracked Eclipse Mirror",
		"author": "Nameless Victim",
		"text": "The Sovereign collects unfinished knights. Each time one of us crawls awake on Floor 1, the mines reset, the vaults refill, and the hunt begins again.",
	},
	"shadow_shard_4": {
		"faction": "shadow", "min_floor": 6, "max_floor": 7,
		"title": "The Hollow Sovereign's Mark",
		"author": "Etched Directly Into Bedrock",
		"text": "Eight floors deep. Every fallen company's steel lies here, neatly arranged in rows. Clear the final sanctum — and force the shadow out of the dark.",
	},
}


static func color_of_faction(faction: String) -> Color:
	if FACTIONS.has(faction):
		return Color.html(FACTIONS[faction]["color"])
	return Color.WHITE


static func pick_for_floor(floor_idx: int, count: int, already_seen: Array[String], rng: RandomNumberGenerator) -> Array[String]:
	var fresh: Array[String] = []
	var fallback: Array[String] = []
	for key in TRACES.keys():
		var id: String = key
		var d: Dictionary = TRACES[id]
		if floor_idx >= int(d["min_floor"]) and floor_idx <= int(d["max_floor"]):
			if not already_seen.has(id):
				fresh.append(id)
			else:
				fallback.append(id)
	_shuffle(fresh, rng)
	_shuffle(fallback, rng)
	var out: Array[String] = []
	for id in fresh:
		if out.size() >= count:
			break
		out.append(id)
	for id in fallback:
		if out.size() >= count:
			break
		out.append(id)
	return out


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
