extends SceneTree
## Headless logic tests (minesweeper rules, relics, gold economy, shop, full runs).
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
	test_death()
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
		b.setup(18, 2, 3, 2, 1, 2, 14)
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
				check(c.kind != Cell.Kind.ENEMY and c.kind != Cell.Kind.LOCKED, "flood revealed a special")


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
	check(run.gold == RunController.START_GOLD, "starts with START_GOLD")
	# Interest math
	run.gold = 25
	check(run.interest_preview() == 5, "25g gives +5g interest")
	run.gold = 90
	check(run.interest_preview() == 10, "default interest capped at +10g")
	run.relics.append("golden_chalice")
	check(run.interest_preview() == 20, "golden chalice raises interest cap to +20g")
	run.relics.erase("golden_chalice")

	# Clear floor 1 cleanly to verify cashout + flawless + skip + shop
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

	# Skip spoils for +15g -> opens SHOP
	var before_skip := run.gold
	run.skip_reward()
	check(run.state == RunController.State.SHOP, "skipping reward opens SHOP")
	check(run.gold == before_skip + RunController.SKIP_REWARD_GOLD, "skipping reward grants gold")
	check(run.shop_relics.size() == 2, "shop stocks 2 relics")
	check(run.shop_supplies.size() == 2, "shop stocks 2 supplies")

	# Reroll escalation
	run.gold = 120
	var r0 := run.reroll_cost()
	check(r0 == RunController.BASE_REROLL_COST, "first reroll costs base")
	check(run.reroll_shop(), "first reroll succeeds")
	check(run.reroll_cost() == r0 + RunController.REROLL_STEP, "second reroll costs more")

	# Merchant Ledger discount + free first reroll next shop
	var relic_cost: int = run.shop_relics[0]["cost"]
	var bought_id: String = run.shop_relics[0]["id"]
	var before_buy := run.gold
	check(run.buy_shop_relic(0), "buying shop relic succeeds")
	check(run.gold == before_buy - relic_cost, "buying deducts exact cost")
	check(run.has_relic(bought_id), "bought relic is owned")

	# Selling an owned relic
	var before_sell := run.gold
	check(run.sell_relic(bought_id), "selling relic in shop succeeds")
	check(not run.has_relic(bought_id), "sold relic removed")
	check(run.gold == before_sell + Relics.sell_value(bought_id), "sell adds half value")

	# Leave shop -> floor 2
	run.leave_shop()
	check(run.state == RunController.State.PLAYING, "leaving shop starts next floor")
	check(run.floor_index == 1, "advanced to floor 2")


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


## A bot that knows where every safe tile is plays full runs (including shopping).
func test_full_runs() -> void:
	var wins := 0
	var enemy_dmg := 0
	var runs := 100
	for s in runs:
		var run := start_playing(10000 + s)
		var guard := 0
		while guard < 5000:
			guard += 1
			if run.state == RunController.State.REWARD:
				run.choose_reward(0)
			elif run.state == RunController.State.SHOP:
				# Buy first affordable relic, then descend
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
			check(run.floor_index == run.floor_count() - 1, "victory on last floor")
		enemy_dmg += int(run.stats["enemy_damage"])
	print("perfect-bot: %d/%d wins, avg slime damage per run %.2f" % [wins, runs, float(enemy_dmg) / runs])
	check(wins > 0, "a perfect bot should win sometimes")


## Prefers safe tiles next to awake slimes (to corner them), else any safe
## tile next to revealed ground, else the first click in the middle.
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
