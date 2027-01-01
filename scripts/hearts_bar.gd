class_name HeartsBar
extends Control
## Row of pixel-art ruby hearts with bounce animation when HP changes.

const HEART_SIZE := 28.0
const GAP := 5.0

var hp := 0
var max_hp := 0
var _tex_full: Texture2D
var _tex_empty: Texture2D
var _pop := 0.0
var _last_hp := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/sprites/heart_full.png"):
		_tex_full = load("res://assets/sprites/heart_full.png")
	if ResourceLoader.exists("res://assets/sprites/heart_empty.png"):
		_tex_empty = load("res://assets/sprites/heart_empty.png")


func set_values(current: int, maximum: int) -> void:
	if _last_hp >= 0 and current != _last_hp:
		_pop = 1.0
	_last_hp = current
	hp = current
	max_hp = maximum
	custom_minimum_size = Vector2(maxi(1, maximum) * (HEART_SIZE + GAP), HEART_SIZE + 4.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 4.5)
		queue_redraw()


func _draw() -> void:
	var boost := sin(_pop * PI) * 5.0
	for i in max_hp:
		var filled := i < hp
		var s := HEART_SIZE + (boost if filled else 0.0)
		var cx := i * (HEART_SIZE + GAP) + HEART_SIZE * 0.5
		var cy := size.y * 0.5
		var rect := Rect2(cx - s * 0.5, cy - s * 0.5, s, s)
		var tex := _tex_full if filled else _tex_empty
		if tex != null:
			draw_texture_rect(tex, rect, false)
		else:
			draw_circle(Vector2(cx, cy), s * 0.4, Color("fe5f55") if filled else Color("3a3344"))
