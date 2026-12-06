## Draws a [LoadingLayer]'s twinkles or bokeh, each dot on its own phase.
## [LoadingSceneView] sets [member time] every frame.
class_name LoadingDots
extends Node2D

## Solid dots are drawn at least this big (design px) so a star never falls
## between the pixel filter's samples and vanishes.
const MIN_RADIUS := 2.0

static var _glow: GradientTexture2D

var layer: LoadingLayer
## Bokeh drifts up as it pulses; off = it only pulses in place.
var float_up: bool = false
var time: float = 0.0:
	set(value):
		time = value
		queue_redraw()


func _draw() -> void:
	var bokeh := layer.kind == "bokeh"
	for i in layer.dot_positions.size():
		var pos := layer.dot_positions[i]
		var r := layer.dot_radii[i]
		var color := layer.dot_colors[i]
		var delay := layer.dot_delays[i]
		if bokeh:
			var b := LoadingMotion.bokeh(time, delay)
			color.a = b.y
			draw_circle(pos + Vector2(0, b.x if float_up else 0.0), r, color)
		elif layer.dot_glow.size() > i and layer.dot_glow[i] == 1:
			draw_texture_rect(glow_texture(), Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0), false,
				Color(1, 1, 1, LoadingMotion.twinkle_alpha(time, delay)))
		else:
			color.a = LoadingMotion.twinkle_alpha(time, delay)
			draw_circle(pos, maxf(r, MIN_RADIUS), color)


## The prototype's mGlow: warm white fading to clear amber.
static func glow_texture() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		g.colors = PackedColorArray([Color("ffe9a8e6"), Color("ffc93c59"), Color("ffc93c00")])
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 64
		_glow.height = 64
	return _glow
