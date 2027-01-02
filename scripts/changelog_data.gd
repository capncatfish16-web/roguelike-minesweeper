class_name ChangelogData
extends RefCounted
## Versioned release history for Delvesweeper's "What's New" modal & title badge.
## Ordered newest-first.

const CURRENT_VERSION := "2.0.2"

const ENTRIES: Array[Dictionary] = [
	{
		"version": "2.0.2",
		"date": "Jan 2, 2027",
		"title": "Shardling Unlock Fix, Recall All Flags, Proto-M.E.G.A. & Spell UI Polish",
		"highlights": [
			"Pyrite Shardling Lock Fix: Shardlings now stay pinned only while all 4 orthogonal flags remain in place -- removing any surrounding flag immediately lets the Shardling break free and resume its 4t countdown.",
			"Recall All Flags: added a one-click flag retrieval button that clears every unrevealed and cleared-tile flag on the board and returns them straight to your Flag Quiver.",
			"New Enemy -- Proto-M.E.G.A. (Floors 9-11): compact obsidian-and-gold scout automatons (3 HP | 8t | 2 DMG) with Anti-One-Shot Adaptive Override and 3x3 Kinetic Leaps to train knights before Floor 12's full M.E.G.A. juggernauts.",
			"Monster Almanac & Spell UI Polish: added the Proto-M.E.G.A. codex entry (22 total) and refined boss spell alert banners.",
		],
	},
	{
		"version": "2.0.1",
		"date": "Jan 2, 2027",
		"title": "UI Polish: Zero-Tofu Web Icons, Desktop Cards & Mobile Boss HUD",
		"highlights": [
			"Zero-Tofu Web Typography: replaced all unsupported browser emoji glyphs across cards, HUD pills, boss badges, and codex views with crisp built-in font tags.",
			"Desktop Overlay Overhaul: Starting Relic, Floor Spoils, and Peddler's Camp cards now sit side-by-side in clean horizontal rows with strict viewport height clamping so buttons never clip off-screen.",
			"Compact Mobile Top Bar & Quick-Menu: streamlined narrow portrait screens into 2 sleek HUD rows with a compact heart badge and a one-tap Menu modal for Codex, Save, Eco, Audio, and CRT controls.",
			"Ultra-Compact Mobile Boss HUD: condensed Vaelkor, Kragmora, and Hollow Sovereign boss strips into 2 tight lines and tightened bottom bars, reclaiming 260px+ of board space on phones.",
		],
	},
	{
		"version": "2.0.0",
		"date": "Jan 2, 2027",
		"title": "The Sovereign's Crucible — Boss Expansion & Mobile Eco",
		"highlights": [
			"Expanded 12-Floor Campaign with 3 Massive, Punishing Boss Arenas on Floors 4, 8, and 12.",
			"Boss 1 (Floor 4): Vaelkor, the Chained Colossus — 2x2 chained titan, 3 Dwarven Anchor Pylons, and 3-lane Amethyst Breath.",
			"Boss 2 (Floor 8): Kragmora, the Pyrite Maw — Melee-immune quarry horror, 5x5 Harmonic Crystal Shatter, unstoppable 9t jaws, and Flag-Lockable Shardlings.",
			"Final Boss (Floor 12): The Hollow Sovereign — 3-Phase battle with Eclipse Shrouds, Mirror Rings, Soul-Vault Relic Seals, Eclipse Marshal waves, Adaptive M.E.G.A. juggernauts, Corrupted Vanguard Echoes, and Execution Finisher!",
			"Climactic Anime Victory Outro & Custom Boss OST tracks.",
			"Flag Mechanics Overhaul: tapping a flagged tile now unflags & immediately reveals it; you can now place tactical marker flags on already-cleared tiles!",
			"UI-1/2/3 Overhaul: Icon-coded Relic Cards, Auto-Keyword Hover Popovers, Relic Dock, and Aegis Greatshield rename with expanded boss-linked lore.",
			"Hidden Boss Bestiary entries unlock full tactical weaknesses only after defeating each Boss, plus 9 Foreshadowing Lore Traces.",
			"Mobile Thermal Eco Mode (Auto / On / Off) persisted across sessions & Audio Overhaul.",
		],
	},
	{
		"version": "1.4.0",
		"date": "Jan 2, 2027",
		"title": "Mobile Pinch-to-Zoom & Studio Overhaul",
		"highlights": [
			"Smooth 2-finger pinch-to-zoom (1.0x–3.0x) and single-finger pan on zoomed boards.",
			"Refined mobile HUD layout, crisp touch hitboxes, and hold-to-flag ergonomics.",
			"Expanded automated test coverage for touch gestures and coordinate mapping.",
		],
	},
	{
		"version": "1.3.0",
		"date": "Jan 1, 2027",
		"title": "Anime Intro, Auto-Save & Item Vault Codex",
		"highlights": [
			"Multi-panel illustrated Anime Intro cutscene telling the fall of the Ironclad Vanguard.",
			"Crash-proof atomic Auto-Save & Resume supporting mid-floor and mid-shop recovery.",
			"Item Vault Codex [I] documenting all 25 Relics, Masterwork +1 upgrades, and 6 Supplies with medieval lore.",
		],
	},
	{
		"version": "1.2.0",
		"date": "Jan 1, 2027",
		"title": "Quiver Cap, Escalating Goblins & Black Market",
		"highlights": [
			"Flag Quiver Cap: limited flags per floor — manage your quiver or equip Flagsmith's Belt.",
			"Escalating Flat + % Goblin Heists, Raid 3 Relic Pilfering, Burrow Slinks, and Gilded Heralds.",
			"Merchant's Anvil Masterwork +1 Forging & Black Market Legendary Relics (Eclipse Crown, Wyrmfang Greatsword, Sovereign's Hourglass).",
		],
	},
	{
		"version": "1.1.0",
		"date": "Jan 1, 2027",
		"title": "6 Slime Variants, Symbiosis & Illustrated Journal",
		"highlights": [
			"6 distinct Slime variants: Emerald, Frost (Permafrost), Venom (Spore Cloud), Cinder (Volatile Core), Bone (Visor Shell), and Gilded Mimic.",
			"Goblin Slime-Tamer Symbiosis, Pack Ambushes, and 24 illustrated Lore Traces across 4 factions.",
			"Monster Almanac / Bestiary [B] tracking sightings, kills, and corner-kills.",
		],
	},
]


static func latest() -> Dictionary:
	return ENTRIES[0] if not ENTRIES.is_empty() else {}


static func has_unseen_update(last_seen_version: String) -> bool:
	return last_seen_version != CURRENT_VERSION
