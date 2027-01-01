class_name RunController
extends RefCounted
## Owns one run: HP, 8 floors, 6 Slime variants, Goblin packs & symbiosis,
## 21 Relics (incl. Aegis Buckler), randomized Lore Traces, Bestiary tracking,
## tighter gold economy, Merchant Shop, and turn processing.

signal changed
signal notified(text: String, pos: Vector2i, color: Color)
signal damaged(amount: int)
signal state_changed(state: int)
signal sfx_event(kind: String, pos: Vector2i, meta: Dictionary)
signal relic_triggered(id: String)
signal trace_discovered(trace_id: String, pos: Vector2i)
signal bestiary_event(entry_id: String, kind: String, amount: int)

enum State { TITLE, PICK_START, PLAYING, REWARD, SHOP, GAME_OVER, VICTORY }

const NO_POS := Vector2i(-1, -1)
const C_BAD := Color("fe5f55")
const C_GOOD := Color("50d890")
const C_GOLD := Color("f5c542")
const C_INFO := Color("7fd6ff")
const C_ARCANE := Color("b892ff")

const START_HP := 3
const START_GOLD := 10
const SKIP_REWARD_GOLD := 12
const FLAWLESS_BONUS := 10
const BASE_REROLL_COST := 10
const REROLL_STEP := 5
const ENEMY_PERIOD := 10
const GOBLIN_PERIOD := 9
const ALARM_TURNS := 4

const FLOOR_NAMES := [
	"Amethyst Crypt",
	"Mossy Catacomb",
	"Flooded Vaults",
	"Fungal Warren",
	"Cinder Forge",
	"Sunken Ossuary",
	"Eclipse Gallery",
	"Hollow Sanctum",
]

const FLOORS := [
	{"w": 9, "h": 9, "mines": 10, "traps": 0, "treasure": 2, "slimes": ["emerald"], "goblins": 0, "exile": false, "sym": 0, "sym_slimes": [], "locked": 0, "enemy_hp": 2},
	{"w": 10, "h": 10, "mines": 14, "traps": 1, "treasure": 2, "slimes": ["emerald"], "goblins": 0, "exile": true, "sym": 0, "sym_slimes": [], "locked": 1, "enemy_hp": 2},
	{"w": 11, "h": 11, "mines": 18, "traps": 2, "treasure": 2, "slimes": ["frost"], "goblins": 2, "exile": false, "sym": 0, "sym_slimes": [], "locked": 1, "enemy_hp": 2},
	{"w": 12, "h": 11, "mines": 22, "traps": 2, "treasure": 2, "slimes": ["venom"], "goblins": 0, "exile": false, "sym": 1, "sym_slimes": ["emerald"], "locked": 1, "enemy_hp": 2},
	{"w": 13, "h": 12, "mines": 27, "traps": 3, "treasure": 3, "slimes": ["cinder", "gilded"], "goblins": 2, "exile": false, "sym": 0, "sym_slimes": [], "locked": 2, "enemy_hp": 3},
	{"w": 14, "h": 12, "mines": 32, "traps": 3, "treasure": 3, "slimes": ["bone", "frost"], "goblins": 1, "exile": false, "sym": 1, "sym_slimes": ["venom"], "locked": 2, "enemy_hp": 3},
	{"w": 15, "h": 13, "mines": 38, "traps": 4, "treasure": 3, "slimes": ["cinder", "venom", "gilded"], "goblins": 3, "exile": false, "sym": 0, "sym_slimes": [], "locked": 2, "enemy_hp": 3},
	{"w": 16, "h": 14, "mines": 44, "traps": 5, "treasure": 4, "slimes": ["bone", "cinder", "frost"], "goblins": 0, "exile": false, "sym": 2, "sym_slimes": ["venom", "cinder"], "locked": 2, "enemy_hp": 3},
]

var rng := RandomNumberGenerator.new()
var state: State = State.TITLE
var run_seed := 0
var hp := START_HP
var max_hp := START_HP
var keys := 0
var gold := 0
var floor_index := 0
var turns := 0
var relics: Array[String] = []
var charges: Dictionary = {}
var reward_options: Array[String] = []
var board: Board
var bomb_suit_ready := false
var aegis_barrier := false
var stats: Dictionary = {}
## Lore traces discovered on THIS run (resets on new run; randomized every run!).
var discovered_traces: Array[String] = []

var floor_damage_taken := 0
var last_cashout: Dictionary = {}
var shop_relics: Array[Dictionary] = []
var shop_supplies: Array[Dictionary] = []
var shop_rerolls := 0
var next_floor_scout_mines := 0
var next_floor_bonus_dmg := 0
var next_floor_bonus_charges := 0
var active_scout_mines := 0
var active_bonus_dmg := 0


# --- Run flow ----------------------------------------------------------------

func start_run(seed_value: int = -1) -> void:
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	run_seed = rng.seed
	hp = START_HP
	max_hp = START_HP
	keys = 0
	gold = START_GOLD
	floor_index = 0
	turns = 0
	relics.clear()
	charges.clear()
	discovered_traces.clear()
	board = null
	aegis_barrier = false
	floor_damage_taken = 0
	last_cashout.clear()
	shop_relics.clear()
	shop_supplies.clear()
	shop_rerolls = 0
	next_floor_scout_mines = 0
	next_floor_bonus_dmg = 0
	next_floor_bonus_charges = 0
	active_scout_mines = 0
	active_bonus_dmg = 0
	stats = {
		"mines_hit": 0, "traps_hit": 0, "enemies_slain": 0, "goblins_slain": 0,
		"vaults_opened": 0, "damage_taken": 0, "enemy_damage": 0,
		"gold_earned": START_GOLD, "gold_spent": 0, "gold_stolen": 0,
		"interest_earned": 0, "items_bought": 0, "relics_sold": 0, "traces_found": 0,
	}
	reward_options = _roll_rewards(3, false)
	_set_state(State.PICK_START)
	changed.emit()


func choose_reward(index: int) -> void:
	if state != State.PICK_START and state != State.REWARD:
		return
	if index < 0 or index >= reward_options.size():
		return
	var was_reward := state == State.REWARD
	_grant(reward_options[index])
	if was_reward:
		_open_shop()
	else:
		start_floor()


func skip_reward() -> void:
	if state != State.REWARD:
		return
	_add_gold(SKIP_REWARD_GOLD, "Skipped spoils")
	sfx_event.emit("coin", NO_POS, {"amount": SKIP_REWARD_GOLD})
	_open_shop()


func start_floor() -> void:
	var f: Dictionary = FLOORS[floor_index]
	board = Board.new(f["w"], f["h"], rng)
	var pbonus := 5 if has_relic("thick_skin") else 0
	var period := ENEMY_PERIOD + pbonus
	var gperiod := GOBLIN_PERIOD + (4 if has_relic("thick_skin") else 0)
	var traces := Lore.pick_random_for_floor(discovered_traces, rng)
	var slimes_arr: Array = f.get("slimes", ["emerald"])
	var sym_slimes_arr: Array = f.get("sym_slimes", [])
	board.setup(
		f["mines"], f["traps"], f["treasure"], slimes_arr.size(), f["locked"],
		f["enemy_hp"], period,
		int(f.get("goblins", 0)), bool(f.get("exile", false)), int(f.get("sym", 0)),
		traces, gperiod, slimes_arr, sym_slimes_arr, pbonus
	)
	# Frostbite Charm slows Frost Slimes by +3 turns!
	if has_relic("frostbite_charm"):
		for p in board.living_enemies():
			var ec := board.get_cell(p)
			if ec.is_slime() and ec.slime_type == "frost":
				ec.enemy_period += 3
				ec.enemy_timer += 3

	# Record Bestiary sightings for visible creatures & vaults on this floor!
	for p in board.all_positions():
		var c := board.get_cell(p)
		if c.is_slime():
			bestiary_event.emit("slime_" + c.slime_type, "seen", 1)
		elif c.is_goblin():
			bestiary_event.emit("goblin_" + c.goblin_role, "seen", 1)
		elif c.kind == Cell.Kind.LOCKED:
			bestiary_event.emit("hazard_vault", "seen", 1)

	bomb_suit_ready = has_relic("bomb_suit")
	aegis_barrier = false
	floor_damage_taken = 0
	active_scout_mines = next_floor_scout_mines
	active_bonus_dmg = next_floor_bonus_dmg
	var bonus_charges := next_floor_bonus_charges
	next_floor_scout_mines = 0
	next_floor_bonus_dmg = 0
	next_floor_bonus_charges = 0
	for id in relics:
		if Relics.is_active(id):
			charges[id] = int(Relics.DEFS[id]["charges"]) + bonus_charges
	_set_state(State.PLAYING)
	var msg := "Floor %d: %s — hover enemies to inspect abilities." % [floor_index + 1, floor_name()]
	if floor_index == 1:
		msg = "Floor 2: An exiled goblin lurks here. Guard your gold!"
	elif floor_index == 2:
		msg = "Floor 3: Frost Slime & Goblin Pack! Watch for refrozen tiles."
	elif floor_index == 3:
		msg = "Floor 4: Venom Slime & Goblin Tamer symbiosis! Break the green tether."
	elif floor_index == 4:
		msg = "Floor 5: Cinder Slime (2 DMG, corner it!) & fleeing Gilded Mimic!"
	elif floor_index == 5:
		msg = "Floor 6: Armored Bone Slime! Crack its visor with 1 melee hit first."
	_notify(msg, NO_POS, C_INFO)
	if has_relic("healing_herb") and hp < max_hp:
		relic_triggered.emit("healing_herb")
		_heal(1, "Healing Herb")
	if floor_index > 0 and has_relic("skeleton_key"):
		keys += 1
		relic_triggered.emit("skeleton_key")
		_notify("Skeleton Key: +1 key", NO_POS, C_GOLD)
	changed.emit()


func has_relic(id: String) -> bool:
	return relics.has(id)


func floor_count() -> int:
	return FLOORS.size()


func floor_name() -> String:
	return FLOOR_NAMES[clampi(floor_index, 0, FLOOR_NAMES.size() - 1)]


# --- Economy & Merchant Shop -------------------------------------------------

func interest_step() -> int:
	return 4 if has_relic("golden_chalice") else 5


func interest_cap() -> int:
	return 15 if has_relic("golden_chalice") else 8


func interest_preview(balance: int = -1) -> int:
	var g := gold if balance < 0 else balance
	return mini(interest_cap(), maxi(0, g) / interest_step())


func shop_price(id: String) -> int:
	var base := float(Relics.base_cost(id))
	var inflation := 1.0 + 0.10 * float(floor_index / 2)
	var price := base * inflation
	if has_relic("merchant_ledger"):
		price *= 0.75
	return maxi(6, int(round(price)))


func reroll_cost() -> int:
	if shop_rerolls == 0 and has_relic("merchant_ledger"):
		return 0
	var paid_rolls := shop_rerolls - (1 if has_relic("merchant_ledger") and shop_rerolls > 0 else 0)
	return BASE_REROLL_COST + paid_rolls * REROLL_STEP


func _open_shop() -> void:
	shop_rerolls = 0
	_stock_shop()
	_set_state(State.SHOP)
	_notify("Peddler's Camp: spend gold, reroll stock, or save for interest.", NO_POS, C_GOLD)
	changed.emit()


func _stock_shop() -> void:
	shop_relics.clear()
	shop_supplies.clear()
	var pool: Array[String] = []
	for key in Relics.DEFS.keys():
		var id: String = key
		if not Relics.is_consumable(id) and not relics.has(id):
			pool.append(id)
	_shuffle(pool)
	for i in mini(2, pool.size()):
		shop_relics.append({"id": pool[i], "cost": shop_price(pool[i]), "sold": false})

	var supply_pool: Array[String] = []
	var has_active := relics.any(func(id: String) -> bool: return Relics.is_active(id))
	for key in Relics.SUPPLIES.keys():
		var sid: String = key
		if sid == "arcane_battery" and not has_active:
			continue
		supply_pool.append(sid)
	_shuffle(supply_pool)
	var chosen_supplies: Array[String] = []
	if hp < max_hp:
		chosen_supplies.append("crimson_tonic")
		supply_pool.erase("crimson_tonic")
	for sid in supply_pool:
		if chosen_supplies.size() >= 2:
			break
		chosen_supplies.append(sid)
	for sid in chosen_supplies:
		shop_supplies.append({"id": sid, "cost": shop_price(sid), "sold": false})


func buy_shop_relic(index: int) -> bool:
	if state != State.SHOP or index < 0 or index >= shop_relics.size():
		return false
	var item: Dictionary = shop_relics[index]
	if item["sold"]:
		return false
	var cost: int = shop_price(item["id"])
	if gold < cost:
		_notify("Not enough gold (%dg needed)." % cost, NO_POS, C_BAD)
		sfx_event.emit("shop_nope", NO_POS, {})
		return false
	gold -= cost
	stats["gold_spent"] += cost
	stats["items_bought"] += 1
	item["sold"] = true
	if has_relic("merchant_ledger"):
		relic_triggered.emit("merchant_ledger")
	_grant(item["id"])
	_refresh_shop_prices()
	sfx_event.emit("shop_buy", NO_POS, {"cost": cost})
	changed.emit()
	return true


func buy_shop_supply(index: int) -> bool:
	if state != State.SHOP or index < 0 or index >= shop_supplies.size():
		return false
	var item: Dictionary = shop_supplies[index]
	if item["sold"]:
		return false
	var sid: String = item["id"]
	if sid == "crimson_tonic" and hp >= max_hp:
		_notify("Already at full HP!", NO_POS, C_INFO)
		sfx_event.emit("shop_nope", NO_POS, {})
		return false
	var cost: int = shop_price(sid)
	if gold < cost:
		_notify("Not enough gold (%dg needed)." % cost, NO_POS, C_BAD)
		sfx_event.emit("shop_nope", NO_POS, {})
		return false
	gold -= cost
	stats["gold_spent"] += cost
	stats["items_bought"] += 1
	item["sold"] = true
	if has_relic("merchant_ledger"):
		relic_triggered.emit("merchant_ledger")
	match sid:
		"crimson_tonic":
			_heal(1, "Crimson Tonic")
		"vitality_elixir":
			max_hp += 1
			_heal(1, "Vitality Elixir")
		"iron_key":
			keys += 1
			_notify("Bought Iron Key (+1 key)", NO_POS, C_GOLD)
		"map_scroll":
			next_floor_scout_mines += 2
			_notify("Scout Scroll: +2 mines exposed next floor!", NO_POS, C_INFO)
		"whetstone":
			next_floor_bonus_dmg += 1
			_notify("Runed Whetstone: +1 enemy damage next floor!", NO_POS, C_INFO)
		"arcane_battery":
			next_floor_bonus_charges += 1
			_notify("Arcane Crystal: +1 active charge next floor!", NO_POS, C_ARCANE)
	sfx_event.emit("shop_buy", NO_POS, {"cost": cost})
	changed.emit()
	return true


func reroll_shop() -> bool:
	if state != State.SHOP:
		return false
	var cost := reroll_cost()
	if gold < cost:
		_notify("Need %dg to reroll." % cost, NO_POS, C_BAD)
		sfx_event.emit("shop_nope", NO_POS, {})
		return false
	if cost == 0 and has_relic("merchant_ledger"):
		relic_triggered.emit("merchant_ledger")
	gold -= cost
	stats["gold_spent"] += cost
	shop_rerolls += 1
	_stock_shop()
	_notify("Peddler shuffles fresh wares!", NO_POS, C_INFO)
	sfx_event.emit("shop_reroll", NO_POS, {})
	changed.emit()
	return true


func sell_relic(id: String) -> bool:
	if state != State.SHOP or not relics.has(id):
		return false
	var val := Relics.sell_value(id)
	relics.erase(id)
	charges.erase(id)
	if id == "heart_locket":
		max_hp = maxi(1, max_hp - 1)
		hp = mini(hp, max_hp)
	elif id == "bomb_suit":
		bomb_suit_ready = false
	stats["relics_sold"] += 1
	_add_gold(val, "Sold %s" % Relics.DEFS[id]["name"])
	_refresh_shop_prices()
	sfx_event.emit("shop_sell", NO_POS, {"amount": val})
	changed.emit()
	return true


func leave_shop() -> void:
	if state != State.SHOP:
		return
	floor_index += 1
	start_floor()


func _refresh_shop_prices() -> void:
	for item in shop_relics:
		item["cost"] = shop_price(item["id"])
	for item in shop_supplies:
		item["cost"] = shop_price(item["id"])


# --- Player input ------------------------------------------------------------

func primary_action(p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	var c := board.get_cell(p)
	var events: Array = []
	if c.flagged or (c.revealed and not board.generated):
		return
	if c.kind == Cell.Kind.LOCKED and keys <= 0:
		_notify("Locked vault! Find or buy a key.", p, C_INFO)
		sfx_event.emit("shop_nope", p, {})
		return
	board.last_revealed.clear()
	_ensure_generated(p, events)
	if c.is_living_enemy():
		_attack_enemy(p, events)
	elif c.kind == Cell.Kind.LOCKED:
		keys -= 1
		board.open_locked(p, events)
	elif c.revealed:
		if not board.chord(p, events):
			return
	else:
		board.reveal(p, events)
	if not board.last_revealed.is_empty():
		sfx_event.emit("reveal", p, {"positions": board.last_revealed.duplicate(), "origin": p})
	_after_action(events)


func secondary_action(p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	if board.toggle_flag(p):
		var placed := board.get_cell(p).flagged
		sfx_event.emit("flag_place" if placed else "flag_remove", p, {})
		changed.emit()


## Instant self-cast active relic (e.g. Aegis Buckler).
func activate_self_ability(id: String) -> bool:
	if state != State.PLAYING or int(charges.get(id, 0)) <= 0:
		return false
	if id == "aegis_buckler":
		if aegis_barrier:
			_notify("Aegis Barrier is already active!", NO_POS, C_INFO)
			sfx_event.emit("shop_nope", NO_POS, {})
			return false
		charges[id] = int(charges[id]) - 1
		aegis_barrier = true
		relic_triggered.emit(id)
		_notify("Aegis Barrier raised! Next damage blocked.", NO_POS, C_GOLD)
		sfx_event.emit("shield_block", NO_POS, {})
		changed.emit()
		return true
	return false


func use_ability(id: String, p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	if int(charges.get(id, 0)) <= 0:
		return
	var events: Array = []
	board.last_revealed.clear()
	_ensure_generated(p, events)
	match id:
		"scanner":
			board.scan(p, 1, events)
		"defuser":
			if not board.defuse(p, events):
				_notify("Nothing to probe there.", p, C_INFO)
				sfx_event.emit("shop_nope", p, {})
				return
		_:
			return
	charges[id] = int(charges[id]) - 1
	relic_triggered.emit(id)
	if not board.last_revealed.is_empty():
		sfx_event.emit("reveal", p, {"positions": board.last_revealed.duplicate(), "origin": p})
	_after_action(events)


# --- Turn processing ---------------------------------------------------------

func _after_action(events: Array) -> void:
	turns += 1
	_process_events(events)
	if state != State.PLAYING:
		changed.emit()
		return
	for i in 16:
		var cornered := board.cornered_enemies()
		if cornered.is_empty():
			break
		var more: Array = []
		for q in cornered:
			_notify("Cornered!", q, C_GOOD)
			_slay(q, more, false, true)
		_process_events(more)
		if state != State.PLAYING:
			changed.emit()
			return
	if board.is_cleared():
		_floor_cleared()
		return
	_tick_enemies()
	changed.emit()


func _process_events(events: Array) -> void:
	for e: Dictionary in events:
		if state != State.PLAYING:
			return
		var pos: Vector2i = e["pos"]
		match e["type"]:
			"mine":
				stats["mines_hit"] += 1
				bestiary_event.emit("hazard_mine", "seen", 1)
				if bomb_suit_ready:
					bomb_suit_ready = false
					relic_triggered.emit("bomb_suit")
					_notify("Bomb Suit absorbed the blast!", pos, C_GOOD)
					sfx_event.emit("shield_block", pos, {})
				else:
					_notify("BOOM!", pos, C_BAD)
					sfx_event.emit("mine", pos, {})
					_damage(1, pos)
			"trap":
				stats["traps_hit"] += 1
				bestiary_event.emit("hazard_trap", "seen", 1)
				_trigger_trap(pos)
			"treasure":
				_loot_treasure(pos)
			"trace":
				_discover_trace(String(e["id"]), pos)
			"vault":
				stats["vaults_opened"] += 1
				bestiary_event.emit("hazard_vault", "slain", 1)
				_loot_vault(pos)
			"defused":
				bestiary_event.emit("hazard_mine", "seen", 1)
				_notify("Defused!", pos, C_GOOD)
				sfx_event.emit("defuse", pos, {})
			"exposed":
				_notify("Detected!", pos, C_INFO)
				sfx_event.emit("exposed", pos, {})
			"scan":
				_notify("Scanned!", pos, C_INFO)
				sfx_event.emit("scan", pos, {})


func _tick_enemies() -> void:
	for p in board.living_enemies():
		var c := board.get_cell(p)
		if not c.enemy_awake:
			if board.neighbors(p).any(func(q: Vector2i) -> bool: return board.get_cell(q).revealed):
				_wake_enemy(p)
			continue

		# Venom Slime maintains an active Spore Cloud (unless player holds Antidote Vial!)
		if c.is_slime() and c.slime_type == "venom":
			if has_relic("antidote_vial"):
				c.spore_target = Vector2i(-1, -1)
			else:
				var valid := c.spore_target.x >= 0 and board.in_bounds(c.spore_target) \
					and board.get_cell(c.spore_target).revealed and board.get_cell(c.spore_target).adjacent > 0
				if not valid:
					var target := board.pick_spore_target(p)
					if target.x >= 0:
						c.spore_target = target
						sfx_event.emit("venom_spore", target, {})

		if c.is_slime() and board.has_living_bond(p) and c.enemy_hp < c.enemy_max_hp and turns % 4 == 0:
			c.enemy_hp += 1
			_notify("Symbiosis: +1 Slime HP!", p, C_GOOD)

		c.enemy_timer -= 1
		if c.enemy_timer <= 0:
			c.enemy_timer = c.enemy_period
			if c.is_goblin():
				_goblin_raid(p)
			else:
				_slime_turn_action(p)
			if state != State.PLAYING:
				return


func _slime_turn_action(p: Vector2i) -> void:
	var c := board.get_cell(p)
	match c.slime_type:
		"gilded":
			_notify("Gilded Mimic escaped!", p, C_GOLD)
			sfx_event.emit("mimic_flee", p, {})
			board.kill_enemy(p, [])
		"frost":
			stats["enemy_damage"] += c.enemy_damage
			if has_relic("frostbite_charm"):
				relic_triggered.emit("frostbite_charm")
				_notify("Frostbite Charm: Permafrost resisted!", p, C_INFO)
			else:
				var frozen := board.freeze_nearby_tiles(p, 2)
				sfx_event.emit("frost_freeze", p, {"frozen": frozen})
				_notify("Permafrost! Froze %d tiles!" % frozen.size() if not frozen.is_empty() else "Frost Slime strikes!", p, C_INFO)
			_damage(c.enemy_damage, p)
		"cinder":
			stats["enemy_damage"] += c.enemy_damage
			sfx_event.emit("cinder_burst", p, {})
			_notify("Cinder scorch! -%d HP" % c.enemy_damage, p, C_BAD)
			_damage(c.enemy_damage, p)
		"venom":
			stats["enemy_damage"] += c.enemy_damage
			if not has_relic("antidote_vial"):
				var target := board.pick_spore_target(p)
				if target.x >= 0:
					c.spore_target = target
			sfx_event.emit("venom_spore", p, {})
			_notify("Venom Slime spits!", p, C_ARCANE)
			_damage(c.enemy_damage, p)
		_:
			stats["enemy_damage"] += c.enemy_damage
			_notify("%s strikes!" % String(Slimes.get_def(c.slime_type)["name"]), p, C_BAD)
			sfx_event.emit("slime_hit", p, {})
			_damage(c.enemy_damage, p)


func _wake_enemy(p: Vector2i) -> void:
	var c := board.get_cell(p)
	if c.enemy_awake:
		return
	c.enemy_awake = true
	if c.is_goblin():
		sfx_event.emit("goblin_wake", p, {})
		var mates := board.living_packmates(p)
		if not mates.is_empty():
			_notify("Goblin pack alerted!", p, C_GOLD)
			for m in mates:
				board.get_cell(m).enemy_awake = true
		elif c.goblin_role == "tamer":
			_notify("Goblin Tamer & Slime awake!", p, C_GOLD)
			if board.has_living_bond(p):
				board.get_cell(c.bond_pos).enemy_awake = true
		else:
			_notify("Exiled Goblin spotted you!", p, C_GOLD)
	else:
		var sname := String(Slimes.get_def(c.slime_type)["name"])
		var scol := Slimes.color_of(c.slime_type)
		if c.slime_type == "gilded":
			_notify("Gilded Mimic! Catch it in %dt!" % c.enemy_timer, p, C_GOLD)
		else:
			_notify("%s wakes up!" % sname, p, scol)
		sfx_event.emit("slime_wake", p, {})
		if c.slime_type == "venom" and not has_relic("antidote_vial"):
			var target := board.pick_spore_target(p)
			if target.x >= 0:
				c.spore_target = target
				sfx_event.emit("venom_spore", target, {})
		if board.has_living_bond(p):
			var tamer := board.get_cell(c.bond_pos)
			if not tamer.enemy_awake:
				tamer.enemy_awake = true
				sfx_event.emit("goblin_wake", c.bond_pos, {})


func _goblin_raid(p: Vector2i) -> void:
	var c := board.get_cell(p)
	var steal_amt := 6 if c.goblin_role == "exile" else 8
	if has_relic("goblin_snare"):
		steal_amt = maxi(1, steal_amt / 2)
		relic_triggered.emit("goblin_snare")
	if gold > 0:
		var taken := mini(gold, steal_amt)
		gold -= taken
		c.stolen_gold += taken
		stats["gold_stolen"] += taken
		bestiary_event.emit("goblin_" + c.goblin_role, "stolen", taken)
		_notify("Goblin stole -%dg!" % taken, p, C_GOLD)
		sfx_event.emit("goblin_steal", p, {"amount": taken})
	else:
		stats["enemy_damage"] += 1
		_notify("Empty purse! Goblin slashes!", p, C_BAD)
		sfx_event.emit("slime_hit", p, {})
		_damage(1, p)


func _floor_cleared() -> void:
	board.flag_all_dangers()
	var mult := _gold_mult()
	if mult > 1:
		relic_triggered.emit("greed_idol")
	var floor_bonus := 8 * (floor_index + 1) * mult
	var flawless := floor_damage_taken == 0
	var flawless_bonus := (FLAWLESS_BONUS * mult) if flawless else 0
	var interest := interest_preview(gold)
	if interest > 0 and has_relic("golden_chalice"):
		relic_triggered.emit("golden_chalice")
	var total := floor_bonus + flawless_bonus + interest
	gold += total
	stats["gold_earned"] += total
	stats["interest_earned"] += interest
	last_cashout = {
		"floor_bonus": floor_bonus,
		"flawless_bonus": flawless_bonus,
		"interest": interest,
		"total": total,
		"flawless": flawless,
	}
	_notify("Floor cleared! +%dg (incl. +%dg interest)" % [total, interest], NO_POS, C_GOLD)
	if floor_index >= FLOORS.size() - 1:
		sfx_event.emit("victory", NO_POS, {})
		_set_state(State.VICTORY)
	else:
		sfx_event.emit("floor_clear", NO_POS, {})
		reward_options = _roll_rewards(3, true)
		_set_state(State.REWARD)
	changed.emit()


# --- Combat & loot -----------------------------------------------------------

func _attack_enemy(p: Vector2i, events: Array) -> void:
	var c := board.get_cell(p)
	if not c.enemy_awake:
		_wake_enemy(p)

	# Symbiotic Slime Shield: Tamer ignores direct melee unless player wields Warhammer!
	if c.is_goblin() and c.goblin_role == "tamer" and board.has_living_bond(p):
		if has_relic("warhammer"):
			relic_triggered.emit("warhammer")
			_notify("Warhammer smashed Slime Shield!", p, C_GOLD)
		else:
			_notify("Slime Shield blocked! Corner the Slime!", p, C_BAD)
			sfx_event.emit("shield_block", p, {})
			_damage(1, c.bond_pos)
			return

	# Bone Slime Visor Shell: Warhammer smashes armor AND deals damage in the same swing!
	if c.is_slime() and c.armor_intact:
		c.armor_intact = false
		sfx_event.emit("bone_crack", p, {})
		if has_relic("warhammer"):
			relic_triggered.emit("warhammer")
			_notify("Warhammer crushed visor!", p, C_GOLD)
		else:
			if board.all_safe_neighbors_open(p):
				_notify("Visor shattered! Exposed!", p, C_GOOD)
			else:
				_notify("Visor shattered! It bashes back!", p, C_INFO)
				_damage(1, p)
			return

	var dmg := (2 if has_relic("sharp_sword") else 1) + active_bonus_dmg
	if has_relic("sharp_sword"):
		relic_triggered.emit("sharp_sword")
	c.enemy_hp -= dmg
	if c.enemy_hp <= 0:
		_notify("Slain!", p, C_GOOD)
		_slay(p, events, true, false)
	else:
		if c.is_goblin():
			var mates := board.living_packmates(p)
			if not mates.is_empty():
				var swiped := mini(gold, 5)
				if swiped > 0:
					gold -= swiped
					c.stolen_gold += swiped
					stats["gold_stolen"] += swiped
					bestiary_event.emit("goblin_" + c.goblin_role, "stolen", swiped)
				_notify("Pack ambush! -%dg & -1 HP" % swiped, p, C_BAD)
				sfx_event.emit("goblin_steal", p, {})
				_damage(1, p)
			elif c.goblin_role == "raider":
				_notify("Panicked goblin! No counter!", p, C_GOOD)
				sfx_event.emit("slime_hit", p, {})
			else:
				_notify("Hit! Goblin slashes back!", p, C_INFO)
				sfx_event.emit("slime_hit", p, {})
				_damage(1, p)
		else:
			_notify("Hit! It strikes back.", p, C_INFO)
			sfx_event.emit("slime_hit", p, {})
			_damage(1, p)


func _slay(p: Vector2i, events: Array, melee_kill: bool = false, was_cornered: bool = false) -> void:
	var c := board.get_cell(p)
	var was_goblin := c.is_goblin()
	var g_role := c.goblin_role
	var was_tamer := was_goblin and g_role == "tamer"
	var stype := c.slime_type
	var recovered := c.stolen_gold
	var partner_pos := c.bond_pos

	var entry_id := ("goblin_" + g_role) if was_goblin else ("slime_" + stype)
	bestiary_event.emit(entry_id, "slain", 1)
	if was_cornered:
		bestiary_event.emit(entry_id, "cornered", 1)

	board.kill_enemy(p, events)
	stats["enemies_slain"] += 1
	if was_goblin:
		stats["goblins_slain"] += 1
		sfx_event.emit("goblin_die", p, {})
		if was_tamer and partner_pos.x >= 0 and board.in_bounds(partner_pos):
			var partner := board.get_cell(partner_pos)
			if partner.is_living_enemy():
				partner.enemy_period += 2
				partner.enemy_timer += 4
				_notify("Tether broken! Slime stunned +4t", partner_pos, C_INFO)
		var mult := _gold_mult()
		var snare_bonus := 12 if has_relic("goblin_snare") else 0
		if snare_bonus > 0:
			relic_triggered.emit("goblin_snare")
		var bounty := (rng.randi_range(6, 10) + snare_bonus) * mult
		var total_drop := recovered + bounty
		gold += total_drop
		stats["gold_earned"] += bounty
		if recovered > 0:
			_notify("Recovered %dg + %dg bounty!" % [recovered, bounty], p, C_GOLD)
		else:
			_notify("+%dg goblin loot" % bounty, p, C_GOLD)
		sfx_event.emit("coin", p, {"amount": total_drop})
		if mult > 1:
			relic_triggered.emit("greed_idol")
	else:
		if stype == "cinder" and melee_kill:
			sfx_event.emit("cinder_burst", p, {})
			_notify("Volatile Core! -1 burn HP", p, C_BAD)
			_damage(1, p)
			if state != State.PLAYING:
				return

		var mult := _gold_mult()
		if stype == "gilded":
			var jackpot := 25 * mult
			gold += jackpot
			keys += 1
			stats["gold_earned"] += jackpot
			_notify("JACKPOT! +%dg & +1 Key!" % jackpot, p, C_GOLD)
			sfx_event.emit("treasure", p, {})
			sfx_event.emit("coin", p, {"amount": jackpot})
		else:
			sfx_event.emit("slime_die", p, {})
			if rng.randf() < 0.45:
				keys += 1
				var bonus := 4 * mult
				gold += bonus
				stats["gold_earned"] += bonus
				_notify("+1 key  +%dg" % bonus, p, C_GOLD)
			else:
				var g := rng.randi_range(8, 14) * mult
				gold += g
				stats["gold_earned"] += g
				_notify("+%dg" % g, p, C_GOLD)
		if mult > 1:
			relic_triggered.emit("greed_idol")
		if stype == "venom" and has_relic("antidote_vial"):
			relic_triggered.emit("antidote_vial")
			_heal(1, "Antidote Vial", p)
		if has_relic("vampire_fang"):
			relic_triggered.emit("vampire_fang")
			_heal(1, "Vampire Fang", p)


func _trigger_trap(p: Vector2i) -> void:
	if has_relic("iron_boots"):
		relic_triggered.emit("iron_boots")
		_notify("Iron Boots: trap ignored!", p, C_GOOD)
		sfx_event.emit("shield_block", p, {})
		return
	sfx_event.emit("trap", p, {})
	var enemies := board.living_enemies()
	if enemies.is_empty():
		_notify("Spike trap!", p, C_BAD)
		_damage(1, p)
		return
	_notify("Alarm! Enemies wake enraged!", p, C_BAD)
	for q in enemies:
		var c := board.get_cell(q)
		c.enemy_awake = true
		c.enemy_timer = maxi(2, c.enemy_timer - ALARM_TURNS)


func _loot_treasure(p: Vector2i) -> void:
	sfx_event.emit("treasure", p, {})
	var r := rng.randf()
	if r < 0.30 and hp < max_hp:
		_heal(1, "Treasure", p)
	elif r < 0.60:
		keys += 1
		_notify("Treasure: +1 key", p, C_GOLD)
	else:
		var mult := _gold_mult()
		if mult > 1:
			relic_triggered.emit("greed_idol")
		var g := rng.randi_range(10, 18) * mult
		gold += g
		stats["gold_earned"] += g
		_notify("Treasure: +%dg" % g, p, C_GOLD)
		sfx_event.emit("coin", p, {"amount": g})


func _discover_trace(trace_id: String, pos: Vector2i) -> void:
	if not Lore.TRACES.has(trace_id):
		return
	if not discovered_traces.has(trace_id):
		discovered_traces.append(trace_id)
	stats["traces_found"] += 1
	var t: Dictionary = Lore.TRACES[trace_id]
	var col := Lore.color_of_faction(String(t["faction"]))
	_notify("Lore Trace!", pos, col)
	if has_relic("lantern_echoes"):
		relic_triggered.emit("lantern_echoes")
		var bonus := 10 * _gold_mult()
		gold += bonus
		stats["gold_earned"] += bonus
		_notify("Lantern of Echoes: +%dg!" % bonus, pos, C_GOLD)
		sfx_event.emit("coin", pos, {"amount": bonus})
	sfx_event.emit("trace_found", pos, {"id": trace_id})
	trace_discovered.emit(trace_id, pos)


func _loot_vault(p: Vector2i) -> void:
	sfx_event.emit("vault_open", p, {})
	var options := _roll_rewards(1, false)
	if options.is_empty() or Relics.is_consumable(options[0]):
		var mult := _gold_mult()
		var g := 40 * mult
		gold += g
		stats["gold_earned"] += g
		_notify("Vault: +%dg!" % g, p, C_GOLD)
		sfx_event.emit("coin", p, {"amount": g})
		return
	_notify("Vault: %s!" % Relics.DEFS[options[0]]["name"], p, C_GOLD)
	_grant(options[0])


func _grant(id: String) -> void:
	var def: Dictionary = Relics.DEFS[id]
	if Relics.is_consumable(id):
		match id:
			"bandage":
				_heal(2, "Bandage")
			"gold_pouch":
				_add_gold(25, "Gold Pouch")
				sfx_event.emit("coin", NO_POS, {"amount": 25})
		return
	relics.append(id)
	match id:
		"heart_locket":
			max_hp += 1
			_heal(1, "Heart Locket")
		"skeleton_key":
			keys += 2
		"bomb_suit":
			bomb_suit_ready = true
	if Relics.is_active(id):
		charges[id] = def["charges"]
	relic_triggered.emit(id)
	_notify("Gained relic: %s" % def["name"], NO_POS, C_GOLD)


func _roll_rewards(count: int, offer_heal: bool) -> Array[String]:
	var pool: Array[String] = []
	for key in Relics.DEFS.keys():
		var id: String = key
		if not Relics.is_consumable(id) and not relics.has(id):
			pool.append(id)
	_shuffle(pool)
	var out: Array[String] = []
	var relic_slots := count - (1 if offer_heal and hp < max_hp else 0)
	for i in mini(relic_slots, pool.size()):
		out.append(pool[i])
	if offer_heal and hp < max_hp:
		out.append("bandage")
	while out.size() < count:
		out.append("gold_pouch" if not out.has("gold_pouch") else "bandage")
	return out


# --- Helpers -----------------------------------------------------------------

func _ensure_generated(p: Vector2i, events: Array) -> void:
	if board.generated:
		return
	var lucky := has_relic("lucky_charm")
	if lucky:
		relic_triggered.emit("lucky_charm")
	board.generate(p, 2 if lucky else 1)
	var expose_count := 0
	if has_relic("metal_detector"):
		expose_count += 2
		relic_triggered.emit("metal_detector")
	if active_scout_mines > 0:
		expose_count += active_scout_mines
		active_scout_mines = 0
	if expose_count > 0:
		board.expose_random_mines(expose_count, events)
	if has_relic("lantern_echoes"):
		# Reveal 1 random Lore Trace tile right away!
		for q in board.all_positions():
			var qc := board.get_cell(q)
			if qc.trace_id != "" and not qc.revealed and qc.is_clearable():
				board.reveal(q, events)
				relic_triggered.emit("lantern_echoes")
				break


func _add_gold(amount: int, source: String) -> void:
	gold += amount
	stats["gold_earned"] += amount
	_notify("%s: +%dg" % [source, amount], NO_POS, C_GOLD)


func _damage(amount: int, pos: Vector2i) -> void:
	if state != State.PLAYING:
		return
	if aegis_barrier:
		aegis_barrier = false
		relic_triggered.emit("aegis_buckler")
		_notify("Aegis Barrier blocked the blow!", pos, C_GOLD)
		sfx_event.emit("shield_block", pos, {})
		return
	hp -= amount
	floor_damage_taken += amount
	stats["damage_taken"] += amount
	_notify("-%d HP" % amount, pos, C_BAD)
	damaged.emit(amount)
	if hp <= 0:
		hp = 0
		sfx_event.emit("game_over", pos, {})
		_set_state(State.GAME_OVER)


func _heal(amount: int, source: String, pos: Vector2i = NO_POS) -> void:
	var before := hp
	hp = mini(max_hp, hp + amount)
	if hp > before:
		_notify("%s: +%d HP" % [source, hp - before], pos, C_GOOD)
		sfx_event.emit("heal", pos, {})


func _gold_mult() -> int:
	return 2 if has_relic("greed_idol") else 1


func _notify(text: String, pos: Vector2i, color: Color) -> void:
	notified.emit(text, pos, color)


func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
