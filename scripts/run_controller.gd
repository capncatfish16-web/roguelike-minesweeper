class_name RunController
extends RefCounted
## Owns one run: HP, floors, keys, gold, relics and turn processing.
## The UI listens to the signals; tests drive it directly.

signal changed
signal notified(text: String, pos: Vector2i, color: Color)
signal damaged(amount: int)
signal state_changed(state: int)

enum State { TITLE, PICK_START, PLAYING, REWARD, GAME_OVER, VICTORY }

const NO_POS := Vector2i(-1, -1)
const C_BAD := Color("ff6b6b")
const C_GOOD := Color("6ad38a")
const C_GOLD := Color("ffd166")
const C_INFO := Color("b8c4ff")

const START_HP := 3
## Turns between attacks once a slime is awake (Thick Skin adds 5).
const ENEMY_PERIOD := 10
const ALARM_TURNS := 4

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
	gold = 0
	floor_index = 0
	turns = 0
	relics.clear()
	charges.clear()
	board = null
	stats = {
		"mines_hit": 0, "traps_hit": 0, "enemies_slain": 0,
		"vaults_opened": 0, "damage_taken": 0, "enemy_damage": 0,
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
		floor_index += 1
	start_floor()


func start_floor() -> void:
	var f: Dictionary = FLOORS[floor_index]
	board = Board.new(f["w"], f["h"], rng)
	var period := ENEMY_PERIOD + (5 if has_relic("thick_skin") else 0)
	board.setup(f["mines"], f["traps"], f["treasure"], f["enemies"], f["locked"], f["enemy_hp"], period)
	bomb_suit_ready = has_relic("bomb_suit")
	for id in relics:
		if Relics.is_active(id):
			charges[id] = Relics.DEFS[id]["charges"]
	_set_state(State.PLAYING)
	_notify("Floor %d. Clear every safe tile to descend." % (floor_index + 1), NO_POS, C_INFO)
	if has_relic("healing_herb"):
		_heal(1, "Healing Herb")
	if floor_index > 0 and has_relic("skeleton_key"):
		keys += 1
		_notify("Skeleton Key: +1 key", NO_POS, C_GOLD)
	changed.emit()


func has_relic(id: String) -> bool:
	return relics.has(id)


func floor_count() -> int:
	return FLOORS.size()


# --- Player input --------------------------------------------------------------

## Left click: reveal, chord, attack a slime or unlock a vault.
func primary_action(p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	var c := board.get_cell(p)
	var events: Array = []
	if c.flagged or (c.revealed and not board.generated):
		return
	if c.kind == Cell.Kind.LOCKED and keys <= 0:
		_notify("Locked. Find a key!", p, C_INFO)
		return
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
	_after_action(events)


## Right click: toggle a flag. Free action.
func secondary_action(p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	if board.toggle_flag(p):
		changed.emit()


func use_ability(id: String, p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	if int(charges.get(id, 0)) <= 0:
		return
	var events: Array = []
	_ensure_generated(p, events)
	match id:
		"scanner":
			board.scan(p, 1, events)
		"defuser":
			if not board.defuse(p, events):
				_notify("Nothing to probe there.", p, C_INFO)
				return
		_:
			return
	charges[id] = int(charges[id]) - 1
	_after_action(events)


# --- Turn processing -------------------------------------------------------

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
					_notify("Bomb Suit absorbed the blast!", pos, C_GOOD)
				else:
					_notify("Boom!", pos, C_BAD)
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
			"exposed":
				_notify("Detected!", pos, C_INFO)
			"scan":
				_notify("Scanned", pos, C_INFO)


func _tick_enemies() -> void:
	for p in board.living_enemies():
		var c := board.get_cell(p)
		if not c.enemy_awake:
			if board.neighbors(p).any(func(q: Vector2i) -> bool: return board.get_cell(q).revealed):
				c.enemy_awake = true
				_notify("A slime wakes up!", p, C_INFO)
			continue
		c.enemy_timer -= 1
		if c.enemy_timer <= 0:
			c.enemy_timer = c.enemy_period
			stats["enemy_damage"] += 1
			_notify("Slime attacks!", p, C_BAD)
			_damage(1, p)
			if state != State.PLAYING:
				return


func _floor_cleared() -> void:
	board.flag_all_dangers()
	var bonus := 10 * (floor_index + 1) * _gold_mult()
	gold += bonus
	_notify("Floor cleared! +%d gold" % bonus, NO_POS, C_GOLD)
	if floor_index >= FLOORS.size() - 1:
		_set_state(State.VICTORY)
	else:
		reward_options = _roll_rewards(3, true)
		_set_state(State.REWARD)
	changed.emit()


# --- Combat & loot -------------------------------------------------------

func _attack_enemy(p: Vector2i, events: Array) -> void:
	var c := board.get_cell(p)
	c.enemy_awake = true
	var dmg := 2 if has_relic("sharp_sword") else 1
	c.enemy_hp -= dmg
	if c.enemy_hp <= 0:
		_notify("Slain!", p, C_GOOD)
		_slay(p, events)
	else:
		_notify("Hit! It strikes back.", p, C_INFO)
		_damage(1, p)


func _slay(p: Vector2i, events: Array) -> void:
	board.kill_enemy(p, events)
	stats["enemies_slain"] += 1
	if rng.randf() < 0.5:
		keys += 1
		_notify("+1 key", p, C_GOLD)
	else:
		var g := rng.randi_range(8, 15) * _gold_mult()
		gold += g
		_notify("+%d gold" % g, p, C_GOLD)
	if has_relic("vampire_fang"):
		_heal(1, "Vampire Fang")


func _trigger_trap(p: Vector2i) -> void:
	if has_relic("iron_boots"):
		_notify("Iron Boots: trap ignored", p, C_GOOD)
		return
	var enemies := board.living_enemies()
	if enemies.is_empty():
		_notify("Spike trap!", p, C_BAD)
		_damage(1, p)
		return
	_notify("Alarm! Slimes wake up enraged", p, C_BAD)
	for q in enemies:
		var c := board.get_cell(q)
		c.enemy_awake = true
		c.enemy_timer = maxi(2, c.enemy_timer - ALARM_TURNS)


func _loot_treasure(p: Vector2i) -> void:
	var r := rng.randf()
	if r < 0.35 and hp < max_hp:
		_heal(1, "Treasure", p)
	elif r < 0.7:
		keys += 1
		_notify("Treasure: +1 key", p, C_GOLD)
	else:
		var g := rng.randi_range(10, 20) * _gold_mult()
		gold += g
		_notify("Treasure: +%d gold" % g, p, C_GOLD)


func _loot_vault(p: Vector2i) -> void:
	var options := _roll_rewards(1, false)
	if options.is_empty() or Relics.is_consumable(options[0]):
		var g := 50 * _gold_mult()
		gold += g
		_notify("Vault: +%d gold" % g, p, C_GOLD)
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
				gold += 30
				_notify("+30 gold", NO_POS, C_GOLD)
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


# --- Helpers -------------------------------------------------------------

func _ensure_generated(p: Vector2i, events: Array) -> void:
	if board.generated:
		return
	board.generate(p, 2 if has_relic("lucky_charm") else 1)
	if has_relic("metal_detector"):
		board.expose_random_mines(2, events)


func _damage(amount: int, pos: Vector2i) -> void:
	if state != State.PLAYING:
		return
	hp -= amount
	stats["damage_taken"] += amount
	_notify("-%d HP" % amount, pos, C_BAD)
	damaged.emit(amount)
	if hp <= 0:
		hp = 0
		_set_state(State.GAME_OVER)


func _heal(amount: int, source: String, pos: Vector2i = NO_POS) -> void:
	var before := hp
	hp = mini(max_hp, hp + amount)
	if hp > before:
		_notify("%s: +%d HP" % [source, hp - before], pos, C_GOOD)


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
