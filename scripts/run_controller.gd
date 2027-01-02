class_name RunController
extends RefCounted
## Owns one run: HP, 12-Floor campaign with 3 Boss Arenas (Vaelkor Floor 4,
## Kragmora Floor 8, The Hollow Sovereign Floor 12), 6 Slime variants, 5 Goblin
## archetypes, Escalating Flat+% Goblin Heists & Relic Pilfering, Flag Quiver Cap
## + Cleared-Tile Marker Flags + Flagged-Tile Instant Reveal, 25 Relics,
## Merchant's Anvil +1 Forging, Black Market Legendaries, Lore Traces, and Bestiary.

signal changed
signal notified(text: String, pos: Vector2i, color: Color)
signal damaged(amount: int)
signal state_changed(state: int)
signal sfx_event(kind: String, pos: Vector2i, meta: Dictionary)
signal relic_triggered(id: String)
signal trace_discovered(trace_id: String, pos: Vector2i)
signal bestiary_event(entry_id: String, kind: String, amount: int)

# --- Boss & Outro Signals (Wave 2 UI / Audio hooks) --------------------------
signal boss_floor_entered(boss_id: String, boss_name: String, subtitle: String)
signal boss_spell_cast(spell_name: String, subtitle: String, accent: Color)
signal boss_defeated_event(boss_id: String, boss_name: String)
signal boss_execution_triggered(boss_name: String)
signal boss_sfx_requested(sfx_name: String)
signal game_outro_requested()

enum State { TITLE, PICK_START, PLAYING, REWARD, SHOP, GAME_OVER, VICTORY }

const MAX_FLOOR := 12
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
## Tapered 12-floor clear gold payouts (with major Boss payouts on Floors 4, 8, 12).
const FLOOR_CLEAR_GOLD := [10, 14, 18, 32, 22, 24, 26, 40, 28, 30, 32, 50]

const FLOOR_NAMES := [
	"Amethyst Crypt",
	"Mossy Catacomb",
	"Flooded Vaults",
	"Shattered Vault of Chains",
	"Fungal Warren",
	"Cinder Forge",
	"Sunken Ossuary",
	"The Harmonic Quarry",
	"Eclipse Gallery",
	"Shattered Bastion",
	"Threshold of the Hollow",
	"The Hollow Sanctum",
]

const FLOORS := [
	# Wing 1: Floors 1-4 (Vaelkor)
	{"w": 9, "h": 9, "mines": 10, "traps": 0, "treasure": 2, "slimes": ["emerald"], "goblins": 0, "exile": false, "sym": 0, "sym_slimes": [], "special_goblins": [], "locked": 0, "enemy_hp": 2, "boss": ""},
	{"w": 10, "h": 10, "mines": 14, "traps": 1, "treasure": 2, "slimes": ["emerald"], "goblins": 0, "exile": true, "sym": 0, "sym_slimes": [], "special_goblins": [], "locked": 1, "enemy_hp": 2, "boss": ""},
	{"w": 11, "h": 11, "mines": 18, "traps": 2, "treasure": 2, "slimes": ["frost"], "goblins": 2, "exile": false, "sym": 0, "sym_slimes": [], "special_goblins": [], "locked": 1, "enemy_hp": 2, "boss": ""},
	{"w": 13, "h": 13, "mines": 22, "traps": 2, "treasure": 2, "slimes": [], "goblins": 0, "exile": false, "sym": 0, "sym_slimes": [], "special_goblins": [], "locked": 0, "enemy_hp": 2, "boss": "vaelkor"},
	# Wing 2: Floors 5-8 (Kragmora)
	{"w": 11, "h": 11, "mines": 20, "traps": 2, "treasure": 2, "slimes": ["venom"], "goblins": 0, "exile": false, "sym": 1, "sym_slimes": ["emerald"], "special_goblins": ["burrower"], "locked": 1, "enemy_hp": 2, "boss": ""},
	{"w": 12, "h": 12, "mines": 24, "traps": 3, "treasure": 3, "slimes": ["cinder", "gilded"], "goblins": 2, "exile": false, "sym": 0, "sym_slimes": [], "special_goblins": ["briber"], "locked": 2, "enemy_hp": 3, "boss": ""},
	{"w": 13, "h": 13, "mines": 28, "traps": 3, "treasure": 3, "slimes": ["bone", "frost"], "goblins": 1, "exile": false, "sym": 1, "sym_slimes": ["venom"], "special_goblins": ["burrower"], "locked": 2, "enemy_hp": 3, "boss": ""},
	{"w": 14, "h": 14, "mines": 28, "traps": 3, "treasure": 2, "slimes": [], "goblins": 0, "exile": false, "sym": 0, "sym_slimes": [], "special_goblins": [], "locked": 0, "enemy_hp": 3, "boss": "kragmora"},
	# Wing 3: Floors 9-12 (The Hollow Sovereign)
	{"w": 13, "h": 13, "mines": 28, "traps": 3, "treasure": 3, "slimes": ["cinder", "venom", "gilded"], "goblins": 2, "exile": false, "sym": 0, "sym_slimes": [], "special_goblins": ["briber"], "mini_megas": 1, "locked": 2, "enemy_hp": 3, "boss": ""},
	{"w": 14, "h": 14, "mines": 32, "traps": 4, "treasure": 3, "slimes": ["bone", "cinder", "frost"], "goblins": 0, "exile": false, "sym": 1, "sym_slimes": ["venom"], "special_goblins": ["burrower", "briber"], "mini_megas": 2, "locked": 2, "enemy_hp": 3, "boss": ""},
	{"w": 14, "h": 14, "mines": 35, "traps": 4, "treasure": 4, "slimes": ["bone", "cinder", "venom"], "goblins": 0, "exile": false, "sym": 2, "sym_slimes": ["frost", "cinder"], "special_goblins": ["briber", "burrower"], "mini_megas": 2, "locked": 2, "enemy_hp": 3, "boss": ""},
	{"w": 15, "h": 15, "mines": 34, "traps": 4, "treasure": 3, "slimes": [], "goblins": 0, "exile": false, "sym": 0, "sym_slimes": [], "special_goblins": [], "locked": 0, "enemy_hp": 3, "boss": "sovereign"},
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
var upgraded_relics: Dictionary = {}
var charges: Dictionary = {}
var reward_options: Array[String] = []
var board: Board
var bomb_suit_ready := false
var bomb_suit_blocks := 0
var aegis_barrier := false
var aegis_barrier_stacks := 0
var stats: Dictionary = {}
## Lore traces discovered on THIS run (resets on new run; randomized every run!).
var discovered_traces: Array[String] = []

var floor_damage_taken := 0
var last_cashout: Dictionary = {}
var shop_relics: Array[Dictionary] = []
var shop_supplies: Array[Dictionary] = []
## Black Market Legendary Pedestal (Floors 5-12 Shops!).
var shop_legendary: Dictionary = {}
var shop_rerolls := 0
var next_floor_scout_mines := 0
var next_floor_bonus_dmg := 0
var next_floor_bonus_charges := 0
var active_scout_mines := 0
var active_bonus_dmg := 0

# --- Boss / Floor 12 Duel Run Modifiers --------------------------------------
## Permanent curses inflicted if the player melee-kills Corrupted Vanguard Echoes:
## "guilt_bren" (-1 Max Flag), "guilt_mira" (-1 Melee DMG, floor 1), "guilt_veyra" (+1 Boss DMG taken).
var sovereign_curses: Array[String] = []
var sovereign_flag_penalty := 0
var sovereign_bonus_flags := 0
var sovereign_sword_bonus := 0
var bosses_defeated_this_run: Array[String] = []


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
	upgraded_relics.clear()
	charges.clear()
	discovered_traces.clear()
	board = null
	bomb_suit_ready = false
	bomb_suit_blocks = 0
	aegis_barrier = false
	aegis_barrier_stacks = 0
	floor_damage_taken = 0
	last_cashout.clear()
	shop_relics.clear()
	shop_supplies.clear()
	shop_legendary.clear()
	shop_rerolls = 0
	next_floor_scout_mines = 0
	next_floor_bonus_dmg = 0
	next_floor_bonus_charges = 0
	active_scout_mines = 0
	active_bonus_dmg = 0
	sovereign_curses.clear()
	sovereign_flag_penalty = 0
	sovereign_bonus_flags = 0
	sovereign_sword_bonus = 0
	bosses_defeated_this_run.clear()
	stats = {
		"mines_hit": 0, "traps_hit": 0, "enemies_slain": 0, "goblins_slain": 0,
		"vaults_opened": 0, "damage_taken": 0, "enemy_damage": 0,
		"gold_earned": START_GOLD, "gold_spent": 0, "gold_stolen": 0,
		"interest_earned": 0, "items_bought": 0, "relics_sold": 0,
		"relics_forged": 0, "relics_pilfered": 0, "goblins_escaped": 0,
		"traces_found": 0, "bosses_slain": 0,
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
	sovereign_flag_penalty = 0
	sovereign_bonus_flags = 0
	sovereign_sword_bonus = 0

	var traces := Lore.pick_random_for_floor(discovered_traces, rng, floor_index)
	var boss_type := String(f.get("boss", ""))

	if boss_type != "":
		match boss_type:
			"vaelkor":
				board.setup_boss_vaelkor(f["mines"], f["traps"], f["treasure"], traces)
				bestiary_event.emit("boss_vaelkor", "seen", 1)
			"kragmora":
				board.setup_boss_kragmora(f["mines"], f["traps"], f["treasure"], traces)
				bestiary_event.emit("boss_kragmora", "seen", 1)
			"sovereign":
				board.setup_boss_sovereign(f["mines"], f["traps"], f["treasure"], traces)
				bestiary_event.emit("boss_sovereign", "seen", 1)
	else:
		var pbonus := (8 if is_upgraded("thick_skin") else 5) if has_relic("thick_skin") else 0
		var gbonus := (6 if is_upgraded("thick_skin") else 4) if has_relic("thick_skin") else 0
		if has_relic("eclipse_crown"):
			var ec_slow := 6 if is_upgraded("eclipse_crown") else 4
			pbonus += ec_slow
			gbonus += ec_slow
		var period := ENEMY_PERIOD + pbonus
		var gperiod := GOBLIN_PERIOD + gbonus
		var slimes_arr: Array = f.get("slimes", ["emerald"])
		var sym_slimes_arr: Array = f.get("sym_slimes", [])
		var special_gobs: Array = f.get("special_goblins", [])
		var mini_mega_count := int(f.get("mini_megas", 0))
		board.setup(
			f["mines"], f["traps"], f["treasure"], slimes_arr.size(), f["locked"],
			f["enemy_hp"], period,
			int(f.get("goblins", 0)), bool(f.get("exile", false)), int(f.get("sym", 0)),
			traces, gperiod, slimes_arr, sym_slimes_arr, pbonus, special_gobs, mini_mega_count
		)
		# Frostbite Charm slows Frost Slimes (+3t, or ALL slimes when +1 Masterwork!)
		if has_relic("frostbite_charm"):
			var all_slimes := is_upgraded("frostbite_charm")
			for p in board.living_enemies():
				var ec := board.get_cell(p)
				if ec.is_slime() and (all_slimes or ec.slime_type == "frost"):
					ec.enemy_period += 3
					ec.enemy_timer += 3

	# Record Bestiary sightings for visible creatures & vaults on this floor!
	for p in board.all_positions():
		var c := board.get_cell(p)
		if c.is_slime():
			bestiary_event.emit("slime_" + c.slime_type, "seen", 1)
		elif c.is_goblin():
			bestiary_event.emit("goblin_" + c.goblin_role, "seen", 1)
		elif c.is_special_enemy():
			var b_entry := _special_bestiary_id(c.enemy_kind)
			if b_entry != "":
				bestiary_event.emit(b_entry, "seen", 1)
		elif c.kind == Cell.Kind.LOCKED:
			bestiary_event.emit("hazard_vault", "seen", 1)

	bomb_suit_blocks = (2 if is_upgraded("bomb_suit") else 1) if has_relic("bomb_suit") else 0
	bomb_suit_ready = bomb_suit_blocks > 0
	aegis_barrier = false
	aegis_barrier_stacks = 0
	floor_damage_taken = 0
	active_scout_mines = next_floor_scout_mines
	active_bonus_dmg = next_floor_bonus_dmg
	var bonus_charges := next_floor_bonus_charges
	next_floor_scout_mines = 0
	next_floor_bonus_dmg = 0
	next_floor_bonus_charges = 0
	for id in relics:
		if Relics.is_active(id):
			var base_ch := int(Relics.DEFS[id]["charges"])
			var up_ch := 1 if is_upgraded(id) else 0
			charges[id] = base_ch + up_ch + bonus_charges
	_set_state(State.PLAYING)

	var msg := "Floor %d/%d: %s — Flag Quiver: %d/%d." % [
		floor_index + 1, MAX_FLOOR, floor_name(), flags_remaining(), flag_cap()
	]
	if boss_type == "vaelkor":
		msg = "[BOSS] FLOOR 4 — VAELKOR, THE CHAINED COLOSSUS awakens! Three violet chains thrum across the vault..."
	elif boss_type == "kragmora":
		msg = "[BOSS] FLOOR 8 — KRAGMORA, THE PYRITE MAW stirs beneath its resonant crystal pit..."
	elif boss_type == "sovereign":
		msg = "[FINAL BOSS] FLOOR 12 — THE HOLLOW SOVEREIGN descends upon the Sanctum. The Eclipse seals the air..."
	elif floor_index == 1:
		msg = "Floor 2: Exiled Goblin! Raids escalate (Flat + %%) and pilfer a relic on Raid 3."
	elif floor_index == 2:
		msg = "Floor 3: Frost Slime & Goblin Pack! Guard your Flag Quiver (%d flags)." % flag_cap()
	elif floor_index == 4:
		msg = "Floor 5: Fungal Warren — Symbiotic Tamer & Burrow Slink! Slay Slink before Raid 3!"
	elif floor_index == 5:
		msg = "Floor 6: Cinder Forge — Cinder Slime, Gilded Mimic & Gilded Herald!"
	elif floor_index == 6:
		msg = "Floor 7: Sunken Ossuary — Armored Bone Slime! Crack visors with 1 melee hit first."
	elif floor_index == 8:
		msg = "Floor 9: Eclipse Gallery -- Proto-M.E.G.A. scout detected! Beware Anti-One-Shot Adapt & 3x3 Leap!"
	elif floor_index == 9:
		msg = "Floor 10: Shattered Bastion -- Twin Proto-M.E.G.A. scouts patrol the flagstones!"
	elif floor_index == 10:
		msg = "Floor 11: Threshold of the Hollow -- Twin Proto-M.E.G.A.s guard the descent to the Sanctum!"
	_notify(msg, NO_POS, C_ARCANE if boss_type != "" else C_INFO)

	if has_relic("healing_herb") and hp < max_hp:
		relic_triggered.emit("healing_herb")
		_heal(2 if is_upgraded("healing_herb") else 1, "Healing Herb")
	if floor_index > 0 and has_relic("skeleton_key"):
		var k_add := 2 if is_upgraded("skeleton_key") else 1
		keys += k_add
		relic_triggered.emit("skeleton_key")
		_notify("Skeleton Key: +%d key%s" % [k_add, "s" if k_add > 1 else ""], NO_POS, C_GOLD)

	if boss_type != "":
		boss_floor_entered.emit(boss_type, board.boss_name, board.boss_subtitle)
		boss_sfx_requested.emit("boss_alert")
	changed.emit()


func has_relic(id: String) -> bool:
	return relics.has(id)


func is_upgraded(id: String) -> bool:
	return bool(upgraded_relics.get(id, false))


func floor_count() -> int:
	return FLOORS.size()


func floor_name() -> String:
	return FLOOR_NAMES[clampi(floor_index, 0, FLOOR_NAMES.size() - 1)]


func is_boss_floor() -> bool:
	return board != null and board.is_boss_floor()


## Returns structured HUD data for Wave 2 Boss Banners, HP bars, and telegraphs.
func get_boss_hud_info() -> Dictionary:
	if board == null or not board.is_boss_floor():
		return {}
	var clear_info := board.safe_clear_stats()
	return {
		"boss_id": board.boss_id,
		"name": board.boss_name,
		"subtitle": board.boss_subtitle,
		"hp": board.boss_hp,
		"max_hp": board.boss_max_hp,
		"phase": board.boss_phase,
		"shields": board.boss_shields,
		"timer": board.boss_timer,
		"max_timer": board.boss_max_timer,
		"executable": board.boss_executable,
		"breath_timer": board.breath_timer,
		"breath_max_timer": board.breath_max_timer,
		"breath_axis": board.breath_axis,
		"breath_lanes": board.breath_lanes.duplicate(),
		"harmonic_flags": board.harmonic_confirmed_flags().size(),
		"clear_ratio": float(clear_info["ratio"]),
		"clear_pct": int(round(float(clear_info["ratio"]) * 100.0)),
		"curses": sovereign_curses.duplicate(),
		"sealed_vaults": board.soul_vaults().size(),
		"marshal_respawn_timer": board.marshal_respawn_timer,
		"mega_remaining": board.mega_remaining,
	}


# --- A1: Flag Quiver Cap -----------------------------------------------------

func flag_cap() -> int:
	var mines := board.mine_count() if board != null else int(FLOORS[floor_index]["mines"])
	var base := maxi(3, int(floor(float(mines) * 0.75)))
	var bonus := 0
	if has_relic("flagsmith_belt"):
		bonus += 6 if is_upgraded("flagsmith_belt") else 3
	if sovereign_curses.has("guilt_bren"):
		bonus -= 1
	bonus += sovereign_bonus_flags - sovereign_flag_penalty
	return maxi(2, base + bonus)


func flags_used() -> int:
	return board.flags_placed() if board != null else 0


func flags_remaining() -> int:
	return maxi(0, flag_cap() - flags_used())


# --- B1 + B4: Combined Escalating Flat + Percentage Goblin Steal Formula -----

func goblin_steal_preview(role: String, raids_done: int, current_gold: int = -1) -> Dictionary:
	var g := gold if current_gold < 0 else current_gold
	var r := maxi(0, raids_done)
	var flat := 4 + 3 * r
	var pct := 0.10 + 0.05 * float(r)
	match role:
		"burrower":
			flat = 6 + 5 * r
			pct = 0.15 + 0.07 * float(r)
		"raider", "tamer":
			flat = 5 + 4 * r
			pct = 0.12 + 0.06 * float(r)
	pct = minf(pct, 0.50)
	var pct_gold := int(round(float(g) * pct))
	var raw := flat + pct_gold
	var final_amt := raw
	if has_relic("goblin_snare"):
		var factor := 0.25 if is_upgraded("goblin_snare") else 0.50
		final_amt = maxi(1, int(round(float(raw) * factor)))
	final_amt = mini(g, final_amt) if g > 0 else 0
	return {
		"flat": flat,
		"pct_int": int(round(pct * 100.0)),
		"pct_gold": pct_gold,
		"raw": raw,
		"final": final_amt,
	}


# --- Economy, C2 Merchant's Anvil & C3 Black Market --------------------------

func interest_step() -> int:
	if has_relic("golden_chalice"):
		return 3 if is_upgraded("golden_chalice") else 4
	return 5


func interest_cap() -> int:
	if has_relic("golden_chalice"):
		return 22 if is_upgraded("golden_chalice") else 15
	return 8


func interest_preview(balance: int = -1) -> int:
	var g := gold if balance < 0 else balance
	return mini(interest_cap(), maxi(0, g) / interest_step())


func _shop_discount() -> float:
	if has_relic("merchant_ledger"):
		return 0.65 if is_upgraded("merchant_ledger") else 0.75
	return 1.0


func shop_price(id: String) -> int:
	var base := float(Relics.base_cost(id))
	var inflation := 1.0 if Relics.is_legendary(id) else (1.0 + 0.10 * float(floor_index / 2))
	var price := base * inflation * _shop_discount()
	return maxi(6, int(round(price)))


func anvil_cost(id: String) -> int:
	var base := float(Relics.anvil_base_cost(id))
	return maxi(20, int(round(base * _shop_discount())))


func upgradeable_relics() -> Array[String]:
	var out: Array[String] = []
	for id in relics:
		if not is_upgraded(id) and Relics.DEFS.has(id) and Relics.DEFS[id].has("up_desc"):
			out.append(id)
	return out


func forge_relic(id: String) -> bool:
	if state != State.SHOP or not has_relic(id) or is_upgraded(id):
		return false
	var cost := anvil_cost(id)
	if gold < cost:
		_notify("Anvil needs %dg to forge +1." % cost, NO_POS, C_BAD)
		sfx_event.emit("shop_nope", NO_POS, {})
		return false
	gold -= cost
	stats["gold_spent"] += cost
	stats["relics_forged"] += 1
	upgraded_relics[id] = true
	if has_relic("merchant_ledger"):
		relic_triggered.emit("merchant_ledger")
	match id:
		"heart_locket":
			max_hp += 2
			_heal(2, "Masterwork Heart Locket +1")
		"bomb_suit":
			bomb_suit_blocks = 2
			bomb_suit_ready = true
	if Relics.is_active(id):
		charges[id] = int(Relics.DEFS[id]["charges"]) + 1
	_refresh_shop_prices()
	relic_triggered.emit(id)
	_notify("FORGED %s +1 Masterwork!" % Relics.DEFS[id]["name"], NO_POS, C_GOLD)
	sfx_event.emit("anvil_forge", NO_POS, {"id": id})
	changed.emit()
	return true


func reroll_cost() -> int:
	var free_rolls := (2 if is_upgraded("merchant_ledger") else 1) if has_relic("merchant_ledger") else 0
	if shop_rerolls < free_rolls:
		return 0
	var paid_rolls := shop_rerolls - free_rolls
	return BASE_REROLL_COST + paid_rolls * REROLL_STEP


func _open_shop() -> void:
	shop_rerolls = 0
	_stock_shop()
	_set_state(State.SHOP)
	if not shop_legendary.is_empty():
		_notify("Peddler's Black Market OPEN! Forge +1 Masterworks or claim a Legendary Relic!", NO_POS, C_ARCANE)
	else:
		_notify("Peddler's Camp: buy gear, forge +1 at the Anvil, or save for interest.", NO_POS, C_GOLD)
	changed.emit()


func _stock_shop() -> void:
	shop_relics.clear()
	shop_supplies.clear()
	shop_legendary.clear()

	var pool: Array[String] = []
	var leg_pool: Array[String] = []
	for key in Relics.DEFS.keys():
		var id: String = key
		if Relics.is_consumable(id) or relics.has(id):
			continue
		if Relics.is_legendary(id):
			leg_pool.append(id)
		else:
			pool.append(id)
	_shuffle(pool)
	for i in mini(2, pool.size()):
		shop_relics.append({"id": pool[i], "cost": shop_price(pool[i]), "sold": false})

	# Black Market Legendary Pedestal unlocks after Floor 4 Boss (entering Floors 5-12)!
	if floor_index >= 3 and not leg_pool.is_empty():
		_shuffle(leg_pool)
		var lid: String = leg_pool[0]
		shop_legendary = {"id": lid, "cost": shop_price(lid), "sold": false}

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


func buy_shop_legendary() -> bool:
	if state != State.SHOP or shop_legendary.is_empty() or bool(shop_legendary.get("sold", false)):
		return false
	var lid: String = String(shop_legendary["id"])
	var cost: int = shop_price(lid)
	if gold < cost:
		_notify("Black Market requires %dg!" % cost, NO_POS, C_BAD)
		sfx_event.emit("shop_nope", NO_POS, {})
		return false
	gold -= cost
	stats["gold_spent"] += cost
	stats["items_bought"] += 1
	shop_legendary["sold"] = true
	if has_relic("merchant_ledger"):
		relic_triggered.emit("merchant_ledger")
	_grant(lid)
	_refresh_shop_prices()
	sfx_event.emit("legendary_buy", NO_POS, {"cost": cost, "id": lid})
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
	var was_up := is_upgraded(id)
	var val := Relics.sell_value(id, was_up)
	relics.erase(id)
	upgraded_relics.erase(id)
	charges.erase(id)
	if id == "heart_locket":
		var drop := 3 if was_up else 1
		max_hp = maxi(1, max_hp - drop)
		hp = mini(hp, max_hp)
	elif id == "bomb_suit":
		bomb_suit_ready = false
		bomb_suit_blocks = 0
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
	if not shop_legendary.is_empty():
		shop_legendary["cost"] = shop_price(String(shop_legendary["id"]))


# --- Player input ------------------------------------------------------------

func primary_action(p: Vector2i) -> void:
	if state != State.PLAYING or not board.in_bounds(p):
		return
	var c := board.get_cell(p)
	var events: Array = []
	board.last_revealed.clear()

	# Boss & Anchor & Soul-Vault interactions
	if c.is_boss():
		_attack_boss(p, events)
		return
	if c.is_boss_anchor():
		_notify("Dwarven Anchor! Surround its 4 cardinal sides (open safe + flag mines) to snap its chain!", p, C_ARCANE)
		sfx_event.emit("shield_block", p, {})
		return
	if c.revealed and not board.generated:
		return
	if c.kind == Cell.Kind.LOCKED and keys <= 0:
		_notify("Locked vault! Find or buy a key.", p, C_INFO)
		sfx_event.emit("shop_nope", p, {})
		return

	# FLAG OVERHAUL: Left-clicking / tapping a flagged unrevealed tile removes the flag
	# (refunding it to the Quiver) and IMMEDIATELY reveals / triggers the tile!
	if not c.revealed and c.flagged:
		c.flagged = false
		sfx_event.emit("flag_remove", p, {"auto_unflag": true})
		_check_shardling_locks()

	_ensure_generated(p, events)
	if c.is_soul_vault():
		_open_soul_vault_tile(p, events)
	elif c.is_living_enemy():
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
	var c := board.get_cell(p)
	if c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_boss() or c.is_boss_anchor() or c.is_soul_vault():
		return
	if c.revealed and (not c.is_clearable() or c.exploded or c.defused):
		return

	var already_flagged := c.cleared_flagged if c.revealed else c.flagged
	# Flag Quiver Cap: unflagging always works; placing (normal OR cleared-tile marker) costs 1 flag!
	if not already_flagged and flags_remaining() <= 0:
		_notify("Flag Quiver empty (%d/%d)! Reclaim a flag or use memory!" % [flags_used(), flag_cap()], p, C_BAD)
		sfx_event.emit("flag_empty", p, {})
		return

	if board.toggle_flag(p):
		if c.revealed:
			var placed := c.cleared_flagged
			var ev := "flag_cleared_place" if placed else "flag_cleared_remove"
			sfx_event.emit(ev, p, {"cleared": true})
			boss_sfx_requested.emit(ev)
		else:
			var placed := c.flagged
			sfx_event.emit("flag_place" if placed else "flag_remove", p, {})

		# Immediate flag-driven boss mechanics (Shardling lock, Vaelkor anchors, Kragmora shatter, Mirror shatter)
		_check_shardling_locks()
		if board.boss_id == "vaelkor":
			var anchor_ev: Array = []
			_check_vaelkor_anchors(anchor_ev)
			if not anchor_ev.is_empty():
				_process_events(anchor_ev)
		elif board.boss_id == "kragmora":
			_check_kragmora_harmonic_shatter()
		elif board.boss_id == "sovereign" and board.boss_phase == 2:
			_check_sovereign_mirror_shatter()
		changed.emit()


## Recalls all flags on the board (both unrevealed and cleared-tile markers) back to the Flag Quiver.
## Immediately unlocks any flag-pinned Shardlings and triggers UI / auto-save refresh.
func recall_all_flags() -> int:
	if state != State.PLAYING or board == null:
		return 0
	var removed := board.recall_all_flags()
	if removed <= 0:
		return 0
	_check_shardling_locks()
	sfx_event.emit("flag_cleared_remove", NO_POS, {"recalled": removed})
	boss_sfx_requested.emit("flag_cleared_remove")
	_notify("Recalled %d flag%s to quiver." % [removed, "" if removed == 1 else "s"], NO_POS, C_INFO)
	changed.emit()
	return removed


## Instant self-cast active relic (Aegis Greatshield & Legendary Sovereign's Hourglass!).
func activate_self_ability(id: String) -> bool:
	if state != State.PLAYING or int(charges.get(id, 0)) <= 0:
		return false
	if id == "aegis_buckler":
		if aegis_barrier and aegis_barrier_stacks > 0:
			_notify("Aegis Barrier is already active!", NO_POS, C_INFO)
			sfx_event.emit("shop_nope", NO_POS, {})
			return false
		charges[id] = int(charges[id]) - 1
		aegis_barrier_stacks = maxi(1, aegis_barrier_stacks + 1)
		aegis_barrier = true
		relic_triggered.emit(id)
		_notify("Aegis Greatshield raised! Next damage blocked.", NO_POS, C_GOLD)
		sfx_event.emit("shield_block", NO_POS, {})
		changed.emit()
		return true
	elif id == "sovereign_hourglass":
		charges[id] = int(charges[id]) - 1
		var freeze_turns := 8 if is_upgraded(id) else 6
		var slowed := 0
		for p in board.living_enemies():
			var ec := board.get_cell(p)
			if ec.enemy_awake and not ec.enemy_locked:
				ec.enemy_timer += freeze_turns
				slowed += 1
		# Kragmora's unstoppable 9t Maw ignores all temporal effects!
		relic_triggered.emit(id)
		_heal(1, "Sovereign's Hourglass")
		if board.boss_id == "kragmora":
			_notify("Hourglass! Froze %d minions (+%dt) & +1 HP! (Kragmora ignores time!)" % [slowed, freeze_turns], NO_POS, C_INFO)
		else:
			_notify("Hourglass! Froze %d enemies (+%dt) & +1 HP!" % [slowed, freeze_turns], NO_POS, C_INFO)
		sfx_event.emit("scan", NO_POS, {})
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

	# Check Shardling flag-locks first
	_check_shardling_locks()

	# Cornered enemies loop (handles M.E.G.A. corner damage + Kinetic Leap & Echo Freeing!)
	for i in 16:
		var cornered := board.cornered_enemies()
		if cornered.is_empty():
			break
		var more: Array = []
		for q in cornered:
			var ec := board.get_cell(q)
			if not ec.is_living_enemy():
				continue
			if ec.enemy_kind == "mega":
				_corner_damage_mega(q, more)
			elif ec.enemy_kind == "mini_mega":
				_corner_damage_mini_mega(q, more)
			else:
				_notify("Cornered!", q, C_GOOD)
				_slay(q, more, false, true)
		_process_events(more)
		if state != State.PLAYING:
			changed.emit()
			return

	# Boss-specific post-action checks (Anchors, Perimeter DMG, Harmonic Shatter, Sovereign Phases!)
	if board.is_boss_floor():
		_post_action_boss_checks()
		if state != State.PLAYING:
			changed.emit()
			return
	else:
		if board.is_cleared():
			_floor_cleared()
			return

	_tick_enemies()
	if state != State.PLAYING:
		changed.emit()
		return

	if board.is_boss_floor():
		_tick_boss()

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
				if bomb_suit_blocks > 0 or bomb_suit_ready:
					bomb_suit_blocks = maxi(0, bomb_suit_blocks - 1)
					bomb_suit_ready = bomb_suit_blocks > 0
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
	# During Sovereign's Execution climax, pause remaining attacks so player gets the finisher!
	if board.boss_id == "sovereign" and board.boss_executable:
		return
	for p in board.living_enemies():
		var c := board.get_cell(p)
		if not c.is_living_enemy() or c.enemy_locked:
			continue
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
			if c.is_special_enemy():
				_special_enemy_turn_action(p)
			elif c.is_goblin():
				_goblin_raid(p)
			else:
				_slime_turn_action(p)
			if state != State.PLAYING:
				return


func _special_enemy_turn_action(p: Vector2i) -> void:
	var c := board.get_cell(p)
	stats["enemy_damage"] += c.enemy_damage
	match c.enemy_kind:
		"shardling":
			_notify("Shardling slices! -%d HP" % c.enemy_damage, p, C_BAD)
			sfx_event.emit("slime_hit", p, {})
			_damage(c.enemy_damage, p)
		"eclipse_marshal":
			_notify("Eclipse Marshal cleaves! -%d HP" % c.enemy_damage, p, C_BAD)
			sfx_event.emit("cinder_burst", p, {})
			_damage(c.enemy_damage, p)
		"mega":
			_notify("M.E.G.A. CANNON SALVO! -%d HP!" % c.enemy_damage, p, C_BAD)
			boss_sfx_requested.emit("boss_attack")
			sfx_event.emit("mine", p, {})
			_damage(c.enemy_damage, p)
		"mini_mega":
			_notify("Proto-M.E.G.A. cleaver slash! -%d HP!" % c.enemy_damage, p, C_BAD)
			boss_sfx_requested.emit("boss_attack")
			sfx_event.emit("cinder_burst", p, {})
			_damage(c.enemy_damage, p)
		"echo_bren", "echo_mira", "echo_veyra":
			_notify("%s strikes! Corner to FREE!" % _echo_name(c.enemy_kind), p, C_ARCANE)
			sfx_event.emit("slime_hit", p, {})
			_damage(c.enemy_damage, p)
		_:
			_damage(c.enemy_damage, p)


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
	if c.is_special_enemy():
		if c.enemy_kind == "mini_mega":
			_notify("Proto-M.E.G.A. online! Anti-One-Shot & 3x3 Leap!", p, Color("ff9e42"))
		sfx_event.emit("slime_wake", p, {})
		return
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
		elif c.goblin_role == "burrower":
			_notify("Burrow Slink awake! Slay before Raid 3!", p, Color("ff9e42"))
		elif c.goblin_role == "briber":
			_notify("Gilded Herald awake! Will frenzy Slimes!", p, C_ARCANE)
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
	var prev := goblin_steal_preview(c.goblin_role, c.goblin_raids, gold)
	var taken: int = int(prev["final"])
	c.goblin_raids += 1

	if has_relic("goblin_snare") and gold > 0:
		relic_triggered.emit("goblin_snare")

	if taken > 0:
		gold -= taken
		c.stolen_gold += taken
		stats["gold_stolen"] += taken
		bestiary_event.emit("goblin_" + c.goblin_role, "stolen", taken)
		_notify("Raid #%d! Stole -%dg (%dg+%d%%)!" % [
			c.goblin_raids, taken, int(prev["flat"]), int(prev["pct_int"])
		], p, C_GOLD)
		sfx_event.emit("goblin_steal", p, {"amount": taken})
	else:
		stats["enemy_damage"] += 1
		_notify("Empty purse! Goblin slashes!", p, C_BAD)
		sfx_event.emit("slime_hit", p, {})
		_damage(1, p)
		if state != State.PLAYING:
			return

	if c.goblin_role == "briber":
		var woke_any := false
		var frenzied := 0
		for q in board.living_enemies():
			if q == p:
				continue
			var ec := board.get_cell(q)
			if not ec.enemy_awake and not woke_any:
				_wake_enemy(q)
				woke_any = true
			elif ec.is_slime() and ec.enemy_awake:
				ec.enemy_timer = maxi(1, ec.enemy_timer - 2)
				frenzied += 1
		_notify("GREED BRIBE! Slimes -2t frenzy (%d)!" % frenzied, p, C_ARCANE)
		sfx_event.emit("goblin_bribe", p, {"frenzied": frenzied})

	var pilfer_raid := 2 if c.goblin_role == "burrower" else 3
	if c.goblin_raids == pilfer_raid and c.stolen_relic == "" and not relics.is_empty():
		_pilfer_relic(c, p)

	if c.goblin_role == "burrower":
		if c.goblin_raids == 2:
			_notify("BURROW WARNING! Escapes next raid!", p, C_BAD)
		elif c.goblin_raids >= 3:
			var lost_gold := c.stolen_gold
			var lost_relic := c.stolen_relic
			stats["goblins_escaped"] += 1
			board.burrow_escape_goblin(p)
			var loss_msg := "Burrow Slink ESCAPED FOREVER with %dg!" % lost_gold
			if lost_relic != "" and Relics.DEFS.has(lost_relic):
				loss_msg = "ESCAPED FOREVER with %dg & %s!" % [lost_gold, Relics.DEFS[lost_relic]["name"]]
			_notify(loss_msg, p, C_BAD)
			sfx_event.emit("goblin_burrow", p, {"lost_gold": lost_gold, "lost_relic": lost_relic})


func _pilfer_relic(c: Cell, p: Vector2i) -> void:
	var idx := rng.randi_range(0, relics.size() - 1)
	var rid: String = relics[idx]
	var was_up := is_upgraded(rid)
	relics.remove_at(idx)
	upgraded_relics.erase(rid)
	charges.erase(rid)
	if rid == "bomb_suit":
		bomb_suit_ready = false
		bomb_suit_blocks = 0
	c.stolen_relic = rid
	c.stolen_relic_upgraded = was_up
	stats["relics_pilfered"] += 1
	var rname: String = String(Relics.DEFS[rid]["name"]) + (" +1" if was_up else "")
	_notify("PILFERED %s! Slay to recover!" % rname, p, C_BAD)
	sfx_event.emit("relic_pilfer", p, {"relic": rid})


# --- Boss Engine (Vaelkor, Kragmora, The Hollow Sovereign) -------------------

func _post_action_boss_checks() -> void:
	match board.boss_id:
		"vaelkor":
			var ev: Array = []
			_check_vaelkor_anchors(ev)
			if not ev.is_empty():
				_process_events(ev)
				if state != State.PLAYING:
					return
			# Once unchained, newly revealed perimeter tiles around Vaelkor deal 1 DMG!
			if board.boss_shields == 0 and board.boss_hp > 0:
				var hit_perimeter := false
				for rp in board.last_revealed:
					if board.is_adjacent_to_boss(rp):
						hit_perimeter = true
						break
				if hit_perimeter:
					board.boss_hp = maxi(0, board.boss_hp - 1)
					boss_sfx_requested.emit("boss_hit")
					_notify("Perimeter exposed! Vaelkor -1 HP (%d/%d)" % [board.boss_hp, board.boss_max_hp], board.boss_origin, C_GOOD)
					if board.boss_hp <= 0:
						_on_boss_defeated()
						return
				elif board.is_cleared():
					board.boss_hp = 0
					_on_boss_defeated()
					return
		"kragmora":
			_check_kragmora_harmonic_shatter()
		"sovereign":
			_check_sovereign_post_action()


func _tick_boss() -> void:
	if not board.generated or state != State.PLAYING:
		return
	match board.boss_id:
		"vaelkor":
			_tick_vaelkor()
		"kragmora":
			_tick_kragmora()
		"sovereign":
			_tick_sovereign()


func _attack_boss(p: Vector2i, events: Array) -> void:
	if not board.generated:
		_notify("Reveal your first safe tile before engaging the Boss!", p, C_INFO)
		sfx_event.emit("shop_nope", p, {})
		return

	match board.boss_id:
		"vaelkor":
			if board.boss_shields > 0:
				_notify("CHAINED SHIELD (%d Anchors left)! Corner the Dwarven Pylons first!" % board.boss_shields, p, C_BAD)
				sfx_event.emit("shield_block", p, {})
				boss_sfx_requested.emit("shield_block")
				return
			var dmg := _player_melee_damage()
			board.boss_hp = maxi(0, board.boss_hp - dmg)
			boss_sfx_requested.emit("boss_hit")
			sfx_event.emit("slime_hit", p, {})
			if board.boss_hp <= 0:
				_notify("VAELKOR SLAIN!", p, C_GOLD)
				_on_boss_defeated()
				return
			_notify("Struck Vaelkor for %d DMG (%d/%d)! Colossus slams back!" % [dmg, board.boss_hp, board.boss_max_hp], p, C_GOLD)
			_damage(_boss_damage_amount(1), p)
			_after_action(events)
		"kragmora":
			_notify("CLANG! Kragmora's Pyrite Hide is IMMUNE to melee! Flag 3 mines in the 5x5 Zone!", p, C_GOLD)
			sfx_event.emit("shield_block", p, {})
			boss_sfx_requested.emit("kragmora_clang")
			return
		"sovereign":
			if board.boss_executable:
				board.boss_hp = 0
				board.boss_executable = false
				boss_sfx_requested.emit("boss_execute")
				sfx_event.emit("boss_execute", p, {})
				boss_execution_triggered.emit(board.boss_name)
				_notify("EXECUTION! THE HOLLOW SOVEREIGN FALLS!", p, C_GOLD)
				_on_boss_defeated()
				return
			# Extreme Punishment for attacking Sovereign before Execution!
			boss_spell_cast.emit("SOVEREIGN'S WRATH", "Melee punished! -2 HP, -2 Flags & Retaliatory Shroud!", C_BAD)
			boss_sfx_requested.emit("sovereign_punish")
			sfx_event.emit("mine", p, {})
			var drain := 2
			if flags_remaining() >= drain:
				sovereign_flag_penalty += drain
			else:
				sovereign_flag_penalty += flags_remaining()
				var gold_loss := mini(gold, 25)
				if gold_loss > 0:
					gold -= gold_loss
					_notify("Sovereign's Wrath drained -%dg!" % gold_loss, p, C_BAD)
			_cast_eclipse_shroud()
			_damage(_boss_damage_amount(2), p)
			changed.emit()


# --- Boss 1: Vaelkor, the Chained Colossus -----------------------------------

func _check_vaelkor_anchors(events: Array) -> void:
	if board.boss_id != "vaelkor":
		return
	var anchors := board.boss_anchors()
	for ap in anchors:
		if board.is_anchor_cornered(ap):
			board.break_anchor(ap, events)
			board.boss_shields = maxi(0, board.boss_shields - 1)
			boss_sfx_requested.emit("chain_break")
			sfx_event.emit("chain_break", ap, {})

			# Tighten breath cadence as chains break (6t -> 5t -> 4t)
			board.breath_max_timer = clampi(6 - (3 - board.boss_shields), 4, 6)
			board.breath_timer = clampi(board.breath_timer + 2, 4, 5)
			_retarget_vaelkor_breath()

			# Spawn 2 awake enemy reinforcements!
			for r_i in 2:
				var sp := board.pick_boss_spawn_spot()
				if sp.x >= 0:
					var st := "frost" if (r_i == 1 and rng.randf() < 0.5) else "emerald"
					board.spawn_half_cornered_slime(st, 2, 9)

			if board.boss_shields == 0:
				boss_spell_cast.emit("COLOSSUS UNCHAINED!", "All 3 Chains broken! Strike Vaelkor or clear adjacent stone!", C_GOLD)
				_notify("ALL CHAINS SNAPPED! Vaelkor is VULNERABLE!", board.boss_origin, C_GOLD)
			else:
				boss_spell_cast.emit("CHAIN SNAPPED — ENRAGED SHIFT!", "Vaelkor redirects 3-Lane Breath onto the next Anchor & summons 2 foes!", C_ARCANE)
				_notify("Anchor shattered (%d left)! Breath aimed at next Anchor!" % board.boss_shields, ap, C_ARCANE)


func _retarget_vaelkor_breath() -> void:
	var anchors := board.boss_anchors()
	var target := board.boss_origin
	if not anchors.is_empty():
		target = anchors[0]
	board.breath_axis = "row" if rng.randi() % 2 == 0 else "col"
	var center_lane := target.y if board.breath_axis == "row" else target.x
	var max_coord := (board.height - 1) if board.breath_axis == "row" else (board.width - 1)
	var mid := clampi(center_lane, 1, max_coord - 1)
	board.breath_lanes = [mid - 1, mid, mid + 1]


func _tick_vaelkor() -> void:
	board.breath_timer -= 1
	if board.breath_timer > 0:
		return
	boss_spell_cast.emit("AMETHYST BREATH", "3-lane crystal deluge — 2 DMG, tiles resealed & 2 slimes!", Color("c78cff"))
	boss_sfx_requested.emit("boss_spell")
	sfx_event.emit("boss_spell", board.boss_origin, {"boss": "vaelkor"})
	_damage(_boss_damage_amount(2), board.boss_origin)
	if state != State.PLAYING:
		return

	# Cover revealed safe tiles across the 3 breath lanes with fresh randomized tiles
	var lane_cells: Array[Vector2i] = []
	for p in board.all_positions():
		if board.is_in_breath_lane(p):
			var c := board.get_cell(p)
			if c.revealed and c.is_clearable():
				lane_cells.append(p)
	if not lane_cells.is_empty():
		board.reset_tiles_region(lane_cells, 0.16, mini(2, lane_cells.size() / 4))

	# Spawn 2 awake, HALF-CORNERED Slimes around the map!
	for i in 2:
		var stype := "frost" if (i == 1 and board.boss_shields <= 1) else "emerald"
		board.spawn_half_cornered_slime(stype, 2, 9)

	board.breath_max_timer = clampi(6 - (3 - board.boss_shields), 4, 6)
	board.breath_timer = board.breath_max_timer
	_retarget_vaelkor_breath()


# --- Boss 2: Kragmora, the Pyrite Maw ----------------------------------------

func _check_kragmora_harmonic_shatter() -> void:
	if board.boss_id != "kragmora" or board.boss_hp <= 0 or state != State.PLAYING:
		return
	var confirmed := board.harmonic_confirmed_flags()
	if confirmed.size() < 3:
		return

	# Consume 3 confirmed mine flags & defuse them!
	for i in 3:
		var mp := confirmed[i]
		var mc := board.get_cell(mp)
		mc.flagged = false
		mc.defused = true
		mc.revealed = true

	board.boss_hp = maxi(0, board.boss_hp - 2)
	boss_spell_cast.emit("HARMONIC SHATTER!", "3 mines resonated — Kragmora takes 2 DMG (%d/%d)!" % [board.boss_hp, board.boss_max_hp], C_GOLD)
	boss_sfx_requested.emit("harmonic_shatter")
	sfx_event.emit("harmonic_shatter", board.boss_origin, {})

	if board.boss_hp <= 0:
		_on_boss_defeated()
		return

	# Reset Kragmora's 5x5 Harmonic Zone with brand-new covered tiles & >= 4 mines!
	var hz_positions: Array[Vector2i] = []
	for y in range(board.harmonic_zone.position.y, board.harmonic_zone.end.y):
		for x in range(board.harmonic_zone.position.x, board.harmonic_zone.end.x):
			hz_positions.append(Vector2i(x, y))
	board.reset_tiles_region(hz_positions, 0.22, 4)

	# Spawn 2 fast Melee-Only Shardlings outside the 5x5 zone!
	for i in 2:
		var sp := board.pick_boss_spawn_spot(board.harmonic_zone)
		if sp.x >= 0:
			board.spawn_special_enemy(sp, "shardling", 2, 4, 1, true, false)
			bestiary_event.emit("boss_shardling", "seen", 1)
	_notify("Kragmora's quarry fractures — two frantic Shardlings skitter across the stone!", board.boss_origin, C_GOLD)
	_check_shardling_locks()


func _check_shardling_locks() -> void:
	if board == null:
		return
	for p in board.living_enemies():
		var c := board.get_cell(p)
		if c.enemy_kind != "shardling":
			continue
		var locked_now := board.is_shardling_flag_locked(p)
		if locked_now and not c.enemy_locked:
			c.enemy_locked = true
			bestiary_event.emit("boss_shardling", "cornered", 1)
			_notify("Shardling pinned by flags!", p, C_INFO)
			sfx_event.emit("defuse", p, {})
			boss_sfx_requested.emit("shardling_lock")
		elif not locked_now and c.enemy_locked:
			c.enemy_locked = false
			_notify("Shardling breaks free!", p, C_BAD)
			sfx_event.emit("slime_wake", p, {})


func _tick_kragmora() -> void:
	# Unstoppable 9t countdown — ignores ALL slowdowns, stuns, and hourglasses!
	board.boss_timer -= 1
	if board.boss_timer > 0:
		return
	board.boss_timer = board.boss_max_timer
	boss_spell_cast.emit("PYRITE MAW CRUSH", "Unstoppable seismic bite — 2 DMG!", C_BAD)
	boss_sfx_requested.emit("boss_attack")
	sfx_event.emit("mine", board.boss_origin, {})
	_damage(_boss_damage_amount(2), board.boss_origin)


# --- Final Boss: The Hollow Sovereign (Phases 1, 2, 3 + Execution) -----------

func _check_sovereign_post_action() -> void:
	if board.boss_id != "sovereign" or board.boss_executable or state != State.PLAYING:
		return

	# Phase 1 & 2: Clearing >= 80% of safe tiles deals 2 DMG to the Sovereign!
	if board.boss_phase == 1 or board.boss_phase == 2:
		if board.last_revealed.size() >= 3:
			board.sovereign_clear_stall = 0
		var ratio := float(board.safe_clear_stats()["ratio"])
		if ratio >= 0.80:
			_damage_sovereign_phase_progress("SANCTUM FRACTURED!", "80%% safe tiles cleared — Sovereign -2 HP!")
			return

	# Phase 2: Flagging 2 confirmed mines inside an active Mirror Ring shatters it for 2 DMG!
	if board.boss_phase == 2:
		_check_sovereign_mirror_shatter()


func _check_sovereign_mirror_shatter() -> void:
	if board.boss_id != "sovereign" or board.boss_phase != 2 or state != State.PLAYING:
		return
	for idx in board.boss_mirrors.size():
		var m: Dictionary = board.boss_mirrors[idx]
		if bool(m.get("shattered", false)):
			continue
		var confirmed := board.mirror_confirmed_flags(idx)
		if confirmed.size() >= 2:
			for i in 2:
				var mp := confirmed[i]
				var mc := board.get_cell(mp)
				mc.flagged = false
				mc.defused = true
				mc.revealed = true
			m["shattered"] = true
			board.sync_boss_zones()
			boss_sfx_requested.emit("harmonic_shatter")
			_damage_sovereign_phase_progress("MIRROR RING SHATTERED!", "2 mines flagged inside Mirror Ring — Sovereign -2 HP!")
			return


func _damage_sovereign_phase_progress(title: String, subtitle: String) -> void:
	board.boss_hp = maxi(4 if board.boss_phase == 2 else 8, board.boss_hp - 2)
	boss_spell_cast.emit(title, subtitle, C_GOLD)
	boss_sfx_requested.emit("boss_hit")

	if board.boss_phase == 1 and board.boss_hp <= 8:
		_enter_sovereign_phase_2()
	elif board.boss_phase == 2 and board.boss_hp <= 4:
		_enter_sovereign_phase_3()
	else:
		# Reset arena with fresh randomized tiles and accelerate pressure!
		board.boss_shrouds.clear()
		board.boss_mirrors.clear()
		board.reset_full_arena_tiles(34, 4, true)
		board.boss_max_timer = maxi(7, board.boss_max_timer - 2)
		board.boss_timer = board.boss_max_timer
		board.sovereign_clear_stall = 0
		_cast_eclipse_shroud()
		if board.boss_phase == 2:
			_cast_mirror_ring("mirage")
			_cast_mirror_ring("parity")


func _enter_sovereign_phase_2() -> void:
	board.boss_phase = 2
	board.boss_hp = 8
	board.boss_shrouds.clear()
	board.boss_mirrors.clear()
	board.reset_full_arena_tiles(34, 4, true)
	board.boss_max_timer = 8
	board.boss_timer = 8
	board.marshal_respawn_timer = 0
	boss_spell_cast.emit("PHASE II — ECLIPSE DOMINION", "Mirror Rings & Eclipse Marshal wave deployed!", C_ARCANE)
	boss_sfx_requested.emit("boss_phase")
	_cast_eclipse_shroud()
	_cast_mirror_ring("mirage")
	_cast_mirror_ring("parity")
	_spawn_eclipse_marshal_wave()


func _spawn_eclipse_marshal_wave() -> void:
	var mp := board.pick_boss_spawn_spot()
	if mp.x >= 0:
		board.spawn_special_enemy(mp, "eclipse_marshal", 3, 7, 2, true, false)
		bestiary_event.emit("boss_eclipse_marshal", "seen", 1)
	var wave_types := ["frost", "venom", "cinder"]
	for i in 3:
		var wp := board.pick_boss_spawn_spot()
		if wp.x < 0:
			break
		var wc := board.get_cell(wp)
		if i == 2:
			wc.kind = Cell.Kind.GOBLIN
			wc.goblin_role = "raider"
			wc.enemy_hp = 2
			wc.enemy_max_hp = 2
			wc.enemy_period = 9
			wc.enemy_timer = 9
			wc.enemy_awake = true
			wc.wave_spawned = true
		else:
			board._configure_slime(wc, wave_types[i], 2, 9, 0, false)
			wc.enemy_awake = true
			wc.wave_spawned = true
	board.recount_mines()
	board.recompute_all()
	_notify("Eclipse Marshal rallies a 3-monster wave! Slay Marshal to wipe wave!", mp, C_ARCANE)


func _enter_sovereign_phase_3() -> void:
	board.boss_phase = 3
	board.boss_hp = 4
	board.boss_shrouds.clear()
	board.boss_mirrors.clear()
	board.marshal_respawn_timer = 0
	# Full map reset clearing all Phase 2 enemies/vaults (restore any previously sealed vaults first? No, seal fresh!)
	_unseal_all_soul_vaults([])
	board.reset_full_arena_tiles(32, 3, false)
	board.boss_max_timer = 8
	board.boss_timer = 8

	boss_spell_cast.emit("PHASE III — THE HOLLOW CRUCIBLE", "2 Adaptive M.E.G.A.s & 3 Fallen Vanguard Echoes awaken!", C_BAD)
	boss_sfx_requested.emit("boss_phase")

	# Spawn 2 M.E.G.A. juggernauts!
	board.mega_remaining = 0
	for i in 2:
		var mp := board.pick_boss_spawn_spot()
		if mp.x >= 0:
			board.spawn_special_enemy(mp, "mega", 5, 9, 3, true, false)
			board.mega_remaining += 1
			bestiary_event.emit("boss_mega", "seen", 1)

	# Spawn 3 Corrupted Vanguard Echoes (Bren, Mira, Veyra)!
	for ek in ["echo_bren", "echo_mira", "echo_veyra"]:
		var ep := board.pick_boss_spawn_spot()
		if ep.x >= 0:
			board.spawn_special_enemy(ep, ek, 2, 8, 1, true, false)
			bestiary_event.emit("boss_vanguard_echo", "seen", 1)

	# Seal up to 2 owned Relics & place 2 Flag Caches in Violet Soul-Vaults!
	for i in mini(2, relics.size()):
		_seal_random_relic_in_soul_vault()
	for i in 2:
		board.place_soul_vault("", false, 3)

	# Cast both Mirror Rings (pure interference in Phase 3 — flagging inside no longer hurts Sovereign!)
	_cast_mirror_ring("mirage")
	_cast_mirror_ring("parity")


func _tick_sovereign() -> void:
	if board.boss_executable:
		return

	# Tick Shroud expiry timers (7t)
	var kept_shrouds: Array[Dictionary] = []
	for s: Dictionary in board.boss_shrouds:
		s["turns"] = int(s["turns"]) - 1
		if int(s["turns"]) > 0:
			kept_shrouds.append(s)
	board.boss_shrouds = kept_shrouds
	board.sync_boss_zones()

	# Phase 1: Stall counter (5 turns without clearing -> another Eclipse Shroud) + Tithe
	if board.boss_phase == 1:
		board.sovereign_clear_stall += 1
		if board.sovereign_clear_stall >= 5:
			board.sovereign_clear_stall = 0
			_cast_eclipse_shroud()
		board.sovereign_tithe_timer -= 1
		if board.sovereign_tithe_timer <= 0:
			board.sovereign_tithe_timer = 8
			_cast_tithe_of_the_hollow()

	# Phase 2: Eclipse Marshal respawn timer (10t)
	if board.boss_phase == 2 and board.marshal_respawn_timer > 0:
		board.marshal_respawn_timer -= 1
		if board.marshal_respawn_timer <= 0:
			_spawn_eclipse_marshal_wave()

	# Sovereign main attack timer (2 DMG)
	board.boss_timer -= 1
	if board.boss_timer <= 0:
		board.boss_timer = board.boss_max_timer
		boss_spell_cast.emit("HOLLOW ECLIPSE", "The Sovereign strikes from the throne — 2 DMG!", C_BAD)
		boss_sfx_requested.emit("boss_attack")
		sfx_event.emit("mine", board.boss_origin, {})
		_damage(_boss_damage_amount(2), board.boss_origin)


func _cast_eclipse_shroud() -> void:
	var max_shrouded := int(floor(float(board.width * board.height) * 0.20))
	var current_shrouded := 0
	for c in board.cells:
		if c.shrouded:
			current_shrouded += 1
	if current_shrouded >= max_shrouded - 3:
		return

	for attempt in 16:
		var rw := rng.randi_range(2, 4)
		var rh := rng.randi_range(2, 4)
		var rx := rng.randi_range(0, board.width - rw)
		var ry := rng.randi_range(0, board.height - rh)
		var rect := Rect2i(rx, ry, rw, rh)
		if rect.has_point(board.boss_origin):
			continue
		var added := 0
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				if not board.get_cell(Vector2i(x, y)).shrouded:
					added += 1
		if current_shrouded + added <= max_shrouded:
			board.boss_shrouds.append({"rect": rect, "turns": 7})
			board.sync_boss_zones()
			boss_spell_cast.emit("ECLIPSE SHROUD", "Shadow mist veils numbers for 7t (<=20% arena)!", Color("9b5de5"))
			boss_sfx_requested.emit("boss_spell")
			return


func _cast_mirror_ring(kind: String) -> void:
	var best_rect := Rect2i(1, 1, 4, 4)
	for attempt in 24:
		var rx := rng.randi_range(0, board.width - 4)
		var ry := rng.randi_range(0, board.height - 4)
		var rect := Rect2i(rx, ry, 4, 4)
		if rect.has_point(board.boss_origin):
			continue
		var overlaps := false
		for m: Dictionary in board.boss_mirrors:
			if not bool(m.get("shattered", false)) and (m["rect"] as Rect2i).intersects(rect):
				overlaps = true
				break
		if overlaps:
			continue
		# Ensure at least 2 mines inside so Phase 2 ring shattering is always solvable!
		var mines_in := 0
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var mc := board.get_cell(Vector2i(x, y))
				if mc.is_danger() and not mc.revealed:
					mines_in += 1
		best_rect = rect
		if mines_in >= 2:
			break
	board.boss_mirrors.append({"rect": best_rect, "kind": kind, "turns": 99, "shattered": false})
	board.sync_boss_zones()
	if kind == "mirage":
		boss_spell_cast.emit("UMBRAL MIRAGE", "4x4 Mirror Ring: numbers read +1 higher!", Color("ff70a6"))
	else:
		boss_spell_cast.emit("FRACTURED PARITY", "4x4 Mirror Ring: numbers display ODD / EVEN!", Color("70d6ff"))
	boss_sfx_requested.emit("boss_spell")


func _cast_tithe_of_the_hollow() -> void:
	sovereign_flag_penalty += 1
	var sealed_name := _seal_random_relic_in_soul_vault()
	var sub := "Drained 1 Flag & sealed %s in a Violet Soul-Vault!" % sealed_name if sealed_name != "" else "Drained 1 Flag from your Quiver!"
	boss_spell_cast.emit("TITHE OF THE HOLLOW", sub, C_ARCANE)
	boss_sfx_requested.emit("boss_spell")


func _seal_random_relic_in_soul_vault() -> String:
	if relics.is_empty():
		return ""
	var idx := rng.randi_range(0, relics.size() - 1)
	var rid: String = relics[idx]
	var was_up := is_upgraded(rid)
	var vp := board.place_soul_vault(rid, was_up, 1)
	if vp.x < 0:
		return ""
	relics.remove_at(idx)
	upgraded_relics.erase(rid)
	charges.erase(rid)
	if rid == "bomb_suit":
		bomb_suit_ready = false
		bomb_suit_blocks = 0
	return String(Relics.DEFS[rid]["name"]) + (" +1" if was_up else "")


func _open_soul_vault_tile(p: Vector2i, events: Array) -> void:
	var payload := board.open_soul_vault(p, events)
	_apply_soul_vault_payload(payload, p)


func _unseal_all_soul_vaults(events: Array) -> void:
	for vp in board.soul_vaults():
		var payload := board.open_soul_vault(vp, events)
		_apply_soul_vault_payload(payload, vp)


func _apply_soul_vault_payload(payload: Dictionary, pos: Vector2i) -> void:
	var rid := String(payload.get("relic_id", ""))
	var was_up := bool(payload.get("upgraded", false))
	var fcount := int(payload.get("flags", 0))
	if fcount > 0:
		var restored := mini(sovereign_flag_penalty, fcount)
		sovereign_flag_penalty -= restored
		sovereign_bonus_flags += (fcount - restored)
	if rid != "" and Relics.DEFS.has(rid):
		if not relics.has(rid):
			relics.append(rid)
		if was_up:
			upgraded_relics[rid] = true
		if Relics.is_active(rid):
			charges[rid] = int(Relics.DEFS[rid]["charges"]) + (1 if was_up else 0)
		if rid == "bomb_suit":
			bomb_suit_blocks = 2 if was_up else 1
			bomb_suit_ready = true
		_notify("UNSEALED %s (+%d Flag)!" % [Relics.DEFS[rid]["name"], fcount], pos, C_GOOD)
	elif fcount > 0:
		_notify("Soul-Vault Cache: +%d Flags restored!" % fcount, pos, C_GOLD)
	sfx_event.emit("vault_open", pos, {})


func _corner_damage_mega(p: Vector2i, events: Array) -> void:
	var c := board.get_cell(p)
	var dmg := mini(2, maxi(1, 2 - c.mega_armor))
	c.enemy_hp -= dmg
	if c.enemy_hp <= 0:
		_notify("M.E.G.A. DISMANTLED!", p, C_GOLD)
		_slay(p, events, false, true)
	else:
		_notify("M.E.G.A. cornered (-%d HP)! KINETIC LEAP!" % dmg, p, C_GOLD)
		var landing := board.leap_mega(p)
		boss_sfx_requested.emit("mega_leap")
		sfx_event.emit("mega_leap", landing, {"from": p})


func _corner_damage_mini_mega(p: Vector2i, events: Array) -> void:
	var c := board.get_cell(p)
	var dmg := mini(2, maxi(1, 2 - c.mega_armor))
	c.enemy_hp -= dmg
	if c.enemy_hp <= 0:
		_notify("Proto-M.E.G.A. dismantled!", p, C_GOLD)
		_slay(p, events, false, true)
	else:
		_notify("Proto-M.E.G.A. cornered (-%d HP)! 3x3 Leap!" % dmg, p, C_GOLD)
		var landing := board.leap_mini_mega(p)
		boss_sfx_requested.emit("mega_leap")
		sfx_event.emit("mega_leap", landing, {"from": p})


func _on_boss_defeated() -> void:
	var bid := board.boss_id
	var bname := board.boss_name
	stats["bosses_slain"] = int(stats.get("bosses_slain", 0)) + 1
	if not bosses_defeated_this_run.has(bid):
		bosses_defeated_this_run.append(bid)
	SaveManager.mark_boss_defeated(bid)
	bestiary_event.emit("boss_" + bid, "slain", 1)

	# Restore any sealed relics still on the board before leaving!
	_unseal_all_soul_vaults([])
	board.clear_all_enemies_except_boss()
	board.boss_shrouds.clear()
	board.boss_mirrors.clear()
	board.sync_boss_zones()

	boss_defeated_event.emit(bid, bname)
	boss_sfx_requested.emit("boss_defeat")
	if bid == "sovereign":
		game_outro_requested.emit()
	_floor_cleared()


func _floor_cleared() -> void:
	var unused_flags := flags_remaining()
	board.flag_all_dangers()

	var base_clear: int = FLOOR_CLEAR_GOLD[clampi(floor_index, 0, FLOOR_CLEAR_GOLD.size() - 1)]
	var floor_bonus := _scale_gold(base_clear)
	var flawless := floor_damage_taken == 0
	var flawless_base := 12 if floor_index >= 4 else FLAWLESS_BONUS
	var flawless_bonus := _scale_gold(flawless_base) if flawless else 0
	var flag_bonus := 0
	if has_relic("flagsmith_belt") and unused_flags > 0:
		var per_flag := 4 if is_upgraded("flagsmith_belt") else 2
		flag_bonus = unused_flags * per_flag
		relic_triggered.emit("flagsmith_belt")
	var interest := interest_preview(gold)
	if interest > 0 and has_relic("golden_chalice"):
		relic_triggered.emit("golden_chalice")
	if has_relic("greed_idol"):
		relic_triggered.emit("greed_idol")

	var total := floor_bonus + flawless_bonus + interest + flag_bonus
	gold += total
	stats["gold_earned"] += total
	stats["interest_earned"] += interest
	last_cashout = {
		"floor_bonus": floor_bonus,
		"flawless_bonus": flawless_bonus,
		"flag_bonus": flag_bonus,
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

func _pierces_defenses() -> bool:
	return has_relic("warhammer") or has_relic("wyrmfang_blade")


func _player_melee_damage() -> int:
	var dmg := 1 + active_bonus_dmg + sovereign_sword_bonus
	if has_relic("sharp_sword"):
		dmg += 2 if is_upgraded("sharp_sword") else 1
		relic_triggered.emit("sharp_sword")
	if has_relic("warhammer") and is_upgraded("warhammer"):
		dmg += 1
		relic_triggered.emit("warhammer")
	if has_relic("wyrmfang_blade"):
		dmg += 3 if is_upgraded("wyrmfang_blade") else 2
		relic_triggered.emit("wyrmfang_blade")
	if sovereign_curses.has("guilt_mira"):
		dmg = maxi(1, dmg - 1)
	return maxi(1, dmg)


func _boss_damage_amount(base: int) -> int:
	return base + (1 if sovereign_curses.has("guilt_veyra") else 0)


func _attack_enemy(p: Vector2i, events: Array) -> void:
	var c := board.get_cell(p)
	if not c.enemy_awake:
		_wake_enemy(p)

	# Symbiotic Slime Shield: Tamer ignores direct melee unless Warhammer / Wyrmfang Blade!
	if c.is_goblin() and c.goblin_role == "tamer" and board.has_living_bond(p):
		if _pierces_defenses():
			var pid := "wyrmfang_blade" if has_relic("wyrmfang_blade") else "warhammer"
			relic_triggered.emit(pid)
			_notify("%s smashed Slime Shield!" % Relics.DEFS[pid]["name"], p, C_GOLD)
		else:
			_notify("Slime Shield blocked! Corner the Slime!", p, C_BAD)
			sfx_event.emit("shield_block", p, {})
			_damage(1, c.bond_pos)
			return

	# Bone Slime Visor Shell: Warhammer / Wyrmfang Blade smashes armor AND deals damage!
	if c.is_slime() and c.armor_intact:
		c.armor_intact = false
		sfx_event.emit("bone_crack", p, {})
		if _pierces_defenses():
			var pid := "wyrmfang_blade" if has_relic("wyrmfang_blade") else "warhammer"
			relic_triggered.emit(pid)
			_notify("%s crushed visor!" % Relics.DEFS[pid]["name"], p, C_GOLD)
		else:
			if board.all_safe_neighbors_open(p):
				_notify("Visor shattered! Exposed!", p, C_GOOD)
			else:
				_notify("Visor shattered! It bashes back!", p, C_INFO)
				_damage(1, p)
			return

	var dmg := _player_melee_damage()

	# M.E.G.A. Anti-One-Shot + Adaptive Override + Kinetic Leap!
	if c.enemy_kind == "mega":
		var actual_dmg := 0
		if dmg >= 3 or (dmg >= c.enemy_hp and c.enemy_hp >= 4):
			actual_dmg = 1
			c.mega_armor += 1
			c.enemy_timer = maxi(1, c.enemy_timer - 2)
			boss_sfx_requested.emit("mega_adapt")
			sfx_event.emit("mega_adapt", p, {})
			_notify("[OVERRIDE] ADAPTIVE! DMG->1, +1 Armor (%d), -2t!" % c.mega_armor, p, C_BAD)
		else:
			actual_dmg = mini(2, maxi(1, dmg - c.mega_armor))
			_notify("M.E.G.A. hit for %d DMG!" % actual_dmg, p, C_INFO)
		c.enemy_hp -= actual_dmg
		if c.enemy_hp <= 0:
			_notify("M.E.G.A. DESTROYED!", p, C_GOLD)
			_slay(p, events, true, false)
		else:
			sfx_event.emit("slime_hit", p, {})
			_damage(1, p)
			if state == State.PLAYING:
				var landing := board.leap_mega(p)
				boss_sfx_requested.emit("mega_leap")
				sfx_event.emit("mega_leap", landing, {"from": p})
				_notify("M.E.G.A. KINETIC LEAP! 5x5 sector scrambled!", landing, Color("ff9e42"))
		return

	# Proto-M.E.G.A. Anti-One-Shot Cap + Mini Adaptive Override + 3x3 Kinetic Leap!
	if c.enemy_kind == "mini_mega":
		var actual_dmg := 0
		if dmg >= 3 or (dmg >= c.enemy_hp and c.enemy_hp >= c.enemy_max_hp):
			actual_dmg = 1
			c.mega_armor += 1
			c.enemy_timer = maxi(1, c.enemy_timer - 1)
			boss_sfx_requested.emit("mega_adapt")
			sfx_event.emit("mega_adapt", p, {})
			_notify("[ADAPT] Proto-M.E.G.A. resists overkill! DMG->1, +1 Armor (%d), -1t!" % c.mega_armor, p, C_BAD)
		else:
			actual_dmg = mini(2, maxi(1, dmg - c.mega_armor))
			_notify("Proto-M.E.G.A. hit for %d DMG!" % actual_dmg, p, C_INFO)
		c.enemy_hp -= actual_dmg
		if c.enemy_hp <= 0:
			_notify("Proto-M.E.G.A. DESTROYED!", p, C_GOLD)
			_slay(p, events, true, false)
		else:
			sfx_event.emit("slime_hit", p, {})
			_damage(1, p)
			if state == State.PLAYING:
				var landing := board.leap_mini_mega(p)
				boss_sfx_requested.emit("mega_leap")
				sfx_event.emit("mega_leap", landing, {"from": p})
				_notify("Proto-M.E.G.A. Kinetic Leap! 3x3 patch scrambled!", landing, Color("ff9e42"))
		return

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
			if not c.enemy_locked:
				_damage(1, p)


func _slay(p: Vector2i, events: Array, melee_kill: bool = false, was_cornered: bool = false) -> void:
	var c := board.get_cell(p)
	var ekind := c.enemy_kind
	var was_goblin := c.is_goblin()
	var g_role := c.goblin_role
	var was_tamer := was_goblin and g_role == "tamer"
	var stype := c.slime_type
	var recovered := c.stolen_gold
	var rec_relic := c.stolen_relic
	var rec_relic_up := c.stolen_relic_upgraded
	var partner_pos := c.bond_pos

	if ekind != "":
		var b_entry := _special_bestiary_id(ekind)
		if b_entry != "":
			bestiary_event.emit(b_entry, "slain", 1)
			if was_cornered:
				bestiary_event.emit(b_entry, "cornered", 1)
	else:
		var entry_id := ("goblin_" + g_role) if was_goblin else ("slime_" + stype)
		bestiary_event.emit(entry_id, "slain", 1)
		if was_cornered:
			bestiary_event.emit(entry_id, "cornered", 1)

	board.kill_enemy(p, events)
	stats["enemies_slain"] += 1

	# Legendary Eclipse Crown: cornering ANY enemy triggers a free 3x3 safe shockwave reveal!
	if was_cornered and has_relic("eclipse_crown"):
		relic_triggered.emit("eclipse_crown")
		board.reveal_safe_area(p, 1, events)
		if is_upgraded("eclipse_crown"):
			gold += 10
			stats["gold_earned"] += 10
			_notify("Eclipse Crown +1: 3x3 Shockwave & +10g!", p, C_ARCANE)
		else:
			_notify("Eclipse Crown: 3x3 Safe Shockwave!", p, C_ARCANE)

	# Legendary Wyrmfang Blade +1 heals +1 HP on melee kill!
	if melee_kill and has_relic("wyrmfang_blade") and is_upgraded("wyrmfang_blade"):
		relic_triggered.emit("wyrmfang_blade")
		_heal(1, "Wyrmfang +1", p)

	# Special Boss-Floor Entities
	if ekind != "":
		_handle_special_enemy_slay(ekind, p, events, melee_kill, was_cornered)
		return

	if was_goblin:
		stats["goblins_slain"] += 1
		sfx_event.emit("goblin_die", p, {})
		if was_tamer and partner_pos.x >= 0 and board.in_bounds(partner_pos):
			var partner := board.get_cell(partner_pos)
			if partner.is_living_enemy():
				partner.enemy_period += 2
				partner.enemy_timer += 4
				_notify("Tether broken! Slime stunned +4t", partner_pos, C_INFO)

		# Restore any pilfered Relic!
		if rec_relic != "" and Relics.DEFS.has(rec_relic):
			if not relics.has(rec_relic):
				relics.append(rec_relic)
			if rec_relic_up:
				upgraded_relics[rec_relic] = true
			if Relics.is_active(rec_relic):
				charges[rec_relic] = int(Relics.DEFS[rec_relic]["charges"]) + (1 if rec_relic_up else 0)
			if rec_relic == "bomb_suit":
				bomb_suit_blocks = 2 if rec_relic_up else 1
				bomb_suit_ready = true
			_notify("RECOVERED %s!" % Relics.DEFS[rec_relic]["name"], p, C_GOOD)

		var snare_bonus := (22 if is_upgraded("goblin_snare") else 12) if has_relic("goblin_snare") else 0
		if snare_bonus > 0:
			relic_triggered.emit("goblin_snare")
		var base_bounty := rng.randi_range(6, 10) + snare_bonus
		var bounty := _scale_gold(base_bounty)
		var total_drop := recovered + bounty
		gold += total_drop
		stats["gold_earned"] += bounty
		if recovered > 0:
			_notify("Recovered %dg + %dg bounty!" % [recovered, bounty], p, C_GOLD)
		else:
			_notify("+%dg goblin loot" % bounty, p, C_GOLD)
		sfx_event.emit("coin", p, {"amount": total_drop})
		if has_relic("greed_idol"):
			relic_triggered.emit("greed_idol")
		if has_relic("vampire_fang") and is_upgraded("vampire_fang"):
			relic_triggered.emit("vampire_fang")
			_heal(1, "Vampire Fang +1", p)
	else:
		var blocks_cinder := has_relic("wyrmfang_blade") or (has_relic("warhammer") and is_upgraded("warhammer"))
		if stype == "cinder" and melee_kill and not blocks_cinder:
			sfx_event.emit("cinder_burst", p, {})
			_notify("Volatile Core! -1 burn HP", p, C_BAD)
			_damage(1, p)
			if state != State.PLAYING:
				return

		if stype == "gilded":
			var jackpot := _scale_gold(25)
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
				var bonus := _scale_gold(4)
				gold += bonus
				stats["gold_earned"] += bonus
				_notify("+1 key  +%dg" % bonus, p, C_GOLD)
			else:
				var g_base := rng.randi_range(6, 11) if floor_index >= 4 else rng.randi_range(8, 13)
				var g := _scale_gold(g_base)
				gold += g
				stats["gold_earned"] += g
				_notify("+%dg" % g, p, C_GOLD)
		if has_relic("greed_idol"):
			relic_triggered.emit("greed_idol")
		if stype == "venom" and has_relic("antidote_vial"):
			relic_triggered.emit("antidote_vial")
			_heal(2 if is_upgraded("antidote_vial") else 1, "Antidote Vial", p)
		if has_relic("vampire_fang"):
			relic_triggered.emit("vampire_fang")
			_heal(1, "Vampire Fang", p)


func _handle_special_enemy_slay(ekind: String, p: Vector2i, events: Array, melee_kill: bool, was_cornered: bool) -> void:
	match ekind:
		"shardling":
			sfx_event.emit("slime_die", p, {})
			if melee_kill and board.boss_id == "kragmora":
				board.boss_timer = maxi(1, board.boss_timer - 3)
				boss_sfx_requested.emit("boss_enrage")
				_notify("Shardling melee-killed! Kragmora Maw -3t (now %dt)!" % board.boss_timer, p, C_BAD)
		"eclipse_marshal":
			sfx_event.emit("goblin_die", p, {})
			# Wipe all remaining wave_spawned monsters!
			for q in board.living_enemies():
				var wc := board.get_cell(q)
				if wc.wave_spawned:
					board.kill_enemy(q, events)
			gold += 20
			stats["gold_earned"] += 20
			sovereign_bonus_flags += 2
			board.boss_timer = maxi(1, board.boss_timer - 2)
			board.boss_max_timer = maxi(6, board.boss_max_timer - 1)
			board.marshal_respawn_timer = 10
			boss_sfx_requested.emit("boss_enrage")
			_notify("MARSHAL SLAIN! Wave wiped, +20g & +2 Flags — Sovereign ENRAGED (-2t)!", p, C_GOLD)
		"mega":
			sfx_event.emit("mine", p, {})
			boss_sfx_requested.emit("boss_hit")
			board.mega_remaining = maxi(0, board.mega_remaining - 1)
			board.boss_hp = maxi(1, board.boss_hp - 2)
			if board.mega_remaining > 0:
				# Enhance the surviving M.E.G.A.!
				for q in board.living_enemies():
					var sc := board.get_cell(q)
					if sc.enemy_kind == "mega":
						sc.enemy_max_hp += 2
						sc.enemy_hp += 2
						sc.enemy_damage += 1
						sc.enemy_period = 7
						sc.enemy_timer = mini(sc.enemy_timer, 7)
						sc.mega_overdrive = true
				boss_spell_cast.emit("M.E.G.A. OVERDRIVE!", "Sovereign -2 HP — Surviving M.E.G.A. surges (+2 HP, +1 DMG, 7t)!", C_BAD)
			else:
				# Both M.E.G.A.s destroyed -> EXECUTION STATE!
				board.boss_hp = 1
				board.boss_executable = true
				board.boss_shrouds.clear()
				board.boss_mirrors.clear()
				board.sync_boss_zones()
				boss_sfx_requested.emit("boss_broken")
				boss_spell_cast.emit("SOVEREIGN BROKEN — EXECUTE!", "Click The Hollow Sovereign to deliver the final blow!", C_GOLD)
		"mini_mega":
			sfx_event.emit("mine", p, {})
			var bounty := _scale_gold(14)
			gold += bounty
			stats["gold_earned"] += bounty
			sfx_event.emit("coin", p, {"amount": bounty})
			if has_relic("greed_idol"):
				relic_triggered.emit("greed_idol")
			_notify("Proto-M.E.G.A. scrapped! +%dg bounty!" % bounty, p, C_GOLD)
		"echo_bren", "echo_mira", "echo_veyra":
			var ename := _echo_name(ekind)
			if was_cornered:
				boss_sfx_requested.emit("echo_freed")
				sfx_event.emit("treasure", p, {})
				match ekind:
					"echo_bren":
						aegis_barrier_stacks += 2
						aegis_barrier = true
						sovereign_flag_penalty = 0
						sovereign_bonus_flags += 4
						_notify("FREED %s! +2 Barrier & Flag Quiver restored!" % ename, p, C_GOOD)
					"echo_mira":
						board.boss_shrouds.clear()
						board.boss_mirrors.clear()
						board.sync_boss_zones()
						_unseal_all_soul_vaults(events)
						_notify("FREED %s! All Shrouds, Mirrors & Sealed Relics purged!" % ename, p, C_GOOD)
					"echo_veyra":
						_heal(2, "Veyra's Boon", p)
						sovereign_sword_bonus += 1
						_notify("FREED %s! +2 HP & +1 permanent Sword DMG!" % ename, p, C_GOOD)
			else:
				boss_sfx_requested.emit("echo_cursed")
				sfx_event.emit("goblin_die", p, {})
				gold += 15
				stats["gold_earned"] += 15
				sovereign_bonus_flags += 1
				var curse_id := "guilt_" + ekind.replace("echo_", "")
				if not sovereign_curses.has(curse_id):
					sovereign_curses.append(curse_id)
				var curse_desc := "-1 Max Flag" if curse_id == "guilt_bren" else ("-1 Melee DMG" if curse_id == "guilt_mira" else "+1 Boss DMG Taken")
				_notify("STRUCK DOWN %s (+15g, +1 Flag) — CURSED (%s)!" % [ename, curse_desc], p, C_BAD)


func _echo_name(ekind: String) -> String:
	match ekind:
		"echo_bren": return "Echo of Bren"
		"echo_mira": return "Echo of Mira"
		"echo_veyra": return "Echo of Captain Veyra"
		_: return "Vanguard Echo"


func _special_bestiary_id(ekind: String) -> String:
	match ekind:
		"shardling": return "boss_shardling"
		"eclipse_marshal": return "boss_eclipse_marshal"
		"mini_mega": return "boss_mini_mega"
		"mega": return "boss_mega"
		"echo_bren", "echo_mira", "echo_veyra": return "boss_vanguard_echo"
		_: return ""


func _trigger_trap(p: Vector2i) -> void:
	if has_relic("iron_boots"):
		relic_triggered.emit("iron_boots")
		if is_upgraded("iron_boots"):
			gold += 8
			stats["gold_earned"] += 8
			_notify("Iron Boots +1: trap scrapped (+8g)!", p, C_GOLD)
			sfx_event.emit("coin", p, {"amount": 8})
		else:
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
		if c.enemy_locked:
			continue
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
		if has_relic("greed_idol"):
			relic_triggered.emit("greed_idol")
		var base_g := rng.randi_range(8, 14) if floor_index >= 4 else rng.randi_range(10, 16)
		var g := _scale_gold(base_g)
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
		var base_b := 20 if is_upgraded("lantern_echoes") else 10
		var bonus := _scale_gold(base_b)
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
		var g := _scale_gold(35)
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
			bomb_suit_blocks = 1
			bomb_suit_ready = true
	if Relics.is_active(id):
		charges[id] = int(def["charges"])
	relic_triggered.emit(id)
	_notify("Gained relic: %s" % def["name"], NO_POS, C_GOLD)


func _roll_rewards(count: int, offer_heal: bool) -> Array[String]:
	var pool: Array[String] = []
	for key in Relics.DEFS.keys():
		var id: String = key
		if not Relics.is_consumable(id) and not Relics.is_legendary(id) and not relics.has(id):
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
	var rad := 1
	if lucky:
		rad = 3 if is_upgraded("lucky_charm") else 2
		relic_triggered.emit("lucky_charm")
	board.generate(p, rad)
	var expose_count := 0
	if has_relic("metal_detector"):
		expose_count += 4 if is_upgraded("metal_detector") else 2
		relic_triggered.emit("metal_detector")
	if lucky and is_upgraded("lucky_charm"):
		expose_count += 1
	if active_scout_mines > 0:
		expose_count += active_scout_mines
		active_scout_mines = 0
	if expose_count > 0:
		board.expose_random_mines(expose_count, events)
	if has_relic("lantern_echoes"):
		var picks := 2 if is_upgraded("lantern_echoes") else 1
		var shown := 0
		for q in board.all_positions():
			var qc := board.get_cell(q)
			if qc.trace_id != "" and not qc.revealed and qc.is_clearable():
				board.reveal(q, events)
				relic_triggered.emit("lantern_echoes")
				shown += 1
				if shown >= picks:
					break
	# Hollow Sovereign opens Phase 1 immediately with an Eclipse Shroud!
	if board.boss_id == "sovereign" and board.boss_phase == 1:
		_cast_eclipse_shroud()


func _add_gold(amount: int, source: String) -> void:
	gold += amount
	stats["gold_earned"] += amount
	_notify("%s: +%dg" % [source, amount], NO_POS, C_GOLD)


func _damage(amount: int, pos: Vector2i) -> void:
	if state != State.PLAYING:
		return
	if aegis_barrier or aegis_barrier_stacks > 0:
		aegis_barrier_stacks = maxi(0, aegis_barrier_stacks - 1)
		aegis_barrier = aegis_barrier_stacks > 0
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


## Greed Idol gives 2x on Floors 1-4, 1.5x on Floors 5-12 (or 2x all floors when +1!).
func _scale_gold(base_amount: int) -> int:
	if not has_relic("greed_idol"):
		return base_amount
	if is_upgraded("greed_idol") or floor_index < 4:
		return base_amount * 2
	return int(round(float(base_amount) * 1.5))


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


# --- Auto-Save & Resume Serialization ----------------------------------------

func to_save_dict() -> Dictionary:
	return {
		"state": int(state),
		"run_seed": run_seed,
		"rng_state": rng.state,
		"hp": hp,
		"max_hp": max_hp,
		"keys": keys,
		"gold": gold,
		"floor_index": floor_index,
		"floor_name": floor_name(),
		"turns": turns,
		"relics": relics.duplicate(),
		"upgraded_relics": upgraded_relics.duplicate(true),
		"charges": charges.duplicate(true),
		"reward_options": reward_options.duplicate(),
		"discovered_traces": discovered_traces.duplicate(),
		"bomb_suit_ready": bomb_suit_ready,
		"bomb_suit_blocks": bomb_suit_blocks,
		"aegis_barrier": aegis_barrier,
		"aegis_barrier_stacks": aegis_barrier_stacks,
		"floor_damage_taken": floor_damage_taken,
		"last_cashout": last_cashout.duplicate(true),
		"shop_relics": shop_relics.duplicate(true),
		"shop_supplies": shop_supplies.duplicate(true),
		"shop_legendary": shop_legendary.duplicate(true),
		"shop_rerolls": shop_rerolls,
		"next_floor_scout_mines": next_floor_scout_mines,
		"next_floor_bonus_dmg": next_floor_bonus_dmg,
		"next_floor_bonus_charges": next_floor_bonus_charges,
		"active_scout_mines": active_scout_mines,
		"active_bonus_dmg": active_bonus_dmg,
		"sovereign_curses": sovereign_curses.duplicate(),
		"sovereign_flag_penalty": sovereign_flag_penalty,
		"sovereign_bonus_flags": sovereign_bonus_flags,
		"sovereign_sword_bonus": sovereign_sword_bonus,
		"bosses_defeated_this_run": bosses_defeated_this_run.duplicate(),
		"stats": stats.duplicate(true),
		"board": board.to_dict() if board != null else {},
	}


func load_from_save_dict(d: Dictionary) -> bool:
	var st := int(d.get("state", int(State.TITLE)))
	if st == int(State.TITLE) or st == int(State.GAME_OVER) or st == int(State.VICTORY):
		return false
	run_seed = int(d.get("run_seed", 0))
	rng.seed = run_seed
	if d.has("rng_state"):
		rng.state = int(d["rng_state"])
	hp = int(d.get("hp", START_HP))
	max_hp = int(d.get("max_hp", START_HP))
	keys = int(d.get("keys", 0))
	gold = int(d.get("gold", START_GOLD))
	floor_index = clampi(int(d.get("floor_index", 0)), 0, FLOORS.size() - 1)
	turns = int(d.get("turns", 0))

	relics.clear()
	for r in d.get("relics", []):
		if Relics.DEFS.has(String(r)):
			relics.append(String(r))
	upgraded_relics.clear()
	var raw_up: Variant = d.get("upgraded_relics", {})
	if raw_up is Dictionary:
		for k in raw_up.keys():
			if bool(raw_up[k]):
				upgraded_relics[String(k)] = true
	charges.clear()
	var raw_ch: Variant = d.get("charges", {})
	if raw_ch is Dictionary:
		for k in raw_ch.keys():
			charges[String(k)] = int(raw_ch[k])
	reward_options.clear()
	for ro in d.get("reward_options", []):
		reward_options.append(String(ro))
	discovered_traces.clear()
	for tr in d.get("discovered_traces", []):
		discovered_traces.append(String(tr))

	bomb_suit_ready = bool(d.get("bomb_suit_ready", false))
	bomb_suit_blocks = int(d.get("bomb_suit_blocks", 1 if bomb_suit_ready else 0))
	aegis_barrier = bool(d.get("aegis_barrier", false))
	aegis_barrier_stacks = int(d.get("aegis_barrier_stacks", 1 if aegis_barrier else 0))
	floor_damage_taken = int(d.get("floor_damage_taken", 0))
	last_cashout = (d.get("last_cashout", {}) as Dictionary).duplicate(true)

	shop_relics.clear()
	for item in d.get("shop_relics", []):
		if item is Dictionary:
			shop_relics.append({
				"id": String(item.get("id", "")),
				"cost": int(item.get("cost", 30)),
				"sold": bool(item.get("sold", false)),
			})
	shop_supplies.clear()
	for item in d.get("shop_supplies", []):
		if item is Dictionary:
			shop_supplies.append({
				"id": String(item.get("id", "")),
				"cost": int(item.get("cost", 16)),
				"sold": bool(item.get("sold", false)),
			})
	var raw_leg: Variant = d.get("shop_legendary", {})
	shop_legendary = {}
	if raw_leg is Dictionary and not (raw_leg as Dictionary).is_empty():
		shop_legendary = {
			"id": String(raw_leg.get("id", "")),
			"cost": int(raw_leg.get("cost", 110)),
			"sold": bool(raw_leg.get("sold", false)),
		}
	shop_rerolls = int(d.get("shop_rerolls", 0))
	next_floor_scout_mines = int(d.get("next_floor_scout_mines", 0))
	next_floor_bonus_dmg = int(d.get("next_floor_bonus_dmg", 0))
	next_floor_bonus_charges = int(d.get("next_floor_bonus_charges", 0))
	active_scout_mines = int(d.get("active_scout_mines", 0))
	active_bonus_dmg = int(d.get("active_bonus_dmg", 0))

	sovereign_curses.clear()
	for sc in d.get("sovereign_curses", []):
		sovereign_curses.append(String(sc))
	sovereign_flag_penalty = int(d.get("sovereign_flag_penalty", 0))
	sovereign_bonus_flags = int(d.get("sovereign_bonus_flags", 0))
	sovereign_sword_bonus = int(d.get("sovereign_sword_bonus", 0))
	bosses_defeated_this_run.clear()
	for bd in d.get("bosses_defeated_this_run", []):
		bosses_defeated_this_run.append(String(bd))

	stats = {
		"mines_hit": 0, "traps_hit": 0, "enemies_slain": 0, "goblins_slain": 0,
		"vaults_opened": 0, "damage_taken": 0, "enemy_damage": 0,
		"gold_earned": START_GOLD, "gold_spent": 0, "gold_stolen": 0,
		"interest_earned": 0, "items_bought": 0, "relics_sold": 0,
		"relics_forged": 0, "relics_pilfered": 0, "goblins_escaped": 0,
		"traces_found": 0, "bosses_slain": 0,
	}
	var raw_st: Variant = d.get("stats", {})
	if raw_st is Dictionary:
		for k in raw_st.keys():
			stats[String(k)] = int(raw_st[k])

	var raw_b: Variant = d.get("board", {})
	if raw_b is Dictionary and not (raw_b as Dictionary).is_empty():
		board = Board.from_dict(raw_b, rng)
	else:
		board = null

	_set_state(st as State)
	_notify("Run resumed on Floor %d (%s)!" % [floor_index + 1, floor_name()], NO_POS, C_GOOD)
	changed.emit()
	return true
