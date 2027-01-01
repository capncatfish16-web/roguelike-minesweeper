extends SceneTree
## Headless logic tests (minesweeper rules, 8 floors, tighter gold economy,
## Exiled Goblin, Goblin Packs, Goblin-Slime Symbiosis, Lore Traces, full runs).
## Run: godot --headless --path . -s res://tests/run_tests.gd

var checks := 0
var failures := 0


func _init() -> void:
	test_first_click_safe()
	test_counts_and_flood()
	test_chord()
	test_cornering()
	test_bomb_suit()
	test_economy_and_shop()
	test_goblins_and_symbiosis()
	test_slime_variants()
	test_flag_quiver_cap()
	test_goblin_escalation_and_specials()
	test_economy_anvil_and_black_market()
	test_new_relics()
	test_item_lore_codex()
	test_autosave_roundtrip()
	test_lore_traces()
	test_bestiary_events()
	test_death()
	test_mobile_zoom_pan_and_touch()
	test_full_runs()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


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
	check(run.floor_count() == 8, "expanded to 8 floors")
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

	# Floor 4: Symbiotic Goblin Tamer + Bonded Slime + Burrow Slink!
	run.floor_index = 3
	run.start_floor()
	var g4 := find_kind(run, Cell.Kind.GOBLIN)
	check(g4.size() == 2, "floor 4 spawns Symbiotic Tamer + Burrow Slink")
	var tp := Vector2i(-1, -1)
	for p in g4:
		if run.board.get_cell(p).goblin_role == "tamer":
			tp = p
			break
	check(tp.x >= 0, "floor 4 has a goblin tamer")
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

	# 2. Venom Slime (Floor 4): masks adjacent revealed number with '?' and blocks chord
	run.floor_index = 3
	run.start_floor()
	var venom_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		if run.board.get_cell(p).slime_type == "venom":
			venom_pos = p
			break
	check(venom_pos.x >= 0, "floor 4 spawns Venom Slime")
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

	# 3. Cinder Slime & Gilded Mimic (Floor 5): 2 dmg + Volatile Core burn + Mimic jackpot/flee
	run.floor_index = 4
	run.start_floor()
	var cinder_pos := Vector2i(-1, -1)
	var gilded_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		var st := run.board.get_cell(p).slime_type
		if st == "cinder":
			cinder_pos = p
		elif st == "gilded":
			gilded_pos = p
	check(cinder_pos.x >= 0 and gilded_pos.x >= 0, "floor 5 spawns Cinder Slime and Gilded Mimic")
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

	# 4. Bone Slime (Floor 6): Visor Shell blocks corner-kill & absorbs 1st hit
	run.floor_index = 5
	run.start_floor()
	var bone_pos := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.ENEMY):
		if run.board.get_cell(p).slime_type == "bone":
			bone_pos = p
			break
	check(bone_pos.x >= 0, "floor 6 spawns Bone Slime")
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

	# 2. Burrow Slink (B2): Pilfers on Raid 2 & PERMANENTLY ESCAPES on Raid 3 leaving a Trap!
	run.floor_index = 3
	run.start_floor()
	run.relics = ["sharp_sword", "iron_boots"]
	run.gold = 100
	run.board.generate(Vector2i(0, 0), 1)
	var bp := Vector2i(-1, -1)
	for p in find_kind(run, Cell.Kind.GOBLIN):
		if run.board.get_cell(p).goblin_role == "burrower":
			bp = p
			break
	check(bp.x >= 0, "Floor 4 spawns a Burrow Slink (B2)")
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

	# 3. Gilded Herald (B3): Greed Bribe wakes sleepers & cuts awake Slime timers -2t!
	run.floor_index = 4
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
	check(hp_pos.x >= 0 and slime_pos.x >= 0, "Floor 5 spawns Gilded Herald (B3) alongside Slimes")
	var sc := run.board.get_cell(slime_pos)
	sc.enemy_awake = true
	sc.enemy_timer = 7
	run._goblin_raid(hp_pos)
	check(sc.enemy_timer == 5, "Gilded Herald Greed Bribe slashes awake Slime timer by -2t")


func test_economy_anvil_and_black_market() -> void:
	var run := start_playing(503)
	# C1: Tapered floor clear gold on Floor 8 is 30g (not 64g)
	check(RunController.FLOOR_CLEAR_GOLD[7] == 30, "C1 tapers Floor 8 base clear payout to 30g")

	# C2: Merchant's Anvil +1 Masterwork Forging
	run.floor_index = 3 # Shop after Floor 4 -> entering Floor 5 (Black Market unlocks!)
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
	check(Relics.is_self_cast("aegis_buckler"), "aegis_buckler is a self-cast active relic")
	check(Relics.is_self_cast("sovereign_hourglass"), "sovereign_hourglass is a self-cast legendary relic")

	# 1. Aegis Buckler absorbs next hit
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

	# 3. Warhammer shatters Bone Slime armor AND deals damage in one strike
	run.floor_index = 5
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

	# 4. Antidote Vial blocks Venom Spore Cloud
	run.floor_index = 3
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

	# Build a complex mid-floor run (Floor 6, Masterwork +1 relic, flags, pilfered relic, awake enemy!)
	var r1 := start_playing(888)
	r1.relics = ["sharp_sword", "flagsmith_belt", "aegis_buckler"]
	r1.upgraded_relics["sharp_sword"] = true
	r1.hp = 2
	r1.max_hp = 4
	r1.keys = 2
	r1.gold = 142
	r1.floor_index = 5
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
	check(int(sum["floor_index"]) == 5 and int(sum["gold"]) == r1.gold, "save summary matches floor & gold")

	# Load into a brand-new RunController (simulating reopening after laptop freeze!)
	var r2 := RunController.new()
	check(SaveManager.load_run(r2, tmp_save), "SaveManager.load_run restores full mid-run state")
	check(r2.state == RunController.State.PLAYING, "restored state is PLAYING")
	check(r2.floor_index == 5 and r2.hp == r1.hp and r2.max_hp == r1.max_hp and r2.gold == r1.gold and r2.keys == 2,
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
	check(Lore.TRACES.size() == 24, "lore archive expanded to 24 illustrated entries")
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
	check(Bestiary.ORDER.size() == 14, "bestiary defines all 14 creatures and hazards (incl. Burrow Slink & Gilded Herald)")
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
	var enemy_dmg := 0
	var stolen_total := 0
	var runs := 60
	for s in runs:
		var run := start_playing(10000 + s)
		var guard := 0
		while guard < 12000:
			guard += 1
			if run.state == RunController.State.REWARD:
				run.choose_reward(0)
			elif run.state == RunController.State.SHOP:
				if run.shop_relics.size() > 0 and run.gold >= int(run.shop_relics[0]["cost"]):
					run.buy_shop_relic(0)
				run.leave_shop()
			elif run.state == RunController.State.PLAYING:
				run.primary_action(_bot_pick(run))
			else:
				break
		check(run.state == RunController.State.VICTORY or run.state == RunController.State.GAME_OVER,
				"run ended in a terminal state (seed %d, state %d)" % [10000 + s, run.state])
		if run.state == RunController.State.VICTORY:
			wins += 1
			check(run.floor_index == run.floor_count() - 1, "victory on floor 8")
		enemy_dmg += int(run.stats["enemy_damage"])
		stolen_total += int(run.stats["gold_stolen"])
	print("perfect-bot (8 floors): %d/%d wins, avg enemy dmg %.2f, avg gold stolen %.1fg" % [
		wins, runs, float(enemy_dmg) / runs, float(stolen_total) / runs,
	])
	check(wins > 0, "a perfect bot should win 8-floor runs sometimes")


func _bot_pick(run: RunController) -> Vector2i:
	var b := run.board
	if not b.generated:
		return Vector2i(b.width / 2, b.height / 2)
	var frontier: Array[Vector2i] = []
	for p in b.all_positions():
		var c := b.get_cell(p)
		if c.revealed or c.flagged or not c.is_clearable():
			continue
		var near_open := false
		for q in b.neighbors(p):
			var n := b.get_cell(q)
			if n.is_living_enemy() and n.enemy_awake:
				return p
			if n.revealed:
				near_open = true
		if near_open:
			frontier.append(p)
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

