class_name RunController
extends RefCounted
## Owns one run: HP, floors, keys, gold economy, relics, Merchant Shop, and turns.
## The UI and AudioManager listen to signals; headless tests drive it directly.

signal changed
signal notified(text: String, pos: Vector2i, color: Color)
signal damaged(amount: int)
signal state_changed(state: int)
signal sfx_event(kind: String, pos: Vector2i, meta: Dictionary)
signal relic_triggered(id: String)

enum State { TITLE, PICK_START, PLAYING, REWARD, SHOP, GAME_OVER, VICTORY }

const NO_POS := Vector2i(-1, -1)
const C_BAD := Color("fe5f55")
const C_GOOD := Color("50d890")
const C_GOLD := Color("f5c542")
const C_INFO := Color("7fd6ff")
const C_ARCANE := Color("b892ff")

const START_HP := 3
const START_GOLD := 15
const SKIP_REWARD_GOLD := 15
const FLAWLESS_BONUS := 12
const BASE_REROLL_COST := 8
const REROLL_STEP := 4
## Turns between attacks once a slime is awake (Thick Skin adds 5).
const ENEMY_PERIOD := 10
const ALARM_TURNS := 4

const FLOOR_NAMES := [
	"Amethyst Crypt",
	"Mossy Catacomb",
	"Flooded Vaults",
	"Cinder Forge",
	"Obsidian Keep",
]

const FLOORS := [
	{"w": 9, "h": 9, "mines": 10, "traps": 0, "treasure": 2, "enemies": 1, "locked": 0, "enemy_hp": 2},
	{"w": 11, "h": 10, "mines": 14, "traps": 1, "treasure": 2, "enemies": 1, "locked": 1, "enemy_hp": 2},
	{"w": 12, "h": 11, "mines": 18, "traps": 2, "treasure": 3, "enemies": 2, "locked": 1, "enemy_hp": 2},
	{"w": 14, "h": 12, "mines": 24, "traps": 3, "treasure": 3, "enemies": 2, "locked": 1, "enemy_hp": 3},
	{"w": 16, "h": 13, "mines": 32, "traps": 4, "treasure": 4, "enemies": 3, "locked": 2, "enemy_hp": 3},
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
var stats: Dictionary = {}

# Economy, shop & temporary single-floor buffs from supplies.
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
	board = null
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
		"mines_hit": 0, "traps_hit": 0, "enemies_slain": 0,
		"vaults_opened": 0, "damage_taken": 0, "enemy_damage": 0,
		"gold_earned": START_GOLD, "gold_spent": 0, "interest_earned": 0,
		"items_bought": 0, "relics_sold": 0,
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


## Skip the free between-floor relic pick and pocket gold instead (Slay the Spire / Balatro).
func skip_reward() -> void:
	if state != State.REWARD:
		return
	_add_gold(SKIP_REWARD_GOLD, "Skipped spoils")
	sfx_event.emit("coin", NO_POS, {"amount": SKIP_REWARD_GOLD})
	_open_shop()


func start_floor() -> void:
	var f: Dictionary = FLOORS[floor_index]
	board = Board.new(f["w"], f["h"], rng)
	var period := ENEMY_PERIOD + (5 if has_relic("thick_skin") else 0)
	board.setup(f["mines"], f["traps"], f["treasure"], f["enemies"], f["locked"], f["enemy_hp"], period)
	bomb_suit_ready = has_relic("bomb_suit")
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
	_notify("Floor %d: %s — clear every safe tile to descend." % [floor_index + 1, floor_name()], NO_POS, C_INFO)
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
	return 20 if has_relic("golden_chalice") else 10


func interest_preview(balance: int = -1) -> int:
	var g := gold if balance < 0 else balance
	return mini(interest_cap(), maxi(0, g) / interest_step())


func shop_price(id: String) -> int:
	var base := Relics.base_cost(id)
	if has_relic("merchant_ledger"):
		return maxi(4, int(round(base * 0.75)))
	return base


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
	# Always stock a Crimson Tonic first when the player is hurt.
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
	# Reprice remaining slots if the player just bought Merchant Ledger!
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
			_notify("Runed Whetstone: +1 slime damage next floor!", NO_POS, C_INFO)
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

## Left click: reveal, chord, attack a slime or unlock a vault.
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


## Right click: toggle a flag. Free action.
func secondary_action(p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	if board.toggle_flag(p):
		var placed := board.get_cell(p).flagged
		sfx_event.emit("flag_place" if placed else "flag_remove", p, {})
		changed.emit()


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
	# Killing one slime can open tiles that corner another, so loop.
	for i in 16:
		var cornered := board.cornered_enemies()
		if cornered.is_empty():
			break
		var more: Array = []
		for q in cornered:
			_notify("Cornered!", q, C_GOOD)
			_slay(q, more)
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
				_trigger_trap(pos)
			"treasure":
				_loot_treasure(pos)
			"vault":
				stats["vaults_opened"] += 1
				_loot_vault(pos)
			"defused":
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
				c.enemy_awake = true
				_notify("A slime wakes up!", p, C_INFO)
				sfx_event.emit("slime_wake", p, {})
			continue
		c.enemy_timer -= 1
		if c.enemy_timer <= 0:
			c.enemy_timer = c.enemy_period
			stats["enemy_damage"] += 1
			_notify("Slime strikes!", p, C_BAD)
			sfx_event.emit("slime_hit", p, {})
			_damage(1, p)
			if state != State.PLAYING:
				return


func _floor_cleared() -> void:
	board.flag_all_dangers()
	var mult := _gold_mult()
	if mult > 1:
		relic_triggered.emit("greed_idol")
	var floor_bonus := 12 * (floor_index + 1) * mult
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
	c.enemy_awake = true
	var dmg := (2 if has_relic("sharp_sword") else 1) + active_bonus_dmg
	if has_relic("sharp_sword"):
		relic_triggered.emit("sharp_sword")
	c.enemy_hp -= dmg
	if c.enemy_hp <= 0:
		_notify("Slain!", p, C_GOOD)
		_slay(p, events)
	else:
		_notify("Hit! It strikes back.", p, C_INFO)
		sfx_event.emit("slime_hit", p, {})
		_damage(1, p)


func _slay(p: Vector2i, events: Array) -> void:
	board.kill_enemy(p, events)
	stats["enemies_slain"] += 1
	sfx_event.emit("slime_die", p, {})
	var mult := _gold_mult()
	if rng.randf() < 0.5:
		keys += 1
		var bonus := 5 * mult
		gold += bonus
		stats["gold_earned"] += bonus
		_notify("+1 key  +%dg" % bonus, p, C_GOLD)
	else:
		var g := rng.randi_range(12, 20) * mult
		gold += g
		stats["gold_earned"] += g
		_notify("+%dg" % g, p, C_GOLD)
	if mult > 1:
		relic_triggered.emit("greed_idol")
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
	_notify("Alarm! Slimes enraged!", p, C_BAD)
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
		var g := rng.randi_range(14, 24) * mult
		gold += g
		stats["gold_earned"] += g
		_notify("Treasure: +%dg" % g, p, C_GOLD)
		sfx_event.emit("coin", p, {"amount": g})


func _loot_vault(p: Vector2i) -> void:
	sfx_event.emit("vault_open", p, {})
	var options := _roll_rewards(1, false)
	if options.is_empty() or Relics.is_consumable(options[0]):
		var mult := _gold_mult()
		var g := 50 * mult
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
				_add_gold(30, "Gold Pouch")
				sfx_event.emit("coin", NO_POS, {"amount": 30})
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


## Rewards are relics you don't own yet. After a floor, if you're hurt, the
## last slot is a Bandage so a bad floor doesn't end the run outright.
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


func _add_gold(amount: int, source: String) -> void:
	gold += amount
	stats["gold_earned"] += amount
	_notify("%s: +%dg" % [source, amount], NO_POS, C_GOLD)


func _damage(amount: int, pos: Vector2i) -> void:
	if state != State.PLAYING:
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
