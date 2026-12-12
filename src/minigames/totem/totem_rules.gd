## TOTEM's pure rules, no state: the colour order every seat unloads, and
## the ranking at the end. From the prototype's makeColors() and standings().
##
## Example:
##   var colors := TotemRules.make_colors(rng, 50, 3)
##   var ranks := TotemRules.ranks(finish_ms, left, misses)
class_name TotemRules
extends RefCounted

## Lane colours: 0 red, 1 blue, 2 green (the dingdong buttons, left to right).
const LANES := 3


## [param count] colours (0..2), from the bottom container up, never the
## same colour more than [param max_run] times in a row.
static func make_colors(rng: RandomNumberGenerator, count: int, max_run: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(maxi(0, count))
	for i in out.size():
		var c := rng.randi_range(0, LANES - 1)
		if max_run > 0 and i >= max_run:
			var run := true
			for k in range(1, max_run + 1):
				if out[i - k] != c:
					run = false
					break
			if run:
				c = (c + rng.randi_range(1, LANES - 1)) % LANES
		out[i] = c
	return out


## The longest run of one colour in [param colors].
static func longest_run(colors: PackedByteArray) -> int:
	var best := 0
	var run := 0
	for i in colors.size():
		run = run + 1 if i > 0 and colors[i] == colors[i - 1] else 1
		best = maxi(best, run)
	return best


## Orders two results: negative when [param a] places above [param b], 0
## when they share a place. Each is Vector3i(finish_ms or -1, containers
## left, misses). Finishers first, by time; then fewest left; then fewest misses.
static func compare(a: Vector3i, b: Vector3i) -> int:
	var a_fin := a.x >= 0
	var b_fin := b.x >= 0
	if a_fin != b_fin:
		return -1 if a_fin else 1
	if a_fin and a.x != b.x:
		return a.x - b.x
	if not a_fin and a.y != b.y:
		return a.y - b.y
	return a.z - b.z


## The places (1 = winner) of [param results] (see [method compare]), in
## the same order; equal results share a place and the next one skips
## (1, 1, 3).
static func ranks(results: Array[Vector3i]) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(results.size())
	for i in results.size():
		var above := 0
		for j in results.size():
			if j != i and compare(results[j], results[i]) < 0:
				above += 1
		out[i] = above + 1
	return out
