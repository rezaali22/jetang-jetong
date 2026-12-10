## One player's controls for a logic tick of [MeledakArenaState]: the held
## direction, a direction tapped shortly before (turn buffer), and whether
## dynamite was asked for. Screens fill it from keys, pads or touch; online
## play will fill it from the network, so the state never reads devices.
##
## Example:
##   var input := MeledakInput.new()
##   input.press_direction(Vector2i.LEFT)
##   input.drop = true
##   state.step([input])
class_name MeledakInput
extends RefCounted

## The direction held now (zero when none).
var held := Vector2i.ZERO
## The last direction pressed, and how long ago (seconds); used for
## turning at the next crossing even after the key is let go.
var buffered := Vector2i.ZERO
var buffered_age := INF
## Drop dynamite on the next tick (cleared by the state once used).
var drop := false


## A new direction press: held, and remembered for the turn buffer.
func press_direction(dir: Vector2i) -> void:
	held = dir
	if dir != Vector2i.ZERO:
		buffered = dir
		buffered_age = 0.0


## The direction to take at a crossing: the held one, else the buffered one
## when younger than [param window] seconds.
func wanted(window: float) -> Vector2i:
	if held != Vector2i.ZERO:
		return held
	if buffered != Vector2i.ZERO and buffered_age <= window:
		return buffered
	return Vector2i.ZERO


## Called by the state once per tick.
func age(seconds: float) -> void:
	buffered_age += seconds


## Forget everything (round start, respawn).
func clear() -> void:
	held = Vector2i.ZERO
	buffered = Vector2i.ZERO
	buffered_age = INF
	drop = false
