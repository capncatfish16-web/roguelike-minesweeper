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
signal execution_finished

const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 3.0
const ZOOM_STEP: float = 0.25
const PAN_DRAG_THRESHOLD: float = 14.0
const LONG_PRESS_DURATION: float = 0.42
const PAN_MARGIN: float = 16.0
const ECO_IDLE_INTERVAL: float = 1.0 / 12.0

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
var eco_mode: bool = false

var _zoom: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _cell_size := 32.0
var _cell := 32.0
var _origin := Vector2.ZERO
var _board_override: Board = null
var _last_board: Board = null
var _eco_redraw_accum := 0.0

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

# Cinematic Execution Finisher Overlay state (Sekiro x DOOM Eternal x Studio Trigger!)
var _exec_active: bool = false
var _exec_t: float = 0.0
var _exec_duration: float = 2.60
var _exec_boss_name: String = ""
var _exec_shards: Array = []
var _exec_cleave_shook: bool = false
var _exec_overlay: Control = null

var _tex_stones: Array[Texture2D] = []
var _tex_floors: Array[Texture2D] = []
var _tex_mine: Texture2D
var _tex_trap: Texture2D
var _tex_flag: Texture2D
var _tex_flag_cleared: Texture2D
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
var _tex_boss_vaelkor: Texture2D
var _tex_boss_anchor: Texture2D
var _tex_boss_kragmora: Texture2D
var _tex_enemy_shardling: Texture2D
var _tex_boss_sovereign: Texture2D
var _tex_enemy_marshal: Texture2D
var _tex_enemy_mega: Texture2D
var _tex_enemy_mini_mega: Texture2D
var _tex_echo_bren: Texture2D
var _tex_echo_mira: Texture2D
var _tex_echo_veyra: Texture2D
var _tex_traces: Dictionary = {}
var _tex_relics: Dictionary = {}
var _sb_cache: StyleBoxFlat = null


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
	_tex_flag_cleared = _load_tex("flag_cleared.png")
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
	_tex_boss_vaelkor = _load_tex("boss_vaelkor.png")
	_tex_boss_anchor = _load_tex("boss_anchor.png")
	_tex_boss_kragmora = _load_tex("boss_kragmora.png")
	_tex_enemy_shardling = _load_tex("enemy_shardling.png")
	_tex_boss_sovereign = _load_tex("boss_sovereign.png")
	_tex_enemy_marshal = _load_tex("enemy_marshal.png")
	_tex_enemy_mega = _load_tex("enemy_mega.png")
	_tex_enemy_mini_mega = _load_tex("enemy_mini_mega.png")
	_tex_echo_bren = _load_tex("echo_bren.png")
	_tex_echo_mira = _load_tex("echo_mira.png")
	_tex_echo_veyra = _load_tex("echo_veyra.png")
	for f: String in ["company", "search", "ancient", "shadow"]:
		_tex_traces[f] = _load_tex("trace_" + f + ".png")


func _load_tex(filename: String) -> Texture2D:
	var p := "res://assets/sprites/" + filename
	return load(p) if ResourceLoader.exists(p) else null


func _get_relic_tex(relic_id: String) -> Texture2D:
	if relic_id == "":
		return null
	if not _tex_relics.has(relic_id):
		_tex_relics[relic_id] = _load_tex("relic_" + relic_id + ".png")
	return _tex_relics[relic_id]


func set_eco_mode(enabled: bool) -> void:
	eco_mode = enabled
	_eco_redraw_accum = 0.0
	queue_redraw()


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
		"flag_cleared_place":
			_spawn_burst(pos, 8, Color("7fd6ff"), 72.0, 0.36)
			_spawn_ring(pos, Color("7fd6ff"), _cell * 1.1, 0.28)
		"flag_cleared_remove":
			_spawn_burst(pos, 5, Color("a6b8d4"), 55.0, 0.28)
		"chain_break":
			shake(14.0)
			_spawn_ring(pos, Color("c78cff"), _cell * 2.8, 0.55)
			_spawn_burst(pos, 26, Color("e0b3ff"), 170.0, 0.62)
			_spawn_burst(pos, 14, Color("ffd166"), 125.0, 0.48)
		"harmonic_shatter":
			shake(16.0)
			_spawn_ring(pos, Color("ffd166"), _cell * 3.2, 0.58)
			_spawn_burst(pos, 28, Color("ffe066"), 180.0, 0.65)
			_spawn_burst(pos, 16, Color("c78cff"), 140.0, 0.52)
		"boss_spell":
			shake(11.0)
			_spawn_ring(pos, Color("b86eff"), _cell * 3.0, 0.52)
			_spawn_burst(pos, 22, Color("c78cff"), 155.0, 0.56)
		"mega_adapt":
			shake(10.0)
			_spawn_ring(pos, Color("ff9e42"), _cell * 2.2, 0.44)
			_spawn_burst(pos, 18, Color("ffd166"), 140.0, 0.48)
		"mega_leap":
			shake(13.0)
			var from_p: Vector2i = meta.get("from", Vector2i(-1, -1))
			if from_p.x >= 0:
				_spawn_burst(from_p, 16, Color("ff9e42"), 130.0, 0.45)
			_spawn_ring(pos, Color("ff5a5a"), _cell * 2.8, 0.50)
			_spawn_burst(pos, 24, Color("ff9e42"), 165.0, 0.56)
		"boss_execute":
			shake(24.0)
			_spawn_ring(pos, Color("ffd166"), _cell * 4.0, 0.65)
			_spawn_burst(pos, 36, Color("ff4455"), 210.0, 0.72)
			_spawn_burst(pos, 26, Color("ffd166"), 185.0, 0.68)


func play_execution_sequence(boss_name: String) -> void:
	_exec_active = true
	_exec_t = 0.0
	_exec_boss_name = boss_name
	_exec_cleave_shook = false
	_exec_shards.clear()
	for i in 52:
		var ang := randf() * TAU
		var spd := randf_range(220.0, 760.0)
		_exec_shards.append({
			"x": 0.0, "y": 0.0,
			"vx": cos(ang) * spd, "vy": sin(ang) * spd,
			"rot": randf() * TAU, "vrot": randf_range(-10.0, 10.0),
			"sz": randf_range(8.0, 24.0),
			"kind": i % 3, # 0 = gold, 1 = violet crown, 2 = crimson flare
		})
	shake(16.0)
	_ensure_exec_overlay()
	if _exec_overlay != null:
		_exec_overlay.visible = true
		_exec_overlay.queue_redraw()
	queue_redraw()


func _ensure_exec_overlay() -> void:
	if _exec_overlay != null and is_instance_valid(_exec_overlay):
		return
	var host := get_tree().current_scene if is_inside_tree() and get_tree() != null else null
	if host == null:
		return
	_exec_overlay = Control.new()
	_exec_overlay.name = "ExecutionCinematicOverlay"
	_exec_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_exec_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_exec_overlay.visible = false
	_exec_overlay.z_index = 200
	_exec_overlay.draw.connect(_draw_execution_overlay)
	host.add_child(_exec_overlay)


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

	# Cinematic Execution Finisher progression (~2.60s)
	if _exec_active:
		_exec_t += delta
		if _exec_t >= 0.28 and not _exec_cleave_shook:
			_exec_cleave_shook = true
			shake(28.0)
		if _exec_t >= 0.52:
			for sh: Dictionary in _exec_shards:
				sh["x"] = float(sh["x"]) + float(sh["vx"]) * delta
				sh["y"] = float(sh["y"]) + float(sh["vy"]) * delta
				sh["vx"] = float(sh["vx"]) * maxf(0.0, 1.0 - delta * 1.1)
				sh["vy"] = float(sh["vy"]) * maxf(0.0, 1.0 - delta * 1.1) + 210.0 * delta
				sh["rot"] = float(sh["rot"]) + float(sh["vrot"]) * delta
		if _exec_overlay != null and is_instance_valid(_exec_overlay):
			_exec_overlay.queue_redraw()
		if _exec_t >= _exec_duration:
			_exec_active = false
			if _exec_overlay != null and is_instance_valid(_exec_overlay):
				_exec_overlay.visible = false
			execution_finished.emit()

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

	var has_active_fx := (
		_shake > 0.01
		or not _floats.is_empty()
		or not _particles.is_empty()
		or not _rings.is_empty()
		or not _reveal_anim.is_empty()
		or _long_press_active
		or _exec_active
	)
	if not eco_mode or has_active_fx:
		_eco_redraw_accum = 0.0
		queue_redraw()
	else:
		_eco_redraw_accum += delta
		if _eco_redraw_accum >= ECO_IDLE_INTERVAL:
			_eco_redraw_accum = 0.0
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		hover = Vector2i(-1, -1)
		cell_hovered.emit(hover)
		queue_redraw()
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
		# In Flag Mode, tapping unrevealed tiles OR revealed safe clearable tiles toggles flags
		# (unrevealed hazard flag or cleared-tile tactical marker flag!), while tapping bosses,
		# anchors, enemies, or vaults still interacts naturally!
		if c.is_boss() or c.is_boss_anchor() or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_soul_vault():
			_emit_cell_action(p, MOUSE_BUTTON_LEFT)
		elif not c.revealed or c.is_clearable():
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
			queue_redraw()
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

	# Boss zones, telegraphs, shrouds, mirror rings, tethers & boss sprites!
	if b.is_boss_floor():
		_draw_boss_zones(b, off)
		_draw_boss_tethers(b, off)
		_draw_boss_entities(b, off)

	_draw_symbiosis_tethers(b, off)
	_draw_preview(b, off)
	_draw_long_press_arc(b, off)
	_draw_rings(off)
	_draw_particles(off)
	_draw_floats(off)

	# Fallback execution drawing if BoardView is rendered standalone without full-screen overlay host
	if _exec_active and (_exec_overlay == null or not is_instance_valid(_exec_overlay)):
		_draw_execution_canvas(self, size)


func _draw_long_press_arc(b: Board, off: Vector2) -> void:
	if not _long_press_active or _long_press_elapsed <= 0.07:
		return
	if not b.in_bounds(_long_press_cell):
		return
	var c := b.get_cell(_long_press_cell)
	if c.is_boss() or c.is_boss_anchor() or c.is_living_enemy() or c.kind == Cell.Kind.LOCKED or c.is_soul_vault():
		return
	if c.revealed and not c.is_clearable():
		return
	var prog := clampf((_long_press_elapsed - 0.07) / (LONG_PRESS_DURATION - 0.07), 0.0, 1.0)
	var r := _cell_rect(_long_press_cell, off)
	var center := r.get_center()
	var rad := _cell * 0.42
	var width := maxf(2.5, _cell * 0.09)
	var arc_col := Color("7fd6ff") if c.revealed else C_BRASS_HI
	draw_arc(center, rad, 0.0, TAU, 28, Color(arc_col, 0.30), width)
	draw_arc(center, rad, -PI * 0.5, -PI * 0.5 + TAU * prog, 28, arc_col, width)


func _draw_board_frame(b: Board, off: Vector2) -> void:
	var board_size := Vector2(b.width, b.height) * _cell
	var pos := _origin + off
	var pad_outer := 10.0
	var pad_mid := 8.0
	var bevel_col := Color("c78cff") if b.boss_id == "sovereign" else (Color("f5c542") if b.boss_id == "kragmora" else (Color("b86eff") if b.boss_id == "vaelkor" else C_FRAME_BEVEL))
	draw_rect(Rect2(pos - Vector2(8, 6) + Vector2(0, 8), board_size + Vector2(16, 18)), Color(0, 0, 0, 0.48))
	draw_rect(Rect2(pos - Vector2(pad_outer, pad_outer), board_size + Vector2(pad_outer * 2.0, pad_outer * 2.0)), C_FRAME_OUTER)
	draw_rect(Rect2(pos - Vector2(pad_mid, pad_mid), board_size + Vector2(pad_mid * 2.0, pad_mid * 2.0)), C_FRAME_MID)
	draw_rect(Rect2(pos - Vector2(pad_mid, pad_mid), board_size + Vector2(pad_mid * 2.0, pad_mid * 2.0)), bevel_col, false, 2.0)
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

	# Boss tiles: draw obsidian floor beneath; full boss artwork renders in _draw_boss_entities()
	if c.is_boss():
		_draw_floor_tile(r, variant)
		draw_rect(r.grow(-1.0), Color("160926", 0.52))
		return

	# Vaelkor Dwarven Anchor Pylon
	if c.is_boss_anchor():
		_draw_floor_tile(r, variant)
		_draw_boss_anchor(r, hovered)
		return

	# Sovereign Violet Soul-Vault (sealed relic / flag cache!)
	if c.is_soul_vault():
		_draw_floor_tile(r, variant)
		_draw_soul_vault(c, r, hovered)
		return

	# Special Boss-Floor Enemies (Shardling, Eclipse Marshal, M.E.G.A., Corrupted Vanguard Echoes)
	if c.is_special_enemy():
		_draw_floor_tile(r, variant)
		_draw_special_enemy(b, c, p, r, hovered)
		return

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
		if hovered and (c.adjacent > 0 or c.trace_id != "" or c.cleared_flagged):
			draw_rect(pop_rect.grow(-1.5), Color(1, 1, 1, 0.09))

	if c.is_danger():
		var tex := _tex_trap if c.kind == Cell.Kind.TRAP else _tex_mine
		if tex != null:
			draw_texture_rect(tex, pop_rect.grow(-s * 0.06), false)
	else:
		if c.trace_id != "" and Lore.TRACES.has(c.trace_id):
			_draw_trace_pip(c.trace_id, pop_rect, c.adjacent > 0)
		var disp := b.displayed_adjacent(p)
		var dkind := String(disp.get("kind", ""))
		var dtext := String(disp.get("text", ""))
		var has_glyph := false
		if dkind == "spore":
			_draw_spore_mask(pop_rect)
			has_glyph = true
		elif dkind == "shroud":
			_draw_shroud_glyph(pop_rect)
			has_glyph = true
		elif dkind == "mirage":
			_draw_mirage_number(dtext, pop_rect)
			has_glyph = true
		elif dkind == "parity":
			_draw_parity_badge(dtext, pop_rect)
			has_glyph = true
		elif c.adjacent > 0:
			_draw_number(c.adjacent, pop_rect)
			has_glyph = true

		# Cleared-Tile Tactical Marker Flag (crisp silver-cyan flag!)
		if c.cleared_flagged:
			_draw_cleared_flag(pop_rect, has_glyph)


func _draw_cleared_flag(r: Rect2, has_glyph: bool) -> void:
	draw_rect(r.grow(-1.5), Color("7fd6ff", 0.22))
	draw_rect(r.grow(-1.5), Color("7fd6ff", 0.78), false, 1.5)
	if has_glyph:
		var sz := r.size.x * 0.48
		var fr := Rect2(Vector2(r.end.x - sz - 1.5, r.position.y + 1.5), Vector2(sz, sz))
		if _tex_flag_cleared != null:
			draw_texture_rect(_tex_flag_cleared, fr, false)
		else:
			draw_circle(fr.get_center(), sz * 0.35, Color("7fd6ff"))
	else:
		var fr := r.grow(-r.size.x * 0.10)
		if _tex_flag_cleared != null:
			draw_texture_rect(_tex_flag_cleared, fr, false)
		else:
			draw_circle(fr.get_center(), r.size.x * 0.26, Color("7fd6ff"))


func _draw_rounded_rect(r: Rect2, bg: Color, border: Color, border_w: float = 1.0, radius: int = 3) -> void:
	if r.size.x <= 0.5 or r.size.y <= 0.5:
		return
	if _sb_cache == null:
		_sb_cache = StyleBoxFlat.new()
		_sb_cache.anti_aliasing = true
	_sb_cache.bg_color = bg
	_sb_cache.border_color = border
	var bw := int(round(border_w)) if (border_w > 0.0 and border.a > 0.001) else 0
	_sb_cache.set_border_width_all(bw)
	_sb_cache.set_corner_radius_all(radius)
	draw_style_box(_sb_cache, r)


func _draw_corner_brackets(r: Rect2, col: Color, arm: float, width: float) -> void:
	var a := minf(arm, minf(r.size.x, r.size.y) * 0.35)
	if a <= 1.0:
		return
	var tl := r.position
	var tr := Vector2(r.end.x, r.position.y)
	var bl := Vector2(r.position.x, r.end.y)
	var br := r.end
	draw_polyline(PackedVector2Array([tl + Vector2(0.0, a), tl, tl + Vector2(a, 0.0)]), col, width, true)
	draw_polyline(PackedVector2Array([tr + Vector2(-a, 0.0), tr, tr + Vector2(0.0, a)]), col, width, true)
	draw_polyline(PackedVector2Array([bl + Vector2(0.0, -a), bl, bl + Vector2(a, 0.0)]), col, width, true)
	draw_polyline(PackedVector2Array([br + Vector2(-a, 0.0), br, br + Vector2(0.0, -a)]), col, width, true)


func _draw_dashed_rect(r: Rect2, col: Color, dash_len: float = 5.0, gap_len: float = 3.5, width: float = 1.6) -> void:
	var step := maxf(2.0, dash_len + gap_len)
	var x := r.position.x
	while x < r.end.x:
		var x2 := minf(x + dash_len, r.end.x)
		draw_line(Vector2(x, r.position.y), Vector2(x2, r.position.y), col, width)
		draw_line(Vector2(x, r.end.y), Vector2(x2, r.end.y), col, width)
		x += step
	var y := r.position.y
	while y < r.end.y:
		var y2 := minf(y + dash_len, r.end.y)
		draw_line(Vector2(r.position.x, y), Vector2(r.position.x, y2), col, width)
		draw_line(Vector2(r.end.x, y), Vector2(r.end.x, y2), col, width)
		y += step


func _draw_shroud_glyph(r: Rect2) -> void:
	# Subtle base dimming; crisp pale-violet '?' floats above the atmospheric fog veil in _draw_boss_zones()!
	draw_rect(r.grow(-1.0), Color(0.10, 0.03, 0.18, 0.22))


func _draw_shroud_question_mark(r: Rect2) -> void:
	var pulse := 0.78 + 0.22 * sin(_time * 3.6 + r.position.x * 0.03)
	var fs := clampi(int(r.size.y * 0.56), 9, 24)
	var baseline := r.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	var pos := Vector2(r.position.x, baseline)
	draw_string_outline(_font, pos, "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 4, Color(0.08, 0.02, 0.16, 0.85))
	draw_string(_font, pos, "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(0.86, 0.74, 1.0, 0.86 * pulse))


func _draw_mirage_number(txt: String, r: Rect2) -> void:
	var pulse := 0.86 + 0.14 * sin(_time * 4.8)
	draw_rect(r.grow(-1.0), Color(0.32, 0.65, 1.0, 0.08 * pulse))
	var fs := int(r.size.y * 0.62)
	var baseline := r.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	var pos := Vector2(r.position.x, baseline)
	var col := Color("7fd6ff").lerp(Color("b6b8ff"), 0.22 + 0.18 * sin(_time * 3.8))
	draw_string_outline(_font, pos + Vector2(0, 1.2), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 5, Color("09061c"))
	draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)
	# Subtle icy cyan '+' indicator in top-right corner so +1 shift is immediately readable!
	var arm := clampf(r.size.x * 0.085, 1.9, 3.2)
	var pc := Vector2(r.end.x - arm - 2.4, r.position.y + arm + 2.4)
	draw_circle(pc, arm + 1.1, Color("09061c", 0.62))
	var plus_col := Color("a8e8ff", 0.92 * pulse)
	draw_line(pc + Vector2(-arm, 0.0), pc + Vector2(arm, 0.0), plus_col, 1.3)
	draw_line(pc + Vector2(0.0, -arm), pc + Vector2(0.0, arm), plus_col, 1.3)


func _draw_parity_badge(txt: String, r: Rect2) -> void:
	var short_txt := "ODD" if txt == "ODD" else "EVN"
	var col := Color("ff77c8") if short_txt == "ODD" else Color("ffd166")
	var inset := minf(4.0, r.size.x * 0.19)
	var pill := r.grow(-inset)
	_draw_rounded_rect(pill, Color(col.r, col.g, col.b, 0.16), Color(col.r, col.g, col.b, 0.55), 1.0, 4)
	var fs := clampi(int(r.size.y * 0.28), 7, 11)
	var baseline := r.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	draw_string_outline(_font, Vector2(r.position.x, baseline), short_txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, 3, Color("0d0518"))
	draw_string(_font, Vector2(r.position.x, baseline), short_txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)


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


# --- Boss Entities, Anchors, Soul-Vaults, Zones & Special Enemies ------------

func _draw_boss_anchor(r: Rect2, hovered: bool) -> void:
	var s := _cell
	var pulse := 0.62 + 0.38 * sin(_time * 4.2)
	draw_circle(r.get_center(), s * 0.44, Color("a84cff", 0.18 * pulse))
	draw_arc(r.get_center(), s * 0.44, 0.0, TAU, 24, Color("d8a6ff", 0.85 * pulse), 2.0)
	if hovered:
		draw_rect(r.grow(-1.0), Color("f5c542", 0.9), false, 2.0)
	var inset := r.grow(-s * 0.05)
	if _tex_boss_anchor != null:
		draw_texture_rect(_tex_boss_anchor, inset, false)
	else:
		draw_rect(r.grow(-s * 0.18), Color("c78cff"))


func _draw_soul_vault(c: Cell, r: Rect2, hovered: bool) -> void:
	var s := _cell
	var pulse := 0.65 + 0.35 * sin(_time * 4.8)
	draw_rect(r.grow(-1.5), Color("2b0d4a", 0.78))
	# Inner silhouette of sealed Relic or Flag!
	var inner := r.grow(-s * 0.18)
	if c.vault_relic_id != "":
		var rtex := _get_relic_tex(c.vault_relic_id)
		if rtex != null:
			draw_texture_rect(rtex, inner, false, Color(0.88, 0.72, 1.0, 0.90))
	elif _tex_flag != null:
		draw_texture_rect(_tex_flag, inner, false, Color(0.95, 0.78, 1.0, 0.88))

	# Glowing Violet Containment Cage Bars!
	var bar_col := Color("d580ff", 0.85 * pulse)
	for i in 3:
		var bx := r.position.x + s * (0.24 + float(i) * 0.26)
		draw_line(Vector2(bx, r.position.y + 3.0), Vector2(bx, r.end.y - 3.0), bar_col, maxf(1.5, s * 0.055))
	draw_rect(r.grow(-1.5), Color("f5c542") if hovered else Color("c78cff", 0.92), false, 2.2)

	# Bottom-right payload badge (REL for relic, +F for flags)
	var fs := maxi(9, int(s * 0.24))
	var badge := "REL" if c.vault_relic_id != "" else "+%dF" % maxi(1, c.vault_flags)
	var bpos := Vector2(r.position.x, r.end.y - s * 0.06)
	draw_string_outline(_font, bpos, badge, HORIZONTAL_ALIGNMENT_RIGHT, s - s * 0.08, fs, 4, Color("0d051a"))
	draw_string(_font, bpos, badge, HORIZONTAL_ALIGNMENT_RIGHT, s - s * 0.08, fs, Color("ffd166"))


func _draw_special_enemy(_b: Board, c: Cell, p: Vector2i, r: Rect2, hovered: bool) -> void:
	var s := _cell
	var angry := c.enemy_awake and c.enemy_timer <= 2 and not c.enemy_locked
	var tex: Texture2D = null
	var accent := Color("ffd166")
	match c.enemy_kind:
		"shardling":
			tex = _tex_enemy_shardling
			accent = Color("7fd6ff") if c.enemy_locked else Color("ffd166")
		"eclipse_marshal":
			tex = _tex_enemy_marshal
			accent = Color("b86eff")
		"mega":
			tex = _tex_enemy_mega
			accent = Color("ff4477") if c.mega_overdrive else Color("ff9e42")
		"mini_mega":
			tex = _tex_enemy_mini_mega if _tex_enemy_mini_mega != null else _tex_enemy_mega
			accent = Color("ff4477") if c.mega_overdrive else Color("f0a04b")
		"echo_bren":
			tex = _tex_echo_bren
			accent = Color("c78cff")
		"echo_mira":
			tex = _tex_echo_mira
			accent = Color("c78cff")
		"echo_veyra":
			tex = _tex_echo_veyra
			accent = Color("c78cff")

	# Aura rings per entity type!
	if c.enemy_kind == "mega":
		var pulse := 0.55 + 0.45 * sin(_time * (8.5 if c.mega_overdrive else 4.2))
		var aura_col := Color("ff2e63", 0.90 * pulse) if c.mega_overdrive else Color("ff9e42", 0.65 * pulse)
		draw_circle(r.get_center(), s * 0.46, Color(aura_col.r, aura_col.g, aura_col.b, 0.22 * pulse))
		draw_arc(r.get_center(), s * 0.46, 0.0, TAU, 26, aura_col, 2.8 if c.mega_overdrive else 2.2)
	elif c.enemy_kind == "mini_mega":
		var pulse := 0.58 + 0.42 * sin(_time * (7.0 if c.mega_overdrive else 3.6))
		var aura_col := Color("ff2e63", 0.85 * pulse) if c.mega_overdrive else Color("f0a04b", 0.60 * pulse)
		draw_circle(r.get_center(), s * 0.43, Color(aura_col.r, aura_col.g, aura_col.b, 0.18 * pulse))
		draw_arc(r.get_center(), s * 0.43, 0.0, TAU, 24, aura_col, 2.0)
	elif c.enemy_kind == "eclipse_marshal":
		var pulse := 0.60 + 0.40 * sin(_time * 5.0)
		draw_circle(r.get_center(), s * 0.45, Color("8a3ffc", 0.20 * pulse))
		draw_arc(r.get_center(), s * 0.45, 0.0, TAU, 24, Color("c78cff", 0.85 * pulse), 2.2)
	elif c.enemy_kind.begins_with("echo_"):
		var pulse := 0.55 + 0.45 * sin(_time * 3.8 + float(p.x + p.y))
		draw_circle(r.get_center(), s * 0.44, Color("a855f7", 0.22 * pulse))
		draw_arc(r.get_center(), s * 0.44, 0.0, TAU, 24, Color("d8b4fe", 0.75 * pulse), 2.0)
		# Subtle non-spoiler corner shimmer hint!
		var shimmer := 0.45 + 0.55 * sin(_time * 5.5)
		var inset_c := s * 0.14
		for cp: Vector2 in [
			r.position + Vector2(inset_c, inset_c),
			Vector2(r.end.x - inset_c, r.position.y + inset_c),
			Vector2(r.position.x + inset_c, r.end.y - inset_c),
			r.end - Vector2(inset_c, inset_c),
		]:
			draw_circle(cp, maxf(1.8, s * 0.055), Color("ffe680", 0.75 * shimmer))
	elif c.enemy_kind == "shardling" and not c.enemy_locked and angry:
		draw_arc(r.get_center(), s * 0.44, 0.0, TAU, 24, Color("ff4444", 0.85), 2.2)

	if hovered:
		draw_rect(r.grow(-1.0), accent, false, 2.2)

	# Draw sprite with bob / lock dim
	var bob := 0.0 if c.enemy_locked else absf(sin(_time * (6.2 if angry else 3.2) + float(p.x * 3 + p.y * 5))) * s * 0.05
	var sr := r.grow(-s * 0.04)
	sr.position.y -= bob
	if tex != null:
		var mod := Color(0.62, 0.78, 0.92, 0.85) if c.enemy_locked else Color.WHITE
		draw_texture_rect(tex, sr, false, mod)
	else:
		draw_rect(r.grow(-s * 0.16), accent)

	# HP pips + timer (or LOCKED ice chains for shut-down Shardlings!)
	if c.enemy_kind == "shardling" and c.enemy_locked:
		var ice := Color("7fd6ff", 0.92)
		var ice_hi := Color("e6f8ff", 0.95)
		draw_rect(r.grow(-2.0), Color("163854", 0.35))
		draw_rect(r.grow(-2.0), ice, false, 2.0)
		draw_line(r.position + Vector2(3, 3), r.end - Vector2(3, 3), ice, 2.4)
		draw_line(Vector2(r.end.x - 3, r.position.y + 3), Vector2(r.position.x + 3, r.end.y - 3), ice, 2.4)
		draw_circle(r.get_center(), maxf(3.0, s * 0.10), ice_hi)
		var lfs := maxi(8, int(s * 0.22))
		var lpos := Vector2(r.position.x, r.end.y - s * 0.07)
		draw_string_outline(_font, lpos, "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, s, lfs, 4, Color("071524"))
		draw_string(_font, lpos, "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, s, lfs, ice_hi)
		return

	# Standard enemy HP + timer overlay
	_draw_enemy_overlay(c, r, angry)

	# M.E.G.A. & Proto-M.E.G.A. special HUD badges: heavy DMG badge + Armor Shield pips!
	if c.enemy_kind == "mega":
		var dmg_txt := "%dDMG" % c.enemy_damage
		var fs := maxi(8, int(s * 0.22))
		var dpos := Vector2(r.position.x + s * 0.04, r.end.y - s * 0.05)
		draw_string_outline(_font, dpos, dmg_txt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0514"))
		draw_string(_font, dpos, dmg_txt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, Color("ff5a7a") if c.mega_overdrive else Color("ffb84d"))
		if c.mega_armor > 0:
			var atxt := "SH%d" % c.mega_armor
			var apos := Vector2(r.position.x + s * 0.04, r.position.y + s * 0.34)
			draw_string_outline(_font, apos, atxt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0514"))
			draw_string(_font, apos, atxt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, Color("9ec5ff"))
	elif c.enemy_kind == "mini_mega":
		var fs := maxi(8, int(s * 0.22))
		var dpos := Vector2(r.position.x + s * 0.04, r.end.y - s * 0.05)
		var btxt := "SH%d" % c.mega_armor if c.mega_armor > 0 else "%dDMG" % maxi(1, c.enemy_damage)
		var bcol := Color("9ec5ff") if c.mega_armor > 0 else (Color("ff5a7a") if c.mega_overdrive else Color("ffb84d"))
		draw_string_outline(_font, dpos, btxt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0514"))
		draw_string(_font, dpos, btxt, HORIZONTAL_ALIGNMENT_LEFT, s, fs, bcol)
	elif c.enemy_kind == "shardling":
		var fs := maxi(8, int(s * 0.22))
		var dpos := Vector2(r.position.x + s * 0.05, r.end.y - s * 0.05)
		draw_string_outline(_font, dpos, "4t!", HORIZONTAL_ALIGNMENT_LEFT, s, fs, 4, Color("0d0514"))
		draw_string(_font, dpos, "4t!", HORIZONTAL_ALIGNMENT_LEFT, s, fs, Color("ff6b6b"))


func _draw_boss_zones(b: Board, off: Vector2) -> void:
	var board_rect := Rect2(_origin + off, Vector2(b.width, b.height) * _cell)

	# 1. Vaelkor 3-Lane Amethyst Breath Telegraph!
	if b.boss_id == "vaelkor" and not b.breath_lanes.is_empty():
		var urgent := b.breath_timer <= 2
		var pulse := 0.55 + 0.45 * sin(_time * (11.0 if urgent else 4.5))
		var fill_a := (0.28 if urgent else 0.14) * pulse
		var border_col := Color("ff55e0", 0.92 * pulse) if urgent else Color("b86eff", 0.72 * pulse)
		for lane: int in b.breath_lanes:
			var lr: Rect2
			if b.breath_axis == "row":
				if lane < 0 or lane >= b.height:
					continue
				lr = Rect2(_origin + off + Vector2(0.0, float(lane) * _cell), Vector2(float(b.width) * _cell, _cell))
			else:
				if lane < 0 or lane >= b.width:
					continue
				lr = Rect2(_origin + off + Vector2(float(lane) * _cell, 0.0), Vector2(_cell, float(b.height) * _cell))
			draw_rect(lr, Color("a84cff", fill_a))
			draw_rect(lr, border_col, false, 2.0 if urgent else 1.4)
			# Directional arrowheads along the telegraphed corridor
			var arrow_step := maxi(2, int(floor(float(b.width if b.breath_axis == "row" else b.height) / 4.0)))
			var count := b.width if b.breath_axis == "row" else b.height
			for idx in range(0, count, arrow_step):
				var ap := Vector2i(idx, lane) if b.breath_axis == "row" else Vector2i(lane, idx)
				if b.get_cell(ap).is_boss():
					continue
				var cr := _cell_rect(ap, off).get_center()
				var d := _cell * 0.22
				if b.breath_axis == "row":
					var dir := -1.0 if idx < b.boss_origin.x else 1.0
					draw_polyline(PackedVector2Array([
						cr + Vector2(-d * dir, -d * 0.75),
						cr + Vector2(d * 0.8 * dir, 0.0),
						cr + Vector2(-d * dir, d * 0.75),
					]), border_col, 2.2)
				else:
					var dir := -1.0 if idx < b.boss_origin.y else 1.0
					draw_polyline(PackedVector2Array([
						cr + Vector2(-d * 0.75, -d * dir),
						cr + Vector2(0.0, d * 0.8 * dir),
						cr + Vector2(d * 0.75, -d * dir),
					]), border_col, 2.2)

	# 2. Kragmora 5x5 Harmonic Crystal Zone!
	if b.boss_id == "kragmora" and b.harmonic_zone.size.x > 0:
		var hz := b.harmonic_zone
		var hr := Rect2(
			_origin + off + Vector2(hz.position) * _cell,
			Vector2(hz.size) * _cell
		)
		var pulse := 0.65 + 0.35 * sin(_time * 4.0)
		var amber := Color("f5c542", 0.90 * pulse)
		var violet := Color("c78cff", 0.72 * pulse)
		_draw_rounded_rect(hr.grow(-0.5), Color("f5c542", 0.08 * pulse), Color(0, 0, 0, 0), 0.0, 4)
		_draw_rounded_rect(hr.grow(1.2), Color(0, 0, 0, 0), violet, 1.5, 5)
		_draw_rounded_rect(hr.grow(-0.8), Color(0, 0, 0, 0), amber, 2.2, 4)
		_draw_corner_brackets(hr.grow(-0.8), Color("fff3c4", 0.92 * pulse), maxf(6.0, _cell * 0.25), 2.0)
		# Live Flag Counter Badge cleanly clamped INSIDE top-left corner of 5x5 Zone!
		var planted := 0
		for y in range(hz.position.y, hz.end.y):
			for x in range(hz.position.x, hz.end.x):
				var qp := Vector2i(x, y)
				if b.in_bounds(qp):
					var qc := b.get_cell(qp)
					if not qc.revealed and qc.flagged:
						planted += 1
		var badge_txt := "ZONE %d/3" % mini(planted, 3)
		_draw_zone_pill(hr, badge_txt, Color(0.14, 0.08, 0.22, 0.72), amber, Color("ffe89a"), board_rect, true)

	# 3. Sovereign Eclipse Shrouds (sleek atmospheric dark-violet mist veil + animated curves + crisp '?' + compact MIST pill)!
	for sh: Dictionary in b.boss_shrouds:
		var rect: Rect2i = sh["rect"]
		var turns_left := int(sh.get("turns", 1))
		var sr := Rect2(_origin + off + Vector2(rect.position) * _cell, Vector2(rect.size) * _cell)
		var pulse := 0.78 + 0.22 * sin(_time * 3.2)
		# Multi-layered atmospheric fog veil
		_draw_rounded_rect(sr.grow(-0.5), Color(0.10, 0.03, 0.18, 0.56), Color(0, 0, 0, 0), 0.0, 5)
		var inner_pad := clampf(_cell * 0.20, 3.0, 7.0)
		if sr.size.x > inner_pad * 2.5 and sr.size.y > inner_pad * 2.5:
			_draw_rounded_rect(sr.grow(-inner_pad), Color(0.06, 0.015, 0.13, 0.26), Color(0, 0, 0, 0), 0.0, 6)
		# 3 gentle animated translucent purple mist ribbons clipped strictly inside sr
		var mist_pad_x := 3.0
		var mist_pad_y := 4.0
		if sr.size.x > mist_pad_x * 2.0 + 4.0 and sr.size.y > mist_pad_y * 2.0 + 4.0:
			var segs := 14
			for band in 3:
				var pts := PackedVector2Array()
				var y_base := sr.position.y + sr.size.y * (0.26 + float(band) * 0.24)
				var amp := minf(sr.size.y * 0.08, 4.2)
				var phase := _time * (0.80 + float(band) * 0.25) + float(band) * 2.1 + float(rect.position.x) * 0.6
				for i in segs + 1:
					var u := float(i) / float(segs)
					var mx := lerpf(sr.position.x + mist_pad_x, sr.end.x - mist_pad_x, u)
					var env := sin(u * PI)
					var my := clampf(y_base + sin(u * TAU * 1.4 + phase) * amp * env, sr.position.y + mist_pad_y, sr.end.y - mist_pad_y)
					pts.append(Vector2(mx, my))
				var mist_w := clampf(_cell * 0.20, 2.8, 6.5)
				draw_polyline(pts, Color(0.54, 0.28, 0.88, 0.18 * pulse), mist_w, true)
				draw_polyline(pts, Color(0.80, 0.62, 1.0, 0.14 * pulse), mist_w * 0.42, true)
		# Soft outer glow + glowing violet dashed border
		_draw_rounded_rect(sr.grow(-0.6), Color(0, 0, 0, 0), Color(0.62, 0.34, 0.96, 0.28 * pulse), 2.0, 5)
		_draw_dashed_rect(sr.grow(-1.0), Color(0.76, 0.52, 1.0, 0.78 * pulse), 5.0, 3.5, 1.5)
		# Crisp translucent pale-violet '?' on veiled revealed tiles!
		for sy in range(rect.position.y, rect.end.y):
			for sx in range(rect.position.x, rect.end.x):
				var sp := Vector2i(sx, sy)
				if not b.in_bounds(sp):
					continue
				var sc := b.get_cell(sp)
				if sc.revealed and sc.is_clearable() and not b.is_tile_spored(sp):
					_draw_shroud_question_mark(_cell_rect(sp, off))
		# Compact inside-corner pill strictly inside board!
		_draw_zone_pill(sr, "MIST %dt" % turns_left, Color(0.08, 0.03, 0.16, 0.70), Color(0.72, 0.48, 0.98, 0.85), Color("e6d0ff"), board_rect, true)

	# 4. Sovereign Twin Mirror Rings (Umbral Mirage & Fractured Parity — clean crystalline glow + inside-corner pill)!
	for m: Dictionary in b.boss_mirrors:
		if bool(m.get("shattered", false)):
			continue
		var rect: Rect2i = m["rect"]
		var mkind := String(m.get("kind", "mirage"))
		var mr := Rect2(_origin + off + Vector2(rect.position) * _cell, Vector2(rect.size) * _cell)
		var pulse := 0.76 + 0.24 * sin(_time * 4.2)
		var arm := clampf(_cell * 0.28, 5.5, 11.0)
		if mkind == "mirage":
			var bcol := Color("5cd4ff").lerp(Color("b68cff"), 0.35 + 0.25 * sin(_time * 3.2))
			_draw_rounded_rect(mr.grow(-0.5), Color(0.32, 0.65, 1.0, 0.09), Color(0, 0, 0, 0), 0.0, 4)
			_draw_rounded_rect(mr.grow(-1.0), Color(0, 0, 0, 0), Color(bcol.r, bcol.g, bcol.b, 0.82 * pulse), 1.8, 4)
			_draw_corner_brackets(mr.grow(-1.0), Color("b8f0ff", 0.94 * pulse), arm, 2.0)
			_draw_zone_pill(mr, "+1 MIRAGE", Color(0.05, 0.10, 0.20, 0.72), Color(bcol.r, bcol.g, bcol.b, 0.85), Color("a8ecff"), board_rect, true)
		else:
			var bcol := Color("ff77c8").lerp(Color("ffd166"), 0.45 + 0.30 * sin(_time * 3.2))
			_draw_rounded_rect(mr.grow(-0.5), Color(0.95, 0.52, 0.25, 0.08), Color(0, 0, 0, 0), 0.0, 4)
			_draw_rounded_rect(mr.grow(-1.0), Color(0, 0, 0, 0), Color(bcol.r, bcol.g, bcol.b, 0.82 * pulse), 1.8, 4)
			_draw_corner_brackets(mr.grow(-1.0), Color("ffe399", 0.94 * pulse), arm, 2.0)
			_draw_zone_pill(mr, "ODD/EVN", Color(0.16, 0.05, 0.18, 0.72), Color(bcol.r, bcol.g, bcol.b, 0.85), Color("ffe09e"), board_rect, true)


func _draw_zone_pill(zone_rect: Rect2, label: String, bg: Color, border: Color, text_col: Color, board_rect: Rect2 = Rect2(), inside_corner: bool = true) -> void:
	var fs := 9 if inside_corner else maxi(10, int(clampf(_cell * 0.30, 10.0, 14.0)))
	var pad_x := 8.0 if inside_corner else 14.0
	var tw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + pad_x
	var th := 13.0 if inside_corner else (float(fs) + 8.0)
	var px := (zone_rect.position.x + 2.0) if inside_corner else (zone_rect.get_center().x - tw * 0.5)
	var py := (zone_rect.position.y + 2.0) if inside_corner else (zone_rect.position.y - th * 0.55)
	if board_rect.size.x > 0.0 and board_rect.size.y > 0.0:
		px = clampf(px, board_rect.position.x + 2.0, maxf(board_rect.position.x + 2.0, board_rect.end.x - tw - 2.0))
		py = clampf(py, board_rect.position.y + 2.0, maxf(board_rect.position.y + 2.0, board_rect.end.y - th - 2.0))
	var pr := Rect2(px, py, tw, th)
	_draw_rounded_rect(pr, bg, border, 1.0 if inside_corner else 1.6, 3 if inside_corner else 4)
	var baseline := pr.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	draw_string(_font, Vector2(pr.position.x, baseline), label, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fs, text_col)


func _draw_boss_tethers(b: Board, off: Vector2) -> void:
	var lw := maxf(1.2, _zoom * 0.95)
	# Vaelkor violet tether chains to every living Anchor Pylon!
	if b.boss_id == "vaelkor" and b.boss_origin.x >= 0:
		var center := _origin + off + (Vector2(b.boss_origin) + Vector2(1.0, 1.0)) * _cell
		var pulse := 0.60 + 0.40 * sin(_time * 5.2)
		for ap: Vector2i in b.boss_anchors():
			var target := _origin + off + (Vector2(ap) + Vector2(0.5, 0.5)) * _cell
			draw_line(center, target, Color("9b4dff", 0.38 * pulse), 7.0 * lw)
			draw_line(center, target, Color("e6c2ff", 0.92 * pulse), 2.4 * lw)
			for seg in 3:
				var frac := fmod(_time * 0.65 + float(seg) * 0.333, 1.0)
				draw_circle(target.lerp(center, frac), 3.6 * lw, Color("fff0ff", 0.95))

	# Eclipse Marshal sinister wave-link glow to wave-spawned minions!
	if b.boss_id == "sovereign":
		var marshal_pos := Vector2i(-1, -1)
		for p in b.living_enemies():
			if b.get_cell(p).enemy_kind == "eclipse_marshal":
				marshal_pos = p
				break
		if marshal_pos.x >= 0:
			var m_pt := _origin + off + (Vector2(marshal_pos) + Vector2(0.5, 0.5)) * _cell
			var pulse := 0.50 + 0.35 * sin(_time * 4.4)
			for p in b.living_enemies():
				if p == marshal_pos:
					continue
				if b.get_cell(p).wave_spawned:
					var t_pt := _origin + off + (Vector2(p) + Vector2(0.5, 0.5)) * _cell
					draw_line(m_pt, t_pt, Color("9b5de5", 0.32 * pulse), 3.5 * lw)
					draw_line(m_pt, t_pt, Color("d8b4fe", 0.72 * pulse), 1.4 * lw)


func _draw_boss_entities(b: Board, off: Vector2) -> void:
	if b.boss_origin.x < 0 or b.boss_hp <= 0:
		return
	var s := _cell
	match b.boss_id:
		"vaelkor":
			var br := Rect2(_origin + off + Vector2(b.boss_origin) * s, Vector2(s * 2.0, s * 2.0))
			var hovered := b.boss_cells.has(hover) and (run == null or run.state == RunController.State.PLAYING)
			var pulse := 0.65 + 0.35 * sin(_time * 4.4)
			if b.boss_shields > 0:
				draw_circle(br.get_center(), s * 1.12, Color("a84cff", 0.16 * pulse))
				draw_arc(br.get_center(), s * 1.08, 0.0, TAU, 36, Color("d599ff", 0.88 * pulse), 3.0)
			if hovered:
				draw_rect(br.grow(-1.0), Color("f5c542"), false, 2.5)
			var bob := sin(_time * 2.6) * s * 0.04
			var sr := br.grow(-s * 0.05)
			sr.position.y += bob
			if _tex_boss_vaelkor != null:
				draw_texture_rect(_tex_boss_vaelkor, sr, false)
			else:
				draw_rect(sr, Color("8a3ffc"))
			_draw_boss_bar_and_badges(br, b.boss_hp, b.boss_max_hp, "SH×%d" % b.boss_shields if b.boss_shields > 0 else "OPEN!", Color("d8a6ff") if b.boss_shields > 0 else Color("ffd166"), "B:%dt" % b.breath_timer, b.breath_timer <= 2)

		"kragmora":
			var br := _cell_rect(b.boss_origin, off)
			var hovered := hover == b.boss_origin and (run == null or run.state == RunController.State.PLAYING)
			var pulse := 0.65 + 0.35 * sin(_time * 5.2)
			# Armored metallic sheen & unstoppable clockwork ring!
			draw_circle(br.get_center(), s * 0.62, Color("f5c542", 0.16 * pulse))
			draw_arc(br.get_center(), s * 0.60, 0.0, TAU, 30, Color("ff5a5a" if b.boss_timer <= 2 else "f5c542", 0.90), 2.8)
			if hovered:
				draw_rect(br.grow(-1.0), Color("ffd166"), false, 2.4)
			var sr := br.grow(s * 0.10)
			if _tex_boss_kragmora != null:
				draw_texture_rect(_tex_boss_kragmora, sr, false)
			else:
				draw_rect(br.grow(-2.0), Color("d9a441"))
			_draw_boss_bar_and_badges(br, b.boss_hp, b.boss_max_hp, "", Color("ffd166"), "%dt" % b.boss_timer, b.boss_timer <= 2)

		"sovereign":
			var br := _cell_rect(b.boss_origin, off)
			var hovered := hover == b.boss_origin and (run == null or run.state == RunController.State.PLAYING)
			var pulse := 0.55 + 0.45 * sin(_time * (10.0 if b.boss_executable else 3.8))
			var sr := br.grow(s * 0.14)
			sr.position.y += sin(_time * 2.8) * s * 0.05
			if b.boss_executable:
				# BLAZING CRIMSON-GOLD EXECUTION TARGET RETICLE!
				var c := br.get_center()
				var rad := s * (0.85 + 0.12 * pulse)
				draw_circle(c, rad * 1.05, Color("ff2e4c", 0.24 * pulse))
				draw_arc(c, rad, 0.0, TAU, 36, Color("ffd166", 0.95), 3.4)
				draw_arc(c, rad * 0.70, _time * 2.8, _time * 2.8 + PI * 1.4, 24, Color("ff3855", 0.95), 2.8)
				for k in 4:
					var ang := float(k) * (PI * 0.5) + _time * 1.2
					var p1 := c + Vector2(cos(ang), sin(ang)) * (rad * 0.55)
					var p2 := c + Vector2(cos(ang), sin(ang)) * (rad * 1.28)
					draw_line(p1, p2, Color("fff0a6", 0.95), 2.6)
				if _tex_boss_sovereign != null:
					draw_texture_rect(_tex_boss_sovereign, sr, false, Color(1.25, 0.92, 0.92, 1.0))
				else:
					draw_rect(br, Color("ff3855"))
				var board_rect := Rect2(_origin + off, Vector2(b.width, b.height) * s)
				_draw_zone_pill(Rect2(br.position - Vector2(s * 0.8, s * 0.55), Vector2(s * 2.6, s * 0.5)), "!! EXECUTE !!", Color("3d0814", 0.96), Color("ffd166"), Color("fff2a6"), board_rect, false)
			else:
				draw_circle(br.get_center(), s * 0.68, Color("7b2cbf", 0.26 * pulse))
				draw_arc(br.get_center(), s * 0.64, 0.0, TAU, 32, Color("c78cff", 0.85 * pulse), 2.4)
				if hovered:
					draw_rect(br.grow(-1.0), Color("fe5f55"), false, 2.2)
				if _tex_boss_sovereign != null:
					draw_texture_rect(_tex_boss_sovereign, sr, false)
				else:
					draw_rect(br, Color("6c2bd9"))
				_draw_boss_bar_and_badges(br, b.boss_hp, b.boss_max_hp, "P%d" % b.boss_phase, Color("d8a6ff"), "%dt" % b.boss_timer, b.boss_timer <= 2)


func _draw_boss_bar_and_badges(r: Rect2, hp: int, max_hp: int, left_badge: String, left_col: Color, right_badge: String, urgent: bool) -> void:
	var bar_w := maxf(r.size.x, _cell * 1.45)
	var bar_h := maxf(6.0, _cell * 0.17)
	var bx := r.get_center().x - bar_w * 0.5
	var by := r.position.y - bar_h - 3.0
	var bg_r := Rect2(bx, by, bar_w, bar_h)
	draw_rect(bg_r.grow(1.2), Color("0d0717", 0.92))
	var fill_ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	draw_rect(Rect2(bx, by, bar_w * fill_ratio, bar_h), Color("ff4466"))
	draw_rect(bg_r, Color("f5c542", 0.8), false, 1.2)

	var fs := maxi(9, int(clampf(_cell * 0.28, 9.0, 14.0)))
	var y_bot := r.end.y + float(fs) * 0.25
	draw_string_outline(_font, Vector2(bx, y_bot), left_badge, HORIZONTAL_ALIGNMENT_LEFT, bar_w, fs, 4, Color("0d0518"))
	draw_string(_font, Vector2(bx, y_bot), left_badge, HORIZONTAL_ALIGNMENT_LEFT, bar_w, fs, left_col)
	var rcol := Color("ff4c5b") if urgent else Color("ffe388")
	draw_string_outline(_font, Vector2(bx, y_bot), right_badge, HORIZONTAL_ALIGNMENT_RIGHT, bar_w, fs, 4, Color("0d0518"))
	draw_string(_font, Vector2(bx, y_bot), right_badge, HORIZONTAL_ALIGNMENT_RIGHT, bar_w, fs, rcol)


# --- Cinematic Execution Finisher Renderer (Sekiro x DOOM x Trigger) ---------

func _draw_execution_overlay() -> void:
	if not _exec_active or _exec_overlay == null:
		return
	_draw_execution_canvas(_exec_overlay, _exec_overlay.size)


func _draw_execution_canvas(canvas: CanvasItem, sz: Vector2) -> void:
	if sz.x < 10.0 or sz.y < 10.0:
		return
	if _font == null:
		_font = ThemeDB.fallback_font
	var t := _exec_t
	var center := sz * 0.5
	var sh := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.2 else Vector2.ZERO

	# Phase A (0.00 - 0.28s): Hitstop Zoom-Focus & Crimson-White Targeting Flash!
	if t < 0.28:
		var k := t / 0.28
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.01, 0.03, 0.35 + k * 0.45))
		var flash_a := (1.0 - k) * 0.75
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.25, 0.30, flash_a))
		var rad := lerpf(minf(sz.x, sz.y) * 0.44, minf(sz.x, sz.y) * 0.14, k * k)
		canvas.draw_arc(center + sh, rad, 0.0, TAU, 48, Color("ff3855", 0.95), 5.0)
		canvas.draw_arc(center + sh, rad * 0.72, 0.0, TAU, 40, Color("ffd166", 0.95), 3.0)
		for i in 4:
			var ang := float(i) * PI * 0.5 + k * 0.8
			var p1 := center + sh + Vector2(cos(ang), sin(ang)) * (rad * 0.45)
			var p2 := center + sh + Vector2(cos(ang), sin(ang)) * (rad * 1.6)
			canvas.draw_line(p1, p2, Color("fff3c4", 0.95), 4.0)
		return

	# Phase B (0.28 - 0.55s): Inverted Pitch-Black + Blinding Crimson-Gold Diagonal Anime Cleave!
	if t < 0.55:
		var k := (t - 0.28) / 0.27
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.01, 0.04, 0.96))
		# Studio Trigger radial speedlines
		for i in 36:
			var ang := float(i) * (TAU / 36.0)
			var p1 := center + sh + Vector2(cos(ang), sin(ang)) * (minf(sz.x, sz.y) * 0.14)
			var p2 := center + sh + Vector2(cos(ang), sin(ang)) * (maxf(sz.x, sz.y) * 0.95)
			canvas.draw_line(p1, p2, Color("ff3855" if i % 2 == 0 else "ffd166", 0.42), 2.5)
		# Blinding edge-to-edge diagonal anime blade cleave!
		var slash_start := Vector2(-sz.x * 0.08, sz.y * 0.86) + sh
		var slash_end := Vector2(sz.x * 1.08, sz.y * 0.14) + sh
		var head := slash_start.lerp(slash_end, clampf(k * 1.55, 0.0, 1.0))
		var width_boost := sin(clampf(k, 0.0, 1.0) * PI)
		canvas.draw_line(slash_start, head, Color("ff1e42", 0.72), 68.0 * (0.45 + width_boost))
		canvas.draw_line(slash_start, head, Color("ffd166", 0.95), 26.0 * (0.45 + width_boost))
		canvas.draw_line(slash_start, head, Color.WHITE, 10.0 * (0.45 + width_boost))
		if k < 0.35:
			canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.96, 0.85, (1.0 - k / 0.35) * 0.75))
		return

	# Phase C (0.55 - 2.60s): Exploding Eclipse Shards + Calligraphy Splash + Fade to Outro!
	var c_prog := clampf((t - 0.55) / 1.20, 0.0, 1.0)
	var fade_out := clampf((t - 1.75) / 0.85, 0.0, 1.0)
	canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.01, 0.06, 0.92))

	# Residual glowing cleave scar fading gently
	var scar_a := maxf(0.0, (1.0 - c_prog * 1.15))
	if scar_a > 0.01:
		var s1 := Vector2(0.0, sz.y * 0.84) + sh
		var s2 := Vector2(sz.x, sz.y * 0.16) + sh
		canvas.draw_line(s1, s2, Color("ff2e55", scar_a * 0.65), 18.0 * scar_a)
		canvas.draw_line(s1, s2, Color("fff0b5", scar_a * 0.92), 5.0 * scar_a)

	# Exploding violet-and-gold eclipse crown shards!
	var shard_a := clampf(1.0 - fade_out * 0.85, 0.0, 1.0)
	for shard: Dictionary in _exec_shards:
		var sp := center + Vector2(float(shard["x"]), float(shard["y"])) + sh
		var sr := float(shard["sz"])
		var rot := float(shard["rot"])
		var poly := PackedVector2Array()
		for v in 4:
			var a := rot + float(v) * TAU / 4.0
			var rad := sr * (1.35 if v % 2 == 0 else 0.55)
			poly.append(sp + Vector2(cos(a), sin(a)) * rad)
		var kind := int(shard["kind"])
		var col := Color("ffd166", 0.92 * shard_a) if kind == 0 else (Color("b86eff", 0.90 * shard_a) if kind == 1 else Color("ff3855", 0.88 * shard_a))
		canvas.draw_colored_polygon(poly, col)

	# Bold Calligraphy Splash: -- SOVEREIGN EXECUTED --
	var title_a := clampf(c_prog * 3.5, 0.0, 1.0) * (1.0 - fade_out * 0.90)
	var title_fs := int(clampf(sz.x * 0.055, 26.0, 62.0))
	var sub_fs := int(clampf(sz.x * 0.022, 14.0, 24.0))
	var headline := "--  SOVEREIGN EXECUTED  --"
	var subline := _exec_boss_name.to_upper() if _exec_boss_name != "" else "THE HOLLOW SOVEREIGN"
	var y_mid := center.y - 12.0 + sh.y * 0.35
	# Dark crimson ribbon band behind splash
	var band_h := float(title_fs) * 1.9
	canvas.draw_rect(Rect2(0.0, y_mid - band_h * 0.62, sz.x, band_h), Color(0.18, 0.02, 0.08, 0.78 * title_a))
	canvas.draw_line(Vector2(0.0, y_mid - band_h * 0.62), Vector2(sz.x, y_mid - band_h * 0.62), Color("ffd166", 0.88 * title_a), 2.5)
	canvas.draw_line(Vector2(0.0, y_mid + band_h * 0.38), Vector2(sz.x, y_mid + band_h * 0.38), Color("ffd166", 0.88 * title_a), 2.5)

	canvas.draw_string_outline(_font, Vector2(0.0, y_mid), headline, HORIZONTAL_ALIGNMENT_CENTER, sz.x, title_fs, 10, Color(0.12, 0.01, 0.05, title_a))
	canvas.draw_string(_font, Vector2(0.0, y_mid), headline, HORIZONTAL_ALIGNMENT_CENTER, sz.x, title_fs, Color(1.0, 0.90, 0.56, title_a))
	canvas.draw_string_outline(_font, Vector2(0.0, y_mid + float(sub_fs) * 1.75), subline + "  —  FELLED", HORIZONTAL_ALIGNMENT_CENTER, sz.x, sub_fs, 6, Color(0.06, 0.02, 0.10, title_a))
	canvas.draw_string(_font, Vector2(0.0, y_mid + float(sub_fs) * 1.75), subline + "  —  FELLED", HORIZONTAL_ALIGNMENT_CENTER, sz.x, sub_fs, Color(0.95, 0.78, 1.0, title_a))

	# Smooth fade into Anime Outro Cutscene!
	if fade_out > 0.001:
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.01, 0.04, fade_out))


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
		b_txt = "REL!"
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
	var max_pips := mini(c.enemy_max_hp, 6)
	var total := max_pips * pip + maxi(0, max_pips - 1) * gap
	var x0 := r.get_center().x - total * 0.5
	for i in max_pips:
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
