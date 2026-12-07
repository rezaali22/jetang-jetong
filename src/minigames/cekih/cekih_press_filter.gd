## The client side of a CEKIH press: one button per press, and buttons that
## go down together are thrown away. A press is held for
## [member CekihConfig.chord_window_ms]; if another button goes down in that
## time, neither is sent. Otherwise [signal pressed] fires with the reaction
## time, measured from when the cards showed on this screen to when the
## button went down (so the hold does not slow anyone down). Implements
## "Spesifikasi Implementasi CEKIH" § Jaringan dan input, Aturan input.
##
## Plain logic: times are the caller's clock in ms.
##
## Example:
##   var f := CekihPressFilter.new(cfg.chord_window_ms)
##   f.pressed.connect(func(lane, ms): server.press(1, qid, lane, ms))
##   f.cards_shown(now_ms)          # new question on screen
##   f.button_down(lane, now_ms)    # touch, key or pad
##   f.advance(now_ms)              # every frame: sends a press once its window is over
class_name CekihPressFilter
extends RefCounted

## A press that survived the window: [param lane], [param reaction_ms].
signal pressed(lane: int, reaction_ms: float)

var chord_window_ms: float
## While locked (before the first cards, after a win, at the end) presses
## are not taken at all.
var locked: bool = true

var _shown_at: float = 0.0
var _held_lane: int = -1
var _held_at: float = 0.0
var _chord: bool = false


func _init(p_chord_window_ms: float) -> void:
	chord_window_ms = p_chord_window_ms


## New cards are on screen at [param now_ms]: reaction times count from here,
## and presses are taken.
func cards_shown(now_ms: float) -> void:
	_shown_at = now_ms
	locked = false
	_clear()


## Stops taking presses, and drops one still in its window.
func lock() -> void:
	locked = true
	_clear()


## A button went down. Returns true when it starts a press (for the
## button's look); a second button inside the window spoils the press.
func button_down(lane: int, now_ms: float) -> bool:
	if locked:
		return false
	advance(now_ms)
	if _held_lane < 0:
		_held_lane = lane
		_held_at = now_ms
		_chord = false
		if chord_window_ms <= 0.0:
			_send()
		return true
	if lane != _held_lane:
		_chord = true
	return false


## Sends the held press once its window has passed without a second button.
func advance(now_ms: float) -> void:
	if _held_lane >= 0 and now_ms - _held_at >= chord_window_ms:
		if _chord:
			_clear()
		else:
			_send()


## True while a press waits out its window.
func is_holding() -> bool:
	return _held_lane >= 0


func _send() -> void:
	var lane := _held_lane
	var reaction := maxf(0.0, _held_at - _shown_at)
	_clear()
	pressed.emit(lane, reaction)


func _clear() -> void:
	_held_lane = -1
	_chord = false
