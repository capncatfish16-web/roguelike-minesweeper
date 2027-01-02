class_name Board
extends RefCounted
## Pure board logic (no rendering).
##
## Mutating calls append event dictionaries ({"type": String, "pos": Vector2i})
## to an `events` array; RunController turns those into HP, gold, loot, etc.
## Supports 12-Floor campaign, 3 Boss Arenas (Vaelkor, Kragmora, Hollow Sovereign),
## cleared-tile tactical marker flags, Shrouds, Mirror Rings, and Soul-Vaults.

const OFFSETS := [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]

const ORTHO_OFFSETS := [
	Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1),
]

var width := 0
var height := 0
var cells: Array[Cell] = []
var generated := false
var rng: RandomNumberGenerator
## Safe tiles revealed during the latest action (for cascade juice & SFX).
var last_revealed: Array[Vector2i] = []

var _mine_count := 0
var _trap_count := 0
var _treasure_count := 0
var _trace_ids: Array[String] = []

# --- Boss Arena State (empty boss_id == standard floor) ----------------------
var boss_id := ""
var boss_name := ""
var boss_subtitle := ""
var boss_hp := 0
var boss_max_hp := 0
var boss_phase := 1
var boss_shields := 0
var boss_timer := 0
var boss_max_timer := 0
var boss_origin := Vector2i(-1, -1)
var boss_cells: Array[Vector2i] = []
var boss_executable := false

## Vaelkor 3-Lane Amethyst Breath telegraph
var breath_timer := 0
var breath_max_timer := 7
var breath_axis := "row"
var breath_lanes: Array[int] = []

## Kragmora 5x5 Harmonic Crystal Zone
var harmonic_zone := Rect2i()

## Sovereign Spells & Timers
## Each shroud: {"rect": Rect2i, "turns": int}
var boss_shrouds: Array[Dictionary] = []
## Each mirror: {"rect": Rect2i, "kind": "mirage"|"parity", "turns": int, "shattered": bool}
var boss_mirrors: Array[Dictionary] = []
var sovereign_clear_stall := 0
var sovereign_tithe_timer := 4
var marshal_respawn_timer := 0
var mega_remaining := 0


func _init(w: int, h: int, random: RandomNumberGenerator) -> void:
	width = w
	height = h
	rng = random
	for i in w * h:
		cells.append(Cell.new())


# --- Queries -----------------------------------------------------------------

func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func get_cell(p: Vector2i) -> Cell:
	return cells[p.y * width + p.x]


func neighbors(p: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for o: Vector2i in OFFSETS:
		var q: Vector2i = p + o
		if in_bounds(q):
			out.append(q)
	return out


func ortho_neighbors(p: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for o: Vector2i in ORTHO_OFFSETS:
		var q: Vector2i = p + o
		if in_bounds(q):
			out.append(q)
	return out


func all_positions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in height:
		for x in width:
			out.append(Vector2i(x, y))
	return out


func is_boss_floor() -> bool:
	return boss_id != ""


func living_enemies() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p in all_positions():
		if get_cell(p).is_living_enemy():
			out.append(p)
	return out


func boss_anchors() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p in all_positions():
		if get_cell(p).is_boss_anchor():
			out.append(p)
	return out


func soul_vaults() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p in all_positions():
		if get_cell(p).is_soul_vault():
			out.append(p)
	return out


func living_packmates(p: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := get_cell(p)
	if not c.is_goblin() or c.pack_id < 0:
		return out
	for q in all_positions():
		if q == p:
			continue
		var other := get_cell(q)
		if other.is_goblin() and other.pack_id == c.pack_id:
			out.append(q)
	return out


func has_living_bond(p: Vector2i) -> bool:
	var c := get_cell(p)
	if c.bond_pos.x < 0 or not in_bounds(c.bond_pos):
		return false
	return get_cell(c.bond_pos).is_living_enemy()


## True if any living, awake Venom Slime is currently masking tile `p` with spores.
func is_tile_spored(p: Vector2i) -> bool:
	for q in living_enemies():
		var e := get_cell(q)
		if e.is_slime() and e.slime_type == "venom" and e.enemy_awake and e.spore_target == p:
			return true
	return false


func is_in_breath_lane(p: Vector2i) -> bool:
	if boss_id != "vaelkor" or breath_lanes.is_empty():
		return false
	return breath_lanes.has(p.y) if breath_axis == "row" else breath_lanes.has(p.x)


func is_in_harmonic_zone(p: Vector2i) -> bool:
	return boss_id == "kragmora" and harmonic_zone.size.x > 0 and harmonic_zone.has_point(p)


func is_adjacent_to_boss(p: Vector2i) -> bool:
	for bp in boss_cells:
		if _cheb(p, bp) == 1:
			return true
	return false


## Returns display-ready number metadata for BoardView (handles Spores, Eclipse Shroud,
## Umbral Mirage +1, and Fractured Parity ODD/EVEN).
func displayed_adjacent(p: Vector2i) -> Dictionary:
	var c := get_cell(p)
	if is_tile_spored(p):
		return {"text": "?", "masked": true, "distorted": false, "kind": "spore"}
	if c.shrouded:
		return {"text": "?", "masked": true, "distorted": false, "kind": "shroud"}
	if c.mirror_kind == "mirage":
		return {"text": str(c.adjacent + 1), "masked": false, "distorted": true, "kind": "mirage"}
	if c.mirror_kind == "parity":
		var label := "ODD" if (c.adjacent % 2 == 1) else "EVEN"
		return {"text": label, "masked": false, "distorted": true, "kind": "parity"}
	return {
		"text": str(c.adjacent) if c.adjacent > 0 else "",
		"masked": false,
		"distorted": false,
		"kind": "",
	}


func mine_count() -> int:
	return _mine_count


## Counts BOTH unrevealed hazard flags (`flagged`) AND cleared-tile marker flags (`cleared_flagged`).
func flags_placed() -> int:
	var n := 0
	for c in cells:
		if (not c.revealed and c.flagged) or (c.revealed and c.cleared_flagged):
			n += 1
	return n


func dangers_left() -> int:
	if not generated:
		return _mine_count + _trap_count
	var n := 0
	for c in cells:
		if not c.revealed:
			if c.is_danger():
				n += 1
			if c.flagged:
				n -= 1
	return n


func is_cleared() -> bool:
	if not generated:
		return false
	for c in cells:
		if c.is_clearable() and not c.revealed:
			return false
	return true


func safe_clear_stats() -> Dictionary:
	var total := 0
	var cleared := 0
	for c in cells:
		if c.is_clearable():
			total += 1
			if c.revealed:
				cleared += 1
	var ratio := float(cleared) / float(maxi(1, total))
	return {"cleared": cleared, "total": total, "ratio": ratio}


func all_safe_neighbors_open(p: Vector2i) -> bool:
	var has_safe := false
	for q in neighbors(p):
		var n := get_cell(q)
		if n.is_clearable():
			has_safe = true
			if not n.revealed:
				return false
	return has_safe


## Living enemies whose safe neighbours have all been revealed (excluding
## Bone Slimes whose Visor Shell hasn't been cracked yet, melee-only Shardlings,
## and already flag-locked Shardlings).
func cornered_enemies() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not generated:
		return out
	for p in living_enemies():
		var c := get_cell(p)
		if c.melee_only or c.enemy_locked:
			continue
		if c.is_slime() and c.armor_intact:
			continue
		if all_safe_neighbors_open(p):
			out.append(p)
	return out


## Vaelkor Anchor Pylon is broken when all orthogonal safe tiles are revealed
## and any orthogonal mines/traps are flagged (or already revealed/defused), with no living enemy blocking.
func is_anchor_cornered(p: Vector2i) -> bool:
	if not generated:
		return false
	var c := get_cell(p)
	if not c.is_boss_anchor():
		return false
	var checked := 0
	for q in ortho_neighbors(p):
		var n := get_cell(q)
		if n.is_clearable():
			if not n.revealed:
				return false
			checked += 1
		elif n.is_danger():
			if not n.flagged and not n.revealed:
				return false
			checked += 1
		elif n.is_living_enemy():
			return false
	return checked > 0


## Kragmora Shardling is shut down when all in-bounds orthogonal tiles carry a flag
## (either unrevealed `flagged` OR cleared-tile `cleared_flagged`).
func is_shardling_flag_locked(p: Vector2i) -> bool:
	var c := get_cell(p)
	if not c.is_living_enemy() or c.enemy_kind != "shardling":
		return false
	var orthos := ortho_neighbors(p)
	if orthos.is_empty():
		return false
	var flagged_sides := 0
	for q in orthos:
		var n := get_cell(q)
		if n.is_boss() or n.is_boss_anchor() or n.kind == Cell.Kind.LOCKED or n.is_soul_vault():
			continue
		if not n.has_any_flag():
			return false
		flagged_sides += 1
	return flagged_sides > 0


## Confirmed flags on hidden mines/traps inside Kragmora's 5x5 Harmonic Zone.
func harmonic_confirmed_flags() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if boss_id != "kragmora" or not generated or harmonic_zone.size.x <= 0:
		return out
	for y in range(harmonic_zone.position.y, harmonic_zone.end.y):
		for x in range(harmonic_zone.position.x, harmonic_zone.end.x):
			var p := Vector2i(x, y)
			if not in_bounds(p):
				continue
			var c := get_cell(p)
			if not c.revealed and c.flagged and c.is_danger():
				out.append(p)
	return out


## Confirmed flags on hidden mines/traps inside an active Sovereign Mirror Ring.
func mirror_confirmed_flags(mirror_idx: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not generated or mirror_idx < 0 or mirror_idx >= boss_mirrors.size():
		return out
	var m: Dictionary = boss_mirrors[mirror_idx]
	if bool(m.get("shattered", false)):
		return out
	var rect: Rect2i = m["rect"]
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var p := Vector2i(x, y)
			if not in_bounds(p):
				continue
			var c := get_cell(p)
			if not c.revealed and c.flagged and c.is_danger():
				out.append(p)
	return out


func sync_boss_zones() -> void:
	for c in cells:
		c.shrouded = false
		c.mirror_kind = ""
	for s: Dictionary in boss_shrouds:
		var rect: Rect2i = s["rect"]
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var p := Vector2i(x, y)
				if in_bounds(p) and not get_cell(p).is_boss():
					get_cell(p).shrouded = true
	for m: Dictionary in boss_mirrors:
		if bool(m.get("shattered", false)):
			continue
		var rect: Rect2i = m["rect"]
		var mkind := String(m.get("kind", "mirage"))
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var p := Vector2i(x, y)
				if in_bounds(p) and not get_cell(p).is_boss():
					get_cell(p).mirror_kind = mkind


func shroud_coverage_ratio() -> float:
	var n := 0
	for c in cells:
		if c.shrouded:
			n += 1
	return float(n) / float(maxi(1, width * height))


# --- Setup -------------------------------------------------------------------

func setup(mines: int, traps: int, treasures: int, enemies: int, locked: int,
		enemy_hp: int, enemy_period: int,
		goblins: int = 0, goblin_exile: bool = false, symbiotic_pairs: int = 0,
		trace_ids: Array[String] = [], goblin_period: int = 9,
		slime_types: Array = [], sym_slime_types: Array = [],
		period_bonus: int = 0, special_goblins: Array = [], mini_megas: int = 0) -> void:
	_mine_count = mines
	_trap_count = traps
	_treasure_count = treasures
	_trace_ids = trace_ids.duplicate()

	# 1. Symbiotic Goblin Tamer + Bonded Slime pairs (adjacent tiles!)
	for i in symbiotic_pairs:
		var gp := _pick_spot(func(q: Vector2i) -> bool: return not _on_edge(q) and not _special_near(q, 2))
		if gp.x < 0:
			break
		var adj_empty: Array[Vector2i] = []
		for q in neighbors(gp):
			if get_cell(q).kind == Cell.Kind.EMPTY and not _on_edge(q):
				adj_empty.append(q)
		if adj_empty.is_empty():
			for q in neighbors(gp):
				if get_cell(q).kind == Cell.Kind.EMPTY:
					adj_empty.append(q)
		if adj_empty.is_empty():
			break
		var sp: Vector2i = adj_empty[rng.randi_range(0, adj_empty.size() - 1)]
		var gc := get_cell(gp)
		gc.kind = Cell.Kind.GOBLIN
		gc.goblin_role = "tamer"
		gc.pack_id = -1
		gc.enemy_hp = 2
		gc.enemy_max_hp = 2
		gc.enemy_period = goblin_period
		gc.enemy_timer = goblin_period
		gc.bond_pos = sp

		var stype := String(sym_slime_types[i]) if i < sym_slime_types.size() else "emerald"
		var sc := get_cell(sp)
		_configure_slime(sc, stype, enemy_hp, enemy_period, period_bonus, true)
		sc.bond_pos = gp

	# 2. Exiled Goblin (solo intro) OR Goblin Pack (clustered group sharing pack_id)
	if goblin_exile:
		var ep := _pick_spot(func(q: Vector2i) -> bool: return not _on_edge(q) and not _special_near(q, 2))
		if ep.x >= 0:
			var ec := get_cell(ep)
			ec.kind = Cell.Kind.GOBLIN
			ec.goblin_role = "exile"
			ec.pack_id = -1
			ec.enemy_hp = 2
			ec.enemy_max_hp = 2
			ec.enemy_period = goblin_period
			ec.enemy_timer = goblin_period
	elif goblins > 0:
		var anchor := _pick_spot(func(q: Vector2i) -> bool: return not _on_edge(q) and not _special_near(q, 2))
		if anchor.x >= 0:
			var placed: Array[Vector2i] = [anchor]
			for i in range(1, goblins):
				var near: Array[Vector2i] = []
				for q in all_positions():
					if get_cell(q).kind == Cell.Kind.EMPTY and not _on_edge(q) and not placed.has(q):
						var d := _cheb(q, anchor)
						if d >= 1 and d <= 2:
							near.append(q)
				if near.is_empty():
					break
				placed.append(near[rng.randi_range(0, near.size() - 1)])
			for gp in placed:
				var gc := get_cell(gp)
				gc.kind = Cell.Kind.GOBLIN
				gc.goblin_role = "raider"
				gc.pack_id = 1 if placed.size() > 1 else -1
				gc.enemy_hp = 2
				gc.enemy_max_hp = 2
				gc.enemy_period = goblin_period
				gc.enemy_timer = goblin_period

	# 2b. Special Goblins: Burrow Slink ("burrower", B2) & Gilded Herald ("briber", B3)!
	for role_v in special_goblins:
		var role := String(role_v)
		var sp := _pick_spot(func(q: Vector2i) -> bool: return not _on_edge(q) and not _special_near(q, 2))
		if sp.x < 0:
			break
		var gc := get_cell(sp)
		gc.kind = Cell.Kind.GOBLIN
		gc.goblin_role = role
		gc.pack_id = -1
		gc.enemy_hp = 2
		gc.enemy_max_hp = 2
		var p_val := maxi(6, goblin_period - 1) if role == "burrower" else goblin_period
		gc.enemy_period = p_val
		gc.enemy_timer = p_val

	# 3. Slimes (using explicit variant roster when supplied, else classic emerald)
	var slime_count := slime_types.size() if not slime_types.is_empty() else enemies
	for i in slime_count:
		var p := _pick_spot(func(q: Vector2i) -> bool: return not _on_edge(q) and not _special_near(q, 2))
		if p.x < 0:
			break
		var stype := String(slime_types[i]) if i < slime_types.size() else "emerald"
		_configure_slime(get_cell(p), stype, enemy_hp, enemy_period, period_bonus, false)

	# 3b. Proto-M.E.G.A. Scout Automatons (Floors 9-11 training encounters!)
	for i in mini_megas:
		var mp := _pick_spot(func(q: Vector2i) -> bool: return not _on_edge(q) and not _special_near(q, 2))
		if mp.x < 0:
			break
		var mc := get_cell(mp)
		_clear_enemy_fields(mc)
		mc.kind = Cell.Kind.ENEMY
		mc.enemy_kind = "mini_mega"
		mc.enemy_hp = 3
		mc.enemy_max_hp = 3
		mc.enemy_damage = 2
		mc.enemy_period = 8
		mc.enemy_timer = 8
		mc.enemy_awake = false
		mc.melee_only = false
		mc.enemy_locked = false

	# 4. Locked Vaults
	for i in locked:
		var p := _pick_spot(func(q: Vector2i) -> bool: return not _special_near(q, 1))
		if p.x < 0:
			break
		get_cell(p).kind = Cell.Kind.LOCKED
	recompute_all()


func setup_boss_vaelkor(mines: int, traps: int, treasures: int, trace_ids: Array[String] = []) -> void:
	_mine_count = mines
	_trap_count = traps
	_treasure_count = treasures
	_trace_ids = trace_ids.duplicate()

	boss_id = "vaelkor"
	boss_name = "Vaelkor, the Chained Colossus"
	boss_subtitle = "Shattered Vault of Chains"
	boss_hp = 6
	boss_max_hp = 6
	boss_phase = 1
	boss_shields = 3
	boss_timer = 0
	boss_max_timer = 0
	boss_executable = false

	# 2x2 Center Colossus at (5,5),(6,5),(5,6),(6,6)
	var ox := (width - 2) / 2
	var oy := (height - 2) / 2
	boss_origin = Vector2i(ox, oy)
	boss_cells = [
		Vector2i(ox, oy), Vector2i(ox + 1, oy),
		Vector2i(ox, oy + 1), Vector2i(ox + 1, oy + 1),
	]
	for i in boss_cells.size():
		var bp: Vector2i = boss_cells[i]
		var c := get_cell(bp)
		c.kind = Cell.Kind.BOSS
		c.boss_part = "vaelkor"
		c.boss_is_origin = (i == 0)
		c.revealed = true

	# 3 Dwarven Anchor Pylons in distinct perimeter quadrants
	var anchor_spots: Array[Vector2i] = [
		Vector2i(2, 2),
		Vector2i(width - 3, 2),
		Vector2i(width - 3, height - 3),
	]
	if rng.randi() % 2 == 0:
		anchor_spots[2] = Vector2i(2, height - 3)
	for ap: Vector2i in anchor_spots:
		var ac := get_cell(ap)
		ac.kind = Cell.Kind.BOSS_ANCHOR
		ac.enemy_kind = "boss_anchor"
		ac.enemy_hp = 1
		ac.enemy_max_hp = 1
		ac.revealed = true

	breath_timer = 7
	breath_max_timer = 7
	breath_axis = "row" if rng.randi() % 2 == 0 else "col"
	var mid := oy if breath_axis == "row" else ox
	breath_lanes = [mid - 1, mid, mid + 1]
	recompute_all()


func setup_boss_kragmora(mines: int, traps: int, treasures: int, trace_ids: Array[String] = []) -> void:
	_mine_count = mines
	_trap_count = traps
	_treasure_count = treasures
	_trace_ids = trace_ids.duplicate()

	boss_id = "kragmora"
	boss_name = "Kragmora, the Pyrite Maw"
	boss_subtitle = "The Harmonic Quarry"
	boss_hp = 8
	boss_max_hp = 8
	boss_phase = 1
	boss_shields = 0
	boss_timer = 9
	boss_max_timer = 9
	boss_executable = false

	var cx := (width - 1) / 2  # 6 on 14x14
	var cy := (height - 1) / 2 # 6 on 14x14
	boss_origin = Vector2i(cx, cy)
	boss_cells = [boss_origin]
	var bc := get_cell(boss_origin)
	bc.kind = Cell.Kind.BOSS
	bc.boss_part = "kragmora"
	bc.boss_is_origin = true
	bc.revealed = true

	# 5x5 Harmonic Crystal Zone centered on Kragmora (x in 4..8, y in 4..8)
	harmonic_zone = Rect2i(cx - 2, cy - 2, 5, 5)
	recompute_all()


func setup_boss_sovereign(mines: int, traps: int, treasures: int, trace_ids: Array[String] = []) -> void:
	_mine_count = mines
	_trap_count = traps
	_treasure_count = treasures
	_trace_ids = trace_ids.duplicate()

	boss_id = "sovereign"
	boss_name = "The Hollow Sovereign"
	boss_subtitle = "The Hollow Sanctum"
	boss_hp = 12
	boss_max_hp = 12
	boss_phase = 1
	boss_shields = 0
	boss_timer = 10
	boss_max_timer = 10
	boss_executable = false
	sovereign_clear_stall = 0
	sovereign_tithe_timer = 4
	marshal_respawn_timer = 0
	mega_remaining = 0
	boss_shrouds.clear()
	boss_mirrors.clear()

	var cx := width / 2  # 7 on 15x15
	var cy := height / 2 # 7 on 15x15
	boss_origin = Vector2i(cx, cy)
	boss_cells = [boss_origin]
	var bc := get_cell(boss_origin)
	bc.kind = Cell.Kind.BOSS
	bc.boss_part = "sovereign"
	bc.boss_is_origin = true
	bc.revealed = true
	recompute_all()


func _configure_slime(c: Cell, stype: String, floor_hp: int, fallback_period: int, period_bonus: int, bonded: bool) -> void:
	var def := Slimes.get_def(stype)
	c.kind = Cell.Kind.ENEMY
	c.enemy_kind = ""
	c.melee_only = false
	c.enemy_locked = false
	c.slime_type = stype
	var base_hp := int(def["hp"])
	c.enemy_hp = maxi(base_hp, floor_hp) if stype == "emerald" else base_hp
	c.enemy_max_hp = c.enemy_hp
	c.enemy_damage = int(def["damage"])
	c.armor_intact = bool(def["armor"])
	c.spore_target = Vector2i(-1, -1)
	var base_p := int(def["period"]) if stype != "emerald" else fallback_period
	var p_val := base_p + (period_bonus if stype != "emerald" else 0)
	if bonded:
		p_val = maxi(5, p_val - 2) # Tamer Surge!
	c.enemy_period = p_val
	c.enemy_timer = p_val


func generate(center: Vector2i, radius: int) -> void:
	var needed := _mine_count + _trap_count
	var r := radius
	var pool: Array[Vector2i] = []
	while true:
		pool.clear()
		for p in all_positions():
			if get_cell(p).kind == Cell.Kind.EMPTY and _cheb(p, center) > r:
				pool.append(p)
		if pool.size() >= needed + _treasure_count or r == 0:
			break
		r -= 1

	var mines_remaining := _mine_count
	# Kragmora guarantee: at least 5 mines (min 4) inside the 5x5 Harmonic Zone!
	if boss_id == "kragmora" and harmonic_zone.size.x > 0:
		var hz_pool: Array[Vector2i] = []
		for p in pool:
			if harmonic_zone.has_point(p):
				hz_pool.append(p)
		if hz_pool.size() < 4:
			hz_pool.clear()
			for y in range(harmonic_zone.position.y, harmonic_zone.end.y):
				for x in range(harmonic_zone.position.x, harmonic_zone.end.x):
					var q := Vector2i(x, y)
					if in_bounds(q) and q != center and get_cell(q).kind == Cell.Kind.EMPTY:
						hz_pool.append(q)
		_shuffle(hz_pool)
		var hz_target := mini(5, mini(hz_pool.size(), mines_remaining))
		for i in hz_target:
			var mp: Vector2i = hz_pool[i]
			get_cell(mp).kind = Cell.Kind.MINE
			pool.erase(mp)
			mines_remaining -= 1

	_shuffle(pool)
	var idx := 0
	for i in mines_remaining:
		if idx >= pool.size():
			break
		get_cell(pool[idx]).kind = Cell.Kind.MINE
		idx += 1
	for i in _trap_count:
		if idx >= pool.size():
			break
		get_cell(pool[idx]).kind = Cell.Kind.TRAP
		idx += 1
	for i in _treasure_count:
		if idx >= pool.size():
			break
		get_cell(pool[idx]).kind = Cell.Kind.TREASURE
		idx += 1

	if not _trace_ids.is_empty():
		var safe_pool: Array[Vector2i] = []
		for p in all_positions():
			if p != center and get_cell(p).kind == Cell.Kind.EMPTY:
				safe_pool.append(p)
		_shuffle(safe_pool)
		for i in mini(_trace_ids.size(), safe_pool.size()):
			get_cell(safe_pool[i]).trace_id = _trace_ids[i]

	generated = true
	recount_mines()
	recompute_all()
	sync_boss_zones()


func recount_mines() -> void:
	var m := 0
	var t := 0
	for c in cells:
		if c.kind == Cell.Kind.MINE:
			m += 1
		elif c.kind == Cell.Kind.TRAP:
			t += 1
	_mine_count = m
	_trap_count = t


func recompute_all() -> void:
	for p in all_positions():
		_recompute(p)


# --- Boss Region Resets, Spawning & Special Entities -------------------------

## Resets eligible tiles in `positions` back to covered randomized tiles with new mines,
## preserving bosses, anchors, living enemies, locked vaults, and soul-vaults.
func reset_tiles_region(positions: Array[Vector2i], mine_density: float, min_mines: int = 0) -> Dictionary:
	var eligible: Array[Vector2i] = []
	for p in positions:
		if not in_bounds(p):
			continue
		var c := get_cell(p)
		if c.is_boss() or c.is_boss_anchor() or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_soul_vault():
			continue
		c.kind = Cell.Kind.EMPTY
		c.revealed = false
		c.flagged = false
		c.cleared_flagged = false
		c.exploded = false
		c.defused = false
		c.frosted = false
		eligible.append(p)

	_shuffle(eligible)
	var target_mines := maxi(min_mines, int(round(float(eligible.size()) * mine_density)))
	target_mines = mini(target_mines, maxi(0, eligible.size() - 2))
	var placed_mines := 0
	for i in target_mines:
		get_cell(eligible[i]).kind = Cell.Kind.MINE
		placed_mines += 1
	if eligible.size() >= 12 and placed_mines + 2 < eligible.size() and rng.randf() < 0.35:
		get_cell(eligible[placed_mines]).kind = Cell.Kind.TRAP

	recount_mines()
	recompute_all()
	sync_boss_zones()
	return {"reset_count": eligible.size(), "mines_placed": placed_mines}


## Resets the entire Sovereign arena to fresh covered tiles with randomized mines & traps,
## revealing a small guaranteed safe foothold near the rim so no unfair blind-guess occurs.
func reset_full_arena_tiles(mine_count_target: int, trap_count_target: int, preserve_specials: bool = true) -> void:
	var pool: Array[Vector2i] = []
	for p in all_positions():
		var c := get_cell(p)
		if c.is_boss():
			continue
		if preserve_specials and (c.is_living_enemy() or c.is_soul_vault() or c.kind == Cell.Kind.LOCKED):
			continue
		if not preserve_specials and c.is_living_enemy():
			_clear_enemy_fields(c)
		if not preserve_specials and c.is_soul_vault():
			c.vault_relic_id = ""
			c.vault_relic_upgraded = false
			c.vault_flags = 0
		c.kind = Cell.Kind.EMPTY
		c.revealed = false
		c.flagged = false
		c.cleared_flagged = false
		c.exploded = false
		c.defused = false
		c.frosted = false
		pool.append(p)

	# Pick a rim foothold and keep its 1-radius safe so player has an immediate deduction anchor
	var foothold := Vector2i(1, 1)
	var corners: Array[Vector2i] = [
		Vector2i(1, 1), Vector2i(width - 2, 1),
		Vector2i(1, height - 2), Vector2i(width - 2, height - 2),
	]
	_shuffle(corners)
	for cp: Vector2i in corners:
		if get_cell(cp).kind == Cell.Kind.EMPTY:
			foothold = cp
			break

	var danger_pool: Array[Vector2i] = []
	for p in pool:
		if _cheb(p, foothold) > 1:
			danger_pool.append(p)
	_shuffle(danger_pool)
	var idx := 0
	for i in mine_count_target:
		if idx >= danger_pool.size():
			break
		get_cell(danger_pool[idx]).kind = Cell.Kind.MINE
		idx += 1
	for i in trap_count_target:
		if idx >= danger_pool.size():
			break
		get_cell(danger_pool[idx]).kind = Cell.Kind.TRAP
		idx += 1

	recount_mines()
	recompute_all()
	sync_boss_zones()
	# Open the safe foothold cleanly
	var dummy_events: Array = []
	_flood(foothold, dummy_events)


func pick_boss_spawn_spot(exclude_zone: Rect2i = Rect2i(), min_dist_from: Vector2i = Vector2i(-1, -1), min_dist: int = 0) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for p in all_positions():
		var c := get_cell(p)
		if c.kind != Cell.Kind.EMPTY or c.is_boss() or c.is_boss_anchor() or c.is_living_enemy() or c.is_soul_vault():
			continue
		if exclude_zone.size.x > 0 and exclude_zone.has_point(p):
			continue
		if min_dist_from.x >= 0 and _cheb(p, min_dist_from) < min_dist:
			continue
		if not _on_edge(p) and not _special_near(p, 1):
			candidates.append(p)
	if candidates.is_empty():
		for p in all_positions():
			var c := get_cell(p)
			if (c.kind == Cell.Kind.EMPTY or c.kind == Cell.Kind.TREASURE) and not c.is_boss() and not c.is_boss_anchor() and not c.is_living_enemy() and not c.is_soul_vault():
				if exclude_zone.size.x > 0 and exclude_zone.has_point(p):
					continue
				if min_dist_from.x >= 0 and _cheb(p, min_dist_from) < min_dist:
					continue
				candidates.append(p)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## Spawns an awake, HALF-CORNERED slime (2 orthogonal tiles revealed safe, 2 covered) for Vaelkor!
func spawn_half_cornered_slime(stype: String, hp: int, period: int) -> Vector2i:
	var pos := pick_boss_spawn_spot()
	if pos.x < 0:
		return Vector2i(-1, -1)
	var c := get_cell(pos)
	c.revealed = false
	c.flagged = false
	c.cleared_flagged = false
	c.frosted = false
	_configure_slime(c, stype, hp, period, 0, false)
	c.enemy_awake = true

	var orthos := ortho_neighbors(pos)
	_shuffle(orthos)
	var revealed_done := 0
	var covered_done := 0
	for q in orthos:
		var n := get_cell(q)
		if n.is_boss() or n.is_boss_anchor() or n.is_living_enemy() or n.kind == Cell.Kind.LOCKED or n.is_soul_vault():
			continue
		if revealed_done < 2:
			n.kind = Cell.Kind.EMPTY
			n.revealed = true
			n.flagged = false
			n.exploded = false
			n.defused = false
			n.frosted = false
			revealed_done += 1
		elif covered_done < 2:
			if n.is_clearable():
				n.revealed = false
				n.flagged = false
				n.cleared_flagged = false
			covered_done += 1
	recount_mines()
	recompute_all()
	return pos


func spawn_special_enemy(p: Vector2i, kind_id: String, hp: int, period: int, dmg: int, awake: bool = true, wave: bool = false) -> void:
	if not in_bounds(p):
		return
	var c := get_cell(p)
	_clear_enemy_fields(c)
	c.kind = Cell.Kind.ENEMY
	c.revealed = false
	c.flagged = false
	c.cleared_flagged = false
	c.frosted = false
	c.exploded = false
	c.defused = false
	c.enemy_kind = kind_id
	c.enemy_hp = hp
	c.enemy_max_hp = hp
	c.enemy_damage = dmg
	c.enemy_period = period
	c.enemy_timer = period
	c.enemy_awake = awake
	c.melee_only = (kind_id == "shardling")
	c.enemy_locked = false
	c.wave_spawned = wave
	recount_mines()
	recompute_all()


## M.E.G.A. Kinetic Leap: repositions surviving M.E.G.A. and scrambles a 5x5 sector around landing!
func leap_mega(from_pos: Vector2i) -> Vector2i:
	var src := get_cell(from_pos)
	if not src.is_living_enemy() or src.enemy_kind != "mega":
		return from_pos
	var dest := pick_boss_spawn_spot(Rect2i(), from_pos, 3)
	if dest.x < 0:
		dest = pick_boss_spawn_spot(Rect2i(), from_pos, 1)
	if dest.x < 0 or dest == from_pos:
		# Still scramble 5x5 around current tile!
		dest = from_pos
	else:
		var dst := get_cell(dest)
		_clear_enemy_fields(dst)
		dst.kind = Cell.Kind.ENEMY
		dst.revealed = false
		dst.flagged = false
		dst.cleared_flagged = false
		dst.enemy_kind = "mega"
		dst.enemy_hp = src.enemy_hp
		dst.enemy_max_hp = src.enemy_max_hp
		dst.enemy_damage = src.enemy_damage
		dst.enemy_timer = src.enemy_timer
		dst.enemy_period = src.enemy_period
		dst.enemy_awake = true
		dst.mega_armor = src.mega_armor
		dst.mega_overdrive = src.mega_overdrive
		dst.melee_only = false

		_clear_enemy_fields(src)
		src.kind = Cell.Kind.EMPTY
		src.revealed = true

	var sector: Array[Vector2i] = []
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := dest + Vector2i(dx, dy)
			if q != dest and in_bounds(q):
				sector.append(q)
	reset_tiles_region(sector, 0.18, 2)
	return dest


## Proto-M.E.G.A. Mini Kinetic Leap: repositions surviving Proto-M.E.G.A. and scrambles a 3x3 patch around landing!
func leap_mini_mega(from_pos: Vector2i) -> Vector2i:
	var src := get_cell(from_pos)
	if not src.is_living_enemy() or src.enemy_kind != "mini_mega":
		return from_pos
	var dest := pick_boss_spawn_spot(Rect2i(), from_pos, 3)
	if dest.x < 0:
		dest = pick_boss_spawn_spot(Rect2i(), from_pos, 1)
	if dest.x < 0 or dest == from_pos:
		dest = from_pos
	else:
		var dst := get_cell(dest)
		_clear_enemy_fields(dst)
		dst.kind = Cell.Kind.ENEMY
		dst.revealed = false
		dst.flagged = false
		dst.cleared_flagged = false
		dst.frosted = false
		dst.exploded = false
		dst.defused = false
		dst.enemy_kind = "mini_mega"
		dst.enemy_hp = src.enemy_hp
		dst.enemy_max_hp = src.enemy_max_hp
		dst.enemy_damage = src.enemy_damage
		dst.enemy_timer = src.enemy_timer
		dst.enemy_period = src.enemy_period
		dst.enemy_awake = true
		dst.mega_armor = src.mega_armor
		dst.mega_overdrive = src.mega_overdrive
		dst.melee_only = false

		_clear_enemy_fields(src)
		src.kind = Cell.Kind.EMPTY
		src.revealed = true

	var patch: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := dest + Vector2i(dx, dy)
			if q != dest and in_bounds(q):
				patch.append(q)
	reset_tiles_region(patch, 0.20, 1)
	return dest


func place_soul_vault(relic_id: String, upgraded: bool, flag_count: int = 0) -> Vector2i:
	var p := pick_boss_spawn_spot()
	if p.x < 0:
		return Vector2i(-1, -1)
	var c := get_cell(p)
	c.kind = Cell.Kind.SOUL_VAULT
	c.revealed = false
	c.flagged = false
	c.cleared_flagged = false
	c.vault_relic_id = relic_id
	c.vault_relic_upgraded = upgraded
	c.vault_flags = flag_count
	recount_mines()
	recompute_all()
	return p


func open_soul_vault(p: Vector2i, events: Array) -> Dictionary:
	var c := get_cell(p)
	var payload := {
		"relic_id": c.vault_relic_id,
		"upgraded": c.vault_relic_upgraded,
		"flags": c.vault_flags,
	}
	c.kind = Cell.Kind.EMPTY
	c.vault_relic_id = ""
	c.vault_relic_upgraded = false
	c.vault_flags = 0
	c.revealed = true
	recompute_all()
	_flood(p, events)
	return payload


func break_anchor(p: Vector2i, events: Array) -> void:
	var c := get_cell(p)
	c.kind = Cell.Kind.EMPTY
	c.enemy_kind = ""
	c.enemy_hp = 0
	c.enemy_max_hp = 0
	c.revealed = true
	recompute_all()
	reveal_safe_area(p, 1, events)


func clear_all_enemies_except_boss() -> void:
	for p in all_positions():
		var c := get_cell(p)
		if c.is_living_enemy():
			_clear_enemy_fields(c)
			c.kind = Cell.Kind.EMPTY
			c.revealed = true
	recompute_all()


# --- Slime variant board abilities -------------------------------------------

## Frost Slime Permafrost Seal: refreezes up to `count` nearby revealed safe tiles.
func freeze_nearby_tiles(center: Vector2i, count: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for p in all_positions():
		if _cheb(p, center) >= 1 and _cheb(p, center) <= 2:
			var c := get_cell(p)
			if c.revealed and c.is_clearable():
				candidates.append(p)
	_shuffle(candidates)
	var frozen: Array[Vector2i] = []
	for i in mini(count, candidates.size()):
		var q := candidates[i]
		var c := get_cell(q)
		c.revealed = false
		c.frosted = true
		c.flagged = false
		c.cleared_flagged = false
		frozen.append(q)
	return frozen


## Venom Slime Spore Cloud: picks an adjacent revealed numbered tile to mask as '?'.
func pick_spore_target(center: Vector2i) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for q in neighbors(center):
		var c := get_cell(q)
		if c.revealed and c.is_clearable() and c.adjacent > 0:
			candidates.append(q)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	return candidates[rng.randi_range(0, candidates.size() - 1)]


# --- Player actions ----------------------------------------------------------

func reveal(p: Vector2i, events: Array) -> void:
	if not in_bounds(p):
		return
	var c := get_cell(p)
	if c.revealed or c.flagged or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_boss() or c.is_boss_anchor() or c.is_soul_vault():
		return
	if c.is_danger():
		c.revealed = true
		c.exploded = true
		events.append({"type": "mine" if c.kind == Cell.Kind.MINE else "trap", "pos": p})
		return
	_flood(p, events)


func chord(p: Vector2i, events: Array) -> bool:
	var c := get_cell(p)
	if not c.revealed or not c.is_clearable() or c.adjacent == 0 or is_tile_spored(p) or c.shrouded or c.mirror_kind != "":
		return false
	var known := 0
	var hidden: Array[Vector2i] = []
	for q in neighbors(p):
		var n := get_cell(q)
		if n.flagged or (n.is_danger() and n.revealed) or n.is_living_enemy():
			known += 1
		elif not n.revealed and n.kind != Cell.Kind.LOCKED and not n.is_boss() and not n.is_boss_anchor() and not n.is_soul_vault():
			hidden.append(q)
	if known != c.adjacent or hidden.is_empty():
		return false
	for q in hidden:
		reveal(q, events)
	return true


## Toggles a hazard flag on an unrevealed tile OR a tactical marker flag (`cleared_flagged`)
## on an already-revealed safe tile!
func toggle_flag(p: Vector2i) -> bool:
	if not in_bounds(p):
		return false
	var c := get_cell(p)
	if c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_boss() or c.is_boss_anchor() or c.is_soul_vault():
		return false
	if c.revealed:
		if not c.is_clearable() or c.exploded or c.defused:
			return false
		c.cleared_flagged = not c.cleared_flagged
		return true
	c.flagged = not c.flagged
	return true


## Clears every flag on the board (both unrevealed `flagged` and cleared-tile `cleared_flagged`)
## and returns the total number of active flags recalled.
func recall_all_flags() -> int:
	var removed := 0
	for c in cells:
		if not c.revealed and c.flagged:
			c.flagged = false
			removed += 1
		elif c.revealed and c.cleared_flagged:
			c.cleared_flagged = false
			removed += 1
		else:
			if c.flagged:
				c.flagged = false
			if c.cleared_flagged:
				c.cleared_flagged = false
	return removed


func kill_enemy(p: Vector2i, events: Array) -> void:
	var c := get_cell(p)
	if c.bond_pos.x >= 0 and in_bounds(c.bond_pos):
		var partner := get_cell(c.bond_pos)
		partner.bond_pos = Vector2i(-1, -1)
	_clear_enemy_fields(c)
	c.kind = Cell.Kind.EMPTY
	c.revealed = true
	_recompute(p)
	for q in neighbors(p):
		_recompute(q)
	_flood(p, events)
	for q in neighbors(p):
		var n := get_cell(q)
		if n.revealed and n.is_clearable() and n.adjacent == 0:
			_flood(q, events)


## Burrow Slink permanent escape: clears the goblin and leaves a hidden Spike Trap
## in its collapsing tunnel (neighbor danger counts stay perfectly accurate!).
func burrow_escape_goblin(p: Vector2i) -> void:
	var c := get_cell(p)
	_clear_enemy_fields(c)
	c.kind = Cell.Kind.TRAP
	c.revealed = false
	c.flagged = false
	c.cleared_flagged = false
	c.exploded = false
	c.defused = false
	recount_mines()
	_recompute(p)
	for q in neighbors(p):
		_recompute(q)


## Safely reveals all clearable tiles in a square radius without triggering dangers
## (used by Legendary Eclipse Crown corner shockwave & Vaelkor Anchor break).
func reveal_safe_area(center: Vector2i, radius: int, events: Array) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var q := center + Vector2i(dx, dy)
			if not in_bounds(q):
				continue
			var c := get_cell(q)
			if not c.revealed and c.is_clearable():
				c.flagged = false
				_flood(q, events)


func open_locked(p: Vector2i, events: Array) -> void:
	var c := get_cell(p)
	c.kind = Cell.Kind.EMPTY
	c.revealed = true
	events.append({"type": "vault", "pos": p})
	_flood(p, events)


func scan(center: Vector2i, radius: int, events: Array) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var q := center + Vector2i(dx, dy)
			if not in_bounds(q):
				continue
			var c := get_cell(q)
			if c.revealed or c.is_boss() or c.is_boss_anchor() or c.is_soul_vault():
				continue
			if c.is_danger():
				c.flagged = true
			elif c.is_clearable():
				c.flagged = false
				_flood(q, events)
	events.append({"type": "scan", "pos": center})


func defuse(p: Vector2i, events: Array) -> bool:
	var c := get_cell(p)
	if c.revealed or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_boss() or c.is_boss_anchor() or c.is_soul_vault():
		return false
	c.flagged = false
	if c.is_danger():
		c.revealed = true
		c.defused = true
		events.append({"type": "defused", "pos": p})
	else:
		_flood(p, events)
	return true


func expose_random_mines(count: int, events: Array) -> void:
	var hidden: Array[Vector2i] = []
	for p in all_positions():
		var c := get_cell(p)
		if c.kind == Cell.Kind.MINE and not c.revealed:
			hidden.append(p)
	_shuffle(hidden)
	for i in mini(count, hidden.size()):
		var c := get_cell(hidden[i])
		c.revealed = true
		c.defused = true
		c.flagged = false
		events.append({"type": "exposed", "pos": hidden[i]})


func flag_all_dangers() -> void:
	for c in cells:
		if c.is_danger() and not c.revealed:
			c.flagged = true


# --- Internals ---------------------------------------------------------------

func _clear_enemy_fields(c: Cell) -> void:
	c.bond_pos = Vector2i(-1, -1)
	c.slime_type = "emerald"
	c.enemy_hp = 0
	c.enemy_max_hp = 0
	c.enemy_damage = 1
	c.armor_intact = false
	c.spore_target = Vector2i(-1, -1)
	c.enemy_awake = false
	c.enemy_timer = 0
	c.enemy_period = 0
	c.goblin_role = ""
	c.pack_id = -1
	c.stolen_gold = 0
	c.goblin_raids = 0
	c.stolen_relic = ""
	c.stolen_relic_upgraded = false
	c.enemy_kind = ""
	c.melee_only = false
	c.enemy_locked = false
	c.mega_armor = 0
	c.mega_overdrive = false
	c.wave_spawned = false


func _flood(start: Vector2i, events: Array) -> void:
	var stack: Array[Vector2i] = [start]
	var seen := {}
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if seen.has(p):
			continue
		seen[p] = true
		var c := get_cell(p)
		if c.flagged or c.is_danger() or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_boss() or c.is_boss_anchor() or c.is_soul_vault():
			continue
		if not c.revealed:
			c.revealed = true
			c.frosted = false
			last_revealed.append(p)
			if c.kind == Cell.Kind.TREASURE:
				c.kind = Cell.Kind.EMPTY
				events.append({"type": "treasure", "pos": p})
			if c.trace_id != "" and not c.trace_read:
				c.trace_read = true
				events.append({"type": "trace", "pos": p, "id": c.trace_id})
		if c.adjacent == 0:
			for q in neighbors(p):
				if not seen.has(q):
					stack.append(q)


func _recompute(p: Vector2i) -> void:
	var n := 0
	for q in neighbors(p):
		if get_cell(q).counts_as_danger():
			n += 1
	get_cell(p).adjacent = n


func _pick_spot(pred: Callable) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for p in all_positions():
		if get_cell(p).kind == Cell.Kind.EMPTY and pred.call(p):
			candidates.append(p)
	if candidates.is_empty():
		for p in all_positions():
			if get_cell(p).kind == Cell.Kind.EMPTY:
				candidates.append(p)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func _on_edge(p: Vector2i) -> bool:
	return p.x == 0 or p.y == 0 or p.x == width - 1 or p.y == height - 1


func _special_near(p: Vector2i, dist: int) -> bool:
	for q in all_positions():
		var c := get_cell(q)
		if (c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_boss() or c.is_boss_anchor() or c.is_soul_vault()) and _cheb(p, q) <= dist:
			return true
	return false


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func to_dict() -> Dictionary:
	var cell_arr: Array = []
	for c in cells:
		cell_arr.append(c.to_dict())
	var bc_arr: Array = []
	for bp in boss_cells:
		bc_arr.append([bp.x, bp.y])
	var sh_arr: Array = []
	for s: Dictionary in boss_shrouds:
		var r: Rect2i = s["rect"]
		sh_arr.append({"rect": [r.position.x, r.position.y, r.size.x, r.size.y], "turns": int(s["turns"])})
	var mr_arr: Array = []
	for m: Dictionary in boss_mirrors:
		var r: Rect2i = m["rect"]
		mr_arr.append({
			"rect": [r.position.x, r.position.y, r.size.x, r.size.y],
			"kind": String(m.get("kind", "mirage")),
			"turns": int(m.get("turns", 99)),
			"shattered": bool(m.get("shattered", false)),
		})
	return {
		"width": width,
		"height": height,
		"generated": generated,
		"mine_count": _mine_count,
		"trap_count": _trap_count,
		"treasure_count": _treasure_count,
		"trace_ids": _trace_ids.duplicate(),
		"cells": cell_arr,
		"boss_id": boss_id,
		"boss_name": boss_name,
		"boss_subtitle": boss_subtitle,
		"boss_hp": boss_hp,
		"boss_max_hp": boss_max_hp,
		"boss_phase": boss_phase,
		"boss_shields": boss_shields,
		"boss_timer": boss_timer,
		"boss_max_timer": boss_max_timer,
		"boss_origin": [boss_origin.x, boss_origin.y],
		"boss_cells": bc_arr,
		"boss_executable": boss_executable,
		"breath_timer": breath_timer,
		"breath_max_timer": breath_max_timer,
		"breath_axis": breath_axis,
		"breath_lanes": breath_lanes.duplicate(),
		"harmonic_zone": [harmonic_zone.position.x, harmonic_zone.position.y, harmonic_zone.size.x, harmonic_zone.size.y],
		"boss_shrouds": sh_arr,
		"boss_mirrors": mr_arr,
		"sovereign_clear_stall": sovereign_clear_stall,
		"sovereign_tithe_timer": sovereign_tithe_timer,
		"marshal_respawn_timer": marshal_respawn_timer,
		"mega_remaining": mega_remaining,
	}


static func from_dict(d: Dictionary, random: RandomNumberGenerator) -> Board:
	var w := int(d.get("width", 9))
	var h := int(d.get("height", 9))
	var b := Board.new(w, h, random)
	b.generated = bool(d.get("generated", false))
	b._mine_count = int(d.get("mine_count", 0))
	b._trap_count = int(d.get("trap_count", 0))
	b._treasure_count = int(d.get("treasure_count", 0))
	b._trace_ids.clear()
	for tid in d.get("trace_ids", []):
		b._trace_ids.append(String(tid))
	var raw_cells: Array = d.get("cells", [])
	if raw_cells.size() == w * h:
		b.cells.clear()
		for cd in raw_cells:
			b.cells.append(Cell.from_dict(cd))

	b.boss_id = String(d.get("boss_id", ""))
	b.boss_name = String(d.get("boss_name", ""))
	b.boss_subtitle = String(d.get("boss_subtitle", ""))
	b.boss_hp = int(d.get("boss_hp", 0))
	b.boss_max_hp = int(d.get("boss_max_hp", 0))
	b.boss_phase = int(d.get("boss_phase", 1))
	b.boss_shields = int(d.get("boss_shields", 0))
	b.boss_timer = int(d.get("boss_timer", 0))
	b.boss_max_timer = int(d.get("boss_max_timer", 0))
	var bo: Array = d.get("boss_origin", [-1, -1])
	b.boss_origin = Vector2i(int(bo[0]), int(bo[1]))
	b.boss_cells.clear()
	for bp in d.get("boss_cells", []):
		b.boss_cells.append(Vector2i(int(bp[0]), int(bp[1])))
	b.boss_executable = bool(d.get("boss_executable", false))
	b.breath_timer = int(d.get("breath_timer", 0))
	b.breath_max_timer = int(d.get("breath_max_timer", 7))
	b.breath_axis = String(d.get("breath_axis", "row"))
	b.breath_lanes.clear()
	for bl in d.get("breath_lanes", []):
		b.breath_lanes.append(int(bl))
	var hz: Array = d.get("harmonic_zone", [0, 0, 0, 0])
	b.harmonic_zone = Rect2i(int(hz[0]), int(hz[1]), int(hz[2]), int(hz[3]))
	b.boss_shrouds.clear()
	for s in d.get("boss_shrouds", []):
		var r: Array = s.get("rect", [0, 0, 0, 0])
		b.boss_shrouds.append({"rect": Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), "turns": int(s.get("turns", 1))})
	b.boss_mirrors.clear()
	for m in d.get("boss_mirrors", []):
		var r: Array = m.get("rect", [0, 0, 0, 0])
		b.boss_mirrors.append({
			"rect": Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])),
			"kind": String(m.get("kind", "mirage")),
			"turns": int(m.get("turns", 99)),
			"shattered": bool(m.get("shattered", false)),
		})
	b.sovereign_clear_stall = int(d.get("sovereign_clear_stall", 0))
	b.sovereign_tithe_timer = int(d.get("sovereign_tithe_timer", 4))
	b.marshal_respawn_timer = int(d.get("marshal_respawn_timer", 0))
	b.mega_remaining = int(d.get("mega_remaining", 0))
	b.sync_boss_zones()
	return b
