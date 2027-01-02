extends SceneTree
## Headless logic tests (minesweeper rules, 12 floors, 3 Boss Arenas, Flag Overhaul,
## Exiled Goblin, Goblin Packs, Goblin-Slime Symbiosis, Lore Traces, Bestiary, Meta, full runs).
## Run: godot --headless --path . -s res://tests/run_tests.gd

var checks := 0
var failures := 0


func _init() -> void:
	var meta_backup := _backup_meta_file()
	test_first_click_safe()
	test_counts_and_flood()
	test_chord()
	test_cornering()
	test_bomb_suit()
	test_economy_and_shop()
	test_goblins_and_symbiosis()
	test_slime_variants()
	test_flag_quiver_cap()
	test_flag_overhaul()
	test_goblin_escalation_and_specials()
	test_economy_anvil_and_black_market()
	test_new_relics()
	test_item_lore_codex()
	test_autosave_roundtrip()
	test_lore_traces()
	test_bestiary_events()
	test_boss_vaelkor_floor4()
	test_boss_kragmora_floor8()
	test_boss_sovereign_floor12()
	test_shardling_unlock_and_recall_flags()
	test_proto_mega_floors_9_to_11()
	test_hidden_bestiary_changelog_and_eco()
	test_death()
	test_mobile_zoom_pan_and_touch()
	test_full_runs()
	_restore_meta_file(meta_backup)
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _backup_meta_file() -> Dictionary:
	if FileAccess.file_exists(SaveManager.META_PATH):
		return {"existed": true, "content": FileAccess.get_file_as_string(SaveManager.META_PATH)}
	return {"existed": false, "content": ""}


func _restore_meta_file(backup: Dictionary) -> void:
	if bool(backup.get("existed", false)):
		var f := FileAccess.open(SaveManager.META_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(String(backup.get("content", "")))
			f.close()
	else:
		SaveManager.clear_save(SaveManager.META_PATH)


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + msg)


func new_board(w: int, h: int, seed_value: int) -> Board:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return Board.new(w, h, rng)


func test_first_click_safe() -> void:
	for s in 300:
		var b := new_board(9, 9, s)
		b.setup(10, 2, 2, 1, 1, 2, 14)
		var p := Vector2i(s % 9, (s / 9) % 9)
		if b.get_cell(p).kind != Cell.Kind.EMPTY:
			continue
		b.generate(p, 1)
		var events: Array = []
		b.reveal(p, events)
		var hit := events.any(func(e: Dictionary) -> bool: return e["type"] == "mine" or e["type"] == "trap")
		check(not hit, "first click hit a danger (seed %d)" % s)
		var mines := 0
		for c in b.cells:
			if c.kind == Cell.Kind.MINE:
				mines += 1
		check(mines == 10, "expected 10 mines, got %d" % mines)


func test_counts_and_flood() -> void:
	for s in 50:
		var b := new_board(12, 11, 1000 + s)
		b.setup(18, 2, 3, 2, 1, 2, 14, 2, false, 1)
		b.generate(Vector2i(5, 5), 1)
		for p in b.all_positions():
			var n := 0
			for q in b.neighbors(p):
				if b.get_cell(q).counts_as_danger():
					n += 1
			check(b.get_cell(p).adjacent == n, "adjacency mismatch at %s" % p)
		b.reveal(Vector2i(5, 5), [])
		for c in b.cells:
			if c.revealed:
				check(not c.is_danger(), "flood revealed a danger")
				check(not c.is_living_enemy() and c.kind != Cell.Kind.LOCKED, "flood revealed a special")


func test_chord() -> void:
	var b := new_board(5, 5, 1)
	b.get_cell(Vector2i(0, 0)).kind = Cell.Kind.MINE
	b.generated = true
	b.recompute_all()
	var events: Array = []
	b.reveal(Vector2i(1, 1), events)
	check(b.get_cell(Vector2i(1, 1)).adjacent == 1, "chord setup number")
	check(not b.chord(Vector2i(1, 1), events), "chord without flag should fail")
	b.toggle_flag(Vector2i(0, 0))
	check(b.chord(Vector2i(1, 1), events), "chord with flag should succeed")
	check(b.get_cell(Vector2i(4, 4)).revealed, "chord should cascade")
	check(events.is_empty(), "chord should not trigger anything")
	check(b.is_cleared(), "board should be cleared")


func test_cornering() -> void:
	var b := new_board(5, 5, 2)
	b.setup(0, 0, 0, 1, 0, 2, 14)
	b.generate(Vector2i(0, 0), 1)
	var enemies := b.living_enemies()
	check(enemies.size() == 1, "one enemy placed")
	check(b.cornered_enemies().is_empty(), "not cornered before reveals")
	for p in b.all_positions():
		b.reveal(p, [])
	check(b.cornered_enemies().size() == 1, "enemy cornered after clearing around it")
	b.kill_enemy(enemies[0], [])
	for c in b.cells:
		check(c.adjacent == 0, "numbers drop after enemy dies")


func start_playing(seed_value: int) -> RunController:
	var run := RunController.new()
	run.start_run(seed_value)
	run.choose_reward(0)
	return run


func find_kind(run: RunController, kind: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p in run.board.all_positions():
		var c := run.board.get_cell(p)
		if c.kind == kind and not c.revealed:
			out.append(p)
	return out


func calm_enemies(run: RunController) -> void:
	for p in run.board.living_enemies():
		run.board.get_cell(p).enemy_timer = 9999


func test_bomb_suit() -> void:
	var run := start_playing(5)
	if not run.has_relic("bomb_suit"):
		run.relics.append("bomb_suit")
		run.bomb_suit_ready = true
	run.relics.erase("metal_detector")
	calm_enemies(run)
	var center := Vector2i(run.board.width / 2, run.board.height / 2)
	run.primary_action(center)
	calm_enemies(run)
	var mines := find_kind(run, Cell.Kind.MINE)
	var hp := run.hp
	run.primary_action(mines[0])
	check(run.hp == hp, "bomb suit should absorb first mine")
	run.primary_action(mines[1])
	check(run.hp == hp - 1, "second mine should hurt")


func test_economy_and_shop() -> void:
	var run := start_playing(77)
	check(RunController.MAX_FLOOR == 12, "MAX_FLOOR expanded to 12 floors")
	check(run.floor_count() == 12, "expanded to 12 floors")
	check(run.gold == RunController.START_GOLD, "starts with tightened START_GOLD")
	run.gold = 25
	check(run.interest_preview() == 5, "25g gives +5g interest")
	run.gold = 90
	check(run.interest_preview() == 8, "tightened interest capped at +8g")
	run.relics.append("golden_chalice")
	check(run.interest_preview() == 15, "golden chalice raises interest cap to +15g")
	run.relics.erase("golden_chalice")

	run.gold = 20
	calm_enemies(run)
	var guard := 0
	while run.state == RunController.State.PLAYING and guard < 400:
		guard += 1
		run.primary_action(_bot_pick(run))
		calm_enemies(run)
	check(run.state == RunController.State.REWARD, "clearing floor 1 enters REWARD")
	check(bool(run.last_cashout.get("flawless", false)), "0-damage floor awards flawless bonus")
	check(int(run.last_cashout.get("interest", 0)) >= 4, "interest paid on held gold")

	var before_skip := run.gold
	run.skip_reward()
	check(run.state == RunController.State.SHOP, "skipping reward opens SHOP")
	check(run.gold == before_skip + RunController.SKIP_REWARD_GOLD, "skipping reward grants gold")
	check(run.shop_relics.size() == 2, "shop stocks 2 relics")
	check(run.shop_supplies.size() == 2, "shop stocks 2 supplies")

	run.gold = 120
	var r0 := run.reroll_cost()
	check(r0 == RunController.BASE_REROLL_COST, "first reroll costs base")
	check(run.reroll_shop(), "first reroll succeeds")
	check(run.reroll_cost() == r0 + RunController.REROLL_STEP, "second reroll escalates")

	var relic_cost: int = run.shop_relics[0]["cost"]
	var bought_id: String = run.shop_relics[0]["id"]
	var before_buy := run.gold
	check(run.buy_shop_relic(0), "buying shop relic succeeds")
	check(run.gold == before_buy - relic_cost, "buying deducts exact cost")
	check(run.has_relic(bought_id), "bought relic is owned")

	var before_sell := run.gold
	check(run.sell_relic(bought_id), "selling relic in shop succeeds")
	check(not run.has_relic(bought_id), "sold relic removed")
	check(run.gold == before_sell + Relics.sell_value(bought_id), "sell adds half value")

	run.leave_shop()
	check(run.state == RunController.State.PLAYING, "leaving shop starts floor 2")
	check(run.floor_index == 1, "advanced to floor 2")


func test_goblins_and_symbiosis() -> void:
	# Floor 2: Exiled Goblin solo intro
	var run := start_playing(123)
	run.floor_index = 1
	run.start_floor()
	var goblins := find_kind(run, Cell.Kind.GOBLIN)
	check(goblins.size() == 1, "floor 2 introduces exactly 1 Exiled Goblin")
	var gp := goblins[0]
	check(run.board.get_cell(gp).goblin_role == "exile", "floor 2 goblin is an exile")
	# Simulate goblin raid stealing gold (Flat 4g + 10% of 30g = 7g!) & recovering it on kill
	run.gold = 30
	run.board.get_cell(gp).enemy_awake = true
	run.board.get_cell(gp).enemy_timer = 1
	run.board.generate(Vector2i(0, 0), 1)
	run._tick_enemies()
	check(run.gold == 23, "exiled goblin stole 4g + 10% of 30g = 7g")
	check(run.board.get_cell(gp).stolen_gold == 7, "stolen gold stored in goblin sack")
	run._slay(gp, [])
	check(run.gold >= 30, "slaying goblin returns stolen gold + bounty")

	# Floor 3: Goblin Pack wakes together!
	run.floor_index = 2
	run.start_floor()
	var pack := find_kind(run, Cell.Kind.GOBLIN)
	check(pack.size() == 2, "floor 3 spawns a 2-goblin pack")
	check(run.board.living_packmates(pack[0]).size() == 1, "packmates linked")
	run._wake_enemy(pack[0])
	check(run.board.get_cell(pack[1]).enemy_awake, "waking one pack goblin wakes its packmate")

	# Floor 5 (Fungal Warren): Symbiotic Goblin Tamer + Bonded Slime + Burrow Slink!
	run.floor_index = 4
	run.start_floor()
	var g5 := find_kind(run, Cell.Kind.GOBLIN)
	check(g5.size() == 2, "floor 5 spawns Symbiotic Tamer + Burrow Slink")
	var tp := Vector2i(-1, -1)
	for p in g5:
		if run.board.get_cell(p).goblin_role == "tamer":
			tp = p
			break
	check(tp.x >= 0, "floor 5 has a goblin tamer")
	var tc := run.board.get_cell(tp)
	check(run.board.has_living_bond(tp), "tamer is bonded to a living slime")
	var hp_before := run.hp
	run.board.generate(Vector2i(0, 0), 1)
	run._attack_enemy(tp, [])
	check(tc.enemy_hp == tc.enemy_max_hp, "slime shield blocks direct melee hit on tamer")
	check(run.hp == hp_before - 1, "bonded slime retaliates against blocked hit")


func test_slime_variants() -> void:
	# 1. Frost Slime (Floor 3): refreezes nearby revealed tiles on attack
	var run := start_playing(301)
	run.floor_index = 2
	run.start_floor()
	var frost_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		if run.board.get_cell(p).slime_type == "frost":
			frost_pos = p
			break
	check(frost_pos.x >= 0, "floor 3 spawns Frost Slime")
	run.board.generate(Vector2i(0, 0), 1)
	# Reveal safe neighbours around frost slime, then trigger its attack
	for q in run.board.neighbors(frost_pos):
		var nc := run.board.get_cell(q)
		if nc.is_clearable():
			nc.revealed = true
	run.hp = 5
	run.max_hp = 5
	run.board.get_cell(frost_pos).enemy_awake = true
	run.board.get_cell(frost_pos).enemy_timer = 1
	run._tick_enemies()
	var frosted_count := 0
	for c in run.board.cells:
		if c.frosted and not c.revealed:
			frosted_count += 1
	check(frosted_count >= 1, "Frost Slime Permafrost refroze nearby revealed tiles")

	# 2. Venom Slime (Floor 5): masks adjacent revealed number with '?' and blocks chord
	run.floor_index = 4
	run.start_floor()
	var venom_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		if run.board.get_cell(p).slime_type == "venom":
			venom_pos = p
			break
	check(venom_pos.x >= 0, "floor 5 spawns Venom Slime")
	run.board.generate(Vector2i(0, 0), 1)
	for q in run.board.neighbors(venom_pos):
		var nc := run.board.get_cell(q)
		if nc.is_clearable():
			nc.revealed = true
	run._wake_enemy(venom_pos)
	var sp := run.board.get_cell(venom_pos).spore_target
	check(sp.x >= 0 and run.board.is_tile_spored(sp), "Venom Slime creates Spore Cloud on adjacent numbered tile")
	check(not run.board.chord(sp, []), "spored tile cannot be chorded")
	run._slay(venom_pos, [], false)
	check(not run.board.is_tile_spored(sp), "slaying Venom Slime clears Spore Cloud")

	# 3. Cinder Slime & Gilded Mimic (Floor 6): 2 dmg + Volatile Core burn + Mimic jackpot/flee
	run.floor_index = 5
	run.start_floor()
	var cinder_pos := Vector2i(-1, -1)
	var gilded_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		var st := run.board.get_cell(p).slime_type
		if st == "cinder":
			cinder_pos = p
		elif st == "gilded":
			gilded_pos = p
	check(cinder_pos.x >= 0 and gilded_pos.x >= 0, "floor 6 spawns Cinder Slime and Gilded Mimic")
	run.board.generate(Vector2i(0, 0), 1)
	run.hp = 6
	run.max_hp = 6
	run.board.get_cell(cinder_pos).enemy_awake = true
	run.board.get_cell(cinder_pos).enemy_timer = 1
	run._slime_turn_action(cinder_pos)
	check(run.hp == 4, "Cinder Slime deals 2 HP damage")
	# Volatile Core burn on melee kill!
	run.board.get_cell(cinder_pos).enemy_hp = 1
	run._attack_enemy(cinder_pos, [])
	check(run.hp == 3, "melee-killing Cinder Slime triggers 1 HP Volatile Core burn")
	# Gilded Mimic jackpot on slay
	var g_before := run.gold
	var k_before := run.keys
	run._slay(gilded_pos, [], false)
	check(run.gold >= g_before + 25 and run.keys == k_before + 1, "slaying Gilded Mimic drops 25g + 1 Key jackpot")

	# 4. Bone Slime (Floor 7): Visor Shell blocks corner-kill & absorbs 1st hit
	run.floor_index = 6
	run.start_floor()
	var bone_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		if run.board.get_cell(p).slime_type == "bone":
			bone_pos = p
			break
	check(bone_pos.x >= 0, "floor 7 spawns Bone Slime")
	run.board.generate(Vector2i(0, 0), 1)
	var bc := run.board.get_cell(bone_pos)
	check(bc.armor_intact, "Bone Slime starts with Visor Shell intact")
	for q in run.board.neighbors(bone_pos):
		var nc := run.board.get_cell(q)
		if nc.is_clearable():
			nc.revealed = true
	check(not run.board.cornered_enemies().has(bone_pos), "armored Bone Slime cannot be corner-killed")
	var hp_pre_crack := run.hp
	run._attack_enemy(bone_pos, [])
	check(not bc.armor_intact, "first melee hit shatters Bone Slime visor")
	check(bc.enemy_hp == bc.enemy_max_hp, "armor-cracking hit deals 0 HP damage")
	check(run.hp == hp_pre_crack, "cracking an already-cornered Bone Slime deals no unfair retaliation")
	check(run.board.cornered_enemies().has(bone_pos), "once cracked, Bone Slime is immediately cornerable")


func test_flag_quiver_cap() -> void:
	var run := start_playing(501)
	# Floor 1 has 10 mines -> base cap = floor(10 * 0.75) = 7 flags!
	run.relics.erase("flagsmith_belt")
	check(run.flag_cap() == 7, "Floor 1 base Flag Quiver cap is 7 (75% of 10 mines)")
	var placed_positions: Array[Vector2i] = []
	for p in run.board.all_positions():
		var c := run.board.get_cell(p)
		if not c.revealed and not c.is_living_enemy() and c.kind != Cell.Kind.LOCKED:
			run.secondary_action(p)
			if c.flagged:
				placed_positions.append(p)
			if placed_positions.size() == 8:
				break
	check(run.flags_used() == 7 and run.flags_remaining() == 0, "cannot place more flags than quiver cap")
	# Unflagging reclaims a flag!
	run.secondary_action(placed_positions[0])
	check(run.flags_remaining() == 1, "unflagging reclaims a flag back to quiver")
	# Flagsmith's Belt adds +3 (+6 when +1 Masterwork!)
	run.relics.append("flagsmith_belt")
	check(run.flag_cap() == 10, "Flagsmith's Belt raises Flag Quiver by +3")
	run.upgraded_relics["flagsmith_belt"] = true
	check(run.flag_cap() == 13, "Masterwork Flagsmith's Belt +1 raises Flag Quiver by +6")


func test_flag_overhaul() -> void:
	var run := start_playing(511)
	run.relics.erase("bomb_suit")
	run.bomb_suit_ready = false
	run.bomb_suit_blocks = 0
	run.relics.erase("metal_detector")
	run.hp = 6
	run.max_hp = 6
	var sfx_kinds: Array[String] = []
	var boss_sfx: Array[String] = []
	run.sfx_event.connect(func(kind: String, _p: Vector2i, _m: Dictionary) -> void: sfx_kinds.append(kind))
	run.boss_sfx_requested.connect(func(name: String) -> void: boss_sfx.append(name))

	calm_enemies(run)
	run.primary_action(Vector2i(4, 4))
	calm_enemies(run)

	# 1. Left-clicking an unrevealed flagged safe tile removes flag, refunds quiver & reveals immediately
	var safe_pos := Vector2i(-1, -1)
	for p in run.board.all_positions():
		var c := run.board.get_cell(p)
		if not c.revealed and c.is_clearable():
			safe_pos = p
			break
	check(safe_pos.x >= 0, "found unrevealed safe tile for flag overhaul test")
	run.secondary_action(safe_pos)
	check(run.board.get_cell(safe_pos).flagged and run.flags_used() == 1, "safe tile flagged")
	run.primary_action(safe_pos)
	check(not run.board.get_cell(safe_pos).flagged, "primary_action on flagged safe tile removes flag")
	check(run.board.get_cell(safe_pos).revealed, "primary_action on flagged safe tile immediately reveals it")
	check(run.flags_used() == 0, "primary_action on flagged safe tile refunds quiver")

	# 2. Left-clicking a flagged MINE removes flag, refunds quiver & detonates the mine!
	var mines := find_kind(run, Cell.Kind.MINE)
	check(not mines.is_empty(), "floor 1 has mines for flagged-mine detonation test")
	var mp := mines[0]
	run.secondary_action(mp)
	check(run.board.get_cell(mp).flagged and run.flags_used() == 1, "mine flagged")
	var hp_pre := run.hp
	run.primary_action(mp)
	var mc := run.board.get_cell(mp)
	check(not mc.flagged and mc.revealed and mc.exploded, "primary_action on flagged mine unflags and detonates it")
	check(run.flags_used() == 0, "detonating flagged mine refunds quiver")
	check(run.hp == hp_pre - 1, "detonating flagged mine deals 1 HP damage")

	# 3. secondary_action on already-revealed safe tile toggles cleared_flagged, uses quiver & emits SFX!
	var rev_pos := Vector2i(-1, -1)
	for p in run.board.all_positions():
		var c := run.board.get_cell(p)
		if c.revealed and c.is_clearable() and not c.exploded and not c.defused:
			rev_pos = p
			break
	check(rev_pos.x >= 0, "found already-revealed safe tile for cleared-tile flag test")
	sfx_kinds.clear()
	boss_sfx.clear()
	var q_pre := run.flags_remaining()
	run.secondary_action(rev_pos)
	check(run.board.get_cell(rev_pos).cleared_flagged, "secondary_action on revealed tile sets cleared_flagged")
	check(run.flags_remaining() == q_pre - 1, "cleared_flagged draws 1 flag from quiver")
	check(sfx_kinds.has("flag_cleared_place") and boss_sfx.has("flag_cleared_place"),
			"placing cleared-tile flag emits flag_cleared_place")
	run.secondary_action(rev_pos)
	check(not run.board.get_cell(rev_pos).cleared_flagged, "second secondary_action removes cleared_flagged")
	check(run.flags_remaining() == q_pre, "removing cleared-tile flag refunds quiver")
	check(sfx_kinds.has("flag_cleared_remove") and boss_sfx.has("flag_cleared_remove"),
			"removing cleared-tile flag emits flag_cleared_remove")


func test_goblin_escalation_and_specials() -> void:
	# 1. Combined Flat + % Escalation (B1 + B4) & Raid 3 Relic Pilfering on Exiled Goblin
	var run := start_playing(502)
	run.floor_index = 1
	run.start_floor()
	run.relics = ["sharp_sword", "bomb_suit"]
	run.relics.erase("goblin_snare")
	run.gold = 100
	var gp := find_kind(run, Cell.Kind.GOBLIN)[0]
	var gc := run.board.get_cell(gp)
	run.board.generate(Vector2i(0, 0), 1)
	# Raid 1: 4 + 10% of 100 = 14g (gold -> 86)
	run._goblin_raid(gp)
	check(run.gold == 86 and gc.goblin_raids == 1, "Exile Raid 1 steals 4g + 10% = 14g")
	# Raid 2: 7 + 15% of 86 (13) = 20g (gold -> 66)
	run._goblin_raid(gp)
	check(run.gold == 66 and gc.goblin_raids == 2, "Exile Raid 2 escalates to 7g + 15% = 20g")
	# Raid 3: 10 + 20% of 66 (13) = 23g (gold -> 43) AND PILFERS a Relic!
	run._goblin_raid(gp)
	check(run.gold == 43 and gc.goblin_raids == 3, "Exile Raid 3 escalates to 10g + 20% = 23g")
	check(gc.stolen_relic != "" and run.relics.size() == 1, "Raid 3 pilfers an owned Relic into goblin sack")
	var stolen_id := gc.stolen_relic
	run._slay(gp, [], false, true)
	check(run.has_relic(stolen_id), "slaying goblin recovers pilfered Relic")
	check(run.gold >= 100, "slaying goblin recovers all stolen gold + bounty")

	# 2. Burrow Slink (B2, Floor 5): Pilfers on Raid 2 & PERMANENTLY ESCAPES on Raid 3 leaving a Trap!
	run.floor_index = 4
	run.start_floor()
	run.relics = ["sharp_sword", "iron_boots"]
	run.gold = 100
	run.board.generate(Vector2i(0, 0), 1)
	var bp := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.GOBLIN):
		if run.board.get_cell(p).goblin_role == "burrower":
			bp = p
			break
	check(bp.x >= 0, "Floor 5 spawns a Burrow Slink (B2)")
	var bc := run.board.get_cell(bp)
	run._goblin_raid(bp) # Raid 1: 6 + 15% of 100 = 21g (gold -> 79)
	check(run.gold == 79, "Burrow Slink Raid 1 steals 6g + 15% = 21g")
	run._goblin_raid(bp) # Raid 2: 11 + 22% of 79 (17) = 28g (gold -> 51) + PILFERS relic!
	check(run.gold == 51 and bc.stolen_relic != "", "Burrow Slink Raid 2 escalates & pilfers a relic")
	run._goblin_raid(bp) # Raid 3: 16 + 29% of 51 (15) = 31g (gold -> 20) + PERMANENT ESCAPE!
	check(run.gold == 20, "Burrow Slink Raid 3 steals final haul")
	check(not bc.is_goblin() and bc.kind == Cell.Kind.TRAP and not bc.revealed,
			"Burrow Slink escapes permanently leaving a hidden Spike Trap")
	check(int(run.stats["goblins_escaped"]) >= 1, "burrow escape stat tracked")

	# 3. Gilded Herald (B3, Floor 6): Greed Bribe wakes sleepers & cuts awake Slime timers -2t!
	run.floor_index = 5
	run.start_floor()
	run.gold = 60
	run.board.generate(Vector2i(0, 0), 1)
	var hp_pos := Vector2i(-1, -1)
	var slime_pos := Vector2i(-1, -1)
	for p in run.board.living_enemies():
		var ec := run.board.get_cell(p)
		if ec.is_goblin() and ec.goblin_role == "briber":
			hp_pos = p
		elif ec.is_slime():
			slime_pos = p
	check(hp_pos.x >= 0 and slime_pos.x >= 0, "Floor 6 spawns Gilded Herald (B3) alongside Slimes")
	var sc := run.board.get_cell(slime_pos)
	sc.enemy_awake = true
	sc.enemy_timer = 7
	run._goblin_raid(hp_pos)
	check(sc.enemy_timer == 5, "Gilded Herald Greed Bribe slashes awake Slime timer by -2t")


func test_economy_anvil_and_black_market() -> void:
	var run := start_playing(503)
	# C1: Tapered 12-floor clear gold payouts with Boss spikes (F4=32g, F8=40g, F12=50g)
	check(RunController.FLOOR_CLEAR_GOLD.size() == 12, "12-floor clear gold table defined")
	check(RunController.FLOOR_CLEAR_GOLD[3] == 32 and RunController.FLOOR_CLEAR_GOLD[7] == 40 and RunController.FLOOR_CLEAR_GOLD[11] == 50,
			"Boss floor clear payouts are 32g / 40g / 50g")

	# C2: Merchant's Anvil +1 Masterwork Forging
	run.floor_index = 3 # Shop after Floor 4 Boss -> entering Floor 5 (Black Market unlocks!)
	run.relics = ["sharp_sword", "bomb_suit"]
	run.gold = 260
	run._open_shop()
	check(not run.shop_legendary.is_empty(), "C3 Black Market Legendary Pedestal unlocks entering Floor 5")
	var sword_cost := run.anvil_cost("sharp_sword")
	check(sword_cost == 55, "Common relic Anvil +1 base cost is 55g")
	check(run.forge_relic("sharp_sword"), "forging Sharp Sword +1 succeeds")
	check(run.is_upgraded("sharp_sword"), "Sharp Sword marked Masterwork +1")
	check(not run.forge_relic("sharp_sword"), "cannot forge an already +1 relic twice")

	# C3: Buy Black Market Legendary Relic!
	var leg_id: String = String(run.shop_legendary["id"])
	check(Relics.is_legendary(leg_id), "Black Market stocks a Legendary relic")
	check(run.buy_shop_legendary(), "buying Black Market Legendary succeeds")
	check(run.has_relic(leg_id), "player owns bought Legendary relic")

	# Verify Sovereign's Hourglass self-cast freezes awake enemies +6t & heals +1 HP
	run.leave_shop()
	if not run.has_relic("sovereign_hourglass"):
		run.relics.append("sovereign_hourglass")
	run.charges["sovereign_hourglass"] = 1
	run.hp = 2
	run.max_hp = 3
	var enemies := run.board.living_enemies()
	var e0 := run.board.get_cell(enemies[0])
	e0.enemy_awake = true
	e0.enemy_timer = 4
	check(run.activate_self_ability("sovereign_hourglass"), "activating Sovereign's Hourglass succeeds")
	check(e0.enemy_timer == 10 and run.hp == 3, "Sovereign's Hourglass freezes awake enemies +6t and heals +1 HP")


func test_new_relics() -> void:
	check(Relics.DEFS.size() == 27, "relic defs expanded to 22 standard + 3 legendaries + 2 fallbacks")
	check(Relics.DEFS["aegis_buckler"]["name"] == "Aegis Greatshield", "aegis_buckler renamed to Aegis Greatshield")
	check(Relics.is_self_cast("aegis_buckler"), "aegis_buckler is a self-cast active relic")
	check(Relics.is_self_cast("sovereign_hourglass"), "sovereign_hourglass is a self-cast legendary relic")

	# 1. Aegis Greatshield absorbs next hit
	var run := start_playing(401)
	run.relics.append("aegis_buckler")
	run.charges["aegis_buckler"] = 1
	check(run.activate_self_ability("aegis_buckler"), "activating aegis_buckler raises barrier")
	check(run.aegis_barrier, "aegis_barrier flag set")
	var hp_pre := run.hp
	run._damage(2, Vector2i.ZERO)
	check(run.hp == hp_pre, "aegis_barrier absorbs incoming damage")
	check(not run.aegis_barrier, "aegis_barrier consumed after absorbing hit")

	# 2. Goblin Snare halves goblin steal and grants +12g bonus on slay
	run.floor_index = 1
	run.start_floor()
	run.relics.append("goblin_snare")
	run.gold = 40
	var goblins := find_kind(run, Cell.Kind.GOBLIN)
	var gp := goblins[0]
	run.board.get_cell(gp).enemy_awake = true
	run.board.get_cell(gp).enemy_timer = 1
	run.board.generate(Vector2i(0, 0), 1)
	# Raw exile raid 1 on 40g = 4 + 4 = 8g; halved by goblin_snare -> 4g!
	run._tick_enemies()
	check(run.gold == 36, "goblin_snare halves exile steal from 8g to 4g")
	var before_slay := run.gold
	run._slay(gp, [], false)
	check(run.gold >= before_slay + 4 + 12, "goblin_snare returns stolen gold + 12g bonus bounty")

	# 3. Warhammer shatters Bone Slime armor AND deals damage in one strike (Floor 7)
	run.floor_index = 6
	run.start_floor()
	run.relics.append("warhammer")
	run.board.generate(Vector2i(0, 0), 1)
	var bone_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		if run.board.get_cell(p).slime_type == "bone":
			bone_pos = p
			break
	var bc := run.board.get_cell(bone_pos)
	var bone_max := bc.enemy_max_hp
	run._attack_enemy(bone_pos, [])
	check(not bc.armor_intact, "warhammer shatters Bone Slime armor")
	check(bc.enemy_hp < bone_max, "warhammer deals HP damage on the armor-shattering blow")

	# 4. Antidote Vial blocks Venom Spore Cloud (Floor 5)
	run.floor_index = 4
	run.start_floor()
	run.relics.append("antidote_vial")
	run.board.generate(Vector2i(0, 0), 1)
	var venom_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		if run.board.get_cell(p).slime_type == "venom":
			venom_pos = p
			break
	for q in run.board.neighbors(venom_pos):
		var nc := run.board.get_cell(q)
		if nc.is_clearable():
			nc.revealed = true
	run._wake_enemy(venom_pos)
	check(run.board.get_cell(venom_pos).spore_target.x < 0, "antidote_vial prevents Venom Slime spore cloud")


func test_item_lore_codex() -> void:
	check(Relics.codex_relic_ids().size() == 25, "Item Vault tracks all 25 Relics (22 standard + 3 legendaries)")
	check(Relics.codex_supply_ids().size() == 6, "Item Vault tracks all 6 Supplies")
	for rid in Relics.codex_relic_ids():
		var lore_txt := String(Relics.DEFS[rid].get("lore", ""))
		check(lore_txt.length() >= 30, "relic %s has rich Item Lore" % rid)
	for sid in Relics.codex_supply_ids():
		var lore_txt := String(Relics.SUPPLIES[sid].get("lore", ""))
		check(lore_txt.length() >= 30, "supply %s has rich Item Lore" % sid)


func test_autosave_roundtrip() -> void:
	var tmp_save := "user://test_autosave_roundtrip.json"
	SaveManager.clear_save(tmp_save)

	# Build a complex mid-floor run (Floor 5, Masterwork +1 relic, flags, pilfered relic, awake enemy!)
	var r1 := start_playing(888)
	r1.relics = ["sharp_sword", "flagsmith_belt", "aegis_buckler"]
	r1.upgraded_relics["sharp_sword"] = true
	r1.hp = 2
	r1.max_hp = 4
	r1.keys = 2
	r1.gold = 142
	r1.floor_index = 4
	r1.start_floor()
	r1.primary_action(Vector2i(r1.board.width / 2, r1.board.height / 2))
	var bp := Vector2i(-1, -1)
	for p in r1.board.living_enemies():
		var c := r1.board.get_cell(p)
		if c.is_goblin() and c.goblin_role == "burrower":
			bp = p
			r1._goblin_raid(p)
			r1._goblin_raid(p) # Pilfers a relic!
			break
	check(SaveManager.save_run(r1, tmp_save), "atomic SaveManager.save_run succeeds")
	check(SaveManager.has_save(tmp_save), "save file exists on disk")
	var sum := SaveManager.get_summary(tmp_save)
	check(int(sum["floor_index"]) == 4 and int(sum["gold"]) == r1.gold, "save summary matches floor & gold")

	# Load into a brand-new RunController (simulating reopening after laptop freeze!)
	var r2 := RunController.new()
	check(SaveManager.load_run(r2, tmp_save), "SaveManager.load_run restores full mid-run state")
	check(r2.state == RunController.State.PLAYING, "restored state is PLAYING")
	check(r2.floor_index == 4 and r2.hp == r1.hp and r2.max_hp == r1.max_hp and r2.gold == r1.gold and r2.keys == 2,
			"restored floor, HP, gold, and keys match exactly")
	check(r2.is_upgraded("sharp_sword"), "restored Masterwork +1 upgrade preserved")
	check(r2.board != null and r2.board.width == r1.board.width and r2.board.generated == r1.board.generated,
			"restored board dimensions and generation state match")
	if bp.x >= 0:
		var c1 := r1.board.get_cell(bp)
		var c2 := r2.board.get_cell(bp)
		check(c2.goblin_raids == c1.goblin_raids and c2.stolen_gold == c1.stolen_gold and c2.stolen_relic == c1.stolen_relic,
				"restored Burrow Slink raid count, stolen gold & pilfered relic match exactly")

	# Also test mid-shop auto-save roundtrip!
	r1.floor_index = 3
	r1.gold = 210
	r1._open_shop()
	check(SaveManager.save_run(r1, tmp_save), "mid-shop save succeeds")
	var r3 := RunController.new()
	check(SaveManager.load_run(r3, tmp_save), "mid-shop load succeeds")
	check(r3.state == RunController.State.SHOP and not r3.shop_legendary.is_empty(),
			"restored mid-shop preserves SHOP state & Black Market Legendary")
	SaveManager.clear_save(tmp_save)
	check(not SaveManager.has_save(tmp_save), "clear_save removes save cleanly")


func test_lore_traces() -> void:
	check(Lore.TRACES.size() == 33, "lore archive expanded to 33 illustrated entries (24 classic + 9 boss foreshadowing)")
	for tid: String in Lore.TRACES:
		var t: Dictionary = Lore.TRACES[tid]
		check(FileAccess.file_exists("res://assets/journal/" + String(t["art"])), "journal art exists for %s" % tid)
		check(not t.has("floor_hint"), "trace %s has no floor spoilers" % tid)

	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var seen: Array[String] = []
	var batch1 := Lore.pick_random_for_floor(seen, rng)
	check(batch1.size() >= 1 and batch1.size() <= 3, "randomized lore spawns 1-3 traces per floor")
	seen.append_array(batch1)
	var batch2 := Lore.pick_random_for_floor(seen, rng)
	for tid in batch2:
		check(not batch1.has(tid), "subsequent floor does not repeat already-found traces")

	# Wing foreshadowing priority check (Floor 3 -> Vaelkor clue)
	var wing1 := Lore.pick_random_for_floor([], rng, 2)
	check(wing1.any(func(id: String) -> bool: return String(Lore.TRACES[id].get("foreshadow_boss", "")) == "vaelkor"),
			"Floor 3 trace picker prioritizes a Vaelkor foreshadowing clue")

	var run := start_playing(55)
	run.board.generate(Vector2i(4, 4), 1)
	var trace_pos := Vector2i(-1, -1)
	for p in run.board.all_positions():
		if run.board.get_cell(p).trace_id != "":
			trace_pos = p
			break
	check(trace_pos.x >= 0, "floor 1 spawns hidden lore traces")
	calm_enemies(run)
	run.primary_action(trace_pos)
	check(run.discovered_traces.size() >= 1, "revealing trace tile records it in discovered_traces")
	check(int(run.stats["traces_found"]) >= 1, "trace stat incremented")


func test_bestiary_events() -> void:
	check(Bestiary.ORDER.size() == 22, "bestiary defines all 22 creatures, hazards, and boss entries")
	var events: Array = []
	var run := start_playing(606)
	run.bestiary_event.connect(func(eid: String, kind: String, amt: int) -> void:
		events.append({"id": eid, "kind": kind, "amt": amt})
	)
	run.floor_index = 1
	run.start_floor()
	check(events.any(func(e: Dictionary) -> bool: return e["id"] == "goblin_exile" and e["kind"] == "seen"),
			"starting floor 2 emits bestiary 'seen' for goblin_exile")
	var gp := find_kind(run, Cell.Kind.GOBLIN)[0]
	run.board.generate(Vector2i(0, 0), 1)
	run._slay(gp, [], false, true)
	check(events.any(func(e: Dictionary) -> bool: return e["id"] == "goblin_exile" and e["kind"] == "slain"),
			"slaying goblin emits bestiary 'slain'")
	check(events.any(func(e: Dictionary) -> bool: return e["id"] == "goblin_exile" and e["kind"] == "cornered"),
			"corner-killing goblin emits bestiary 'cornered'")


func _corner_anchor_for_test(run: RunController, ap: Vector2i) -> void:
	var b := run.board
	var orthos := b.ortho_neighbors(ap)
	var last_action_pos := Vector2i(-1, -1)
	var last_is_flag := false
	for q in orthos:
		var n := b.get_cell(q)
		if n.is_living_enemy():
			b.kill_enemy(q, [])
		if n.is_clearable() and not n.revealed:
			last_action_pos = q
			last_is_flag = false
		elif n.is_danger() and not n.flagged and not n.revealed:
			last_action_pos = q
			last_is_flag = true
	for q in orthos:
		if q == last_action_pos:
			continue
		var n := b.get_cell(q)
		if n.is_clearable() and not n.revealed:
			n.revealed = true
		elif n.is_danger() and not n.flagged and not n.revealed:
			n.flagged = true
	if last_action_pos.x >= 0:
		if last_is_flag:
			run.secondary_action(last_action_pos)
		else:
			run.primary_action(last_action_pos)


func test_boss_vaelkor_floor4() -> void:
	SaveManager.clear_save(SaveManager.META_PATH)
	var run := start_playing(701)
	run.hp = 16
	run.max_hp = 16
	run.relics = ["flagsmith_belt", "sharp_sword"]
	run.upgraded_relics["flagsmith_belt"] = true
	run.floor_index = 3
	run.start_floor()

	var b := run.board
	check(b.width == 13 and b.height == 13, "Floor 4 Vaelkor arena is 13x13")
	check(b.boss_id == "vaelkor", "Floor 4 spawns Vaelkor")
	check(b.boss_cells.size() == 4, "Vaelkor occupies a 2x2 footprint")
	check(b.boss_shields == 3 and b.boss_hp == 6, "Vaelkor starts with 3 shields and 6 HP")
	check(b.boss_anchors().size() == 3, "Floor 4 spawns 3 BOSS_ANCHOR pylons")
	check(b.breath_lanes.size() == 3, "Vaelkor telegraphs 3-lane Amethyst Breath")

	# Safe first click away from 2x2 boss
	run.primary_action(Vector2i(0, 0))
	check(b.generated, "first click generates Vaelkor arena")

	# Attacking shielded Vaelkor deals 0 DMG
	run.primary_action(b.boss_origin)
	check(b.boss_hp == 6 and b.boss_shields == 3, "shielded Vaelkor takes 0 melee damage")

	# Corner Anchor #1 -> snaps chain, decrements shields, shifts breath aim & spawns enemies
	var anchors := b.boss_anchors()
	var enemies_before := b.living_enemies().size()
	_corner_anchor_for_test(run, anchors[0])
	check(b.boss_shields == 2 and b.boss_anchors().size() == 2, "cornering an Anchor snaps chain and decrements shields")
	check(b.living_enemies().size() > enemies_before, "snapping Anchor spawns reinforcement enemies")
	var next_anchor := b.boss_anchors()[0]
	var aimed_coord := next_anchor.y if b.breath_axis == "row" else next_anchor.x
	check(b.breath_lanes.has(aimed_coord), "snapping Anchor redirects 3-lane breath onto next Anchor")

	# Trigger Amethyst Breath hitting 0 -> damages player (-2 HP), covers revealed tiles in breath lanes, spawns half-cornered awake enemies
	var revealed_in_lanes: Array[Vector2i] = []
	for p in b.all_positions():
		if b.is_in_breath_lane(p):
			var c := b.get_cell(p)
			if c.is_clearable():
				c.revealed = true
				revealed_in_lanes.append(p)
	check(revealed_in_lanes.size() >= 3, "revealed tiles prepared in Vaelkor breath lanes")
	var hp_pre_breath := run.hp
	var enemies_pre_breath := b.living_enemies().size()
	b.breath_timer = 1
	run._tick_vaelkor()
	check(run.hp == hp_pre_breath - 2, "Amethyst Breath hitting 0 deals 2 DMG to player")
	var covered_count := 0
	for p in revealed_in_lanes:
		if not b.get_cell(p).revealed:
			covered_count += 1
	check(covered_count >= 1, "Amethyst Breath re-covers revealed tiles in breath lanes")
	check(b.living_enemies().size() > enemies_pre_breath, "Amethyst Breath spawns awake half-cornered enemies")
	var has_awake_spawn := false
	for ep in b.living_enemies():
		if b.get_cell(ep).enemy_awake:
			has_awake_spawn = true
			break
	check(has_awake_spawn, "Amethyst Breath reinforcements spawn awake")

	# Break remaining 2 Anchors to unchain Vaelkor
	while not b.boss_anchors().is_empty():
		_corner_anchor_for_test(run, b.boss_anchors()[0])
	check(b.boss_shields == 0, "all 3 Vaelkor chains snapped")

	# Kill unchained Vaelkor -> Floor 4 ends immediately & marks vaelkor defeated in SaveManager!
	run.hp = 20
	run.max_hp = 20
	var guard := 0
	while run.state == RunController.State.PLAYING and guard < 12:
		guard += 1
		run.primary_action(b.boss_origin)
	check(b.boss_hp == 0, "unchained Vaelkor killed to 0 HP")
	check(run.state == RunController.State.REWARD, "killing unchained Vaelkor ends Floor 4 immediately")
	check(SaveManager.is_boss_defeated("vaelkor"), "defeating Vaelkor persists boss defeat in SaveManager")


func test_boss_kragmora_floor8() -> void:
	SaveManager.clear_save(SaveManager.META_PATH)
	var run := start_playing(702)
	run.hp = 16
	run.max_hp = 16
	run.relics = ["flagsmith_belt", "sovereign_hourglass", "sharp_sword"]
	run.upgraded_relics["flagsmith_belt"] = true
	run.floor_index = 7
	run.start_floor()

	var b := run.board
	check(b.width == 14 and b.height == 14, "Floor 8 Kragmora arena is 14x14")
	check(b.boss_id == "kragmora", "Floor 8 spawns Kragmora")
	check(b.boss_hp == 8 and b.harmonic_zone.size == Vector2i(5, 5), "Kragmora starts with 8 HP and 5x5 harmonic_zone")
	check(b.boss_timer == 9, "Kragmora starts with unstoppable 9t timer")

	run.primary_action(Vector2i(0, 0))
	check(b.generated, "first click generates Kragmora arena")

	# Melee attacking Kragmora deals 0 DMG (immune)
	run.primary_action(b.boss_origin)
	check(b.boss_hp == 8, "Kragmora is immune to melee attacks (0 DMG)")

	# Unstoppable timer ignores Sovereign's Hourglass
	var t_before := b.boss_timer
	run.charges["sovereign_hourglass"] = 1
	check(run.activate_self_ability("sovereign_hourglass"), "Sovereign's Hourglass activates on Floor 8")
	check(b.boss_timer == t_before, "Kragmora unstoppable timer ignores Sovereign's Hourglass")
	run._tick_kragmora()
	check(b.boss_timer == t_before - 1, "Kragmora timer still ticks down relentlessly")

	# Plant 3 confirmed mine flags inside harmonic_zone -> triggers Harmonic Shatter!
	var hz_mines: Array[Vector2i] = []
	for y in range(b.harmonic_zone.position.y, b.harmonic_zone.end.y):
		for x in range(b.harmonic_zone.position.x, b.harmonic_zone.end.x):
			var p := Vector2i(x, y)
			var c := b.get_cell(p)
			if c.is_danger() and not c.revealed:
				hz_mines.append(p)
	check(hz_mines.size() >= 3, "5x5 harmonic_zone guarantees at least 3 hidden mines")
	for i in 3:
		run.secondary_action(hz_mines[i])
	check(b.boss_hp == 6, "3 confirmed flags in harmonic_zone triggers Harmonic Shatter (-2 HP)")

	# Verify 2 fast 4t melee-only Shardlings spawned
	var shardlings: Array[Vector2i] = []
	for ep in b.living_enemies():
		var ec := b.get_cell(ep)
		if ec.enemy_kind == "shardling":
			shardlings.append(ep)
	check(shardlings.size() == 2, "Harmonic Shatter spawns 2 Pyrite Shardlings")
	var s1 := shardlings[0]
	var s1c := b.get_cell(s1)
	check(s1c.melee_only and s1c.enemy_period == 4, "Shardling is fast 4t and melee-only")

	# Surround Shardling #1 with 4 orthogonal flags (including cleared-tile flags!) -> locks it!
	var orthos := b.ortho_neighbors(s1)
	var used_cleared_flag := false
	for q in orthos:
		var nc := b.get_cell(q)
		if nc.is_living_enemy():
			b.kill_enemy(q, [])
		if nc.is_clearable() and not used_cleared_flag:
			nc.revealed = true
			used_cleared_flag = true
		if not nc.is_boss() and not nc.is_boss_anchor() and nc.kind != Cell.Kind.LOCKED and not nc.is_soul_vault():
			if not nc.has_any_flag():
				run.secondary_action(q)
	check(used_cleared_flag, "used at least one cleared-tile flag to box in Shardling")
	check(s1c.enemy_locked, "surrounding Shardling with 4 orthogonal flags locks it (enemy_locked == true)")
	var locked_t := s1c.enemy_timer
	run._tick_enemies()
	run._tick_enemies()
	check(s1c.enemy_timer == locked_t, "locked Shardling timer never ticks")

	# Melee-killing Shardling #2 reduces Kragmora's unstoppable timer by -3t!
	var s2 := shardlings[1]
	b.boss_timer = 8
	run._attack_enemy(s2, []) # sharp_sword deals 2 DMG -> kills 2 HP Shardling
	check(not b.get_cell(s2).is_living_enemy(), "melee strike kills Shardling #2")
	check(b.boss_timer == 5, "melee-killing Shardling slashes Kragmora unstoppable timer by -3t (8 -> 5)")

	# Trigger 3 more Harmonic Shatters to defeat Kragmora & verify persistence
	for shatter_round in 3:
		if run.state != RunController.State.PLAYING:
			break
		# Reclaim flags outside harmonic zone if needed
		for p in b.all_positions():
			if not b.is_in_harmonic_zone(p):
				var c := b.get_cell(p)
				if (not c.revealed and c.flagged) or (c.revealed and c.cleared_flagged):
					run.secondary_action(p)
		var mines_now: Array[Vector2i] = []
		for y in range(b.harmonic_zone.position.y, b.harmonic_zone.end.y):
			for x in range(b.harmonic_zone.position.x, b.harmonic_zone.end.x):
				var p := Vector2i(x, y)
				var c := b.get_cell(p)
				if c.is_danger() and not c.revealed and not c.flagged:
					mines_now.append(p)
		for i in mini(3, mines_now.size()):
			run.secondary_action(mines_now[i])
	check(b.boss_hp == 0 and run.state == RunController.State.REWARD, "4 Harmonic Shatters defeat Kragmora & clear Floor 8")
	check(SaveManager.is_boss_defeated("kragmora"), "defeating Kragmora persists boss defeat in SaveManager")


func _clear_sovereign_to_80pct(run: RunController) -> void:
	var b := run.board
	var clearables: Array[Vector2i] = []
	for p in b.all_positions():
		var c := b.get_cell(p)
		if c.is_clearable() and not c.revealed:
			clearables.append(p)
	if clearables.is_empty():
		return
	var stats_now := b.safe_clear_stats()
	var total := int(stats_now["total"])
	var needed := int(ceil(float(total) * 0.80))
	var already := int(stats_now["cleared"])
	var to_open := maxi(1, needed - already)
	for i in mini(to_open - 1, clearables.size() - 1):
		var c := b.get_cell(clearables[i])
		c.revealed = true
		c.flagged = false
	var last_p := clearables[mini(to_open - 1, clearables.size() - 1)]
	run.primary_action(last_p)


func test_boss_sovereign_floor12() -> void:
	SaveManager.clear_save(SaveManager.META_PATH)
	var run := start_playing(703)
	run.hp = 24
	run.max_hp = 24
	run.relics = ["sharp_sword", "wyrmfang_blade", "flagsmith_belt", "bomb_suit"]
	run.upgraded_relics["flagsmith_belt"] = true
	run.floor_index = 11
	run.start_floor()

	var sig_log := {"exec": false, "outro": false}
	run.boss_execution_triggered.connect(func(_bn: String) -> void: sig_log["exec"] = true)
	run.game_outro_requested.connect(func() -> void: sig_log["outro"] = true)

	var b := run.board
	check(b.width == 15 and b.height == 15, "Floor 12 Sovereign arena is 15x15")
	check(b.boss_id == "sovereign" and b.boss_hp == 12 and b.boss_phase == 1,
			"Floor 12 spawns Hollow Sovereign (12 HP, Phase 1)")

	run.primary_action(Vector2i(0, 0))
	check(b.generated, "first click generates Sovereign arena")

	# Phase 1: Melee punishment while hp > 1 (0 DMG to boss, -2 HP to player)
	var hp_pre_punish := run.hp
	run.primary_action(b.boss_origin)
	check(b.boss_hp == 12, "meleeing Sovereign before Execution deals 0 DMG to boss")
	check(run.hp == hp_pre_punish - 2, "meleeing Sovereign before Execution punishes player (-2 HP)")

	# Phase 1: Eclipse Shroud Mist stays <= 20% map coverage even after repeated casts
	for _i in 6:
		run._cast_eclipse_shroud()
	check(b.boss_shrouds.size() >= 1, "Phase 1 casts Eclipse Shroud")
	check(b.shroud_coverage_ratio() <= 0.20 + 0.0001,
			"Eclipse Shroud coverage strictly stays <= 20%% (got %.3f)" % b.shroud_coverage_ratio())

	# Clear 80% safe tiles twice -> damages Sovereign (12 -> 10 -> 8) & resets map into Phase 2!
	_clear_sovereign_to_80pct(run)
	check(b.boss_hp == 10 and b.boss_phase == 1, "first 80%% clear damages Sovereign 12 -> 10 HP")
	_clear_sovereign_to_80pct(run)
	check(b.boss_hp == 8 and b.boss_phase == 2, "second 80%% clear transitions Sovereign into Phase 2 (8 HP)")

	# Phase 2: Twin Mirror Rings (mirage +1 & parity ODD/EVEN) verified via board.displayed_adjacent!
	var mirage_ok := false
	var parity_ok := false
	for p in b.all_positions():
		var c := b.get_cell(p)
		if c.is_boss() or c.shrouded or b.is_tile_spored(p):
			continue
		if c.mirror_kind == "mirage" and not mirage_ok:
			var disp := b.displayed_adjacent(p)
			mirage_ok = (disp["kind"] == "mirage" and disp["text"] == str(c.adjacent + 1) and bool(disp["distorted"]))
		elif c.mirror_kind == "parity" and not parity_ok:
			var disp := b.displayed_adjacent(p)
			var expected := "ODD" if (c.adjacent % 2 == 1) else "EVEN"
			parity_ok = (disp["kind"] == "parity" and disp["text"] == expected and bool(disp["distorted"]))
	check(mirage_ok, "Phase 2 Umbral Mirage ring displays adjacent + 1 via displayed_adjacent()")
	check(parity_ok, "Phase 2 Fractured Parity ring displays ODD/EVEN via displayed_adjacent()")

	# Phase 2: Eclipse Marshal + wave monsters; killing Marshal kills ALL wave monsters!
	var marshal_pos := Vector2i(-1, -1)
	var wave_before := 0
	for ep in b.living_enemies():
		var ec := b.get_cell(ep)
		if ec.enemy_kind == "eclipse_marshal":
			marshal_pos = ep
		elif ec.wave_spawned:
			wave_before += 1
	check(marshal_pos.x >= 0 and wave_before >= 1, "Phase 2 spawns Eclipse Marshal + wave monsters")
	run._slay(marshal_pos, [], true, false)
	var wave_after := 0
	for ep in b.living_enemies():
		if b.get_cell(ep).wave_spawned:
			wave_after += 1
	check(wave_after == 0, "killing Eclipse Marshal instantly kills all wave monsters")

	# Advance Phase 2 -> Phase 3 via 80% clears (8 -> 6 -> 4)
	_clear_sovereign_to_80pct(run)
	check(b.boss_hp == 6 and b.boss_phase == 2, "Phase 2 progress damages Sovereign 8 -> 6 HP")
	_clear_sovereign_to_80pct(run)
	check(b.boss_hp == 4 and b.boss_phase == 3, "Phase 3 reached at 4 HP")

	# Phase 3: 2 M.E.G.A.s + 3 Corrupted Vanguard Echoes + Violet Soul-Vaults!
	var megas: Array[Vector2i] = []
	var echoes: Dictionary = {}
	for ep in b.living_enemies():
		var ec := b.get_cell(ep)
		if ec.enemy_kind == "mega":
			megas.append(ep)
		elif ec.enemy_kind in ["echo_bren", "echo_mira", "echo_veyra"]:
			echoes[ec.enemy_kind] = ep
	check(megas.size() == 2 and b.mega_remaining == 2, "Phase 3 spawns 2 M.E.G.A. juggernauts")
	check(echoes.has("echo_bren") and echoes.has("echo_mira") and echoes.has("echo_veyra"),
			"Phase 3 spawns all 3 Corrupted Vanguard Echoes (Bren, Mira, Veyra)")
	check(b.soul_vaults().size() >= 2, "Phase 3 spawns Violet Soul-Vaults")

	# M.E.G.A. anti-one-shot cap + Adaptive Override (mega_armor increases) + Kinetic Leap repositioning!
	# Ensure player has >= 3 raw melee DMG (sharp_sword + wyrmfang_blade -> 4 DMG)
	if not run.has_relic("wyrmfang_blade"):
		run.relics.append("wyrmfang_blade")
	if not run.has_relic("sharp_sword"):
		run.relics.append("sharp_sword")
	run.hp = 24
	run.max_hp = 24
	var m1_orig := megas[0]
	var m1_pre_timer := b.get_cell(m1_orig).enemy_timer
	run._attack_enemy(m1_orig, [])
	# Find the leaped M.E.G.A. (different from megas[1] and moved from m1_orig!)
	var m1_landed := Vector2i(-1, -1)
	for ep in b.living_enemies():
		if b.get_cell(ep).enemy_kind == "mega" and ep != megas[1]:
			m1_landed = ep
			break
	check(m1_landed.x >= 0 and m1_landed != m1_orig, "M.E.G.A. Kinetic Leap repositions surviving M.E.G.A. to a new tile")
	var m1_cell := b.get_cell(m1_landed)
	check(m1_cell.enemy_hp == 4, "M.E.G.A. Adaptive Override caps high-DMG hit to 1 DMG (anti-one-shot: 5 -> 4 HP)")
	check(m1_cell.mega_armor == 1, "M.E.G.A. Adaptive Override increments mega_armor to 1")
	check(m1_cell.enemy_timer == maxi(1, m1_pre_timer - 2), "M.E.G.A. Adaptive Override hastens timer by -2t")

	# Echo Corner-Free Boon (Bren) vs Melee-Kill Permanent Curse (Veyra)!
	var bren_pos: Vector2i = echoes["echo_bren"]
	var bren_clearables: Array[Vector2i] = []
	for q in b.neighbors(bren_pos):
		var nc := b.get_cell(q)
		if nc.is_clearable():
			bren_clearables.append(q)
	if not bren_clearables.is_empty():
		for i in bren_clearables.size() - 1:
			b.get_cell(bren_clearables[i]).revealed = true
		var trigger_q := bren_clearables[bren_clearables.size() - 1]
		b.get_cell(trigger_q).revealed = false
		b.get_cell(trigger_q).flagged = false
		run.primary_action(trigger_q)
	else:
		run._slay(bren_pos, [], false, true)
	check(run.aegis_barrier_stacks >= 2 and not run.sovereign_curses.has("guilt_bren"),
			"Corner-freeing Echo of Bren grants +2 Barrier boon without curse")

	var veyra_pos: Vector2i = echoes["echo_veyra"]
	b.get_cell(veyra_pos).enemy_hp = 1
	run._attack_enemy(veyra_pos, [])
	check(run.sovereign_curses.has("guilt_veyra"),
			"Melee-killing Echo of Veyra inflicts permanent guilt_veyra curse")

	# Destroying both M.E.G.A.s triggers Overdrive on survivor then drops Sovereign to 1 HP executable!
	var current_megas: Array[Vector2i] = []
	for ep in b.living_enemies():
		if b.get_cell(ep).enemy_kind == "mega":
			current_megas.append(ep)
	check(current_megas.size() == 2, "both M.E.G.A.s still alive before finale")
	run._slay(current_megas[0], [], true, false)
	check(b.mega_remaining == 1 and b.boss_hp == 2, "killing 1st M.E.G.A. drops Sovereign to 2 HP")
	check(b.get_cell(current_megas[1]).mega_overdrive, "surviving M.E.G.A. enters Overdrive")
	run._slay(current_megas[1], [], true, false)
	check(b.mega_remaining == 0 and b.boss_hp == 1 and b.boss_executable,
			"killing both M.E.G.A.s drops Sovereign to 1 HP with boss_executable == true")

	# Final Execution click!
	run.primary_action(b.boss_origin)
	check(bool(sig_log["exec"]), "clicking executable Sovereign emits boss_execution_triggered")
	check(bool(sig_log["outro"]), "executing Sovereign emits game_outro_requested")
	check(run.state == RunController.State.VICTORY and b.boss_hp == 0,
			"executing Sovereign completes Floor 12 in VICTORY")
	check(SaveManager.is_boss_defeated("sovereign"), "defeating Sovereign persists boss defeat in SaveManager")


func test_hidden_bestiary_changelog_and_eco() -> void:
	# 1. Hidden Boss Bestiary entries lock mechanics until boss is defeated
	for bid: String in ["boss_vaelkor", "boss_kragmora", "boss_sovereign"]:
		var hidden_e := Bestiary.get_display_entry(bid, false)
		var shown_e := Bestiary.get_display_entry(bid, true)
		check(bool(hidden_e.get("mechanics_hidden", false)), "%s hides mechanics when not defeated" % bid)
		check(String(hidden_e.get("tips", "")).contains("Defeat this Boss"), "%s tips shrouded before defeat" % bid)
		check(not bool(shown_e.get("mechanics_hidden", true)), "%s unlocks mechanics once defeated" % bid)
		check(String(shown_e.get("tips", "")) == String(Bestiary.ENTRIES[bid]["tips"]),
				"%s reveals full tactical tips once defeated" % bid)

	# 2. ChangelogData v2.0.2 & SaveManager meta profile roundtrip
	check(ChangelogData.CURRENT_VERSION == "2.0.2", "ChangelogData.CURRENT_VERSION is 2.0.2")
	check(ChangelogData.has_unseen_update("2.0.1"), "2.0.1 detects unseen 2.0.2 update")
	check(not ChangelogData.has_unseen_update("2.0.2"), "2.0.2 has no unseen update")
	var tmp_meta := "user://test_meta_v2_roundtrip.json"
	SaveManager.clear_save(tmp_meta)
	check(SaveManager.get_last_seen_changelog(tmp_meta) == "", "fresh meta has empty last_seen_changelog")
	check(SaveManager.mark_changelog_seen("2.0.2", tmp_meta), "mark_changelog_seen succeeds")
	check(SaveManager.get_last_seen_changelog(tmp_meta) == "2.0.2", "changelog version roundtrips")
	check(SaveManager.mark_boss_defeated("vaelkor", tmp_meta), "mark_boss_defeated(vaelkor) succeeds")
	check(SaveManager.mark_boss_defeated("kragmora", tmp_meta), "mark_boss_defeated(kragmora) succeeds")
	check(SaveManager.is_boss_defeated("vaelkor", tmp_meta) and SaveManager.is_boss_defeated("kragmora", tmp_meta),
			"defeated bosses persist cleanly")
	check(not SaveManager.is_boss_defeated("sovereign", tmp_meta), "undefeated boss reports false")
	check(SaveManager.set_eco_mode_pref(1, tmp_meta) and SaveManager.get_eco_mode_pref(tmp_meta) == 1,
			"eco_mode_pref ON (1) persists")
	check(SaveManager.set_eco_mode_pref(0, tmp_meta) and SaveManager.get_eco_mode_pref(tmp_meta) == 0,
			"eco_mode_pref OFF (0) persists")
	check(SaveManager.set_eco_mode_pref(-1, tmp_meta) and SaveManager.get_eco_mode_pref(tmp_meta) == -1,
			"eco_mode_pref AUTO (-1) persists")
	SaveManager.clear_save(tmp_meta)

	# 3. Relics UI-1/UI-2 short_lines, keywords & Aegis Greatshield rename
	check(Relics.DEFS["aegis_buckler"]["name"] == "Aegis Greatshield", "Aegis Greatshield display name verified")
	var short_base := Relics.get_short_lines("aegis_buckler", false)
	var short_up := Relics.get_short_lines("aegis_buckler", true)
	var kws := Relics.get_keywords("aegis_buckler")
	check(not short_base.is_empty() and not short_up.is_empty(), "Relics.get_short_lines returns base & +1 icon lines")
	check(kws.has("Barrier") and Relics.get_keyword_desc("Barrier") != "",
			"Relics.get_keywords & KEYWORD_GLOSSARY define Barrier")

	# 4. Boss-floor Auto-Save roundtrip (preserves boss HP, anchors/zones/shrouds/mirrors & cleared_flagged!)
	var tmp_boss_save := "user://test_boss_autosave_v2.json"
	SaveManager.clear_save(tmp_boss_save)

	# 4a. Floor 12 Sovereign Phase 2 (shrouds, mirrors, cleared_flagged tile!)
	var s1 := start_playing(704)
	s1.hp = 12
	s1.max_hp = 12
	s1.relics = ["flagsmith_belt", "aegis_buckler"]
	s1.floor_index = 11
	s1.start_floor()
	s1.primary_action(Vector2i(0, 0))
	s1._enter_sovereign_phase_2()
	var cf_pos := Vector2i(-1, -1)
	for p in s1.board.all_positions():
		var c := s1.board.get_cell(p)
		if c.revealed and c.is_clearable() and not c.exploded and not c.defused:
			cf_pos = p
			break
	check(cf_pos.x >= 0, "found revealed clearable tile on Sovereign arena for cleared_flagged autosave")
	s1.secondary_action(cf_pos)
	check(s1.board.get_cell(cf_pos).cleared_flagged, "cleared_flagged set before boss autosave")
	var d_sov := s1.to_save_dict()
	var s2 := RunController.new()
	check(s2.load_from_save_dict(d_sov), "boss-floor load_from_save_dict succeeds on Sovereign Phase 2")
	check(s2.board.boss_id == "sovereign" and s2.board.boss_hp == s1.board.boss_hp and s2.board.boss_phase == 2,
			"boss autosave preserves Sovereign id, HP & phase")
	check(s2.board.boss_shrouds.size() == s1.board.boss_shrouds.size() and s2.board.boss_mirrors.size() == s1.board.boss_mirrors.size(),
			"boss autosave preserves active shrouds & mirror rings")
	check(s2.board.get_cell(cf_pos).cleared_flagged, "boss autosave preserves cleared_flagged tile")

	# 4b. Floor 4 Vaelkor (anchors & breath lanes) + Floor 8 Kragmora (harmonic_zone)
	var v1 := start_playing(705)
	v1.floor_index = 3
	v1.start_floor()
	v1.primary_action(Vector2i(0, 0))
	var v2 := RunController.new()
	check(v2.load_from_save_dict(v1.to_save_dict()), "boss autosave succeeds on Vaelkor")
	check(v2.board.boss_anchors().size() == 3 and v2.board.breath_lanes == v1.board.breath_lanes,
			"boss autosave preserves Vaelkor anchors & breath_lanes")

	var k1 := start_playing(706)
	k1.floor_index = 7
	k1.start_floor()
	k1.primary_action(Vector2i(0, 0))
	var k2 := RunController.new()
	check(k2.load_from_save_dict(k1.to_save_dict()), "boss autosave succeeds on Kragmora")
	check(k2.board.harmonic_zone == k1.board.harmonic_zone and k2.board.boss_hp == k1.board.boss_hp,
			"boss autosave preserves Kragmora harmonic_zone & boss HP")
	SaveManager.clear_save(tmp_boss_save)


func test_death() -> void:
	var run := start_playing(9)
	var center := Vector2i(run.board.width / 2, run.board.height / 2)
	run.primary_action(center)
	for p in find_kind(run, Cell.Kind.MINE):
		if run.state != RunController.State.PLAYING:
			break
		run.primary_action(p)
	check(run.state == RunController.State.GAME_OVER, "should die after hitting mines")
	check(run.hp == 0, "hp should be 0 on death")


func test_full_runs() -> void:
	var wins := 0
	var max_floor_reached := 0
	var enemy_dmg := 0
	var stolen_total := 0
	var runs := 30
	var preferred_rewards := ["healing_herb", "heart_locket", "vampire_fang", "aegis_buckler", "lucky_charm", "thick_skin", "sharp_sword", "warhammer", "bomb_suit"]
	for s in runs:
		var run := start_playing(10000 + s)
		var guard := 0
		while guard < 16000:
			guard += 1
			if run.state == RunController.State.REWARD:
				var pick := 0
				if run.hp <= run.max_hp - 2 and run.reward_options.has("bandage"):
					pick = run.reward_options.find("bandage")
				else:
					for pref: String in preferred_rewards:
						var idx := run.reward_options.find(pref)
						if idx >= 0:
							pick = idx
							break
				run.choose_reward(pick)
			elif run.state == RunController.State.SHOP:
				for i in run.shop_supplies.size():
					var sup: Dictionary = run.shop_supplies[i]
					if not bool(sup["sold"]) and String(sup["id"]) in ["vitality_elixir", "crimson_tonic"]:
						if run.gold >= int(sup["cost"]):
							run.buy_shop_supply(i)
				for forge_id: String in ["heart_locket", "healing_herb", "aegis_buckler", "sharp_sword"]:
					if run.has_relic(forge_id) and not run.is_upgraded(forge_id) and run.gold >= run.anvil_cost(forge_id):
						run.forge_relic(forge_id)
				if not run.shop_legendary.is_empty() and not bool(run.shop_legendary["sold"]):
					if run.gold >= int(run.shop_legendary["cost"]):
						run.buy_shop_legendary()
				for i in run.shop_relics.size():
					var item: Dictionary = run.shop_relics[i]
					if not bool(item["sold"]) and run.gold >= int(item["cost"]):
						run.buy_shop_relic(i)
				run.leave_shop()
			elif run.state == RunController.State.PLAYING:
				_bot_step(run)
			else:
				break
		max_floor_reached = maxi(max_floor_reached, run.floor_index + 1)
		check(run.state == RunController.State.VICTORY or run.state == RunController.State.GAME_OVER,
				"run ended in a terminal state (seed %d, state %d)" % [10000 + s, run.state])
		if run.state == RunController.State.VICTORY:
			wins += 1
			check(run.floor_index == run.floor_count() - 1, "victory on floor 12")
		enemy_dmg += int(run.stats["enemy_damage"])
		stolen_total += int(run.stats["gold_stolen"])
	print("perfect-bot (12 floors + 3 Bosses): %d/%d wins (max floor %d), avg enemy dmg %.2f, avg gold stolen %.1fg" % [
		wins, runs, max_floor_reached, float(enemy_dmg) / runs, float(stolen_total) / runs,
	])
	check(wins > 0, "a boss-aware perfect bot should win 12-floor runs sometimes")


func _bot_reclaim_flag(run: RunController, avoid: Callable) -> bool:
	for p in run.board.all_positions():
		if avoid.call(p):
			continue
		var c := run.board.get_cell(p)
		if (not c.revealed and c.flagged) or (c.revealed and c.cleared_flagged):
			run.secondary_action(p)
			return true
	return false


func _bot_try_chord(run: RunController) -> bool:
	var b := run.board
	var best_pos := Vector2i(-1, -1)
	var best_gain := 1
	var best_to_flag: Array[Vector2i] = []
	for p in b.all_positions():
		var c := b.get_cell(p)
		if not c.revealed or not c.is_clearable() or c.adjacent <= 0 or b.is_tile_spored(p) or c.shrouded or c.mirror_kind != "":
			continue
		var to_flag: Array[Vector2i] = []
		var gain := 0
		var blocked := false
		for q in b.neighbors(p):
			var n := b.get_cell(q)
			if n.is_danger() and not n.revealed and not n.flagged:
				to_flag.append(q)
			elif not n.revealed and n.is_clearable() and not n.flagged:
				gain += 1
			elif not n.revealed and n.flagged and not n.is_danger():
				blocked = true
		if blocked or gain <= best_gain:
			continue
		if to_flag.size() <= run.flag_cap():
			best_gain = gain
			best_pos = p
			best_to_flag = to_flag
	if best_pos.x < 0:
		return false
	for fp in best_to_flag:
		while run.flags_remaining() <= 0:
			if not _bot_reclaim_flag(run, func(x: Vector2i) -> bool: return b.neighbors(best_pos).has(x)):
				return false
		run.secondary_action(fp)
	run.primary_action(best_pos)
	return true


func _bot_step(run: RunController) -> void:
	var b := run.board
	if not b.generated:
		run.primary_action(Vector2i(0, 0))
		return
	if run.has_relic("aegis_buckler") and int(run.charges.get("aegis_buckler", 0)) > 0 and not run.aegis_barrier:
		run.activate_self_ability("aegis_buckler")
	if run.has_relic("sovereign_hourglass") and int(run.charges.get("sovereign_hourglass", 0)) > 0 and run.hp < run.max_hp:
		run.activate_self_ability("sovereign_hourglass")

	# Crack already-cornered Bone Slimes for 0 retaliation!
	for ep in b.living_enemies():
		var ec := b.get_cell(ep)
		if ec.is_slime() and ec.armor_intact and b.all_safe_neighbors_open(ep):
			run.primary_action(ep)
			return

	# Prioritize awake Proto-M.E.G.A.s on Floors 9-11: finish 1 HP in 1 click (0 retaliation!), else corner!
	for ep in b.living_enemies():
		var ec := b.get_cell(ep)
		if ec.enemy_kind == "mini_mega" and ec.enemy_awake:
			if ec.enemy_hp <= 1:
				run.primary_action(ep)
				return
			for q in b.neighbors(ep):
				var nc := b.get_cell(q)
				if nc.is_clearable() and not nc.revealed:
					run.primary_action(q)
					return

	if b.boss_id == "vaelkor":
		if b.boss_shields > 0:
			var anchors := b.boss_anchors()
			if not anchors.is_empty():
				var ap := anchors[0]
				for q in b.ortho_neighbors(ap):
					var nc := b.get_cell(q)
					if nc.is_living_enemy():
						run.primary_action(q)
						return
					if nc.is_danger() and not nc.flagged and not nc.revealed:
						if run.flags_remaining() <= 0:
							_bot_reclaim_flag(run, func(fp: Vector2i) -> bool: return b.ortho_neighbors(ap).has(fp))
						run.secondary_action(q)
						return
				for q in b.ortho_neighbors(ap):
					var nc := b.get_cell(q)
					if nc.is_clearable() and not nc.revealed:
						run.primary_action(q)
						return
		else:
			# Prefer zero-retaliation perimeter reveals around unchained Vaelkor!
			for p in b.all_positions():
				if b.is_adjacent_to_boss(p):
					var c := b.get_cell(p)
					if c.is_clearable() and not c.revealed:
						run.primary_action(p)
						return
			run.primary_action(b.boss_origin)
			return
	elif b.boss_id == "kragmora":
		if run.flags_remaining() <= 0:
			_bot_reclaim_flag(run, func(fp: Vector2i) -> bool: return b.is_in_harmonic_zone(fp))
		for y in range(b.harmonic_zone.position.y, b.harmonic_zone.end.y):
			for x in range(b.harmonic_zone.position.x, b.harmonic_zone.end.x):
				var p := Vector2i(x, y)
				if b.in_bounds(p):
					var c := b.get_cell(p)
					if c.is_danger() and not c.revealed and not c.flagged:
						run.secondary_action(p)
						return
	elif b.boss_id == "sovereign":
		if b.boss_executable:
			run.primary_action(b.boss_origin)
			return
		if b.boss_phase == 3:
			# 1. Corner-free Bren (+2 Barrier), Mira (purges & unseals all Soul-Vaults!), then Veyra (+2 HP)!
			for target_ek: String in ["echo_bren", "echo_mira", "echo_veyra"]:
				for ep in b.living_enemies():
					if b.get_cell(ep).enemy_kind == target_ek:
						if run.has_relic("scanner") and int(run.charges.get("scanner", 0)) > 0:
							run.use_ability("scanner", ep)
							return
						for q in b.neighbors(ep):
							var nc := b.get_cell(q)
							if nc.is_clearable() and not nc.revealed:
								run.primary_action(q)
								return
			# 2. Focus-fire lowest-HP M.E.G.A. (tiebreak fewest unrevealed neighbors)!
			var best_mega := Vector2i(-1, -1)
			var best_score := 999999
			for ep in b.living_enemies():
				var mc := b.get_cell(ep)
				if mc.enemy_kind == "mega":
					var rem_n := 0
					for q in b.neighbors(ep):
						var nc := b.get_cell(q)
						if nc.is_clearable() and not nc.revealed:
							rem_n += 1
					var sc := mc.enemy_hp * 100 + rem_n
					if sc < best_score:
						best_score = sc
						best_mega = ep
			if best_mega.x >= 0:
				var mc := b.get_cell(best_mega)
				if mc.enemy_hp <= 1:
					run.primary_action(best_mega)
					return
				if run.has_relic("scanner") and int(run.charges.get("scanner", 0)) > 0:
					run.use_ability("scanner", best_mega)
					return
				for q in b.neighbors(best_mega):
					var nc := b.get_cell(q)
					if nc.is_clearable() and not nc.revealed:
						run.primary_action(q)
						return
				run.primary_action(best_mega)
				return
		var sv := b.soul_vaults()
		if not sv.is_empty():
			run.primary_action(sv[0])
			return
		if b.boss_phase == 2:
			for m_idx in b.boss_mirrors.size():
				var m: Dictionary = b.boss_mirrors[m_idx]
				if bool(m.get("shattered", false)):
					continue
				var rect: Rect2i = m["rect"]
				for y in range(rect.position.y, rect.end.y):
					for x in range(rect.position.x, rect.end.x):
						var p := Vector2i(x, y)
						if b.in_bounds(p):
							var c := b.get_cell(p)
							if c.is_danger() and not c.revealed and not c.flagged:
								if run.flags_remaining() <= 0:
									_bot_reclaim_flag(run, func(fp: Vector2i) -> bool: return rect.has_point(fp))
								run.secondary_action(p)
								return
		elif b.boss_phase == 1:
			# Open 0-tiles first, then chord high-gain numbers to reach 80% fast!
			for p in b.all_positions():
				var c := b.get_cell(p)
				if not c.revealed and not c.flagged and c.is_clearable() and c.adjacent == 0:
					run.primary_action(p)
					return
			if _bot_try_chord(run):
				return
	if _bot_try_chord(run):
		return
	run.primary_action(_bot_pick(run))


func _bot_pick(run: RunController) -> Vector2i:
	var b := run.board
	if not b.generated:
		return Vector2i(0, 0)
	var zero_tiles: Array[Vector2i] = []
	var frontier: Array[Vector2i] = []
	for p in b.all_positions():
		var c := b.get_cell(p)
		if c.revealed or c.flagged or not c.is_clearable():
			continue
		var near_open := false
		for q in b.neighbors(p):
			var n := b.get_cell(q)
			if n.is_living_enemy() and n.enemy_awake and not n.melee_only:
				return p
			if n.revealed:
				near_open = true
		if c.adjacent == 0:
			zero_tiles.append(p)
		elif near_open:
			frontier.append(p)
	if not zero_tiles.is_empty():
		return zero_tiles[0]
	if not frontier.is_empty():
		return frontier[0]
	for p in b.all_positions():
		var c := b.get_cell(p)
		if not c.revealed and c.is_clearable():
			return p
	return Vector2i.ZERO


func test_mobile_zoom_pan_and_touch() -> void:
	var bv := BoardView.new()
	bv.size = Vector2(430.0, 560.0)
	var b := new_board(9, 9, 777)
	bv.set_board(b)

	check(bv.clip_contents, "BoardView enables clip_contents for clean zoomed clipping")
	check(is_equal_approx(bv.get_zoom(), 1.0), "BoardView starts at 1.0x zoom")
	check(bv.get_pan_offset() == Vector2.ZERO, "BoardView starts centered with zero pan")

	# 1. Zoom clamping (0.5 -> 1.0, 5.0 -> 3.0) + zoom_changed signal
	var zoom_events: Array[float] = []
	bv.zoom_changed.connect(func(z: float) -> void: zoom_events.append(z))
	bv.set_zoom(0.5)
	check(is_equal_approx(bv.get_zoom(), BoardView.MIN_ZOOM), "zoom clamps 0.5 -> 1.0")
	bv.set_zoom(5.0)
	check(is_equal_approx(bv.get_zoom(), BoardView.MAX_ZOOM), "zoom clamps 5.0 -> 3.0")
	check(zoom_events.size() == 1 and is_equal_approx(zoom_events[0], 3.0), "zoom_changed emits on change")
	bv.set_zoom(1.0)
	check(bv.get_pan_offset() == Vector2.ZERO, "returning to 1.0x zoom re-centers pan to ZERO")

	# 2. _pos_at() coordinate accuracy at 1.0x, 2.0x, and 2.5x with pan offset
	for cfg: Array in [[1.0, Vector2.ZERO], [2.0, Vector2(60.0, -45.0)], [2.5, Vector2(-80.0, 75.0)]]:
		var z: float = cfg[0]
		var pan: Vector2 = cfg[1]
		bv.set_zoom(z)
		bv.set_pan_offset(pan)
		var orig := bv._tile_origin()
		var cell_px := bv._cell
		for tile: Vector2i in [Vector2i(0, 0), Vector2i(4, 4), Vector2i(8, 8), Vector2i(2, 6)]:
			var center_pt := orig + (Vector2(tile) + Vector2(0.5, 0.5)) * cell_px
			check(bv._pos_at(center_pt) == tile, "_pos_at accurate at %.1fx zoom & pan %s for tile %s" % [z, pan, tile])

	# 3. Synthetic 2-finger pinch-out (zoom > 1.3) & pinch-in (shrinks toward 1.0) without firing tap!
	var left_clicks: Array[Vector2i] = []
	var right_clicks: Array[Vector2i] = []
	bv.cell_left_clicked.connect(func(p: Vector2i) -> void: left_clicks.append(p))
	bv.cell_right_clicked.connect(func(p: Vector2i) -> void: right_clicks.append(p))

	bv.reset_view()
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(180.0, 280.0)
	bv._gui_input(t0)

	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(250.0, 280.0)
	bv._gui_input(t1)

	# Spread fingers apart from 70px -> 150px (> 2.1x)
	var d0 := InputEventScreenDrag.new()
	d0.index = 0
	d0.position = Vector2(140.0, 280.0)
	bv._gui_input(d0)

	var d1 := InputEventScreenDrag.new()
	d1.index = 1
	d1.position = Vector2(290.0, 280.0)
	bv._gui_input(d1)
	var zoomed_after_out := bv.get_zoom()
	check(zoomed_after_out > 1.3, "2-finger pinch-out zooms in > 1.3x (got %.2f)" % zoomed_after_out)

	# Pinch fingers back together from 150px -> 75px -> shrinks back toward 1.0
	var d0_in := InputEventScreenDrag.new()
	d0_in.index = 0
	d0_in.position = Vector2(178.0, 280.0)
	bv._gui_input(d0_in)

	var d1_in := InputEventScreenDrag.new()
	d1_in.index = 1
	d1_in.position = Vector2(252.0, 280.0)
	bv._gui_input(d1_in)
	check(bv.get_zoom() < zoomed_after_out - 0.3, "2-finger pinch-in shrinks zoom back toward 1.0x (got %.2f)" % bv.get_zoom())

	# Lift both fingers -> MUST NOT trigger any tile click!
	var u0 := InputEventScreenTouch.new()
	u0.index = 0
	u0.pressed = false
	u0.position = Vector2(178.0, 280.0)
	bv._gui_input(u0)

	var u1 := InputEventScreenTouch.new()
	u1.index = 1
	u1.pressed = false
	u1.position = Vector2(252.0, 280.0)
	bv._gui_input(u1)
	check(left_clicks.is_empty() and right_clicks.is_empty(), "releasing fingers after 2-finger pinch never triggers a tile click")

	# 4. Synthetic 1-finger drag-pan when zoomed moves _pan_offset and does NOT emit cell_left_clicked
	bv.set_zoom(2.0)
	bv.set_pan_offset(Vector2.ZERO)
	var p_down := InputEventScreenTouch.new()
	p_down.index = 0
	p_down.pressed = true
	p_down.position = Vector2(215.0, 280.0)
	bv._gui_input(p_down)

	var p_drag := InputEventScreenDrag.new()
	p_drag.index = 0
	p_drag.position = Vector2(275.0, 230.0)
	bv._gui_input(p_drag)

	var p_up := InputEventScreenTouch.new()
	p_up.index = 0
	p_up.pressed = false
	p_up.position = Vector2(275.0, 230.0)
	bv._gui_input(p_up)
	check(bv.get_pan_offset().length() > 20.0, "1-finger drag when zoomed moves _pan_offset (got %s)" % bv.get_pan_offset())
	check(left_clicks.is_empty(), "1-finger drag-pan does NOT emit cell_left_clicked")

	# 5. flag_mode = true causes tap on unrevealed tile to emit cell_right_clicked
	bv.reset_view()
	bv.set_flag_mode(true)
	var target_tile := Vector2i(3, 3)
	var tap_pt := bv._tile_origin() + (Vector2(target_tile) + Vector2(0.5, 0.5)) * bv._cell
	var f_down := InputEventScreenTouch.new()
	f_down.index = 0
	f_down.pressed = true
	f_down.position = tap_pt
	bv._gui_input(f_down)
	var f_up := InputEventScreenTouch.new()
	f_up.index = 0
	f_up.pressed = false
	f_up.position = tap_pt
	bv._gui_input(f_up)
	check(right_clicks.size() == 1 and right_clicks[0] == target_tile, "flag_mode tap on unrevealed tile emits cell_right_clicked")
	check(left_clicks.is_empty(), "flag_mode tap on unrevealed tile does NOT emit cell_left_clicked")

	# 6. Mobile long-press (0.42s) emits cell_right_clicked and releasing does NOT also left-click
	bv.set_flag_mode(false)
	right_clicks.clear()
	left_clicks.clear()
	var lp_tile := Vector2i(5, 5)
	var lp_pt := bv._tile_origin() + (Vector2(lp_tile) + Vector2(0.5, 0.5)) * bv._cell
	var lp_down := InputEventScreenTouch.new()
	lp_down.index = 0
	lp_down.pressed = true
	lp_down.position = lp_pt
	bv._gui_input(lp_down)
	bv._process(0.45)
	var lp_up := InputEventScreenTouch.new()
	lp_up.index = 0
	lp_up.pressed = false
	lp_up.position = lp_pt
	bv._gui_input(lp_up)
	check(right_clicks.size() == 1 and right_clicks[0] == lp_tile, "0.42s long-press emits cell_right_clicked")
	check(left_clicks.is_empty(), "releasing after long-press does NOT emit cell_left_clicked")

	# 7. Emulated mouse button (InputEvent.DEVICE_ID_EMULATION == -1) is ignored to prevent double-trigger
	var emu := InputEventMouseButton.new()
	emu.device = InputEvent.DEVICE_ID_EMULATION
	emu.pressed = true
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.position = lp_pt
	bv._gui_input(emu)
	check(left_clicks.is_empty(), "touch-emulated mouse event (device == -1) is ignored by BoardView")

	# 8. set_board() resets zoom to 1.0 and pan to Vector2.ZERO
	bv.set_zoom(2.4)
	bv.set_pan_offset(Vector2(50.0, -40.0))
	bv.set_board(new_board(10, 10, 888))
	check(is_equal_approx(bv.get_zoom(), 1.0), "set_board() resets zoom to 1.0")
	check(bv.get_pan_offset() == Vector2.ZERO, "set_board() resets pan_offset to Vector2.ZERO")

	# 9. Verify HTML5 export preset parses cleanly and includes mobile viewport + touch-action CSS + pinch guard
	var cfg_file := ConfigFile.new()
	check(cfg_file.load("res://export_presets.cfg") == OK, "export_presets.cfg parses cleanly")
	var head_inc := String(cfg_file.get_value("preset.0.options", "html/head_include", ""))
	check(head_inc.contains("user-scalable=no") and head_inc.contains("viewport-fit=cover"), "HTML5 head_include sets mobile viewport meta")
	check(head_inc.contains("touch-action: none") and head_inc.contains("gesturestart"), "HTML5 head_include disables browser pinch zoom so Godot receives multi-touch")

	bv.free()


func test_shardling_unlock_and_recall_flags() -> void:
	var run := start_playing(901)
	run.hp = 16
	run.max_hp = 16
	run.relics = ["flagsmith_belt"]
	run.upgraded_relics["flagsmith_belt"] = true
	run.floor_index = 7 # Floor 8: Kragmora
	run.start_floor()
	run.primary_action(Vector2i(0, 0))

	var b := run.board
	# Spawn a Shardling at a clean interior tile outside the 5x5 harmonic zone
	var sp := Vector2i(2, 2)
	b.spawn_special_enemy(sp, "shardling", 2, 4, 1, true, false)
	var sc := b.get_cell(sp)
	check(sc.enemy_kind == "shardling" and not sc.enemy_locked, "fresh Shardling starts unlocked")

	# Prepare all 4 orthogonal neighbors (2 revealed clearables + 2 unrevealed clearables)
	var orthos := b.ortho_neighbors(sp)
	check(orthos.size() == 4, "interior Shardling has 4 orthogonal neighbors")
	for i in orthos.size():
		var q := orthos[i]
		var nc := b.get_cell(q)
		b._clear_enemy_fields(nc)
		nc.kind = Cell.Kind.EMPTY
		nc.revealed = (i < 2)
		nc.flagged = false
		nc.cleared_flagged = false
		nc.exploded = false
		nc.defused = false
	b.recompute_all()

	# 1. Surround Shardling with 4 orthogonal flags -> locks immediately!
	var sfx_log: Array[String] = []
	var boss_sfx_log: Array[String] = []
	run.sfx_event.connect(func(kind: String, _p: Vector2i, _m: Dictionary) -> void: sfx_log.append(kind))
	run.boss_sfx_requested.connect(func(name: String) -> void: boss_sfx_log.append(name))

	for q in orthos:
		run.secondary_action(q)
	check(sc.enemy_locked, "surrounding Shardling with 4 flags locks it")
	check(boss_sfx_log.has("shardling_lock"), "locking Shardling emits shardling_lock SFX")
	var frozen_t := sc.enemy_timer
	run._tick_enemies()
	check(sc.enemy_timer == frozen_t, "locked Shardling does NOT tick")

	# 2. BUG FIX: Removing 1 surrounding flag via secondary_action IMMEDIATELY unlocks Shardling & resumes timer!
	sfx_log.clear()
	run.secondary_action(orthos[0])
	check(not sc.enemy_locked, "removing 1 surrounding flag immediately unlocks Shardling (enemy_locked == false)")
	check(sfx_log.has("slime_wake"), "unlocking Shardling emits slime_wake SFX")
	var pre_tick_t := sc.enemy_timer
	run._tick_enemies()
	check(sc.enemy_timer == pre_tick_t - 1, "unlocked Shardling timer IMMEDIATELY resumes ticking on next turn")

	# 3. Re-lock Shardling, then test unflag-reveal via primary_action on unrevealed flag orthos[2]!
	run.secondary_action(orthos[0])
	check(sc.enemy_locked, "re-planting 4th flag re-locks Shardling")
	var pre_unflag_t := sc.enemy_timer
	run.primary_action(orthos[2])
	check(not sc.enemy_locked, "primary_action unflag-reveal on surrounding flag immediately unlocks Shardling")
	check(sc.enemy_timer < pre_unflag_t or sc.enemy_timer == sc.enemy_period,
			"Shardling unlocked by primary_action ticks immediately during that turn")

	# 4. Re-lock Shardling (now orthos[2] is revealed -> cleared_flagged!) + plant extra flags across board
	run.secondary_action(orthos[2])
	check(sc.enemy_locked, "Shardling locked again with cleared_flagged tile")
	var extra_unrev := Vector2i(0, 1)
	var extra_rev := Vector2i(0, 2)
	for ep: Vector2i in [extra_unrev, extra_rev]:
		var ec := b.get_cell(ep)
		b._clear_enemy_fields(ec)
		ec.kind = Cell.Kind.EMPTY
		ec.flagged = false
		ec.cleared_flagged = false
		ec.exploded = false
		ec.defused = false
	b.get_cell(extra_unrev).revealed = false
	b.get_cell(extra_rev).revealed = true
	run.secondary_action(extra_unrev)
	run.secondary_action(extra_rev)
	var expected_flags := run.flags_used()
	check(expected_flags >= 6, "placed >= 6 mixed unrevealed + cleared flags before recall_all_flags()")

	# 5. Call run.recall_all_flags() -> clears ALL flags, restores full quiver, emits SFX & unlocks Shardling!
	sfx_log.clear()
	boss_sfx_log.clear()
	var recalled := run.recall_all_flags()
	check(recalled == expected_flags, "recall_all_flags() returns exact count of recalled flags (%d == %d)" % [recalled, expected_flags])
	check(b.flags_placed() == 0 and run.flags_used() == 0, "board.flags_placed() == 0 after recall_all_flags()")
	check(run.flags_remaining() == run.flag_cap(), "Flag Quiver fully restored after recall_all_flags()")
	check(not sc.enemy_locked, "recall_all_flags() immediately unlocks previously flag-locked Shardling")
	check(sfx_log.has("flag_cleared_remove") and boss_sfx_log.has("flag_cleared_remove"),
			"recall_all_flags() emits flag_cleared_remove SFX")
	check(run.recall_all_flags() == 0, "recall_all_flags() returns 0 when no flags remain")


func test_proto_mega_floors_9_to_11() -> void:
	# 1. Bestiary & sprite verification for Proto-M.E.G.A.
	check(Bestiary.ORDER.has("boss_mini_mega"), "Bestiary.ORDER includes boss_mini_mega")
	check(Bestiary.ORDER.find("boss_mini_mega") == Bestiary.ORDER.find("boss_mega") - 1,
			"boss_mini_mega is ordered right before boss_mega")
	var disp := Bestiary.get_display_entry("boss_mini_mega", false)
	check(not disp.is_empty() and not bool(disp.get("mechanics_hidden", true)),
			"Proto-M.E.G.A. bestiary entry is non-hidden so players learn from encountering it")
	check(FileAccess.file_exists("res://assets/sprites/enemy_mini_mega.png"),
			"assets/sprites/enemy_mini_mega.png sprite exists")

	# 2. Spawning counts on Floors 9 (1), 10 (2), and 11 (2)
	var run := start_playing(902)
	var bestiary_log: Array = []
	run.bestiary_event.connect(func(eid: String, kind: String, amt: int) -> void:
		bestiary_log.append({"id": eid, "kind": kind, "amt": amt})
	)
	for cfg: Array in [[8, 1], [9, 2], [10, 2]]:
		var fi: int = cfg[0]
		var expected_n: int = cfg[1]
		run.floor_index = fi
		run.start_floor()
		var minis: Array[Vector2i] = []
		for ep in run.board.living_enemies():
			if run.board.get_cell(ep).enemy_kind == "mini_mega":
				minis.append(ep)
		check(minis.size() == expected_n, "Floor %d spawns exactly %d Proto-M.E.G.A. (got %d)" % [fi + 1, expected_n, minis.size()])
		if not minis.is_empty():
			var mc := run.board.get_cell(minis[0])
			check(mc.enemy_hp == 3 and mc.enemy_max_hp == 3 and mc.enemy_period == 8 and mc.enemy_damage == 2 and not mc.melee_only,
					"Proto-M.E.G.A. stats are 3 HP | 8t | 2 DMG | cornerable")
	check(bestiary_log.any(func(e: Dictionary) -> bool: return e["id"] == "boss_mini_mega" and e["kind"] == "seen"),
			"starting Floors 9-11 emits bestiary 'seen' for boss_mini_mega")

	# 3. Anti-One-Shot Cap + Mini Adaptive Override + 3x3 Kinetic Leap + Follow-up Kill on Floor 9!
	run.floor_index = 8
	run.relics = ["sharp_sword", "wyrmfang_blade"] # raw_dmg == 4 (>= 3 -> triggers Mini Adaptive Override!)
	run.hp = 20
	run.max_hp = 20
	run.start_floor()
	run.primary_action(Vector2i(0, 0))
	var b := run.board
	var m_pos := Vector2i(-1, -1)
	for ep in b.living_enemies():
		if b.get_cell(ep).enemy_kind == "mini_mega":
			m_pos = ep
			break
	check(m_pos.x >= 0, "found Proto-M.E.G.A. on Floor 9")
	var pre_timer := b.get_cell(m_pos).enemy_timer
	var sfx_log: Array[String] = []
	var boss_sfx_log: Array[String] = []
	run.sfx_event.connect(func(kind: String, _p: Vector2i, _m: Dictionary) -> void: sfx_log.append(kind))
	run.boss_sfx_requested.connect(func(name: String) -> void: boss_sfx_log.append(name))

	run._attack_enemy(m_pos, [])
	# Find where Proto-M.E.G.A. landed after its Kinetic Leap!
	var landed := Vector2i(-1, -1)
	for ep in b.living_enemies():
		if b.get_cell(ep).enemy_kind == "mini_mega":
			landed = ep
			break
	check(landed.x >= 0 and landed != m_pos, "Proto-M.E.G.A. survives 4 DMG burst and leaps to a new tile")
	var lc := b.get_cell(landed)
	check(lc.enemy_hp == 2, "Anti-One-Shot + Mini Adaptive Override caps 4 DMG burst to 1 DMG (3 -> 2 HP)")
	check(lc.mega_armor == 1, "Mini Adaptive Override increments mega_armor to 1")
	check(lc.enemy_timer == maxi(1, pre_timer - 1), "Mini Adaptive Override drops timer by -1t")
	check(sfx_log.has("mega_adapt") and boss_sfx_log.has("mega_adapt"), "Mini Adaptive Override emits mega_adapt SFX")
	check(sfx_log.has("mega_leap") and boss_sfx_log.has("mega_leap"), "Mini Kinetic Leap emits mega_leap SFX")

	# Verify 3x3 landing patch was reset & board adjacency counts are 100% consistent
	var covered_around := 0
	for q in b.neighbors(landed):
		if not b.get_cell(q).revealed:
			covered_around += 1
	check(covered_around >= 4, "3x3 Kinetic Leap resets surrounding patch to covered tiles")
	var adj_ok := true
	for p in b.all_positions():
		var cnt := 0
		for q in b.neighbors(p):
			if b.get_cell(q).counts_as_danger():
				cnt += 1
		if b.get_cell(p).adjacent != cnt:
			adj_ok = false
			break
	check(adj_ok, "board adj_mines counts stay 100%% accurate after Proto-M.E.G.A. 3x3 Kinetic Leap")

	# Serialization roundtrip check while Proto-M.E.G.A. has mega_armor == 1 and 2 HP
	var snap := run.to_save_dict()
	var resumed := RunController.new()
	check(resumed.load_from_save_dict(snap), "auto-save roundtrip succeeds with Proto-M.E.G.A. on board")
	var rc := resumed.board.get_cell(landed)
	check(rc.enemy_kind == "mini_mega" and rc.enemy_hp == 2 and rc.mega_armor == 1,
			"auto-save preserves Proto-M.E.G.A. kind, HP, and mega_armor")

	# Follow-up hits kill Proto-M.E.G.A. cleanly & award +14g bounty + bestiary slain!
	var gold_before_kill := run.gold
	bestiary_log.clear()
	var guard := 0
	while guard < 6:
		guard += 1
		var cur := Vector2i(-1, -1)
		for ep in b.living_enemies():
			if b.get_cell(ep).enemy_kind == "mini_mega":
				cur = ep
				break
		if cur.x < 0:
			break
		run._attack_enemy(cur, [])
	var still_alive := false
	for ep in b.living_enemies():
		if b.get_cell(ep).enemy_kind == "mini_mega":
			still_alive = true
	check(not still_alive, "Proto-M.E.G.A. dies cleanly on follow-up hits")
	check(run.gold >= gold_before_kill + 14, "killing Proto-M.E.G.A. drops +14g bounty")
	check(bestiary_log.any(func(e: Dictionary) -> bool: return e["id"] == "boss_mini_mega" and e["kind"] == "slain"),
			"killing Proto-M.E.G.A. emits bestiary 'slain' for boss_mini_mega")

	# 4. Cornering a full 3 HP Proto-M.E.G.A. deals 2 DMG (3 -> 1 HP) and leaps!
	run.floor_index = 8
	run.relics.clear()
	run.start_floor()
	run.primary_action(Vector2i(0, 0))
	var b2 := run.board
	var cm_pos := Vector2i(-1, -1)
	for ep in b2.living_enemies():
		if b2.get_cell(ep).enemy_kind == "mini_mega":
			cm_pos = ep
			break
	check(cm_pos.x >= 0, "found fresh 3 HP Proto-M.E.G.A. for corner test")
	run._corner_damage_mini_mega(cm_pos, [])
	var cm_landed := Vector2i(-1, -1)
	for ep in b2.living_enemies():
		if b2.get_cell(ep).enemy_kind == "mini_mega":
			cm_landed = ep
			break
	check(cm_landed.x >= 0 and b2.get_cell(cm_landed).enemy_hp == 1,
			"cornering full 3 HP Proto-M.E.G.A. caps at 2 DMG (3 -> 1 HP) and triggers leap")
	run._corner_damage_mini_mega(cm_landed, [])
	var cm_dead := true
	for ep in b2.living_enemies():
		if b2.get_cell(ep).enemy_kind == "mini_mega":
			cm_dead = false
	check(cm_dead, "second corner finishes remaining 1 HP Proto-M.E.G.A. cleanly")


