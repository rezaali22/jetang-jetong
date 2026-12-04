## The mode cards on the menu as a ring that turns: the cards ride an
## oval, one at the front, full size, and the only one that takes presses;
## the others further round, smaller, darker, lower, tipped outwards and
## turned a little away. Turning swings a card in along the arc (one sound
## sliding right, another sliding left) while the one it replaces swings back round, passing
## behind. Every card floats, bobbing out of step with the others over a
## soft shadow on the ground that shrinks and fades as the card rises.
## Numbers follow the prototype's mode carousel (side cards 400 px out,
## 0.72 size, 26 px down, tipped 4°, turned 24°, 62% bright).
##
## Drag sideways and the ring follows the finger, then settles on the
## nearest card; roll the mouse wheel, press left/right, or tap a card at
## the back to bring it round. It wraps around.
##
## Hover differs by place: the front card lifts a little, a card at the back
## lights up to say it can be tapped.
##
## A drag that starts on a button ends on it too, so the card's own
## handlers ask [method accepts_press] before acting.
##
## Example:
##   var carousel := ModeCarousel.new(Vector2(430, 420))
##   carousel.add_card(solo_card, tr("UI_MENU_SOLO"))
##   carousel.add_card(group_card, tr("UI_MENU_GROUP"))
##   add_child(carousel)
##   start.pressed.connect(func() -> void:
##       if carousel.accepts_press():
##           _start_solo())
class_name ModeCarousel
extends Control

## A different card came to the front.
signal front_changed(index: int)

## With three cards a side card sits a quarter of the way from the far
## back to the front (depth 0.25) and sin(120°) of the half-width across;
## the "back" values below are chosen so the side card lands on the
## prototype's numbers.
## Half the oval's width: puts a side card's centre 400 px out.
const ORBIT_X := 461.9
## Scale at the far back (side card 0.72); the front is 1.
const BACK_SCALE := 0.627
## Horizontal squash at the far back, standing in for the prototype's
## 24° turn away (side card cos 24° = 0.91).
const BACK_SQUASH := 0.88
## Tint at the far back (side card about 62% bright, a little purple).
const BACK_TINT := Color(0.47, 0.45, 0.55)
## How much lower the far back sits (side card 26 px down).
const BACK_DROP := 34.7
## Tip outwards, at full sideways reach (side card 4°).
const SIDE_TILT_DEG := 4.62
## Floating: rise at the top of the bob, and one bob's length in seconds;
## each card is a third of a bob behind the one before.
const FLOAT_RISE := 12.0
const FLOAT_PERIOD := 3.3
## The ground shadow: an ellipse this size, this far below the card's
## bottom edge, at this darkness; at the top of the bob it is this much
## smaller and fainter.
const SHADOW_SIZE := Vector2(280, 28)
const SHADOW_BELOW := 10.0
const SHADOW_COLOR := Color(0.078, 0.031, 0.169, 0.55)
const SHADOW_RISEN_SCALE := 0.8
const SHADOW_RISEN_ALPHA := 0.6
## Multiplies the back tint while a back card is hovered (62% -> 78%).
const SIDE_HOVER_TINT := Color(1.26, 1.26, 1.26)
const FRONT_HOVER_LIFT := 8.0
const FRONT_HOVER_SCALE := 1.02
const TURN_TIME := 0.55
const HOVER_TIME := 0.12
## Dragging this far turns the ring by one card.
const DRAG_PER_CARD := 340.0
## A drag shorter than this is still a tap.
const DRAG_START := 12.0
## A release after a drag this long turns at least one card, even if the
## ring was nearer its start.
const SWIPE_MIN := 60.0
## Gap between the cards' bottom edge and the dots (room for the shadow).
const DOTS_GAP := 62.0
const DOTS_HEIGHT := 10.0

## False while something covers the menu (Settings, the sign-in card), so
## drags, the wheel and arrow keys there leave the cards alone.
var enabled := true

var _card_size: Vector2
var _slots: Array[Control] = []
## Inside each slot: the card's bobbing holder, and the ground shadow.
var _floaters: Array[Control] = []
var _shadows: Array[Node2D] = []
var _cards: Array[Control] = []
var _covers: Array[Button] = []
var _names: PackedStringArray = []
var _front := 0
## Where the ring stands, in cards: card i is in front when this equals i
## (mod the count). Turning tweens it; dragging sets it.
var _phase := 0.0
## Where the running turn ends.
var _goal := 0.0
var _time := 0.0
var _depth: PackedFloat32Array = []
var _order: PackedInt32Array = []
var _hovered := -1
var _turn: Tween
var _hover_tweens: Dictionary = {}
var _pressing := false
var _dragging := false
var _press_at := Vector2.ZERO
var _press_phase := 0.0
var _swiped := false
var _dots: HBoxContainer


func _init(card_size: Vector2) -> void:
	_card_size = card_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, card_size.y + DOTS_GAP + DOTS_HEIGHT)


## Adds [param card] as the next card round. [param title] names it for
## screen readers while it waits at the back.
func add_card(card: Control, title: String) -> void:
	var i := _slots.size()
	var slot := Control.new()
	slot.size = _card_size
	slot.pivot_offset = _card_size * 0.5
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := _GroundShadow.new()
	shadow.position = Vector2(_card_size.x * 0.5, _card_size.y + SHADOW_BELOW + SHADOW_SIZE.y * 0.5)
	slot.add_child(shadow)
	var floater := Control.new()
	floater.size = _card_size
	floater.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(floater)
	card.size = _card_size
	card.pivot_offset = _card_size * 0.5
	# Wrapped labels measure tall before they know their width, and a
	# Control outside a container never shrinks back by itself.
	card.minimum_size_changed.connect(func() -> void: card.size = _card_size)
	floater.add_child(card)
	var cover := Button.new()
	cover.flat = true
	cover.focus_mode = Control.FOCUS_NONE
	cover.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cover.accessibility_name = title
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.pressed.connect(func() -> void:
		if accepts_press():
			show_card(i))
	slot.add_child(cover)
	add_child(slot)
	_slots.append(slot)
	_floaters.append(floater)
	_shadows.append(shadow)
	_cards.append(card)
	_covers.append(cover)
	_names.append(title)
	_depth.append(0.0)
	_order.append(i)
	_settle_front()
	_place()


## How many cards there are.
func count() -> int:
	return _slots.size()


## The index of the card in front (or turning to the front).
func front() -> int:
	return _front


## Every card, in the order they were added.
func get_cards() -> Array[Control]:
	return _cards.duplicate()


## The card in front.
func front_card() -> Control:
	return _cards[_front] if not _cards.is_empty() else null


## Brings card [param index] to the front the short way round, turning
## unless [param animated] is false.
func show_card(index: int, animated: bool = true) -> void:
	var n := _slots.size()
	if n == 0:
		return
	index = posmod(index, n)
	var step := posmod(index - _front, n)
	if step > int(n / 2.0):
		step -= n
	_turn_to(roundf(_target_phase()) + step, animated)


## Turns by [param step] cards: +1 brings the right-hand card to the front.
func turn(step: int) -> void:
	if _slots.is_empty():
		return
	_turn_to(roundf(_target_phase()) + step, true)


## False for the press that ends a drag: the finger was turning the ring,
## not tapping the button under it.
func accepts_press() -> bool:
	return not _swiped


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_place()


## Where the ring is heading: the running turn's end, or where it stands.
func _target_phase() -> float:
	return _goal if _turn and _turn.is_running() else _phase


func _turn_to(target: float, animated: bool) -> void:
	if _turn:
		_turn.kill()
	_set_hovered(-1)
	_goal = target
	var was := _front
	_front = posmod(int(target), _slots.size())
	if animated and _front != was:
		# A step back (-1) slides the cards right: the left-hand card comes in.
		var back := posmod(_front - was, _slots.size()) > _slots.size() / 2.0
		UiSfxPlayer.play_in(get_tree(),
				UiSfxPlayer.Kind.TURN_RIGHT if back else UiSfxPlayer.Kind.TURN_LEFT)
	if animated:
		_turn = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_turn.tween_property(self, "_phase", target, TURN_TIME)
		_turn.tween_callback(func() -> void: _set_hovered(_slot_under_mouse()))
	else:
		_phase = target
		_place()
	_settle_front()
	front_changed.emit(_front)


## Who takes presses and Tab, and the dots: set once per turn, not per frame.
func _settle_front() -> void:
	for i in _slots.size():
		var at_front := i == _front
		_covers[i].visible = not at_front
		_set_buttons_focusable(_cards[i], at_front)
	_update_dots()


## Puts every card on the ring for the current phase and time.
func _place() -> void:
	var n := _slots.size()
	if n == 0:
		return
	for i in n:
		var a := (float(i) - _phase) * TAU / n
		var d := (1.0 + cos(a)) * 0.5
		var slot := _slots[i]
		slot.position = Vector2(size.x * 0.5 - _card_size.x * 0.5 + sin(a) * ORBIT_X,
				lerpf(BACK_DROP, 0.0, d))
		var s := lerpf(BACK_SCALE, 1.0, d)
		slot.scale = Vector2(s * lerpf(BACK_SQUASH, 1.0, d), s)
		slot.rotation = sin(a) * deg_to_rad(SIDE_TILT_DEG)
		slot.modulate = BACK_TINT.lerp(Color.WHITE, d)
		# 0 resting, 1 at the top of the bob; a third of a bob apart.
		var up := 0.5 - 0.5 * cos(TAU * (_time + i * FLOAT_PERIOD / 3.0) / FLOAT_PERIOD)
		_floaters[i].position.y = -FLOAT_RISE * up
		var shadow := _shadows[i]
		shadow.scale = Vector2.ONE * lerpf(1.0, SHADOW_RISEN_SCALE, up)
		shadow.modulate.a = lerpf(1.0, SHADOW_RISEN_ALPHA, up)
		_depth[i] = d
	# Nearest last, so it draws on top and takes the pointer first.
	var changed := false
	for k in range(1, n):
		var j := k
		while j > 0 and _depth[_order[j - 1]] > _depth[_order[j]]:
			var t := _order[j]
			_order[j] = _order[j - 1]
			_order[j - 1] = t
			j -= 1
			changed = true
	if changed:
		for k in n:
			move_child(_slots[_order[k]], k)


func _input(event: InputEvent) -> void:
	if _slots.is_empty() or not enabled or not is_visible_in_tree():
		_pressing = false
		_dragging = false
		_set_hovered(-1)
		return
	if event is InputEventMouseMotion:
		_on_mouse_motion()
	elif event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and not is_ancestor_of(focus):
			return
		turn(-1 if event.is_action_pressed("ui_left") else 1)
		get_viewport().set_input_as_handled()
		if focus != null:
			_focus_front()


func _on_mouse_motion() -> void:
	if not _pressing:
		_set_hovered(_slot_under_mouse())
		return
	var dx := get_global_mouse_position().x - _press_at.x
	if not _dragging and absf(dx) >= DRAG_START:
		_dragging = true
		if _turn:
			_turn.kill()
		_set_hovered(-1)
	if _dragging:
		# Dragging left pulls the right-hand card in.
		_phase = _press_phase - dx / DRAG_PER_CARD
		_place()


func _on_mouse_button(e: InputEventMouseButton) -> void:
	var over := get_global_rect().has_point(get_global_mouse_position())
	match e.button_index:
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				_pressing = over
				_dragging = false
				_press_at = get_global_mouse_position()
				_press_phase = _phase
			elif _pressing:
				_pressing = false
				if _dragging:
					_dragging = false
					# The button under the finger hears this release next.
					_swiped = true
					set_deferred("_swiped", false)
					_release_drag(get_global_mouse_position().x - _press_at.x)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
			if not e.pressed or not over:
				return
			get_viewport().set_input_as_handled()
			# One notch, one card: a wheel sends a burst of events.
			if _turn and _turn.is_running():
				return
			var back := e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]
			turn(-1 if back else 1)


## Settles on the nearest card; a real swipe always moves at least one.
func _release_drag(dx: float) -> void:
	var start := roundf(_press_phase)
	var target := roundf(_phase)
	if target == start and absf(dx) >= SWIPE_MIN:
		target = start + (-1.0 if dx > 0.0 else 1.0)
	_turn_to(target, true)


## The top-most card under the pointer, or -1.
func _slot_under_mouse() -> int:
	var at := get_global_mouse_position()
	for k in range(_order.size() - 1, -1, -1):
		var i := _order[k]
		var slot := _slots[i]
		var local := slot.get_global_transform().affine_inverse() * at
		if Rect2(Vector2.ZERO, slot.size).has_point(local):
			return i
	return -1


func _set_hovered(index: int) -> void:
	if index == _hovered:
		return
	if _hovered >= 0 and _hovered < _cards.size():
		_hover_card(_hovered, false)
	_hovered = index
	if _hovered >= 0:
		_hover_card(_hovered, true)


func _hover_card(index: int, on: bool) -> void:
	var card := _cards[index]
	var at_front := index == _front
	if _hover_tweens.has(index):
		(_hover_tweens[index] as Tween).kill()
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hover_tweens[index] = t
	var lift := on and at_front
	t.tween_property(card, "position:y", -FRONT_HOVER_LIFT if lift else 0.0, HOVER_TIME)
	t.tween_property(card, "scale", Vector2.ONE * (FRONT_HOVER_SCALE if lift else 1.0), HOVER_TIME)
	t.tween_property(card, "modulate", SIDE_HOVER_TINT if on and not at_front else Color.WHITE, HOVER_TIME)


## Buttons on the back cards stay out of the Tab order.
func _set_buttons_focusable(node: Node, on: bool) -> void:
	for child in node.get_children():
		if child is BaseButton:
			var b := child as BaseButton
			b.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
			if not on and b.has_focus():
				b.release_focus()
		_set_buttons_focusable(child, on)


## The soft shadow on the ground under a floating card: a radial fade
## stretched into an ellipse, centred on its position. A [Node2D], so
## scaling it every frame does not redraw it (scaling a Control does).
class _GroundShadow:
	extends Node2D

	static var _fade: GradientTexture2D

	func _init() -> void:
		if _fade == null:
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 1.0])
			g.colors = PackedColorArray([SHADOW_COLOR, Color(SHADOW_COLOR, 0.0)])
			_fade = GradientTexture2D.new()
			_fade.gradient = g
			_fade.fill = GradientTexture2D.FILL_RADIAL
			_fade.fill_from = Vector2(0.5, 0.5)
			_fade.fill_to = Vector2(1.0, 0.5)

	func _draw() -> void:
		draw_texture_rect(_fade, Rect2(-SHADOW_SIZE * 0.5, SHADOW_SIZE), false)


func _focus_front() -> void:
	var first := _first_button(_cards[_front])
	if first:
		first.grab_focus()


func _first_button(node: Node) -> BaseButton:
	for child in node.get_children():
		if child is BaseButton:
			return child
		var found := _first_button(child)
		if found:
			return found
	return null


func _update_dots() -> void:
	if _dots:
		_dots.queue_free()
	var label := "%s, %d/%d" % [_names[_front], _front + 1, _slots.size()]
	_dots = PlayUi.step_dots(_front, _slots.size(), label)
	_dots.anchor_left = 0.0
	_dots.anchor_right = 1.0
	_dots.offset_top = _card_size.y + DOTS_GAP
	_dots.offset_bottom = _dots.offset_top + DOTS_HEIGHT
	add_child(_dots)
