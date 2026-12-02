## Rays from one point, like the burst behind the Jetang Jetong logo. On the
## account screens it sits behind the characters so the eye lands on them;
## in the celebration it spins in yellow and red.
class_name Starburst
extends Control

## Centre of the rays, as a fraction of the size.
var center_ratio: Vector2 = Vector2(0.5, 0.5)
var rays: int = 18
var color: Color = JJPalette.DUSK:
	set(value):
		color = value
		queue_redraw()
## Second colour for every other ray; transparent lets the background show.
var color_alt: Color = Color(0, 0, 0, 0):
	set(value):
		color_alt = value
		queue_redraw()
## Radians per second; 0 keeps it still.
var spin_speed: float = 0.0:
	set(value):
		spin_speed = value
		set_process(value != 0.0)

var _angle: float = 0.0
var _points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _process(delta: float) -> void:
	_angle = fmod(_angle + spin_speed * delta, TAU)
	queue_redraw()


func _draw() -> void:
	var c := size * center_ratio
	var r := size.length() * 1.2
	var step := TAU / float(rays * 2)
	for i in rays * 2:
		var col := color if i % 2 == 0 else color_alt
		if col.a <= 0.0:
			continue
		var a := _angle + step * float(i)
		_points[0] = c
		_points[1] = c + Vector2(cos(a), sin(a)) * r
		_points[2] = c + Vector2(cos(a + step), sin(a + step)) * r
		draw_colored_polygon(_points, col)
