## A short burst of paper confetti in the logo colours. Falls for
## [member seconds], then frees itself. Pieces are allocated once in
## [method _ready]; the frame loop only updates them.
class_name Confetti
extends Control

const COLORS := [JJPalette.RED, JJPalette.YELLOW, JJPalette.TEAL, JJPalette.WHITE]

var count: int = 70
var seconds: float = 2.6
## Injectable for tests and repeatable screenshots.
var rng: RandomNumberGenerator

var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _spin := PackedFloat32Array()
var _angle := PackedFloat32Array()
var _color := PackedInt32Array()
var _age: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	_pos.resize(count)
	_vel.resize(count)
	_spin.resize(count)
	_angle.resize(count)
	_color.resize(count)
	var w := maxf(size.x, 1280.0)
	for i in count:
		_pos[i] = Vector2(rng.randf_range(0.0, w), rng.randf_range(-260.0, -10.0))
		_vel[i] = Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(260.0, 520.0))
		_spin[i] = rng.randf_range(-7.0, 7.0)
		_angle[i] = rng.randf_range(0.0, TAU)
		_color[i] = rng.randi_range(0, COLORS.size() - 1)


func _process(delta: float) -> void:
	_age += delta
	if _age >= seconds:
		queue_free()
		return
	for i in count:
		_pos[i] += _vel[i] * delta
		_angle[i] += _spin[i] * delta
	queue_redraw()


func _draw() -> void:
	var fade := clampf((seconds - _age) / 0.5, 0.0, 1.0)
	for i in count:
		draw_set_transform(_pos[i], _angle[i], Vector2.ONE)
		var c: Color = COLORS[_color[i]]
		c.a = fade
		draw_rect(Rect2(-9, -5, 18, 10), c)
		draw_rect(Rect2(-9, -5, 18, 10), Color(JJPalette.INK, fade), false, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
