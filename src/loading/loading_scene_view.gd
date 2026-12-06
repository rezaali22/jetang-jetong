## Plays a [LoadingScene] in 2.5D: its layers stay separate, the lights
## twinkle each on their own beat, and whichever of the prototype's motions
## are in [member motions] play (the rocket's flame flickers by default).
## With [member drift] or [member push_in] set, a slow camera also sways and
## pushes in, moving every top-level layer by its depth so near things slide
## past far ones.
##
## Draws in the scene's 1280 x 720 design pixels; the owner scales it.
##
## Example:
##   var view := LoadingSceneView.new()
##   view.scene = load("res://assets/data/loading_scenes/loading_scene_1.tres")
##   view.motions = PackedStringArray(["flame", "spin"])
##   add_child(view)
class_name LoadingSceneView
extends Node2D

var scene: LoadingScene
## Camera sway in design px at depth 1 (x, y); zero holds the camera still.
var drift: Vector2 = Vector2.ZERO
## Seconds per sway cycle (x, y).
var drift_seconds: Vector2 = Vector2(9, 6.5)
## Extra scale at depth 1 when fully pushed in.
var push_in: float = 0.0
## Seconds the push-in takes.
var push_seconds: float = 5.0
## [LoadingMotion] kinds that move; groups of other kinds hold still.
var motions: PackedStringArray = PackedStringArray(["flame"])
## Bokeh drifts up as it pulses; off = it only pulses.
var bokeh_float: bool = false
## Seconds into the loops; injectable for screenshots and tests.
var time: float = 0.0

var _holders: Array[Node2D] = []
var _depths: PackedFloat32Array = PackedFloat32Array()
var _movers: Array[Node2D] = []
var _mover_layers: Array[LoadingLayer] = []
var _dots: Array[LoadingDots] = []
var _extras: Array[Node2D] = []
var _extra_after: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	var back := ColorRect.new()
	back.color = scene.background
	back.size = LoadingScene.DESIGN_SIZE
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	for i in scene.layers.size():
		var layer := scene.layers[i]
		_add_holder(_build(layer), layer.depth)
		for e in _extras.size():
			if _extra_after[e] == i:
				# Moves with the layer it sits on.
				_add_holder(_extras[e], layer.depth)
	_apply()


## Adds [param node] (with a [code]time[/code] property, like [LoadingBirds])
## just in front of top-level layer [param after_layer]. Call before the view
## enters the tree.
func add_extra(node: Node2D, after_layer: int) -> void:
	_extras.append(node)
	_extra_after.append(clampi(after_layer, 0, maxi(scene.layers.size() - 1, 0)))


func _add_holder(content: Node2D, depth: float) -> void:
	var holder := Node2D.new()
	holder.add_child(content)
	add_child(holder)
	_holders.append(holder)
	_depths.append(depth)


func _process(delta: float) -> void:
	time += delta
	_apply()


## The camera at [param t]: x, y = sway offset at depth 1 (design px),
## z = push-in progress 0..1.
static func camera_at(t: float, sway: Vector2, sway_seconds: Vector2, push_time: float) -> Vector3:
	var x := sway.x * sin(TAU * t / maxf(sway_seconds.x, 0.01))
	var y := sway.y * sin(TAU * t / maxf(sway_seconds.y, 0.01) + 1.3)
	var z := smoothstep(0.0, 1.0, clampf(t / maxf(push_time, 0.01), 0.0, 1.0))
	return Vector3(x, y, z)


## Scale for a layer at [param depth]: enough to hide its edges while it
## sways, plus the push-in. Nearer layers grow more, which reads as depth.
static func layer_scale(depth: float, sway: Vector2, push: float, pushed: float) -> float:
	var half := LoadingScene.DESIGN_SIZE * 0.5
	var cover := maxf(absf(sway.x) / half.x, absf(sway.y) / half.y)
	return 1.0 + maxf(depth, 0.0) * (cover + push * pushed)


func _apply() -> void:
	var cam := camera_at(time, drift, drift_seconds, push_seconds)
	var center := LoadingScene.DESIGN_SIZE * 0.5
	for i in _holders.size():
		var d := _depths[i]
		var s := layer_scale(d, drift, push_in, cam.z)
		_holders[i].scale = Vector2(s, s)
		_holders[i].position = center - center * s - Vector2(cam.x, cam.y) * d
	for i in _movers.size():
		var l := _mover_layers[i]
		_movers[i].transform = LoadingMotion.transform_of(l.kind, time, l.delay, l.pivot)
	for dots in _dots:
		dots.time = time
	for extra in _extras:
		extra.set("time", time)


func _build(layer: LoadingLayer) -> Node2D:
	match layer.kind:
		"slice":
			var sprite := Sprite2D.new()
			sprite.centered = false
			sprite.texture = layer.texture
			sprite.position = layer.rect.position
			if layer.texture:
				sprite.scale = layer.rect.size / layer.texture.get_size()
			return sprite
		"twinkle", "bokeh":
			var dots := LoadingDots.new()
			dots.layer = layer
			dots.float_up = bokeh_float
			_dots.append(dots)
			return dots
	# A group: static placement outside, its motion inside.
	var base := Node2D.new()
	base.transform = layer.parent_transform
	base.modulate.a = layer.opacity
	var mover := Node2D.new()
	base.add_child(mover)
	for child in layer.children:
		mover.add_child(_build(child as LoadingLayer))
	if layer.kind in motions:
		_movers.append(mover)
		_mover_layers.append(layer)
	return base
