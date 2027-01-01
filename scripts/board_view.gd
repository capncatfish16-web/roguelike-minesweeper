class_name BoardView
extends Control
## Renders the dungeon board using medieval pixel-art sprites, Balatro-style
## cascade pop animations, particle bursts, all 6 Slime variants (plus Frost
## ice glaze & Venom '?' spore clouds), Goblin packs, Symbiosis tethers, and
## worldbuilding lore trace relics.

signal cell_pressed(pos: Vector2i, button: int)
signal cell_left_clicked(pos: Vector2i)
signal cell_right_clicked(pos: Vector2i)
signal cell_hovered(pos: Vector2i)
signal zoom_changed(new_zoom: float)

const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 3.0
const ZOOM_STEP: float = 0.25
const PAN_DRAG_THRESHOLD: float = 14.0
const LONG_PRESS_DURATION: float = 0.42
const PAN_MARGIN: float = 16.0

const C_FRAME_OUTER := Color("0d0914")
const C_FRAME_MID := Color("3b314f")
const C_FRAME_BEVEL := Color("6a5c8a")
const C_BRASS := Color("d9a441")
const C_BRASS_HI := Color("fff0a6")
const C_EXPLODED := Color("8a1e2e")
const C_DEFUSED := Color("1d5460")
const NUMBER_COLORS := [
	Color.WHITE,
	Color("5bb8ff"), # 1 - Arcane Blue
	Color("56e385"), # 2 - Emerald
	Color("ff6363"), # 3 - Crimson
	Color("c78cff"), # 4 - Amethyst
	Color("ffb84d"), # 5 - Amber
	Color("4be8e8"), # 6 - Cyan
	Color("f7edf0"), # 7 - Ivory
	Color("a6a1b5"), # 8 - Pewter
]

var run: RunController
var preview := ""
var hover := Vector2i(-1, -1)
var flag_mode: bool = false

var _zoom: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _cell_size := 32.0
var _cell := 32.0
var _origin := Vector2.ZERO
var _board_override: Board = null
var _last_board: Board = null

# Touch, pinch-to-zoom, drag-pan & long-press state
var _touches: Dictionary = {}
var _pinch_active: bool = false
var _pinch_prev_dist: float = 0.0
var _pinch_prev_mid: Vector2 = Vector2.ZERO
var _gesture_consumed: bool = false
var _touch_primary_index: int = -1
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_last_pos: Vector2 = Vector2.ZERO
var _panning: bool = false
var _long_press_active: bool = false
var _long_press_elapsed: float = 0.0
var _long_press_cell: Vector2i = Vector2i(-1, -1)
var _long_press_fired: bool = false

var _shake := 0.0
var _floats: Array = []
var _particles: Array = []
var _rings: Array = []
var _reveal_anim: Dictionary = {}
var _time := 0.0
var _font: Font

var _tex_stones: Array[Texture2D] = []
var _tex_floors: Array[Texture2D] = []
var _tex_mine: Texture2D
var _tex_trap: Texture2D
var _tex_flag: Texture2D
var _tex_vault: Texture2D
var _tex_slime_sleep: Texture2D
var _tex_slime_awake: Texture2D
var _tex_slime_angry: Texture2D
var _tex_slime_frost: Texture2D
var _tex_slime_cinder: Texture2D
var _tex_slime_venom: Texture2D
var _tex_slime_bone_armored: Texture2D
var _tex_slime_bone_cracked: Texture2D
var _tex_slime_gilded: Texture2D
var _tex_overlay_frost: Texture2D
var _tex_overlay_spore: Texture2D
var _tex_goblin_exile: Texture2D
var _tex_goblin_raider: Texture2D
var _tex_goblin_tamer: Texture2D
var _tex_goblin_burrower: Texture2D
var _tex_goblin_briber: Texture2D
var _tex_traces: Dictionary = {}


func _init() -> void:
	clip_contents = true


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = ThemeDB.fallback_font
	_load_sprites()


func _load_sprites() -> void:
	for i in 4:
		var sp := "res://assets/sprites/tile_stone_%d.png" % i
		var fp := "res://assets/sprites/tile_floor_%d.png" % i
		if ResourceLoader.exists(sp):
			_tex_stones.append(load(sp))
		if ResourceLoader.exists(fp):
			_tex_floors.append(load(fp))
	_tex_mine = _load_tex("mine.png")
	_tex_trap = _load_tex("trap.png")
	_tex_flag = _load_tex("flag.png")
	_tex_vault = _load_tex("vault.png")
	_tex_slime_sleep = _load_tex("slime_sleep.png")
	_tex_slime_awake = _load_tex("slime_awake.png")
	_tex_slime_angry = _load_tex("slime_angry.png")
	_tex_slime_frost = _load_tex("slime_frost.png")
	_tex_slime_cinder = _load_tex("slime_cinder.png")
	_tex_slime_venom = _load_tex("slime_venom.png")
	_tex_slime_bone_armored = _load_tex("slime_bone_armored.png")
	_tex_slime_bone_cracked = _load_tex("slime_bone_cracked.png")
	_tex_slime_gilded = _load_tex("slime_gilded.png")
	_tex_overlay_frost = _load_tex("overlay_frost.png")
	_tex_overlay_spore = _load_tex("overlay_spore.png")
	_tex_goblin_exile = _load_tex("goblin_exile.png")
	_tex_goblin_raider = _load_tex("goblin_raider.png")
	_tex_goblin_tamer = _load_tex("goblin_tamer.png")
	_tex_goblin_burrower = _load_tex("goblin_burrower.png")
	_tex_goblin_briber = _load_tex("goblin_briber.png")
	for f: String in ["company", "search", "ancient", "shadow"]:
		_tex_traces[f] = _load_tex("trace_" + f + ".png")


func _load_tex(filename: String) -> Texture2D:
	var p := "res://assets/sprites/" + filename
	return load(p) if ResourceLoader.exists(p) else null


# --- Zoom, Pan & Mobile Control API ------------------------------------------

func _active_board() -> Board:
	if _board_override != null:
		return _board_override
	if run != null:
		return run.board
	return null


func set_board(b: Board) -> void:
	_board_override = b
	_last_board = b
	reset_view()
	clear_effects()
	queue_redraw()


func get_zoom() -> float:
	return _zoom


func set_zoom(new_zoom: float, anchor_local: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var target := clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
	var b := _active_board()
	var prev_zoom := _zoom
	if b != null:
		_cell_size = _compute_base_cell(b)
		var anchor := size * 0.5 if (anchor_local.x < 0.0 or anchor_local.y < 0.0) else anchor_local
		var old_cell := _cell_size * prev_zoom
		var old_origin := _base_origin(b, old_cell) + _pan_offset
		var board_coord := (anchor - old_origin) / maxf(old_cell, 1.0)
		_zoom = target
		var new_cell := _cell_size * _zoom
		var raw_pan := anchor - _base_origin(b, new_cell) - board_coord * new_cell
		_pan_offset = _clamp_pan(raw_pan, b, _zoom)
		_cell = new_cell
		_origin = (_base_origin(b, _cell) + _pan_offset).floor()
	else:
		_zoom = target
		if _zoom <= MIN_ZOOM + 0.0001:
			_pan_offset = Vector2.ZERO
	if absf(_zoom - prev_zoom) > 0.0001:
		zoom_changed.emit(_zoom)
	queue_redraw()


func zoom_in() -> void:
	set_zoom(_zoom + ZOOM_STEP)


func zoom_out() -> void:
	set_zoom(_zoom - ZOOM_STEP)


func reset_view() -> void:
	var prev_zoom := _zoom
	_zoom = MIN_ZOOM
	_pan_offset = Vector2.ZERO
	_touches.clear()
	_pinch_active = false
	_panning = false
	_gesture_consumed = false
	_touch_primary_index = -1
	_cancel_long_press()
	var b := _active_board()
	if b != null:
		_origin = _tile_origin()
	if absf(_zoom - prev_zoom) > 0.0001:
		zoom_changed.emit(_zoom)
	queue_redraw()


func set_flag_mode(enabled: bool) -> void:
	flag_mode = enabled
	queue_redraw()


func get_pan_offset() -> Vector2:
	return _pan_offset


func set_pan_offset(offset: Vector2) -> void:
	var b := _active_board()
	if b != null:
		_cell_size = _compute_base_cell(b)
		_cell = _cell_size * _zoom
		_pan_offset = _clamp_pan(offset, b, _zoom)
		_origin = (_base_origin(b, _cell) + _pan_offset).floor()
	else:
		_pan_offset = Vector2.ZERO if _zoom <= MIN_ZOOM + 0.0001 else offset
	queue_redraw()


# --- Effects API -------------------------------------------------------------

func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func clear_effects() -> void:
	_floats.clear()
	_particles.clear()
	_rings.clear()
	_reveal_anim.clear()
	_shake = 0.0


func add_float(text: String, p: Vector2i, color: Color) -> void:
	var stack := 0
	for f: Dictionary in _floats:
		var fp: Vector2i = f["pos"]
		if absi(fp.x - p.x) + absi(fp.y - p.y) <= 2 and float(f["t"]) < 0.55:
			stack += 1
	_floats.append({"text": text, "pos": p, "color": color, "t": 0.0, "stack": stack})


func animate_reveal(positions: Array, origin: Vector2i) -> void:
	for raw in positions:
		var p: Vector2i = raw
		var dist := absi(p.x - origin.x) + absi(p.y - origin.y)
		_reveal_anim[p] = -minf(0.18, float(dist) * 0.018)
		if positions.size() <= 14 or dist <= 3:
			_spawn_burst(p, 4 if positions.size() <= 6 else 2, Color("8d80b0"), 55.0, 0.35)


func trigger_vfx(kind: String, pos: Vector2i, meta: Dictionary) -> void:
	if run == null or run.board == null:
		return
	match kind:
		"reveal":
			animate_reveal(meta.get("positions", []), meta.get("origin", pos))
		"flag_place":
			_spawn_burst(pos, 6, Color("fe5f55"), 65.0, 0.35)
		"mine":
			_spawn_burst(pos, 22, Color("ff7b35"), 155.0, 0.65)
			_spawn_burst(pos, 12, Color("ffd166"), 110.0, 0.50)
			_spawn_ring(pos, Color("ff5a45"), _cell * 2.1, 0.42)
		"trap":
			_spawn_burst(pos, 14, Color("fe5f55"), 115.0, 0.48)
			_spawn_ring(pos, Color("fe5f55"), _cell * 1.6, 0.38)
		"shield_block":
			_spawn_burst(pos, 16, Color("7fd6ff"), 120.0, 0.48)
			_spawn_ring(pos, Color("f5c542"), _cell * 1.5, 0.36)
		"treasure", "coin":
			if pos.x >= 0:
				_spawn_burst(pos, 16, Color("ffd166"), 120.0, 0.58)
				_spawn_ring(pos, Color("f5c542"), _cell * 1.4, 0.36)
		"vault_open":
			_spawn_burst(pos, 22, Color("ffe37a"), 145.0, 0.65)
			_spawn_ring(pos, Color("f5c542"), _cell * 1.9, 0.45)
		"slime_hit":
			_spawn_burst(pos, 12, Color("66eb8a"), 105.0, 0.44)
		"slime_die":
			_spawn_burst(pos, 20, Color("50d890"), 135.0, 0.56)
			_spawn_burst(pos, 10, Color("ffd166"), 105.0, 0.50)
			_spawn_ring(pos, Color("66eb8a"), _cell * 1.7, 0.40)
		"frost_freeze":
			_spawn_ring(pos, Color("7fd6ff"), _cell * 2.2, 0.48)
			_spawn_burst(pos, 16, Color("a8ecff"), 120.0, 0.52)
			for fp in meta.get("frozen", []):
				_spawn_burst(fp, 10, Color("7fd6ff"), 85.0, 0.45)
		"cinder_burst":
			_spawn_ring(pos, Color("ff7b29"), _cell * 2.2, 0.45)
			_spawn_burst(pos, 22, Color("ff6e26"), 155.0, 0.58)
			_spawn_burst(pos, 12, Color("ffd166"), 115.0, 0.45)
		"venom_spore":
			_spawn_ring(pos, Color("b255f5"), _cell * 1.4, 0.38)
			_spawn_burst(pos, 12, Color("86eb52"), 90.0, 0.48)
		"bone_crack":
			_spawn_ring(pos, Color("d8d4e8"), _cell * 1.6, 0.36)
			_spawn_burst(pos, 18, Color("ede4d3"), 135.0, 0.50)
		"mimic_flee":
			_spawn_ring(pos, Color("f5c542"), _cell * 1.8, 0.42)
			_spawn_burst(pos, 20, Color("ffe066"), 135.0, 0.55)
		"goblin_steal":
			_spawn_burst(pos, 14, Color("f5c542"), 115.0, 0.46)
			_spawn_ring(pos, Color("f5c542"), _cell * 1.4, 0.34)
		"goblin_die":
			_spawn_burst(pos, 22, Color("ffd166"), 145.0, 0.60)
			_spawn_burst(pos, 10, Color("9ee06e"), 100.0, 0.45)
			_spawn_ring(pos, Color("f5c542"), _cell * 1.8, 0.42)
		"goblin_burrow":
			shake(11.0)
			_spawn_ring(pos, Color("ff7b29"), _cell * 2.4, 0.52)
			_spawn_burst(pos, 26, Color("b57b42"), 160.0, 0.62)
			_spawn_burst(pos, 14, Color("fe5f55"), 125.0, 0.48)
		"goblin_bribe":
			_spawn_ring(pos, Color("d580ff"), _cell * 2.6, 0.52)
			_spawn_burst(pos, 22, Color("ffd166"), 155.0, 0.55)
			_spawn_burst(pos, 14, Color("c78cff"), 120.0, 0.48)
		"relic_pilfer":
			shake(9.0)
			_spawn_ring(pos, Color("ff5a8a"), _cell * 2.0, 0.46)
			_spawn_burst(pos, 18, Color("ff80ff"), 140.0, 0.52)
		"trace_found":
			_spawn_burst(pos, 14, Color("d8b4fe"), 105.0, 0.55)
			_spawn_ring(pos, Color("f5c542"), _cell * 1.5, 0.42)
		"scan":
			_spawn_ring(pos, Color("38b6ff"), _cell * 2.5, 0.50)
			_spawn_burst(pos, 14, Color("7fd6ff"), 110.0, 0.48)
		"defuse", "exposed":
			_spawn_burst(pos, 12, Color("4fd6d6"), 95.0, 0.45)
			_spawn_ring(pos, Color("4fd6d6"), _cell * 1.3, 0.32)
		"heal":
			if pos.x >= 0:
				_spawn_burst(pos, 12, Color("56e385"), 90.0, 0.52)


func _spawn_burst(pos: Vector2i, count: int, color: Color, speed: float, life: float) -> void:
	if pos.x < 0:
		return
	var denom := maxf(_cell_size, 1.0)
	var center_tile := Vector2(pos) + Vector2(0.5, 0.5)
	for i in count:
		var ang := randf() * TAU
		var spd := randf_range(speed * 0.35, speed)
		_particles.append({
			"p": center_tile + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)) / denom,
			"v": (Vector2.from_angle(ang) * spd + Vector2(0.0, -35.0)) / denom,
			"col": color.lightened(randf_range(-0.12, 0.25)),
			"size": randf_range(3.0, 6.0),
			"t": 0.0,
			"life": life * randf_range(0.75, 1.15),
		})


func _spawn_ring(pos: Vector2i, color: Color, max_r: float, life: float) -> void:
	if pos.x < 0:
		return
	var max_r_cells := max_r / maxf(_cell, 1.0)
	_rings.append({
		"tile": Vector2(pos) + Vector2(0.5, 0.5),
		"col": color,
		"max_r_cells": max_r_cells,
		"t": 0.0,
		"life": life,
	})


# --- Loop & Input ------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_shake = move_toward(_shake, 0.0, delta * 42.0)

	# Mobile long-press to flag (0.42s hold)
	if _long_press_active and not _long_press_fired:
		_long_press_elapsed += delta
		if _long_press_elapsed >= LONG_PRESS_DURATION:
			_long_press_fired = true
			_long_press_active = false
			_gesture_consumed = true
			var b := _active_board()
			if b != null and b.in_bounds(_long_press_cell):
				_emit_cell_action(_long_press_cell, MOUSE_BUTTON_RIGHT)

	for f: Dictionary in _floats:
		f["t"] = float(f["t"]) + delta
	_floats = _floats.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.35)

	var grav := 260.0 / maxf(_cell_size, 1.0)
	for pt: Dictionary in _particles:
		pt["t"] = float(pt["t"]) + delta
		var v: Vector2 = pt["v"]
		v.y += grav * delta
		pt["v"] = v
		pt["p"] = Vector2(pt["p"]) + v * delta
	_particles = _particles.filter(func(pt: Dictionary) -> bool: return float(pt["t"]) < float(pt["life"]))

	for rg: Dictionary in _rings:
		rg["t"] = float(rg["t"]) + delta
	_rings = _rings.filter(func(rg: Dictionary) -> bool: return float(rg["t"]) < float(rg["life"]))

	var done_keys: Array[Vector2i] = []
	for k in _reveal_anim.keys():
		var v: float = float(_reveal_anim[k]) + delta * 5.2
		if v >= 1.0:
			done_keys.append(k)
		else:
			_reveal_anim[k] = v
	for k in done_keys:
		_reveal_anim.erase(k)

	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		hover = Vector2i(-1, -1)
		cell_hovered.emit(hover)
	elif what == NOTIFICATION_RESIZED:
		var b := _active_board()
		if b != null:
			_origin = _tile_origin()
			queue_redraw()


func _cancel_long_press() -> void:
	_long_press_active = false
	_long_press_elapsed = 0.0
	_long_press_cell = Vector2i(-1, -1)


func _two_touch_positions() -> Array[Vector2]:
	var keys := _touches.keys()
	keys.sort()
	return [_touches[keys[0]], _touches[keys[1]]]


func _start_pinch() -> void:
	if _touches.size() < 2:
		return
	var pair := _two_touch_positions()
	_pinch_active = true
	_pinch_prev_dist = pair[0].distance_to(pair[1])
	_pinch_prev_mid = (pair[0] + pair[1]) * 0.5


func _emit_cell_action(p: Vector2i, button: int) -> void:
	cell_pressed.emit(p, button)
	if button == MOUSE_BUTTON_LEFT:
		cell_left_clicked.emit(p)
	elif button == MOUSE_BUTTON_RIGHT:
		cell_right_clicked.emit(p)


func _emit_tap(p: Vector2i) -> void:
	var b := _active_board()
	if b == null or not b.in_bounds(p):
		return
	if preview != "":
		_emit_cell_action(p, MOUSE_BUTTON_LEFT)
		return
	if flag_mode:
		var c := b.get_cell(p)
		# In Flag Mode, tapping unrevealed/flagged tiles toggles flags, while tapping
		# enemies, locked vaults, or revealed numbers/traces still interacts naturally!
		if not c.revealed and not c.is_living_enemy() and c.kind != Cell.Kind.LOCKED:
			_emit_cell_action(p, MOUSE_BUTTON_RIGHT)
		else:
			_emit_cell_action(p, MOUSE_BUTTON_LEFT)
	else:
		_emit_cell_action(p, MOUSE_BUTTON_LEFT)


func _accept_if_in_tree() -> void:
	if is_inside_tree():
		accept_event()


func _gui_input(event: InputEvent) -> void:
	var b := _active_board()
	if b == null:
		return

	# 1. Trackpad / Safari pinch & pan gestures
	if event is InputEventMagnifyGesture:
		set_zoom(_zoom * event.factor, event.position)
		_accept_if_in_tree()
		return
	if event is InputEventPanGesture:
		if _zoom > MIN_ZOOM + 0.01:
			set_pan_offset(_pan_offset - event.delta * 24.0)
			_accept_if_in_tree()
		return

	# 2. Native multi-touch: 2-finger pinch-to-zoom + pan, 1-finger drag-pan, long-press, tap
	if event is InputEventScreenTouch:
		var idx: int = event.index
		var pos: Vector2 = event.position
		if event.pressed:
			_touches[idx] = pos
			if _touches.size() == 1:
				_pinch_active = false
				_panning = false
				_gesture_consumed = false
				_touch_primary_index = idx
				_touch_start_pos = pos
				_touch_last_pos = pos
				var p := _pos_at(pos)
				hover = p
				cell_hovered.emit(hover)
				if b.in_bounds(p):
					_long_press_active = true
					_long_press_elapsed = 0.0
					_long_press_cell = p
					_long_press_fired = false
				else:
					_cancel_long_press()
			elif _touches.size() >= 2:
				_cancel_long_press()
				_panning = false
				_gesture_consumed = true
				_start_pinch()
		else:
			_touches.erase(idx)
			if _touches.size() < 2:
				_pinch_active = false
			if _touches.is_empty():
				var was_consumed := _gesture_consumed or _long_press_fired or _panning
				var tap_cell := _pos_at(pos)
				_cancel_long_press()
				_panning = false
				_touch_primary_index = -1
				_gesture_consumed = false
				_long_press_fired = false
				if not was_consumed and b.in_bounds(tap_cell):
					_emit_tap(tap_cell)
			elif _touches.size() == 1:
				# Keep _gesture_consumed true after lifting one finger from a pinch
				_gesture_consumed = true
				var rem_idx: int = _touches.keys()[0]
				_touch_primary_index = rem_idx
				_touch_last_pos = _touches[rem_idx]
				_touch_start_pos = _touches[rem_idx]
		_accept_if_in_tree()
		queue_redraw()
		return

	if event is InputEventScreenDrag:
		var idx: int = event.index
		var pos: Vector2 = event.position
		_touches[idx] = pos
		if _touches.size() >= 2:
			_cancel_long_press()
			_gesture_consumed = true
			if not _pinch_active:
				_start_pinch()
			else:
				var pair := _two_touch_positions()
				var new_mid: Vector2 = (pair[0] + pair[1]) * 0.5
				var new_dist: float = pair[0].distance_to(pair[1])
				if _pinch_prev_dist > 4.0 and new_dist > 4.0:
					var ratio := new_dist / _pinch_prev_dist
					set_pan_offset(_pan_offset + (new_mid - _pinch_prev_mid))
					set_zoom(_zoom * ratio, new_mid)
				_pinch_prev_dist = new_dist
				_pinch_prev_mid = new_mid
		elif _touches.size() == 1 and idx == _touch_primary_index:
			var dist_from_start := pos.distance_to(_touch_start_pos)
			if dist_from_start > PAN_DRAG_THRESHOLD:
				_cancel_long_press()
				if _zoom > MIN_ZOOM + 0.01:
					if not _panning:
						_panning = true
						_gesture_consumed = true
					var delta_px := pos - _touch_last_pos
					set_pan_offset(_pan_offset + delta_px)
				else:
					_gesture_consumed = true
			_touch_last_pos = pos
		_accept_if_in_tree()
		queue_redraw()
		return

	# 3. Desktop Mouse (ignore touch-emulated mouse events so mobile taps NEVER double-fire!)
	if event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var next := _pos_at(event.position)
		if next != hover:
			hover = next
			cell_hovered.emit(hover)
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				set_zoom(_zoom + ZOOM_STEP, event.position)
				_accept_if_in_tree()
				return
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				set_zoom(_zoom - ZOOM_STEP, event.position)
				_accept_if_in_tree()
				return
			var p := _pos_at(event.position)
			if b.in_bounds(p):
				if event.button_index == MOUSE_BUTTON_LEFT:
					_emit_tap(p)
				else:
					_emit_cell_action(p, event.button_index)
				_accept_if_in_tree()


func _compute_base_cell(b: Board) -> float:
	if b == null or b.width <= 0 or b.height <= 0:
		return 32.0
	var pad := 24.0 if minf(size.x, size.y) < 520.0 else 32.0
	var avail_w := maxf(size.x - pad, 64.0)
	var avail_h := maxf(size.y - pad, 64.0)
	var raw := floorf(minf(avail_w / float(b.width), avail_h / float(b.height)))
	return clampf(raw, 16.0, 56.0)


func _base_origin(b: Board, cell_px: float) -> Vector2:
	return (size - Vector2(b.width, b.height) * cell_px) * 0.5


func _clamp_pan(offset: Vector2, b: Board = null, zoom_val: float = -1.0) -> Vector2:
	var board_ref := b if b != null else _active_board()
	var z := zoom_val if zoom_val >= 0.0 else _zoom
	if board_ref == null or z <= MIN_ZOOM + 0.0001:
		return Vector2.ZERO
	var cell_px := _compute_base_cell(board_ref) * z
	var board_px := Vector2(board_ref.width, board_ref.height) * cell_px
	var max_x := maxf(0.0, (board_px.x - size.x) * 0.5 + PAN_MARGIN)
	var max_y := maxf(0.0, (board_px.y - size.y) * 0.5 + PAN_MARGIN)
	return Vector2(clampf(offset.x, -max_x, max_x), clampf(offset.y, -max_y, max_y))


func _tile_origin() -> Vector2:
	var b := _active_board()
	if b == null:
		return Vector2.ZERO
	_cell_size = _compute_base_cell(b)
	_cell = _cell_size * _zoom
	_pan_offset = _clamp_pan(_pan_offset, b, _zoom)
	return (_base_origin(b, _cell) + _pan_offset).floor()


func _cell_rect(p: Vector2i, off: Vector2 = Vector2.ZERO) -> Rect2:
	return Rect2(_origin + off + Vector2(p) * _cell, Vector2(_cell, _cell))


func _layout(b: Board) -> void:
	if b != _last_board:
		_last_board = b
		if _zoom != MIN_ZOOM or _pan_offset != Vector2.ZERO:
			var prev := _zoom
			_zoom = MIN_ZOOM
			_pan_offset = Vector2.ZERO
			if absf(_zoom - prev) > 0.0001:
				zoom_changed.emit(_zoom)
	_origin = _tile_origin()


func _pos_at(pt: Vector2) -> Vector2i:
	var b := _active_board()
	if b == null:
		return Vector2i(-1, -1)
	_origin = _tile_origin()
	if _cell <= 0.0:
		return Vector2i(-1, -1)
	var rel := (pt - _origin) / _cell
	return Vector2i(floori(rel.x), floori(rel.y))


func _cell_at(pos: Vector2) -> Vector2i:
	return _pos_at(pos)


# --- Rendering ---------------------------------------------------------------

func _draw() -> void:
	var b := _active_board()
	if b == null:
		return
	if _font == null:
		_font = ThemeDB.fallback_font
	_layout(b)
	var off := Vector2.ZERO
	if _shake > 0.0:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake

	_draw_board_frame(b, off)

	var show_all := run != null and run.state == RunController.State.GAME_OVER
	for y in b.height:
		for x in b.width:
			var p := Vector2i(x, y)
			var r := _cell_rect(p, off)
			_draw_cell(b, b.get_cell(p), p, r, show_all)

	_draw_symbiosis_tethers(b, off)
	_draw_preview(b, off)
	_draw_long_press_arc(b, off)
	_draw_rings(off)
	_draw_particles(off)
	_draw_floats(off)


func _draw_long_press_arc(b: Board, off: Vector2) -> void:
	if not _long_press_active or _long_press_elapsed <= 0.07:
		return
	if not b.in_bounds(_long_press_cell):
		return
	var c := b.get_cell(_long_press_cell)
	if c.revealed or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED:
		return
	var prog := clampf((_long_press_elapsed - 0.07) / (LONG_PRESS_DURATION - 0.07), 0.0, 1.0)
	var r := _cell_rect(_long_press_cell, off)
	var center := r.get_center()
	var rad := _cell * 0.42
	var width := maxf(2.5, _cell * 0.09)
	draw_arc(center, rad, 0.0, TAU, 28, Color(C_BRASS, 0.30), width)
	draw_arc(center, rad, -PI * 0.5, -PI * 0.5 + TAU * prog, 28, C_BRASS_HI, width)


func _draw_board_frame(b: Board, off: Vector2) -> void:
	var board_size := Vector2(b.width, b.height) * _cell
	var pos := _origin + off
	var pad_outer := 10.0
	var pad_mid := 8.0
	draw_rect(Rect2(pos - Vector2(8, 6) + Vector2(0, 8), board_size + Vector2(16, 18)), Color(0, 0, 0, 0.48))
	draw_rect(Rect2(pos - Vector2(pad_outer, pad_outer), board_size + Vector2(pad_outer * 2.0, pad_outer * 2.0)), C_FRAME_OUTER)
	draw_rect(Rect2(pos - Vector2(pad_mid, pad_mid), board_size + Vector2(pad_mid * 2.0, pad_mid * 2.0)), C_FRAME_MID)
	draw_rect(Rect2(pos - Vector2(pad_mid, pad_mid), board_size + Vector2(pad_mid * 2.0, pad_mid * 2.0)), C_FRAME_BEVEL, false, 2.0)
	draw_rect(Rect2(pos - Vector2(3, 3), board_size + Vector2(6, 6)), C_FRAME_OUTER)
	var corners := [
		pos - Vector2(5, 5),
		pos + Vector2(board_size.x + 5, -5),
		pos + Vector2(-5, board_size.y + 5),
		pos + board_size + Vector2(5, 5),
	]
	for cp: Vector2 in corners:
		draw_circle(cp, 3.2, C_BRASS)
		draw_circle(cp + Vector2(-0.8, -0.8), 1.2, C_BRASS_HI)


func _draw_cell(b: Board, c: Cell, p: Vector2i, r: Rect2, show_all: bool) -> void:
	var variant := (p.x * 37 + p.y * 91) & 3
	var hovered := p == hover and (run == null or run.state == RunController.State.PLAYING)
	var s := _cell

	var anim_t := 1.0
	if _reveal_anim.has(p):
		anim_t = float(_reveal_anim[p])

	if c.is_slime():
		_draw_floor_tile(r, variant)
		_draw_slime(c, p, r, hovered)
		return

	if c.is_goblin():
		_draw_floor_tile(r, variant)
		_draw_goblin(b, c, p, r, hovered)
		return

	if c.kind == Cell.Kind.LOCKED:
		_draw_stone_tile(r, variant, hovered, false)
		var inset := r.grow(-s * 0.08)
		if hovered:
			inset.position.y -= 2.0
		if _tex_vault != null:
			draw_texture_rect(_tex_vault, inset, false)
		return

	if not c.revealed or anim_t < 0.0:
		_draw_stone_tile(r, variant, hovered, c.frosted)
		if c.flagged:
			var fr := r.grow(-s * 0.06)
			if _tex_flag != null:
				draw_texture_rect(_tex_flag, fr, false)
			if show_all and not c.is_danger():
				_draw_cross(r.get_center(), s)
		elif show_all and c.is_danger():
			var dr := r.grow(-s * 0.08)
			var tex := _tex_trap if c.kind == Cell.Kind.TRAP else _tex_mine
			if tex != null:
				draw_texture_rect(tex, dr, false, Color(1, 1, 1, 0.65))
		return

	var pop_rect := r
	if anim_t < 1.0:
		var scale_f := 0.78 + 0.28 * sin(minf(1.0, anim_t) * PI * 0.85)
		var sz := r.size * scale_f
		pop_rect = Rect2(r.get_center() - sz * 0.5, sz)

	if c.exploded:
		draw_rect(pop_rect.grow(-1.0), C_EXPLODED)
	elif c.defused:
		draw_rect(pop_rect.grow(-1.0), C_DEFUSED)
	else:
		_draw_floor_tile(pop_rect, variant)
		if hovered and (c.adjacent > 0 or c.trace_id != ""):
			draw_rect(pop_rect.grow(-1.5), Color(1, 1, 1, 0.09))

	if c.is_danger():
		var tex := _tex_trap if c.kind == Cell.Kind.TRAP else _tex_mine
		if tex != null:
			draw_texture_rect(tex, pop_rect.grow(-s * 0.06), false)
	else:
		if c.trace_id != "" and Lore.TRACES.has(c.trace_id):
			_draw_trace_pip(c.trace_id, pop_rect, c.adjacent > 0)
		if b.is_tile_spored(p):
			_draw_spore_mask(pop_rect)
		elif c.adjacent > 0:
			_draw_number(c.adjacent, pop_rect)


func _draw_spore_mask(r: Rect2) -> void:
	var pulse := 0.82 + 0.18 * sin(_time * 4.5)
	if _tex_overlay_spore != null:
		draw_texture_rect(_tex_overlay_spore, r.grow(-1.0), false, Color(1, 1, 1, pulse))
	var fs := int(r.size.y * 0.62)
	var baseline := r.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	var pos := Vector2(r.position.x, baseline)
	draw_string_outline(_font, pos, "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 5, Color("1a0826"))
	draw_string(_font, pos, "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color("9cff57"))


func _draw_trace_pip(trace_id: String, r: Rect2, has_number: bool) -> void:
	var faction: String = Lore.TRACES[trace_id]["faction"]
	var tex: Texture2D = _tex_traces.get(faction, null)
	if tex == null:
		return
	var pulse := 0.75 + 0.25 * sin(_time * 3.0)
	if has_number:
		var sz := r.size.x * 0.42
		draw_texture_rect(tex, Rect2(r.position + Vector2(2, 2), Vector2(sz, sz)), false, Color(1, 1, 1, 0.85 * pulse))
	else:
		var glow := Lore.color_of_faction(faction)
		draw_circle(r.get_center(), r.size.x * 0.34, Color(glow, 0.14 * pulse))
		draw_texture_rect(tex, r.grow(-r.size.x * 0.16), false, Color(1, 1, 1, 0.95))


func _draw_stone_tile(r: Rect2, variant: int, hovered: bool, frosted: bool) -> void:
	var draw_r := r
	if hovered:
		draw_r.position.y -= 1.5
	if not _tex_stones.is_empty():
		var mod := Color(1.18, 1.14, 1.24, 1.0) if hovered else Color.WHITE
		draw_texture_rect(_tex_stones[variant % _tex_stones.size()], draw_r, false, mod)
	else:
		draw_rect(draw_r.grow(-1.0), Color("5b5078") if hovered else Color("4b4360"))
	if frosted and _tex_overlay_frost != null:
		draw_texture_rect(_tex_overlay_frost, draw_r, false)
	if hovered:
		draw_rect(draw_r.grow(-1.0), Color("7fd6ff" if frosted else "f5c542", 0.8), false, 1.8)


func _draw_floor_tile(r: Rect2, variant: int) -> void:
	if not _tex_floors.is_empty():
		draw_texture_rect(_tex_floors[variant % _tex_floors.size()], r, false)
	else:
		draw_rect(r.grow(-1.0), Color("231e2c"))


func _draw_number(n: int, r: Rect2) -> void:
	var fs := int(r.size.y * 0.62)
	var col: Color = NUMBER_COLORS[clampi(n, 0, 8)]
	var baseline := r.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	var pos := Vector2(r.position.x, baseline)
	draw_string_outline(_font, pos + Vector2(0, 1.5), str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 5, Color(0.05, 0.03, 0.08, 0.9))
	draw_string(_font, pos, str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)


func _draw_cross(c: Vector2, s: float) -> void:
	var w := maxf(2.0, s * 0.08)
	var k := s * 0.28
	draw_line(c + Vector2(-k, -k), c + Vector2(k, k), Color("ff384c"), w)
	draw_line(c + Vector2(k, -k), c + Vector2(-k, k), Color("ff384c"), w)


func _slime_texture(c: Cell, angry: bool) -> Texture2D:
	match c.slime_type:
		"frost":
			return _tex_slime_frost
		"cinder":
			return _tex_slime_cinder
		"venom":
			return _tex_slime_venom
		"bone":
			return _tex_slime_bone_armored if c.armor_intact else _tex_slime_bone_cracked
		"gilded":
			return _tex_slime_gilded
		_:
			return _tex_slime_angry if angry else (_tex_slime_awake if c.enemy_awake else _tex_slime_sleep)


func _draw_slime(c: Cell, p: Vector2i, r: Rect2, hovered: bool) -> void:
	var s := _cell
	var angry := c.enemy_awake and c.enemy_timer <= 2
	var tex := _slime_texture(c, angry)
	var speed := 6.0 if angry else (3.8 if c.enemy_awake else 1.8)
	var wave := sin(_time * speed + float(p.x * 5 + p.y * 3))
	var sx := 1.0 + wave * (0.06 if angry else 0.04)
	var sy := 1.0 - wave * (0.06 if angry else 0.04)
	var draw_sz := Vector2(s * 0.92 * sx, s * 0.92 * sy)
	var bottom := Vector2(r.get_center().x, r.end.y - s * 0.04)
	var sr := Rect2(bottom.x - draw_sz.x * 0.5, bottom.y - draw_sz.y, draw_sz.x, draw_sz.y)

	# Variant status auras!
	if c.slime_type == "bone" and c.armor_intact:
		draw_arc(r.get_center(), s * 0.44, 0.0, TAU, 24, Color("c9d6ff", 0.72), 2.0)
	elif c.slime_type == "gilded" and c.enemy_awake:
		var pulse := 0.55 + 0.45 * sin(_time * 7.0)
		draw_arc(r.get_center(), s * 0.44, 0.0, TAU, 24, Color("ffd166", pulse), 2.2)
	elif angry and c.slime_type != "emerald":
		draw_arc(r.get_center(), s * 0.44, 0.0, TAU, 24, Color("ff5a5a", 0.75), 2.0)

	if hovered:
		draw_rect(r.grow(-1.0), Slimes.color_of(c.slime_type), false, 2.0)
	if tex != null:
		var mod := Color(0.76, 0.76, 0.86) if (not c.enemy_awake and c.slime_type != "emerald") else Color.WHITE
		draw_texture_rect(tex, sr, false, mod)
	_draw_enemy_overlay(c, r, angry)

	# Subtle bottom-left danger/ability glyph for instant readability!
	var fs := maxi(9, int(s * 0.25))
	var bpos := Vector2(r.position.x + s * 0.06, r.end.y - s * 0.05)
	if c.slime_type == "cinder":
		draw_string_outline(_font, bpos, "2!", HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0914"))
		draw_string(_font, bpos, "2!", HORIZONTAL_ALIGNMENT_LEFT, s, fs, Color("ff7b29"))
	elif c.slime_type == "bone" and c.armor_intact:
		draw_string_outline(_font, bpos, "SH", HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0914"))
		draw_string(_font, bpos, "SH", HORIZONTAL_ALIGNMENT_LEFT, s, fs, Color("c9d6ff"))
	elif c.slime_type == "gilded":
		draw_string_outline(_font, bpos, "$$", HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0914"))
		draw_string(_font, bpos, "$$", HORIZONTAL_ALIGNMENT_LEFT, s, fs, Color("ffe066"))


func _draw_goblin(b: Board, c: Cell, p: Vector2i, r: Rect2, hovered: bool) -> void:
	var s := _cell
	var angry := c.enemy_awake and (c.enemy_timer <= 2 or (c.goblin_role == "burrower" and c.goblin_raids >= 2))
	var tex := _tex_goblin_raider
	match c.goblin_role:
		"exile": tex = _tex_goblin_exile
		"tamer": tex = _tex_goblin_tamer
		"burrower": tex = _tex_goblin_burrower
		"briber": tex = _tex_goblin_briber
	var bob := absf(sin(_time * (5.6 if c.enemy_awake else 1.6) + float(p.x * 3 + p.y * 7))) * (s * 0.06 if c.enemy_awake else s * 0.02)
	var gr := r.grow(-s * 0.05)
	gr.position.y -= bob
	if hovered:
		draw_rect(r.grow(-1.0), Color("f5c542", 0.8), false, 2.0)
	if c.goblin_role == "tamer" and b.has_living_bond(p):
		draw_arc(r.get_center(), s * 0.44, 0.0, TAU, 24, Color("4be89c", 0.75), 2.0)
	elif c.goblin_role == "burrower" and c.goblin_raids >= 2:
		var pulse := 0.55 + 0.45 * sin(_time * 9.0)
		draw_arc(r.get_center(), s * 0.45, 0.0, TAU, 24, Color("ff5a5a", pulse), 2.5)
	elif c.goblin_role == "briber" and c.enemy_awake:
		draw_arc(r.get_center(), s * 0.43, 0.0, TAU, 24, Color("d580ff", 0.60), 2.0)
	if tex != null:
		var mod := Color(0.82, 0.82, 0.90) if not c.enemy_awake else Color.WHITE
		draw_texture_rect(tex, gr, false, mod)
	_draw_enemy_overlay(c, r, angry)
	if c.stolen_gold > 0:
		var fs := maxi(9, int(s * 0.25))
		var gpos := Vector2(r.position.x + s * 0.06, r.end.y - s * 0.05)
		var gtxt := "%dg" % c.stolen_gold
		draw_string_outline(_font, gpos, gtxt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0914"))
		draw_string(_font, gpos, gtxt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, Color("ffe066"))
	# Escalation / Pilfered Relic / Burrow Escape badge at top-left!
	var b_txt := ""
	var b_col := Color("ffd166")
	if c.goblin_role == "burrower" and c.goblin_raids >= 2:
		b_txt = "ESC!"
		b_col = Color("ff5a5a")
	elif c.stolen_relic != "":
		b_txt = "★"
		b_col = Color("ff80ff")
	elif c.goblin_raids > 0:
		b_txt = "R%d" % c.goblin_raids
		b_col = Color("ffae52")
	if b_txt != "":
		var bfs := maxi(9, int(s * 0.25))
		var bpos := Vector2(r.position.x + s * 0.06, r.position.y + s * 0.28)
		draw_string_outline(_font, bpos, b_txt, HORIZONTAL_ALIGNMENT_LEFT, s, bfs, 4, Color("0d0914"))
		draw_string(_font, bpos, b_txt, HORIZONTAL_ALIGNMENT_LEFT, s, bfs, b_col)


func _draw_enemy_overlay(c: Cell, r: Rect2, angry: bool) -> void:
	var s := _cell
	var pip := maxf(4.0, s * 0.11)
	var gap := pip * 0.45
	var total := c.enemy_max_hp * pip + (c.enemy_max_hp - 1) * gap
	var x0 := r.get_center().x - total * 0.5
	for i in c.enemy_max_hp:
		var pr := Rect2(x0 + i * (pip + gap), r.position.y + s * 0.05, pip, pip)
		draw_rect(pr.grow(1.0), Color("120d1a"))
		draw_rect(pr, Color("fe5f55") if i < c.enemy_hp else Color("3a3344"))
	var fs := maxi(11, int(s * 0.32))
	var txt := str(c.enemy_timer) if c.enemy_awake else "z"
	var pos := Vector2(r.position.x, r.end.y - s * 0.05)
	var tcol := Color("ff5a5a") if angry else (Color("ffd166") if c.enemy_awake else Color("9ec5ff"))
	draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_RIGHT, s - s * 0.08, fs, 5, Color("0d0914"))
	draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_RIGHT, s - s * 0.08, fs, tcol)


func _draw_symbiosis_tethers(b: Board, off: Vector2) -> void:
	var lw := maxf(1.0, _zoom * 0.85)
	for p in b.all_positions():
		var c := b.get_cell(p)
		if c.is_goblin() and c.goblin_role == "tamer" and b.has_living_bond(p):
			var a := _origin + off + (Vector2(p) + Vector2(0.5, 0.5)) * _cell
			var d := _origin + off + (Vector2(c.bond_pos) + Vector2(0.5, 0.5)) * _cell
			var pulse := 0.55 + 0.35 * sin(_time * 4.5)
			draw_line(a, d, Color("2be084", 0.35 * pulse), 5.0 * lw)
			draw_line(a, d, Color("9effcb", 0.85 * pulse), 2.0 * lw)
			var frac := fmod(_time * 0.85, 1.0)
			draw_circle(a.lerp(d, frac), 3.2 * lw, Color("d8ffea", 0.95))


func _draw_preview(b: Board, off: Vector2) -> void:
	if preview == "" or not b.in_bounds(hover) or (run != null and run.state != RunController.State.PLAYING):
		return
	var radius := 1 if preview == "scanner" else 0
	var col := Color("38b6ff") if preview == "scanner" else Color("4fd6d6")
	var tl := Vector2(hover - Vector2i(radius, radius))
	var rect := Rect2(_origin + off + tl * _cell, Vector2.ONE * _cell * (radius * 2 + 1))
	var pulse := 0.16 + 0.08 * sin(_time * 6.0)
	draw_rect(rect, Color(col, pulse))
	draw_rect(rect, col, false, 2.5)


func _draw_rings(off: Vector2) -> void:
	for rg: Dictionary in _rings:
		var prog := float(rg["t"]) / float(rg["life"])
		var max_r := float(rg["max_r_cells"]) * _cell
		var rad := lerpf(_cell * 0.25, max_r, 1.0 - pow(1.0 - prog, 2.0))
		var col: Color = rg["col"]
		col.a = (1.0 - prog) * 0.85
		var center := _origin + off + Vector2(rg["tile"]) * _cell
		draw_arc(center, rad, 0.0, TAU, 28, col, maxf(1.5, 4.0 * (1.0 - prog)))


func _draw_particles(off: Vector2) -> void:
	for pt: Dictionary in _particles:
		var prog := float(pt["t"]) / float(pt["life"])
		var col: Color = pt["col"]
		col.a = clampf(1.0 - prog, 0.0, 1.0)
		var sz := float(pt["size"]) * _zoom * (1.0 - prog * 0.45)
		var pos := _origin + off + Vector2(pt["p"]) * _cell
		draw_rect(Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col)


func _draw_floats(off: Vector2) -> void:
	var fs := int(clampf(_cell * 0.44, 15.0, 26.0))
	var box_w := minf(440.0, maxf(180.0, size.x - 16.0))
	for f: Dictionary in _floats:
		var t: float = float(f["t"])
		var p: Vector2i = f["pos"]
		var center := _origin + off + (Vector2(p) + Vector2(0.5, 0.5)) * _cell
		var x := clampf(center.x - box_w * 0.5, 8.0, maxf(8.0, size.x - box_w - 8.0))
		var pos := Vector2(x, center.y - _cell * 0.30 - t * 42.0 - float(f["stack"]) * fs)
		var col: Color = f["color"]
		col.a = clampf(1.65 - t * 1.35, 0.0, 1.0)
		var text: String = f["text"]
		draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, box_w, fs, 5, Color(0.05, 0.03, 0.08, col.a))
		draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, box_w, fs, col)
