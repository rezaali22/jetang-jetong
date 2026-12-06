## A small flock of birds flapping across a loading scene, left to right, in
## a loose V. Drawn as simple gull strokes; the loading screen's pixel filter
## turns them into pixel birds. [LoadingSceneView] sets [member time].
##
## Example:
##   var birds := LoadingBirds.new()
##   birds.count = 4
##   birds.band = Vector2(90, 200)
##   add_child(birds)
class_name LoadingBirds
extends Node2D

## Birds per pass.
var count: int = 4
## Ink colour.
var color: Color = Color("3c1361")
## Wingspan of the lead bird, design px.
var wingspan: float = 36.0
## Stroke width, design px.
var stroke: float = 4.0
## Flight speed, design px per second.
var speed: float = 300.0
## Seconds per wing beat.
var flap_seconds: float = 0.5
## Height range the flock flies in: x = top, y = bottom (design px).
var band: Vector2 = Vector2(90, 200)
## Seconds from the screen opening until the first bird enters.
var first_seconds: float = 0.3
## Seconds between one pass leaving and the next entering.
var gap_seconds: float = 2.0
var time: float = 0.0:
	set(value):
		time = value
		queue_redraw()


## Where bird [param index] of [param flock] is at [param t] seconds, in
## design px, for a flock crossing [param width] px; x is off-screen
## (negative or past width) between passes.
static func bird_position(index: int, flock: int, t: float, fly_speed: float, sky: Vector2,
		width: float, start: float, gap: float) -> Vector2:
	# Formation: the lead bird in front, the rest trailing back in a V,
	# alternating above and below it.
	var row := (index + 1) / 2
	var side := -1.0 if index % 2 == 1 else 1.0
	var back := row * 46.0
	var drop := row * 22.0 * side
	var span := width + 240.0 + flock * 46.0
	var cycle := span / maxf(fly_speed, 1.0) + gap
	var local_t := fposmod(t - start, cycle)
	var x := -120.0 - back + local_t * fly_speed
	var mid := (sky.x + sky.y) * 0.5
	# A gentle rise and fall so the flock glides rather than slides.
	var y := mid + drop + sin(local_t * 1.7 + index) * 6.0
	if t < start:
		x = -1000.0
	return Vector2(x, clampf(y, sky.x, sky.y))


func _draw() -> void:
	var width := LoadingScene.DESIGN_SIZE.x
	for i in count:
		var pos := bird_position(i, count, time, speed, band, width, first_seconds, gap_seconds)
		if pos.x < -wingspan or pos.x > width + wingspan:
			continue
		var s := wingspan * (1.0 - 0.08 * ((i + 1) / 2)) * 0.5
		# Wing tips swing from high to low each beat; each bird on its own beat.
		var beat := sin(TAU * (time / maxf(flap_seconds, 0.05)) + i * 1.3)
		var tip := Vector2(s, -s * (0.15 + 0.45 * beat))
		var elbow := Vector2(s * 0.45, -s * 0.28 * (0.5 + 0.5 * beat) - s * 0.08)
		var points := PackedVector2Array([
			pos + Vector2(-tip.x, tip.y), pos + Vector2(-elbow.x, elbow.y), pos,
			pos + elbow, pos + tip])
		draw_polyline(points, color, stroke)
