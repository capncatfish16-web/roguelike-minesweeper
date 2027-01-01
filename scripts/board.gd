class_name Board
extends RefCounted
## Pure board logic (no rendering).
##
## Mutating calls append event dictionaries ({"type": String, "pos": Vector2i})
## to an `events` array; RunController turns those into HP, gold, loot, etc.
## Visible specials (6 slime variants, goblins, vaults) are placed in setup();
## hidden dangers, treasure, and lore traces are placed on the first click so it
## is always safe.

const OFFSETS := [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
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


func _init(w: int, h: int, random: RandomNumberGenerator) -> void:
	width = w
	height = h
	rng = random
	for i in w * h:
		cells.append(Cell.new())


# --- Queries ---------------------------------------------------------------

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


func all_positions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in height:
		for x in width:
			out.append(Vector2i(x, y))
	return out


func living_enemies() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p in all_positions():
		if get_cell(p).is_living_enemy():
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


func mine_count() -> int:
	return _mine_count


func flags_placed() -> int:
	var n := 0
	for c in cells:
		if not c.revealed and c.flagged:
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
## Bone Slimes whose Visor Shell hasn't been cracked yet!).
func cornered_enemies() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not generated:
		return out
	for p in living_enemies():
		var c := get_cell(p)
		if c.is_slime() and c.armor_intact:
			continue
		if all_safe_neighbors_open(p):
			out.append(p)
	return out


# --- Setup -----------------------------------------------------------------

func setup(mines: int, traps: int, treasures: int, enemies: int, locked: int,
		enemy_hp: int, enemy_period: int,
		goblins: int = 0, goblin_exile: bool = false, symbiotic_pairs: int = 0,
		trace_ids: Array[String] = [], goblin_period: int = 9,
		slime_types: Array = [], sym_slime_types: Array = [],
		period_bonus: int = 0, special_goblins: Array = []) -> void:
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

	# 4. Locked Vaults
	for i in locked:
		var p := _pick_spot(func(q: Vector2i) -> bool: return not _special_near(q, 1))
		if p.x < 0:
			break
		get_cell(p).kind = Cell.Kind.LOCKED
	recompute_all()


func _configure_slime(c: Cell, stype: String, floor_hp: int, fallback_period: int, period_bonus: int, bonded: bool) -> void:
	var def := Slimes.get_def(stype)
	c.kind = Cell.Kind.ENEMY
	c.slime_type = stype
	var base_hp := int(def["hp"])
	# Emerald scales gently with floor HP; specialist slimes use their distinct tuned HP.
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
	_shuffle(pool)
	var idx := 0
	for i in _mine_count:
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
	recompute_all()


func recompute_all() -> void:
	for p in all_positions():
		_recompute(p)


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
	if c.revealed or c.flagged or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED:
		return
	if c.is_danger():
		c.revealed = true
		c.exploded = true
		events.append({"type": "mine" if c.kind == Cell.Kind.MINE else "trap", "pos": p})
		return
	_flood(p, events)


func chord(p: Vector2i, events: Array) -> bool:
	var c := get_cell(p)
	if not c.revealed or not c.is_clearable() or c.adjacent == 0 or is_tile_spored(p):
		return false
	var known := 0
	var hidden: Array[Vector2i] = []
	for q in neighbors(p):
		var n := get_cell(q)
		if n.flagged or (n.is_danger() and n.revealed) or n.is_living_enemy():
			known += 1
		elif not n.revealed and n.kind != Cell.Kind.LOCKED:
			hidden.append(q)
	if known != c.adjacent or hidden.is_empty():
		return false
	for q in hidden:
		reveal(q, events)
	return true


func toggle_flag(p: Vector2i) -> bool:
	var c := get_cell(p)
	if c.revealed or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED:
		return false
	c.flagged = not c.flagged
	return true


func kill_enemy(p: Vector2i, events: Array) -> void:
	var c := get_cell(p)
	if c.bond_pos.x >= 0 and in_bounds(c.bond_pos):
		var partner := get_cell(c.bond_pos)
		partner.bond_pos = Vector2i(-1, -1)
	c.bond_pos = Vector2i(-1, -1)
	c.kind = Cell.Kind.EMPTY
	c.slime_type = "emerald"
	c.enemy_hp = 0
	c.enemy_damage = 1
	c.armor_intact = false
	c.spore_target = Vector2i(-1, -1)
	c.goblin_role = ""
	c.pack_id = -1
	c.stolen_gold = 0
	c.goblin_raids = 0
	c.stolen_relic = ""
	c.stolen_relic_upgraded = false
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
	c.bond_pos = Vector2i(-1, -1)
	c.kind = Cell.Kind.TRAP
	c.enemy_hp = 0
	c.goblin_role = ""
	c.pack_id = -1
	c.stolen_gold = 0
	c.goblin_raids = 0
	c.stolen_relic = ""
	c.stolen_relic_upgraded = false
	c.revealed = false
	c.flagged = false
	c.exploded = false
	c.defused = false
	_recompute(p)
	for q in neighbors(p):
		_recompute(q)


## Safely reveals all clearable tiles in a square radius without triggering dangers
## (used by Legendary Eclipse Crown corner shockwave).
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
			if c.revealed:
				continue
			if c.is_danger():
				c.flagged = true
			elif c.is_clearable():
				c.flagged = false
				_flood(q, events)
	events.append({"type": "scan", "pos": center})


func defuse(p: Vector2i, events: Array) -> bool:
	var c := get_cell(p)
	if c.revealed or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED:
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

func _flood(start: Vector2i, events: Array) -> void:
	var stack: Array[Vector2i] = [start]
	var seen := {}
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if seen.has(p):
			continue
		seen[p] = true
		var c := get_cell(p)
		if c.flagged or c.is_danger() or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED:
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
		if (c.is_living_enemy() or c.kind == Cell.Kind.LOCKED) and _cheb(p, q) <= dist:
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
	return {
		"width": width,
		"height": height,
		"generated": generated,
		"mine_count": _mine_count,
		"trap_count": _trap_count,
		"treasure_count": _treasure_count,
		"trace_ids": _trace_ids.duplicate(),
		"cells": cell_arr,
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
	return b
