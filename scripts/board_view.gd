class_name BoardView
extends Control
## Draws the board procedurally and turns mouse input into cell presses.

signal cell_pressed(pos: Vector2i, button: int)

const C_FRAME := Color("0f0b15")
const C_STONE := Color("4b4360")
const C_STONE_HI := Color("6a6084")
const C_STONE_LO := Color("2b2539")
const C_FLOOR := Color("231e2c")
const C_EXPLODED := Color("7a1f2b")
const C_DEFUSED := Color("1f4f57")
const NUMBER_COLORS := [
	Color.WHITE, Color("6fa8ff"), Color("6ad38a"), Color("ff6b6b"), Color("c38bff"),
	Color("ffb347"), Color("4fd6d6"), Color("f0f0f0"), Color("a0a0a0"),
]

var run: RunController
## Active ability being aimed ("scanner", "defuser" or "").
var preview := ""
var hover := Vector2i(-1, -1)

var _cell := 32.0
var _origin := Vector2.ZERO
var _shake := 0.0
var _floats: Array = []
var _time := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func clear_effects() -> void:
	_floats.clear()
	_shake = 0.0


func add_float(text: String, p: Vector2i, color: Color) -> void:
	var stack := 0
	for f: Dictionary in _floats:
		if f["pos"] == p and float(f["t"]) < 0.4:
			stack += 1
	_floats.append({"text": text, "pos": p, "color": color, "t": 0.0, "stack": stack})


func _process(delta: float) -> void:
	_time += delta
	_shake = move_toward(_shake, 0.0, delta * 40.0)
	for f: Dictionary in _floats:
		f["t"] = float(f["t"]) + delta
	_floats = _floats.filter(func(f: Dictionary) -> bool: return float(f["t"]) < 1.4)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		hover = Vector2i(-1, -1)


func _gui_input(event: InputEvent) -> void:
	if run == null or run.board == null:
		return
	if event is InputEventMouseMotion:
		hover = _cell_at(event.position)
	elif event is InputEventMouseButton and event.pressed:
		var p := _cell_at(event.position)
		if run.board.in_bounds(p):
			cell_pressed.emit(p, event.button_index)
			accept_event()


func _layout(b: Board) -> void:
	_cell = floorf(minf((size.x - 16.0) / b.width, (size.y - 16.0) / b.height))
	_cell = clampf(_cell, 10.0, 60.0)
	_origin = ((size - Vector2(b.width, b.height) * _cell) * 0.5).floor()


func _cell_at(pos: Vector2) -> Vector2i:
	var rel := (pos - _origin) / _cell
	return Vector2i(floori(rel.x), floori(rel.y))


func _draw() -> void:
	if run == null or run.board == null:
		return
	var b := run.board
	_layout(b)
	var off := Vector2.ZERO
	if _shake > 0.0:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	var frame := Rect2(_origin + off - Vector2(6, 6), Vector2(b.width, b.height) * _cell + Vector2(12, 12))
	draw_rect(frame, C_FRAME)
	var show_all := run.state == RunController.State.GAME_OVER
	for y in b.height:
		for x in b.width:
			var p := Vector2i(x, y)
			var r := Rect2(_origin + off + Vector2(x, y) * _cell, Vector2(_cell, _cell))
			_draw_cell(b.get_cell(p), p, r, show_all)
	_draw_preview(b, off)
	_draw_floats(off)


func _draw_cell(c: Cell, p: Vector2i, r: Rect2, show_all: bool) -> void:
	var inner := r.grow(-1.0)
	var center := r.get_center()
	var s := _cell
	var hovered := p == hover and run.state == RunController.State.PLAYING
	if c.is_living_enemy():
		draw_rect(inner, C_FLOOR)
		_draw_slime(c, p, r)
	elif c.kind == Cell.Kind.LOCKED:
		_draw_stone(inner, hovered)
		_draw_lock(center, s)
	elif not c.revealed:
		_draw_stone(inner, hovered)
		if c.flagged:
			_draw_flag(center, s)
			if show_all and not c.is_danger():
				_draw_cross(center, s)
		elif show_all and c.is_danger():
			_draw_danger(c, center, s, 0.6)
	else:
		if c.exploded:
			draw_rect(inner, C_EXPLODED)
		elif c.defused:
			draw_rect(inner, C_DEFUSED)
		else:
			draw_rect(inner, C_FLOOR)
		if c.is_danger():
			_draw_danger(c, center, s, 1.0)
		elif c.adjacent > 0:
			_draw_number(c.adjacent, r)


func _draw_stone(r: Rect2, hovered: bool) -> void:
	var bevel := maxf(2.0, _cell * 0.09)
	draw_rect(r, C_STONE_LO)
	draw_rect(Rect2(r.position, r.size - Vector2(bevel, bevel)), C_STONE_HI)
	var face := Rect2(r.position + Vector2(bevel, bevel), r.size - Vector2(bevel, bevel) * 2.0)
	draw_rect(face, C_STONE.lightened(0.15) if hovered else C_STONE)


func _draw_number(n: int, r: Rect2) -> void:
	var fs := int(_cell * 0.6)
	var col: Color = NUMBER_COLORS[clampi(n, 0, 8)]
	var baseline := r.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	draw_string(_font, Vector2(r.position.x, baseline), str(n), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)


func _draw_danger(c: Cell, center: Vector2, s: float, alpha: float) -> void:
	if c.kind == Cell.Kind.TRAP:
		_draw_trap(center, s, alpha)
	else:
		_draw_mine(center, s, alpha)


func _draw_mine(c: Vector2, s: float, alpha: float) -> void:
	var dark := Color(0.08, 0.07, 0.1, alpha)
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0)
		draw_line(c + d * s * 0.1, c + d * s * 0.31, dark, maxf(2.0, s * 0.07))
	draw_circle(c, s * 0.21, dark)
	draw_circle(c + Vector2(-s * 0.07, -s * 0.07), s * 0.05, Color(1, 1, 1, 0.75 * alpha))


func _draw_trap(c: Vector2, s: float, alpha: float) -> void:
	var base_y := c.y + s * 0.24
	for i in 3:
		var x0 := c.x - s * 0.33 + i * s * 0.22
		var tip := Vector2(x0 + s * 0.11, c.y - s * 0.26)
		draw_colored_polygon(PackedVector2Array([Vector2(x0, base_y), Vector2(x0 + s * 0.22, base_y), tip]),
				Color(0.78, 0.78, 0.84, alpha))
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 0.04, s * 0.12), tip + Vector2(s * 0.04, s * 0.12)]),
				Color(0.85, 0.2, 0.25, alpha))
	draw_rect(Rect2(c.x - s * 0.36, base_y, s * 0.72, s * 0.07), Color(0.42, 0.4, 0.48, alpha))


func _draw_flag(c: Vector2, s: float) -> void:
	var pole_x := c.x - s * 0.08
	var pole := Color("d8d0e0")
	draw_line(Vector2(pole_x, c.y - s * 0.28), Vector2(pole_x, c.y + s * 0.24), pole, maxf(1.5, s * 0.06))
	draw_colored_polygon(PackedVector2Array([
		Vector2(pole_x, c.y - s * 0.3), Vector2(c.x + s * 0.25, c.y - s * 0.16), Vector2(pole_x, c.y - s * 0.02),
	]), Color("ff4d5e"))
	draw_rect(Rect2(c.x - s * 0.22, c.y + s * 0.22, s * 0.3, s * 0.07), pole)


func _draw_cross(c: Vector2, s: float) -> void:
	var w := maxf(2.0, s * 0.07)
	var k := s * 0.3
	draw_line(c + Vector2(-k, -k), c + Vector2(k, k), Color("ff3040"), w)
	draw_line(c + Vector2(k, -k), c + Vector2(-k, k), Color("ff3040"), w)


func _draw_lock(c: Vector2, s: float) -> void:
	var gold := Color("e3b341")
	draw_arc(Vector2(c.x, c.y - s * 0.06), s * 0.14, PI, TAU, 16, gold.darkened(0.25), maxf(2.0, s * 0.07))
	draw_rect(Rect2(c.x - s * 0.21, c.y - s * 0.06, s * 0.42, s * 0.32), gold)
	var hole := Color("3a2a10")
	draw_circle(Vector2(c.x, c.y + s * 0.06), s * 0.05, hole)
	draw_rect(Rect2(c.x - s * 0.018, c.y + s * 0.06, s * 0.036, s * 0.11), hole)


func _draw_slime(c: Cell, p: Vector2i, r: Rect2) -> void:
	var s := _cell
	var center := r.get_center()
	var bob := sin(_time * 3.0 + float(p.x * 7 + p.y * 3)) * s * 0.03
	var base_y := center.y + s * 0.3
	var rx := s * 0.37
	var ry := s * 0.48 + bob
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI + PI * i / 16.0
		pts.append(Vector2(center.x + cos(a) * rx, base_y + sin(a) * ry))
	var angry := c.enemy_awake and c.enemy_timer <= 2
	var body := Color("e0903a") if angry else (Color("4fc46a") if c.enemy_awake else Color("3f9a7e"))
	draw_colored_polygon(pts, body)
	draw_circle(Vector2(center.x - rx * 0.45, base_y - ry * 0.7), s * 0.05, Color(1, 1, 1, 0.5))
	var eye_y := base_y - ry * 0.5
	for dx: float in [-0.12, 0.12]:
		var e := Vector2(center.x + s * dx, eye_y)
		if c.enemy_awake:
			draw_circle(e, s * 0.065, Color.WHITE)
			draw_circle(e + Vector2(0, s * 0.015), s * 0.032, Color("101010"))
		else:
			draw_line(e - Vector2(s * 0.06, 0), e + Vector2(s * 0.06, 0), Color("102018"), maxf(1.5, s * 0.04))
	# HP pips along the top.
	var pip := maxf(3.0, s * 0.09)
	var gap := pip * 0.4
	var total := c.enemy_max_hp * pip + (c.enemy_max_hp - 1) * gap
	var x0 := center.x - total * 0.5
	for i in c.enemy_max_hp:
		var col := Color("ff5a6a") if i < c.enemy_hp else Color("3a3344")
		draw_rect(Rect2(x0 + i * (pip + gap), r.position.y + s * 0.06, pip, pip), col)
	# Attack countdown (or snoring), bottom-right.
	var fs := maxi(10, int(s * 0.3))
	var txt := str(c.enemy_timer) if c.enemy_awake else "z"
	var pos := Vector2(r.position.x, r.end.y - s * 0.06)
	var tcol := Color("ff6b6b") if angry else (Color("ffd166") if c.enemy_awake else Color("b8c4ff"))
	draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_RIGHT, s - s * 0.08, fs, 4, Color.BLACK)
	draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_RIGHT, s - s * 0.08, fs, tcol)


func _draw_preview(b: Board, off: Vector2) -> void:
	if preview == "" or not b.in_bounds(hover) or run.state != RunController.State.PLAYING:
		return
	var radius := 1 if preview == "scanner" else 0
	var col := Color("7fd6ff")
	var tl := Vector2(hover - Vector2i(radius, radius))
	var rect := Rect2(_origin + off + tl * _cell, Vector2.ONE * _cell * (radius * 2 + 1))
	draw_rect(rect, Color(col, 0.18))
	draw_rect(rect, col, false, 2.0)


func _draw_floats(off: Vector2) -> void:
	var fs := int(clampf(_cell * 0.45, 14.0, 22.0))
	for f: Dictionary in _floats:
		var t: float = f["t"]
		var p: Vector2i = f["pos"]
		var center := _origin + off + (Vector2(p) + Vector2(0.5, 0.5)) * _cell
		var pos := center + Vector2(-120.0, -_cell * 0.25 - t * 38.0 - float(f["stack"]) * fs)
		var col: Color = f["color"]
		col.a = clampf(1.7 - t * 1.4, 0.0, 1.0)
		var text: String = f["text"]
		draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 240.0, fs, 5, Color(0, 0, 0, col.a))
		draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 240.0, fs, col)
