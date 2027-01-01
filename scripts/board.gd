class_name Board
extends RefCounted
## Pure board logic (no rendering).
##
## Mutating calls append event dictionaries ({"type": String, "pos": Vector2i})
## to an `events` array; RunController turns those into HP, loot, etc.
## Visible specials (enemies, locked vaults) are placed in setup(); hidden
## dangers and treasure are placed on the first click so it is always safe.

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


## Hidden mines/traps minus flags: the classic "mines left" counter.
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


## Living enemies whose safe neighbours have all been revealed.
func cornered_enemies() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not generated:
		return out
	for p in living_enemies():
		var has_safe := false
		var all_open := true
		for q in neighbors(p):
			var n := get_cell(q)
			if n.is_clearable():
				has_safe = true
				if not n.revealed:
					all_open = false
					break
		if has_safe and all_open:
			out.append(p)
	return out


# --- Setup -----------------------------------------------------------------

func setup(mines: int, traps: int, treasures: int, enemies: int, locked: int,
		enemy_hp: int, enemy_period: int) -> void:
	_mine_count = mines
	_trap_count = traps
	_treasure_count = treasures
	for i in enemies:
		var p := _pick_spot(func(q: Vector2i) -> bool: return not _on_edge(q) and not _special_near(q, 2))
		if p.x < 0:
			break
		var c := get_cell(p)
		c.kind = Cell.Kind.ENEMY
		c.enemy_hp = enemy_hp
		c.enemy_max_hp = enemy_hp
		c.enemy_period = enemy_period
		c.enemy_timer = enemy_period
	for i in locked:
		var p := _pick_spot(func(q: Vector2i) -> bool: return not _special_near(q, 1))
		if p.x < 0:
			break
		get_cell(p).kind = Cell.Kind.LOCKED
	recompute_all()


## Places hidden dangers and treasure, keeping a square of `radius` around
## `center` free of dangers.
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
	generated = true
	recompute_all()


func recompute_all() -> void:
	for p in all_positions():
		_recompute(p)


# --- Player actions --------------------------------------------------------

func reveal(p: Vector2i, events: Array) -> void:
	if not in_bounds(p):
		return
	var c := get_cell(p)
	if c.revealed or c.flagged or c.kind == Cell.Kind.ENEMY or c.kind == Cell.Kind.LOCKED:
		return
	if c.is_danger():
		c.revealed = true
		c.exploded = true
		events.append({"type": "mine" if c.kind == Cell.Kind.MINE else "trap", "pos": p})
		return
	_flood(p, events)


## Clicking a revealed number whose flags match reveals the other neighbours.
func chord(p: Vector2i, events: Array) -> bool:
	var c := get_cell(p)
	if not c.revealed or not c.is_clearable() or c.adjacent == 0:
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
	if c.revealed or c.kind == Cell.Kind.ENEMY or c.kind == Cell.Kind.LOCKED:
		return false
	c.flagged = not c.flagged
	return true


func kill_enemy(p: Vector2i, events: Array) -> void:
	var c := get_cell(p)
	c.kind = Cell.Kind.EMPTY
	c.enemy_hp = 0
	c.revealed = true
	_recompute(p)
	for q in neighbors(p):
		_recompute(q)
	# Neighbouring numbers dropped; open up anything that became a zero.
	_flood(p, events)
	for q in neighbors(p):
		var n := get_cell(q)
		if n.revealed and n.is_clearable() and n.adjacent == 0:
			_flood(q, events)


func open_locked(p: Vector2i, events: Array) -> void:
	var c := get_cell(p)
	c.kind = Cell.Kind.EMPTY
	c.revealed = true
	events.append({"type": "vault", "pos": p})
	_flood(p, events)


## Scanner Orb: dangers in the square get flagged, safe tiles get revealed.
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


## Defuser Kit: a danger is neutralised; a safe tile is revealed normally.
func defuse(p: Vector2i, events: Array) -> bool:
	var c := get_cell(p)
	if c.revealed or c.kind == Cell.Kind.ENEMY or c.kind == Cell.Kind.LOCKED:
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


# --- Internals -------------------------------------------------------------

func _flood(start: Vector2i, events: Array) -> void:
	var stack: Array[Vector2i] = [start]
	var seen := {}
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if seen.has(p):
			continue
		seen[p] = true
		var c := get_cell(p)
		if c.flagged or c.is_danger() or c.kind == Cell.Kind.ENEMY or c.kind == Cell.Kind.LOCKED:
			continue
		if not c.revealed:
			c.revealed = true
			last_revealed.append(p)
			if c.kind == Cell.Kind.TREASURE:
				c.kind = Cell.Kind.EMPTY
				events.append({"type": "treasure", "pos": p})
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
		var k := get_cell(q).kind
		if (k == Cell.Kind.ENEMY or k == Cell.Kind.LOCKED) and _cheb(p, q) <= dist:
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
