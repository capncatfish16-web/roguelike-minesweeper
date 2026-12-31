class_name HeartsBar
extends Control
## Row of procedurally drawn hearts for HP.

const HEART := 26.0
const GAP := 6.0

var hp := 0
var max_hp := 0


func set_values(current: int, maximum: int) -> void:
	hp = current
	max_hp = maximum
	custom_minimum_size = Vector2(maxi(1, maximum) * (HEART + GAP), HEART + 4.0)
	queue_redraw()


func _draw() -> void:
	for i in max_hp:
		var c := Vector2(i * (HEART + GAP) + HEART * 0.5, size.y * 0.5)
		var pts := heart_points(c, HEART * 0.5)
		draw_colored_polygon(pts, Color("e0445a") if i < hp else Color("3a3344"))
		pts.append(pts[0])
		draw_polyline(pts, Color("120d18"), 2.0, true)


static func heart_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var k := r / 16.0
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y - 2.5) * k)
	return pts
