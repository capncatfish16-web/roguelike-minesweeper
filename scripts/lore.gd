class_name Lore
extends RefCounted
## 24 expanded, illustrated worldbuilding fragments across 4 factions.
## No floor spoilers — each run spawns a randomized count & selection so
## every delve uncovers different pieces of the dungeon's mystery.

const FACTIONS := {
	"company": {"label": "IRONCLAD COMPANY", "color": "fe5f55", "icon": "trace_company.png"},
	"search": {"label": "SEARCH PARTY", "color": "f5c542", "icon": "trace_search.png"},
	"ancient": {"label": "LONG-LOST DELVERS", "color": "50d890", "icon": "trace_ancient.png"},
	"shadow": {"label": "HOLLOW SOVEREIGN VICTIMS", "color": "b892ff", "icon": "trace_shadow.png"},
}

const TRACES := {
	"company_veyra_ribbon": {
		"faction": "company", "art": "art_ribbon.png",
		"title": "Captain Veyra's Bloodied Ribbon",
		"author": "Captain Veyra — Ironclad Vanguard",
		"teaser": "A torn strip of crimson silk knotted around a crumpled wax-sealed note...",
		"text": "Aldric — if your stubborn skull survived that ceiling collapse, tie this to your wrist and follow our trail downward.\n\nWhatever tore through the cathedral roof didn't care about our steel. It stepped right past Bren's axe, reached straight into Vaelkor's chest, and ripped out the crystal heart while the beast was still twitching. Mira's left leg is badly broken, so I'm dragging her toward the lower cistern stairs where the air is colder.\n\nDo not look back at the upper gate. The masonry sealed shut behind us like jaws.",
	},
	"company_mira_lantern": {
		"faction": "company", "art": "art_lantern_broken.png",
		"title": "Shattered Dawn Lantern",
		"author": "Mira, Cleric of the Dawn",
		"teaser": "Smelling faintly of consecrated oil and ozone, with notes scratched inside the brass lid...",
		"text": "My last flask of dawn-oil went out an hour ago. The glass cracked when the shockwave hit, yet the brass frame is still strangely warm.\n\nVeyra swears the hooded figure spared you by accident because you lay buried under rubble. She is wrong. I watched it through the dust before I passed out. It stood directly over you for ten slow heartbeats, head tilted, listening to your breathing as if judging whether you were ripe.\n\nIf you find my prayer beads further down, keep them. Light doesn't seem to frighten it, only stubbornness.",
	},
	"company_bren_chart": {
		"faction": "company", "art": "art_chart.png",
		"title": "Bren's Torn Sapper Chart",
		"author": "Bren Ironbeard — Company Sapper",
		"teaser": "Grid lines smeared with soot, frantic red X's, and dwarf-cursed margin notes...",
		"text": "Blasted, thrice-cursed masonry! Half these black-iron mines weren't even laid when we marched down the Amethyst Steps! Somebody — or something — re-armed the entire dungeon floor while we were out cold.\n\nLad, trust the carved flagstone numbers with your life. The old dwarven wardens cut resonant channels into every slab so a trained ear hears how many threats sit adjacent. Watch your gold pouch around the cave goblins too; the little rats don't even eat meat anymore, they just hoard bright coin and bribe the slimes to play bodyguard.",
	},
	"company_standard": {
		"faction": "company", "art": "art_banner.png",
		"title": "Splintered Vanguard Standard",
		"author": "Captain Veyra — Final Entry",
		"teaser": "Half a broken spear shaft wrapped in the shredded gold-and-crimson crest of your company...",
		"text": "Just Bren and me left upright now. We hid Mira inside a dry alcove behind a locked vault — if you still carry a spare iron key, check every padlock you pass.\n\nWe finally saw what the hooded stranger is doing down here. It isn't guarding the Wyrm's carcass. It is feeding fallen knights, miners, and monsters into the deep sanctum like coal into a furnace. Every time someone dies in these vaults, the purple veins in the stone pulse brighter.\n\nIf you read this, Aldric, don't waste your breath avenging us. Survive the eighth floor and drag that shadow into the daylight.",
	},
	"company_gauntlet": {
		"faction": "company", "art": "art_sword_broken.png",
		"title": "Aldric's Missing Left Gauntlet",
		"author": "Inscribed inside the steel cuff",
		"teaser": "Your own dented plate gauntlet, half-rusted as though it has lain here for months...",
		"text": "Impossible. The dents across the knuckles match the exact blow Vaelkor landed on your shield arm — yet the leather straps are dry-rotted and speckled with cave moss.\n\nHow long were you unconscious on those cold flagstones? Days? Weeks? Inside the cuff, someone scraped four tiny tally marks with a dagger tip you don't remember making. Did you already walk past this room once before?",
	},
	"company_wyrm_scale": {
		"faction": "company", "art": "art_wyrm_scale.png",
		"title": "Shed Crystal Scale of Vaelkor",
		"author": "Field Tag — Vanguard Contract #114",
		"teaser": "A palm-sized amethyst scale still humming with a faint subterranean pulse...",
		"text": "When the Royal Guild posted the bounty on Vaelkor the Geode Wyrm, the parchment promised the beast was an ancient plague gnawing at the capital's foundations.\n\nHolding this cracked scale up to your lantern reveals tiny hammered runes along its inner ridge — dwarven lock-smithing marks. The Wyrm wasn't invading the keep. Somebody forged chains around it centuries ago and bolted it to the bedrock like a vault door.",
	},
	"search_torin_chalk": {
		"faction": "search", "art": "art_chalk.png",
		"title": "Fresh White Chalk Arrows",
		"author": "Scout Torin — Guild Rescue Squad",
		"teaser": "Crisp white quarry-chalk arrows pointing away from a sealed stone archway...",
		"text": "Day 14 since the Ironclad Vanguard missed muster. Half the tavern swore Captain Veyra pocketed the Wyrm's hoard and sailed south. Absolute rubbish — I found Aldric's cracked shoulder pauldron right beside the entrance stairs.\n\nWarden Kael assembled four of us to bring them home. We're marking every safe corridor in quarry chalk so nobody loses the way back. If any Vanguard member finds our marks, follow the double-feathered arrows straight back to the surface camp.",
	},
	"search_kael_lantern": {
		"faction": "search", "art": "art_lantern_lit.png",
		"title": "Warden Kael's Brass Lantern",
		"author": "Warden Kael — Rescue Captain",
		"teaser": "Still warm, glass smudged with fingerprints, with a folded log tucked under the wick...",
		"text": "Day 19. The chalk arrows lied — no, worse. The stone itself moved.\n\nYesterday we marched six landings down and left Lin guarding the upper stairwell. When we turned back with a wounded scout, the staircase behind us was seamless mortared bedrock. Not collapsed — rebuilt. Whoever rules this pit isn't keeping intruders out; it is herding search parties deeper like cattle into a slaughter-pen.",
	},
	"search_lin_tin": {
		"faction": "search", "art": "art_tin.png",
		"title": "Scratch-Marked Ration Tin",
		"author": "Lin — Lantern Bearer",
		"teaser": "An empty iron biscuit tin covered in anxious tally scratches and a rough goblin doodle...",
		"text": "Kept quiet behind a broken pillar for six hours watching a pack of cave goblins argue over three copper coins. One scrawny runt with brass goggles was spoon-feeding tallow scraps to a glowing emerald slime!\n\nThe slime curled right around his shoulders like living chainmail. When Kael threw a stone at the goblin, the slime took the blow without flinching and spat acid back. Note to anyone still alive: kill the slime cleanly by boxing it in first, or that little tinker is practically invulnerable.",
	},
	"search_signal_bell": {
		"faction": "search", "art": "art_bell.png",
		"title": "Rusted Rescue Signal Bell",
		"author": "Scout Torin — Last Entry",
		"teaser": "A Guild brass hand-bell with its clapper deliberately stuffed full of wool...",
		"text": "Don't ring this bell. For the love of the Dawn, don't ring it.\n\nEvery loud chime wakes the slimes two corridors away and sends the goblin raiders scurrying straight toward your boots. Two tall pale eyes watched us from the upper gallery while Kael's final torch sputtered out. It never once stepped into the firelight. It didn't need to. It just stood there patiently, waiting for one of us to miscount a number.",
	},
	"search_missing_poster": {
		"faction": "search", "art": "art_ribbon.png",
		"title": "Guild Missing-Company Writ",
		"author": "High Steward's Office — Second Dispatch",
		"teaser": "A damp parchment notice bearing the names of both the Vanguard and the Rescue Squad...",
		"text": "PUBLIC NOTICE — The Ironclad Vanguard (4 souls) and Warden Kael's Rescue Detail (4 souls) are hereby declared lost beneath the Old Keep.\n\nNo further guild coin shall be spent on retrieval expeditions. The Peddler who camps near the outer vents claims he still hears iron clicks and distant footsteps echoing from below, though no sane soul believes a word out of that masked old crow.",
	},
	"search_chalk_confession": {
		"faction": "search", "art": "art_chalk.png",
		"title": "Smudged Wall Scrawl",
		"author": "Unidentified Rescue Scout",
		"teaser": "Trembling letters dragged across wet flagstone with a broken stub of chalk...",
		"text": "WE COUNTED WRONG. THERE WAS A SLIME BEHIND THE PILLAR AND IT COUNTED AS ONE OF THE THREE.\n\nRemember that if you want to keep your toes: the stone numbers don't tell mines apart from slimes or goblins. Living or iron, if it wants you dead, it adds one to the stone.",
	},
	"ancient_orin_plaque": {
		"faction": "ancient", "art": "art_plaque.png",
		"title": "Master Sapper's Brass Plaque",
		"author": "Master Sapper Orin, Year 412 of the Old Crown",
		"teaser": "Bolted flat into the masonry, engraved in crisp dwarven block-script...",
		"text": "BY ROYAL SEAL — Twelve hundred black-iron mines have been sown across the Eight Vaults to keep the Geode Wyrm entombed in endless slumber.\n\nOnly a warden calm enough to read the harmonic stone counts may cross unharmed. Should any reckless adventurer clear the seals and slay the beast, know this: the mines were never meant to trap the Wyrm. They were meant to slow down whatever lives underneath it.",
	},
	"ancient_cartographer": {
		"faction": "ancient", "art": "art_skeleton_book.png",
		"title": "Moss-Eaten Field Journal",
		"author": "Cartographer Mael — Third Royal Expedition",
		"teaser": "Clutched tight in bleached finger-bones wrapped in emerald dungeon moss...",
		"text": "Entry 47. We finally decoded the lineage of the Vault Goblins. They are descendants of the Old Crown's mint-slaves sealed down here when the treasury collapsed three centuries ago.\n\nBanished runts are forced to wander the upper catacombs alone until they steal enough gold to buy back into a pack. That explains why their eyes light up at coin rather than rations — and why slaying one spills every stolen piece right back across the floor.",
	},
	"ancient_peddler_ledger": {
		"faction": "ancient", "art": "art_ledger.png",
		"title": "Grease-Stained Peddler's Page",
		"author": "Unknown Delver (Margins in Silver Ink)",
		"teaser": "Columns of impossible interest math and a stern warning about the Camp Peddler...",
		"text": "Never ask how the Peddler slips between sealed stone floors carrying warm crimson tonics and pristine medieval relics.\n\nNotice his interest rule: he pays you bonus coin just for holding gold in your pouch between floors. Why would a merchant reward you for NOT spending? Because gold down here carries weight — and the heavier your pockets are, the louder the goblins hear you coming.",
	},
	"ancient_ossuary_oath": {
		"faction": "ancient", "art": "art_tablet.png",
		"title": "Carved Bone Tablet",
		"author": "Oath of the Sixth-Floor Wardens",
		"teaser": "A heavy pale slab etched with a spiral lock and seven crossed swords...",
		"text": "We buried our fallen knights in full steel visors so their bones might guard the Sixth Ossuary forever.\n\nFoolish pride. The cave ooze crawled straight inside their rusting helmets and learned to wear our own armor like hermit crabs. A single solid strike will still shatter the old visor rivets — once the iron cracks, box the beast in as usual.",
	},
	"ancient_frost_notes": {
		"faction": "ancient", "art": "art_chart.png",
		"title": "Sapper's Permafrost Warning",
		"author": "Apprentice Dain — Flooded Vaults",
		"teaser": "Water-warped parchment with ink smeared by condensation...",
		"text": "The sapphire slimes in the Flooded Vaults drink straight from the glacial aquifer. Whenever one lashes out, the blast flash-freezes nearby flagstones right back into opaque rime-ice!\n\nDon't panic when your hard-won numbers disappear under blue frost. The mines underneath haven't moved — crack the ice back open and trust your memory.",
	},
	"ancient_alchemy_slimes": {
		"faction": "ancient", "art": "art_tin.png",
		"title": "Alchemist's Slime Taxonomy",
		"author": "Arch-Apothecary Vess",
		"teaser": "Stained with purple spore powder and tiny melted scorch holes...",
		"text": "Never swing steel at a Cinder Slime when it is one blow from death! Its magma core ruptures on blade impact and cooks the swordsman alive — yet if you patiently seal every safe stone around it, the creature suffocates cleanly without a single spark.\n\nAs for the golden crowned ones... they aren't even hostile. Just greedy, terrified little hoards on legs. Catch one before it burrows away and you'll buy out half the Peddler's wagon.",
	},
	"shadow_shard_1": {
		"faction": "shadow", "art": "art_obsidian.png",
		"title": "Humming Obsidian Sliver",
		"author": "Scratched by a Shaking Hand",
		"teaser": "Cold as winter iron, pulsing with a faint pale-violet rune...",
		"text": "It never strikes a healthy party at the dungeon gate. Why bother?\n\nIt trails behind you in total silence, counting every bandage you burn, waiting for the exact heartbeat when your greatsword finally drops the Wyrm and your guard slips by an inch. Then the ceiling splits violet. If you hear harp strings stop mid-note in a quiet room... do not look up.",
	},
	"shadow_shard_2": {
		"faction": "shadow", "art": "art_sword_broken.png",
		"title": "Sir Gareth's Snapped Blade",
		"author": "Sir Gareth of the Silver Pike",
		"teaser": "A silvered longsword sheared cleanly in half — dated three winters before your mission...",
		"text": "My company slew the Crystal Wyrm three winters ago — I swear it on my father's grave. I drove this very silver pike through its eye, cheered with my brothers, and then those twin pale eyes opened in the dark above us.\n\nWait. If you are holding my sword right now, and you ALSO came down here to slay Vaelkor... how many times has the Wyrm been stitched back together?",
	},
	"shadow_shard_3": {
		"faction": "shadow", "art": "art_mirror.png",
		"title": "Cracked Eclipse Mirror",
		"author": "Nameless Victim",
		"teaser": "A tarnished silver hand-mirror that reflects only darkness — and two pale eyes...",
		"text": "The Hollow Sovereign is a collector of unfinished heroes.\n\nIt lets you wake on the first floor with three heartbeats and a handful of loose coin, resets the iron mines, refills the locked vaults, and watches from the edges of the swirl to see how far your mind can carry you. Every time you fall, another trace is left on the stone for the next knight who wakes.",
	},
	"shadow_shard_4": {
		"faction": "shadow", "art": "art_wyrm_scale.png",
		"title": "The Hollow Sovereign's Mark",
		"author": "Etched Directly Into Bedrock",
		"teaser": "An eclipse crescent carved impossibly deep into solid obsidian without chisel marks...",
		"text": "Eight vaults deep. Every vanished vanguard's banners hang neatly along the dark pillars like trophies in a gallery.\n\nYet the Sovereign made one fatal miscalculation when it left you breathing on Floor 1: it left the stone numbers intact. Clear every last safe flagstone in the Hollow Sanctum, starve its trap of prey, and force the shadow out into the open.",
	},
	"shadow_whisper_5": {
		"faction": "shadow", "art": "art_obsidian.png",
		"title": "Violet Ash Envelope",
		"author": "Unsigned — Written in Mirror-Script",
		"teaser": "When held beside lantern light, the reversed handwriting becomes chillingly clear...",
		"text": "Do not trust the silence between floors. The Peddler whistles a merry tavern tune so you forget how quiet the stone is above you.\n\nI counted forty-two helmets stacked behind a false wall in the Eclipse Gallery. Some belonged to knights who swore they were the first company ever sent here.",
	},
	"shadow_whisper_6": {
		"faction": "shadow", "art": "art_mirror.png",
		"title": "Torn Last Page of a Familiar Diary",
		"author": "Handwriting eerily identical to your own",
		"teaser": "The ink is still damp, though you have no memory of writing a single word...",
		"text": "If I forget again when I wake: my name is Aldric. Captain Veyra wore the crimson ribbon. The Wyrm is not the true enemy.\n\nWhatever you do, keep moving downward. The mines are cruel, the goblins are greedy, and the slimes are endless — yet every floor you survive cracks the Sovereign's hold on this place a little wider.",
	},
	# --- 9 Boss Foreshadowing Survivor Traces (3 Vaelkor, 3 Kragmora, 3 Sovereign) ---
	"boss_vaelkor_chains": {
		"faction": "company", "art": "art_wyrm_scale.png", "foreshadow_boss": "vaelkor",
		"title": "Snapped Anchor-Bolt Blueprint",
		"author": "Bren Ironbeard — Vault Survey",
		"teaser": "A soot-stained rubbing of three iron mooring pylons lashed by glowing purple chains...",
		"text": "Blast it all, we swung at Vaelkor's hide for ten minutes and didn't scratch a scale! Those three Dwarven Anchor Pylons bolted into the vault floor aren't just holding the Wyrm down — they're feeding a ward-shield straight across its belly.\n\nYou can't hack the pylons apart with a blade, lad. Box each Anchor in on all four cardinal sides — open its safe flagstones and flag any iron mine beside it — and the chain snaps clean with a tremor that shakes loose the tiles around it.",
	},
	"boss_vaelkor_breath": {
		"faction": "ancient", "art": "art_plaque.png", "foreshadow_boss": "vaelkor",
		"title": "Scorched Three-Lane Warning",
		"author": "Master Sapper Orin — Containment Log #9",
		"teaser": "Three parallel amethyst scorch tracks carved dead-straight across a cracked brass plate...",
		"text": "Do NOT mistake Vaelkor's inhale for mere theatre. Every few heartbeats the Chained Colossus vents amethyst fire across three parallel lanes at once, burying cleared masonry under fresh crystal rubble, re-sowing mines, and shaking half-cornered oozes loose from the rafters.\n\nWatch the glowing lane telegraph on the stone and brace your Greatshield when the breath count hits one.",
	},
	"boss_vaelkor_shift": {
		"faction": "search", "art": "art_chart.png", "foreshadow_boss": "vaelkor",
		"title": "Torin's Pylon Margin Note",
		"author": "Scout Torin — Rescue Log",
		"teaser": "Frantic arrows re-drawn across an old floor chart, pointing straight at a stone pillar...",
		"text": "We snapped the first chain and thought we had the beast beaten. Idiots.\n\nThe instant an Anchor shatters, Vaelkor shrieks, calls fresh monsters out of the walls, and whips its three-lane amethyst breath straight across the NEXT standing pylon! Clear the far anchors smartly — once all three chains give way, the colossus finally bleeds.",
	},
	"boss_kragmora_scales": {
		"faction": "ancient", "art": "art_tablet.png", "foreshadow_boss": "kragmora",
		"title": "Quarryman's Resonance Etching",
		"author": "Foreman Durn — Harmonic Quarry",
		"teaser": "A gold-veined slate slab etched with a five-by-five square and three tiny pennants...",
		"text": "The beast's scales ignored my sword... my war-pick bounced off Kragmora's pyrite carapace like rain on an anvil. Only three iron markers ringing its crystal pit made the cavern sing.\n\nMark three true buried mines inside the five-by-five Harmonic Zone around its maw and the whole vein shatters in resonance — blasting the horror from the inside out before the stone seals shut anew.",
	},
	"boss_kragmora_shardlings": {
		"faction": "search", "art": "art_bell.png", "foreshadow_boss": "kragmora",
		"title": "Chipped Pyrite Warning Tag",
		"author": "Warden Kael — Quarry Descent",
		"teaser": "A shattered iron pennant tied to a splinter of humming fool's gold...",
		"text": "Every time Kragmora's crystal zone shatters, two jittering Pyrite Shardlings burst out on a razor-short four-beat timer. They laugh at cornering — only steel kills them. Yet BEWARE: shattering a Shardling with your blade echoes straight into Kragmora's belly and rips three full beats off the Maw's attack clock!\n\nLin found the trick too late: plant flags on all four cardinal sides of a Shardling — even onto bare cleared flagstones! Boxed in by four iron pennants, the little construct freezes completely dead without waking the Maw.",
	},
	"boss_kragmora_clock": {
		"faction": "company", "art": "art_lantern_broken.png", "foreshadow_boss": "kragmora",
		"title": "Mira's Shattered Pendulum",
		"author": "Mira — Notes on the Pyrite Maw",
		"teaser": "A crushed brass pocket-pendulum frozen on the ninth tick...",
		"text": "My stasis wards did nothing. Even relics woven from eclipse-time could not budge Kragmora's jaws by a single heartbeat.\n\nNine turns. Like a mine-collapse counting itself down in bedrock, the Pyrite Maw bites on the ninth beat no matter what magic you carry. Count your flags, lock the Shardlings silently, and trigger the three-mine shatter before the quarry crushes you.",
	},
	"boss_sovereign_mirrors": {
		"faction": "shadow", "art": "art_mirror.png", "foreshadow_boss": "sovereign",
		"title": "Shattered Prism Fragment",
		"author": "Sir Gareth — Final Margin Note",
		"teaser": "One edge reflects '3' when two stones lie behind it; the other spells only 'EVEN'...",
		"text": "Never swing blindly at the Hollow Sovereign upon its throne — it drinks hubris and answers with blood, stolen flags, and blinding mist.\n\nFirst it veils the grid in Eclipse Shroud and locks your own cherished relics inside violet Soul-Vaults. Then come the twin Mirror Rings: Umbral Mirage lies one number high, while Fractured Parity speaks only ODD or EVEN. Clear eighty percent of the flagstones — or plant two true flags inside a Mirror Ring to shatter its glass — and brace when the Eclipse Marshal rallies its wave.",
	},
	"boss_sovereign_mega": {
		"faction": "shadow", "art": "art_obsidian.png", "foreshadow_boss": "sovereign",
		"title": "Gilded Automaton Schematic",
		"author": "Scratched in frantic silver ink",
		"teaser": "A towering black-and-gold mechanical knight annotated with 'M.E.G.A. — DO NOT OVERSTRIKE'...",
		"text": "At the threshold of defeat, the Sovereign wipes the sanctum clean and wakes twin M.E.G.A. juggernauts — Monolithic Eclipse-Gilded Automatons.\n\nThe iron automatons adapt if you strike too greedily — and leap through stone when wounded, scrambling a five-by-five sector wherever they land! Hit them too hard in a single blow and Adaptive Override snaps shut, capping your steel, thickening their plating, and hastening their strikes. Worse still, when one falls, the survivor enters Overdrive. Break both, and the Sovereign finally stands bare for execution.",
	},
	"boss_sovereign_echoes": {
		"faction": "company", "art": "art_ribbon.png", "foreshadow_boss": "sovereign",
		"title": "Whispering Vanguard Oath",
		"author": "A voice between the flagstones",
		"teaser": "Three faded names stitched in gold thread: BREN  •  MIRA  •  VEYRA...",
		"text": "In the final crucible, the Sovereign will drag out three hollow puppets wearing the faces of your fallen company — Bren, Mira, and Captain Veyra.\n\nFree Veyra, Bren, and Mira without drawing steel, if you still have a heart. Corner each Echo cleanly with Minesweeper logic and they break free with a heroic blessing — Bren's shield and quiver, Mira's purge of every shroud and vault, Veyra's mending and edge. Cut them down with your blade instead, and their guilt will curse you for the rest of the duel.",
	},
}


static func color_of_faction(faction: String) -> Color:
	if FACTIONS.has(faction):
		return Color.html(FACTIONS[faction]["color"])
	return Color.WHITE


## Picks a randomized count (1-3) and randomized set of traces, prioritizing unseen entries
## AND relevant Boss Foreshadowing traces on pre-boss / boss floors (optional `floor_idx`).
static func pick_random_for_floor(already_seen: Array[String], rng: RandomNumberGenerator, floor_idx: int = -1) -> Array[String]:
	var count := rng.randi_range(1, 3)
	var target_boss := ""
	if floor_idx >= 1 and floor_idx <= 3:
		target_boss = "vaelkor"
	elif floor_idx >= 4 and floor_idx <= 7:
		target_boss = "kragmora"
	elif floor_idx >= 8 and floor_idx <= 11:
		target_boss = "sovereign"

	var priority_fresh: Array[String] = []
	var fresh: Array[String] = []
	var seen_pool: Array[String] = []
	for key in TRACES.keys():
		var id: String = key
		var t: Dictionary = TRACES[id]
		var fb := String(t.get("foreshadow_boss", ""))
		if not already_seen.has(id):
			if target_boss != "" and fb == target_boss:
				priority_fresh.append(id)
			else:
				fresh.append(id)
		else:
			seen_pool.append(id)
	_shuffle(priority_fresh, rng)
	_shuffle(fresh, rng)
	_shuffle(seen_pool, rng)
	var out: Array[String] = []
	# Guarantee 1 unseen relevant boss foreshadowing clue when available on that wing!
	if not priority_fresh.is_empty():
		out.append(priority_fresh[0])
		for i in range(1, priority_fresh.size()):
			fresh.append(priority_fresh[i])
		_shuffle(fresh, rng)
	for id in fresh:
		if out.size() >= count:
			break
		out.append(id)
	for id in seen_pool:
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
