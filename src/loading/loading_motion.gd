## The loading scenes' looping motions, ported from the prototype's CSS
## keyframes (ld-spin, ld-bob, ...). Pure functions of time, so they can be
## tested and every layer stays in step without tweens.
class_name LoadingMotion
extends RefCounted

const SPIN_SECONDS := 24.0
const BOB_SECONDS := 3.0
const BOB_PX := 10.0
const SWING_SECONDS := 2.4
const SWING_DEG := 16.0
const FLAME_SECONDS := 0.18
const FLAME_STRETCH := 0.25
const FLY_SECONDS := 6.0
const FLY_FROM_DEG := -24.0
const FLY_TO_DEG := -20.0
const FLY_SHIFT := Vector2(14, -16)
const RISE_SECONDS := 9.0
const RISE_PX := 760.0
const ROCK_SECONDS := 3.0
const ROCK_DEG := 6.0
const WAVE_SECONDS := 4.0
const WAVE_PX := 24.0
const TWINKLE_SECONDS := 1.6
const TWINKLE_ALPHA := Vector2(0.25, 0.8)
const BOKEH_SECONDS := 5.0
const BOKEH_RISE_PX := 14.0
const BOKEH_ALPHA := Vector2(0.1, 0.35)


## Where a group of [param kind] is at [param time] seconds: its transform in
## its own coordinates, turning and stretching around [param pivot].
## Kinds without motion ("far", "mid", "near", unknown) give the identity.
static func transform_of(kind: String, time: float, delay: float, pivot: Vector2) -> Transform2D:
	var shift := Vector2.ZERO
	var degrees := 0.0
	var stretch := Vector2.ONE
	match kind:
		"spin":
			degrees = 360.0 * phase(time, delay, SPIN_SECONDS)
		"spinr":
			degrees = -360.0 * phase(time, delay, SPIN_SECONDS)
		"bob":
			shift.y = -BOB_PX * there_and_back(phase(time, delay, BOB_SECONDS))
		"swing":
			degrees = lerpf(-SWING_DEG, SWING_DEG, there_and_back(phase(time, delay, SWING_SECONDS)))
		"flame":
			# CSS steps(2): two frames, full size and a little longer.
			stretch.y = 1.0 + (FLAME_STRETCH * 0.5 if phase(time, delay, FLAME_SECONDS) >= 0.5 else 0.0)
		"fly":
			var k := there_and_back(phase(time, delay, FLY_SECONDS))
			shift = FLY_SHIFT * k
			degrees = lerpf(FLY_FROM_DEG, FLY_TO_DEG, k)
		"rise":
			shift.y = -RISE_PX * phase(time, delay, RISE_SECONDS)
		"rock":
			degrees = lerpf(-ROCK_DEG, ROCK_DEG, there_and_back(phase(time, delay, ROCK_SECONDS)))
		"wave":
			# CSS "alternate": one way per cycle, back on the next.
			shift.x = lerpf(-WAVE_PX, WAVE_PX, there_and_back(phase(time, delay, WAVE_SECONDS * 2.0)))
		_:
			return Transform2D.IDENTITY
	# CSS order: translate to the origin, translate, rotate, scale, translate back.
	return (Transform2D(0.0, pivot + shift)
		* Transform2D(deg_to_rad(degrees), stretch, 0.0, Vector2.ZERO)
		* Transform2D(0.0, -pivot))


## A twinkle's opacity at [param time] (it replaces the dot's own opacity,
## as the CSS animation does).
static func twinkle_alpha(time: float, delay: float) -> float:
	return lerpf(TWINKLE_ALPHA.x, TWINKLE_ALPHA.y, there_and_back(phase(time, delay, TWINKLE_SECONDS)))


## A bokeh dot at [param time]: x = how far it has floated up (negative y
## offset in px), y = its opacity.
static func bokeh(time: float, delay: float) -> Vector2:
	var k := there_and_back(phase(time, delay, BOKEH_SECONDS))
	return Vector2(-BOKEH_RISE_PX * k, lerpf(BOKEH_ALPHA.x, BOKEH_ALPHA.y, k))


## How far through its [param period] a loop is, 0 to 1.
static func phase(time: float, delay: float, period: float) -> float:
	return fposmod(time - delay, period) / period


## 0 -> 1 -> 0 over one cycle, eased at both ends like CSS ease-in-out on
## "0%, 100% {a} 50% {b}" keyframes.
static func there_and_back(p: float) -> float:
	var half := p * 2.0 if p < 0.5 else (1.0 - p) * 2.0
	return smoothstep(0.0, 1.0, half)
