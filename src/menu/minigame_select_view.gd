## "PILIH MINIGAME": every minigame as a striped card in three turning
## columns, from the clickable prototype's Stage screen. Minigame i sits in
## column i % 3; each column loops without end and all three turn together,
## one card (116 px) per step. One card is picked: the middle one of the
## active column, lifted with a yellow ring and glow; the rest sit in the
## dark. Tap a card above or below to turn to it, the middle of another
## column to make that column active, the picked card to start it. The
## wheel, a vertical swipe and the arrow keys turn too; Enter starts.
## Shared by Main Sendiri and Lawan Bot; the pill in the header says which.
## Lives inside the menu screen, over its own backdrop: the purple maze with
## the logo tiles (the title intro's maze).
##
## Example:
##   var pick := MinigameSelectView.new(catalog, tr("UI_MENU_SOLO"))
##   pick.chosen.connect(func(id: String) -> void: print(id))
##   pick.back.connect(pick.queue_free)
##   add_child(pick)
class_name MinigameSelectView
extends Control

## The player started minigame [param id].
signal chosen(id: String)
## Back button, Back key or Escape.
signal back

const BACKDROP_PATH := "res://assets/images/intro/maze.png"
const HEADER_POS := Vector2(40, 26)
## The prototype's small header: 32 px title, 46 px back button.
const TITLE_SIZE := 32
const TITLE_OUTLINE := 7
const TITLE_DROP := 4
const BACK_SIDE := 46
const COLUMNS := 3
const COLS_POS := Vector2(40, 104)
const COLS_SIZE := Vector2(1200, 616)
const COLUMN_GAP := 24.0
## Space between a column's edge and its cards, room for the lift and ring.
const CARD_INSET := 12.0
const STEP := 116.0
## Cards drawn per column: the picked row and four either side.
const REACH := 4
## Track offset that puts row 0 in the middle of the column.
const TRACK_BASE := COLS_SIZE.y * 0.5 - (REACH * STEP + STEP * 0.5)
const TURN_TIME := 0.2
const WHEEL_GAP_MS := 130
## Drag distance that counts as one step of a swipe.
const SWIPE_STEP := STEP * 0.5
## Drag distance after which a press is a swipe, not a tap.
const DRAG_SLOP := 12.0

var catalog: MinigameCatalog

var _header: MenuHeader
var _cols_box: Control
## Catalog indices per column.
var _cols: Array[PackedInt32Array] = []
## Row in each column shown in the middle (wraps).
var _pos := PackedInt32Array([0, 0, 0])
var _active := 1
var _tracks: Array[Control] = []
## Per column, REACH * 2 + 1 cards top to bottom; rotated as it turns.
var _cards: Array = []
var _track_tweens: Array[Tween] = [null, null, null]
var _last_wheel := 0
var _press_y := 0.0
var _drag_rest := 0.0
var _pressing := false
var _dragging := false


## [param chip_text] is the mode pill ("Main Sendiri", "Lawan Bot · Sedang").
## [param selected_id] starts picked (the last minigame played), or "" for
## the middle of the second row.
func _init(p_catalog: MinigameCatalog, chip_text: String, selected_id: String = "") -> void:
	catalog = p_catalog
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var backdrop := TextureRect.new()
	backdrop.texture = load(BACKDROP_PATH)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	var stage := PlayUi.make_stage(self)
	_header = MenuHeader.new("UI_PICK_TITLE", chip_text, TITLE_SIZE, BACK_SIDE, TITLE_OUTLINE, TITLE_DROP)
	_header.position = HEADER_POS
	_header.size = Vector2(COLS_SIZE.x, BACK_SIDE)
	_header.back_pressed.connect(func() -> void: back.emit())
	stage.add_child(_header)

	for c in COLUMNS:
		_cols.append(PackedInt32Array())
	for i in catalog.count():
		_cols[i % COLUMNS].append(i)

	_cols_box = Control.new()
	_cols_box.position = COLS_POS
	_cols_box.size = COLS_SIZE
	_cols_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_cols_box)
	var col_w := (COLS_SIZE.x - COLUMN_GAP * (COLUMNS - 1)) / COLUMNS
	for c in COLUMNS:
		var col := Control.new()
		col.position = Vector2(c * (col_w + COLUMN_GAP), 0)
		col.size = Vector2(col_w, COLS_SIZE.y)
		col.clip_contents = true
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cols_box.add_child(col)
		var track := Control.new()
		track.position = Vector2(CARD_INSET, TRACK_BASE)
		track.size = Vector2(col_w - CARD_INSET * 2, STEP * (REACH * 2 + 1))
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(track)
		_tracks.append(track)
		var row: Array[Tile] = []
		for k in REACH * 2 + 1:
			var card := Tile.new("", Color.BLACK, MinigameCatalog.Shape.CIRCLE)
			card.name_of = catalog.name_of
			card.focus_mode = Control.FOCUS_NONE
			# The picker plays the cards' sounds itself (_on_card): a tap that
			# only moves the pick must not sound like entering the game.
			UiSfxPlayer.mark(card, UiSfxPlayer.Kind.NONE)
			card.position = Vector2(0, k * STEP)
			card.size = Vector2(track.size.x, STEP)
			card.pressed.connect(_on_card_pressed.bind(c, card))
			track.add_child(card)
			row.append(card)
		_cards.append(row)
	select(catalog.ids.find(selected_id))


func _ready() -> void:
	# The cards turn on the arrow keys; nothing else on the page holds focus.
	var owner_now := get_viewport().gui_get_focus_owner()
	if owner_now:
		owner_now.release_focus()


## Picks the minigame at catalog [param index] without starting it or
## animating; -1 picks the middle of the second row.
func select(index: int) -> void:
	if index < 0 or index >= catalog.count():
		_active = mini(1, catalog.count() - 1) if catalog.count() > 0 else 0
		_pos.fill(1)
	else:
		_active = index % COLUMNS
		@warning_ignore("integer_division")
		_pos.fill(index / COLUMNS)
	for c in COLUMNS:
		_fill(c)
		_slide(c, 0.0)
	_restate()


## The picked minigame's id, or "" when the catalog is empty.
func selected_id() -> String:
	var i := _picked_index()
	return catalog.ids[i] if i >= 0 else ""


## The Back key: leave the page. Returns true (the press is used up).
func handle_back() -> bool:
	back.emit()
	return true


## Turns every column [param steps] rows (down the list when positive) and
## makes column [param column] the active one.
func turn(column: int, steps: int) -> void:
	if steps == 0:
		return
	_active = column
	for c in COLUMNS:
		_pos[c] += steps
		_scroll(c, steps)
		_slide(c, steps * STEP)
	_restate()
	_sfx(UiSfxPlayer.Kind.TURN_RIGHT if steps > 0 else UiSfxPlayer.Kind.TURN_LEFT)


func _sfx(kind: UiSfxPlayer.Kind) -> void:
	if is_inside_tree():
		UiSfxPlayer.play_in(get_tree(), kind)


func _picked_index() -> int:
	var list := _cols[_active] if _active < _cols.size() else PackedInt32Array()
	if list.is_empty():
		return -1
	return list[posmod(_pos[_active], list.size())]


## Puts the right minigame on every card of column [param c].
func _fill(c: int) -> void:
	var row: Array = _cards[c]
	for k in row.size():
		_show_row(c, row[k], k)


## Shows on [param card] the minigame [param k] rows down the column.
func _show_row(c: int, card: Tile, k: int) -> void:
	var list := _cols[c]
	if list.is_empty():
		card.visible = false
		return
	var i := list[posmod(_pos[c] + k - REACH, list.size())]
	card.visible = true
	card.set_minigame(catalog.ids[i], catalog.color_of(i), catalog.shape_of(i), catalog.art_of(i), catalog.art_dim_of(i))


## Turns column [param c] by [param steps] rows after [member _pos] moved:
## the cards that leave one end go round to the other and only they get a
## new minigame, so a step re-texts and redraws one card, not nine.
func _scroll(c: int, steps: int) -> void:
	var row: Array = _cards[c]
	var n := row.size()
	if absi(steps) >= n:
		_fill(c)
		return
	var cut := steps if steps > 0 else n + steps
	row = row.slice(cut) + row.slice(0, cut)
	_cards[c] = row
	for k in n:
		(row[k] as Tile).position.y = k * STEP
	var fresh := range(n - steps, n) if steps > 0 else range(0, -steps)
	for k: int in fresh:
		_show_row(c, row[k], k)


## Slides column [param c] in from [param shift] px below (negative: above).
func _slide(c: int, shift: float) -> void:
	var track := _tracks[c]
	if _track_tweens[c]:
		_track_tweens[c].kill()
	if shift == 0.0 or JJUi.reduce_motion():
		track.position.y = TRACK_BASE
		return
	track.position.y = TRACK_BASE + shift
	_track_tweens[c] = track.create_tween().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_track_tweens[c].tween_property(track, "position:y", TRACK_BASE, TURN_TIME)


## Lifts the picked card and dims the rest. The cards' setters skip
## unchanged values, so only the old and new picks redraw.
func _restate() -> void:
	for c in COLUMNS:
		var row: Array = _cards[c]
		for k in row.size():
			var card: Tile = row[k]
			var picked := c == _active and k == REACH
			card.selected = picked
			card.dimmed = not picked


func _on_card_pressed(c: int, card: Tile) -> void:
	_on_card(c, (_cards[c] as Array).find(card) - REACH)


func _on_card(c: int, k: int) -> void:
	if k == 0 and c == _active:
		var i := _picked_index()
		if i >= 0:
			_sfx(UiSfxPlayer.Kind.SELECT)
			chosen.emit(catalog.ids[i])
	elif k == 0:
		_active = c
		_restate()
	else:
		turn(c, k)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var mb := event as InputEventMouseButton
	if mb:
		_on_mouse_button(mb)
		return
	var mm := event as InputEventMouseMotion
	if mm:
		_on_mouse_motion(mm)
		return
	if not event is InputEventKey:
		return
	if event.is_action_pressed("ui_down", true):
		turn(_active, 1)
	elif event.is_action_pressed("ui_up", true):
		turn(_active, -1)
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_left", true):
		_active = posmod(_active + (1 if event.is_action("ui_right") else -1), COLUMNS)
		_restate()
	elif event.is_action_pressed("ui_accept"):
		var i := _picked_index()
		if i >= 0:
			_sfx(UiSfxPlayer.Kind.SELECT)
			chosen.emit(catalog.ids[i])
	else:
		return
	get_viewport().set_input_as_handled()


func _on_mouse_button(mb: InputEventMouseButton) -> void:
	var col := _column_at(mb.global_position)
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP:
			if not mb.pressed or col < 0:
				return
			var now := Time.get_ticks_msec()
			if now - _last_wheel < WHEEL_GAP_MS:
				return
			_last_wheel = now
			turn(col, 1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressing = col >= 0
				_dragging = false
				_press_y = mb.global_position.y
				_drag_rest = 0.0
			else:
				_pressing = false
				if _dragging:
					# The card under the finger must not count this as a tap.
					_set_cards_disabled.call_deferred(false)


func _on_mouse_motion(mm: InputEventMouseMotion) -> void:
	if not _pressing or not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	if not _dragging:
		if absf(mm.global_position.y - _press_y) < DRAG_SLOP:
			return
		_dragging = true
		_set_cards_disabled(true)
	_drag_rest += mm.relative.y
	var col := _column_at(mm.global_position)
	while absf(_drag_rest) >= SWIPE_STEP:
		# Finger up: the list runs on (down the list), as a scroll would.
		var d := -1 if _drag_rest > 0.0 else 1
		_drag_rest += d * SWIPE_STEP
		turn(col if col >= 0 else _active, d)


func _set_cards_disabled(off: bool) -> void:
	for row in _cards:
		for card in row:
			(card as Tile).disabled = off


## The column under [param p] (global), or -1.
func _column_at(p: Vector2) -> int:
	for c in _tracks.size():
		var col := _tracks[c].get_parent() as Control
		var local := col.get_global_transform_with_canvas().affine_inverse() * p
		if Rect2(Vector2.ZERO, col.size).has_point(local):
			return c
	return -1


## One minigame card: diagonal stripes on its colour, a white round icon,
## the name in outlined capitals. A picked card lifts with a yellow ring and
## a glow; a dimmed one is darkened and greyed the way the prototype's CSS
## does it ([constant DIM_BRIGHTNESS], [constant DIM_SATURATION]).
## Also the banner at the top of a round ([MinigameRoundView]).
## A minigame with art ([method MinigameCatalog.art_of]) shows its baked
## card picture instead of stripes, icon and name; MELEDAK's and TOTEM's
## cards are drawn live ([MeledakCardArt], [TotemCardArt]).
##
## Example:
##   var t := MinigameSelectView.Tile.new(id, catalog.color_of(i), catalog.shape_of(i), catalog.art_of(i), catalog.art_dim_of(i))
##   t.name_of = catalog.name_of
class Tile:
	extends Button

	const ICON_SIDE := 66.0
	const PAD := 22.0
	const STRIPE := 14.0
	const STRIPE_ALPHA := 0.14
	const NAME_SIZE := 36
	const LIFT := 1.04
	const LIFT_TIME := 0.18
	const RING := 5.0
	const GLOW := 34.0
	const GLOW_ALPHA := 0.6
	## CSS filter of a card that is not picked: brightness(.32) saturate(.55).
	const DIM_BRIGHTNESS := 0.32
	const DIM_SATURATION := 0.55

	var selected: bool = false:
		set(value):
			if value == selected:
				return
			selected = value
			z_index = 1 if value else 0
			_lift(value)
			if _live:
				_live.set("selected", value)
			queue_redraw()

	## Darkened and greyed, for cards that are not picked.
	var dimmed: bool = false:
		set(value):
			if value == dimmed:
				return
			dimmed = value
			_recolor_name()
			if _live:
				_live.set("dimmed", value)
			queue_redraw()

	## id -> shown name ([method MinigameCatalog.name_of]); unset: the
	## translation of the name key.
	var name_of: Callable:
		set(value):
			name_of = value
			if _name:
				_retext()

	## Fitted name size by "text|room": the same names come round again
	## and again as the columns turn.
	static var _fit_cache := {}
	## Stripe triangles by card size: [points, indices, colours, dim colours].
	static var _stripe_cache := {}

	var _id: String
	var _color: Color
	var _shape: MinigameCatalog.Shape
	var _art: Texture2D
	var _art_dim: Texture2D
	var _name: Label
	var _lift_tween: Tween
	## The live card ([MeledakCardArt] or [TotemCardArt]), made the first
	## time this tile shows that minigame; [member _live_id] says whose.
	var _live: Control
	var _live_id := ""

	func _init(id: String, color: Color, shape: MinigameCatalog.Shape, art: Texture2D = null,
			art_dim: Texture2D = null) -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var clear := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(s, clear)
		var ring := PlayUi.focus_ring(0)
		ring.set_expand_margin_all(-4)
		ring.border_color = PlayUi.YELLOW
		add_theme_stylebox_override("focus", ring)

		_name = PlayUi.heading("", NAME_SIZE, PlayUi.WHITE)
		_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_name.add_theme_constant_override("outline_size", 10)
		_name.add_theme_constant_override("shadow_offset_x", 0)
		_name.add_theme_constant_override("shadow_offset_y", 4)
		_name.add_theme_constant_override("shadow_outline_size", 10)
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_name)
		_recolor_name()

		mouse_entered.connect(func() -> void: self_modulate = Color(1.1, 1.1, 1.1))
		mouse_exited.connect(func() -> void: self_modulate = Color.WHITE)
		JJUi.press_feedback(self)
		set_minigame(id, color, shape, art, art_dim)

	## Shows minigame [param id] on this card (cards are reused as the
	## columns turn). With [param art] (baked, see
	## [method MinigameCatalog.art_of]) the card is that picture instead of
	## icon + name; [param art_dim] is shown while dimmed.
	func set_minigame(id: String, color: Color, shape: MinigameCatalog.Shape, art: Texture2D = null,
			art_dim: Texture2D = null) -> void:
		if id == _id and color == _color and shape == _shape and art == _art and art_dim == _art_dim:
			return
		_id = id
		_color = color
		_shape = shape
		_art = art
		_art_dim = art_dim
		# The baked card is 2x the design size: mipmaps keep it smooth smaller.
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if art else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		var live := MinigameCatalog.LIVE_ART_IDS.has(id)
		if live and _live_id != id:
			# Cards are reused as the columns turn: swap in this one's art.
			if _live:
				_live.queue_free()
			if id == "totem":
				_live = TotemCardArt.new()
			else:
				_live = MeledakCardArt.new()
			_live_id = id
			add_child(_live)
			move_child(_live, 0)
			_live.size = size
			_live.set("selected", selected)
			_live.set("dimmed", dimmed)
		if _live:
			_live.visible = live
		_name.visible = art == null and not live
		_retext()
		queue_redraw()

	## [param c] as this card shows it: through [method dim] when dimmed.
	func tint(c: Color) -> Color:
		return dim(c) if dimmed else c

	## [param c] through the prototype's dim filter. CSS order: brightness,
	## then saturate (its luminance matrix), in sRGB.
	static func dim(c: Color) -> Color:
		var r := c.r * DIM_BRIGHTNESS
		var g := c.g * DIM_BRIGHTNESS
		var b := c.b * DIM_BRIGHTNESS
		var s := DIM_SATURATION
		return Color(
			(0.213 + 0.787 * s) * r + (0.715 - 0.715 * s) * g + (0.072 - 0.072 * s) * b,
			(0.213 - 0.213 * s) * r + (0.715 + 0.285 * s) * g + (0.072 - 0.072 * s) * b,
			(0.213 - 0.213 * s) * r + (0.715 - 0.715 * s) * g + (0.072 + 0.928 * s) * b,
			c.a)

	func _notification(what: int) -> void:
		match what:
			NOTIFICATION_RESIZED:
				_layout()
				if _live:
					_live.size = size
			NOTIFICATION_TRANSLATION_CHANGED:
				if _name:
					_retext()

	func _recolor_name() -> void:
		_name.add_theme_color_override("font_color", tint(PlayUi.WHITE))
		_name.add_theme_color_override("font_outline_color", tint(PlayUi.PURPLE_DEEP))
		_name.add_theme_color_override("font_shadow_color", tint(PlayUi.PURPLE_DEEP))

	func _retext() -> void:
		var shown := ""
		if not _id.is_empty():
			shown = name_of.call(_id) if name_of.is_valid() else tr(MinigameCatalog.name_key(_id))
		_name.text = shown.to_upper()
		if _live:
			_live.set("title", shown)
		accessibility_name = shown
		_layout()

	func _layout() -> void:
		if _name == null:
			return
		var left := PAD + ICON_SIDE + 14.0
		var room := size.x - left - 16.0
		var key := "%s|%d" % [_name.text, int(room)]
		if _fit_cache.has(key):
			_name.add_theme_font_size_override("font_size", _fit_cache[key])
		else:
			_name.add_theme_font_size_override("font_size", NAME_SIZE)
			PlayUi.fit_text(_name, room, 22)
			_fit_cache[key] = _name.get_theme_font_size("font_size")
		_name.position = Vector2(left, 0)
		_name.size = Vector2(room, size.y)
		offset_transform_pivot = size * 0.5
		pivot_offset = size * 0.5

	func _lift(on: bool) -> void:
		if _lift_tween:
			_lift_tween.kill()
		var to := Vector2.ONE * (LIFT if on else 1.0)
		if not is_inside_tree() or JJUi.reduce_motion():
			scale = to
			return
		_lift_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_lift_tween.tween_property(self, "scale", to, LIFT_TIME)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if selected:
			_draw_glow(r)
		if _live and _live.visible:
			if selected:
				draw_rect(r.grow(RING * 0.5), PlayUi.YELLOW, false, RING)
			return
		draw_rect(r, tint(_color))
		if _art:
			# Baked for the picker's card shape; a wider card (the round's
			# banner) shows it at the left on the card's own colour.
			var art := _art_dim if dimmed and _art_dim else _art
			var w := size.y * art.get_width() / float(art.get_height())
			draw_texture_rect(art, Rect2(0, 0, minf(w, size.x), size.y), false)
			if selected:
				draw_rect(r.grow(RING * 0.5), PlayUi.YELLOW, false, RING)
			return
		_draw_stripes(r)
		var c := Vector2(PAD + ICON_SIDE * 0.5, size.y * 0.5)
		var k := ICON_SIDE / 56.0
		draw_circle(c, 26.0 * k, tint(PlayUi.WHITE), true, -1.0, true)
		draw_circle(c, 26.0 * k, tint(PlayUi.PURPLE_DEEP), false, 4.0 * k, true)
		_draw_shape(c, k)
		if selected:
			draw_rect(r.grow(RING * 0.5), PlayUi.YELLOW, false, RING)

	## A soft yellow halo outside the ring, fading over [constant GLOW] px.
	func _draw_glow(r: Rect2) -> void:
		var bands := 8
		var w := GLOW / bands
		for i in bands:
			var t := float(i) / bands
			var a := GLOW_ALPHA * 0.35 * (1.0 - t) * (1.0 - t)
			draw_rect(r.grow(RING + w * (i + 0.5)), Color(PlayUi.YELLOW, a), false, w)

	## Light bands at 135°, 14 px on and 14 px off, cut to the card: one
	## triangle batch, worked out once per card size.
	func _draw_stripes(r: Rect2) -> void:
		var mesh: Array = _stripe_cache.get(r.size, [])
		if mesh.is_empty():
			mesh = _stripe_mesh(r.size)
			_stripe_cache[r.size] = mesh
		var pts: PackedVector2Array = mesh[0]
		if pts.is_empty():
			return
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), mesh[1], pts, mesh[3] if dimmed else mesh[2])

	## The stripe triangles for a card of [param size]: points, indices, and
	## the per-point colours bright and dimmed.
	static func _stripe_mesh(size: Vector2) -> Array:
		var pts := PackedVector2Array()
		var idx := PackedInt32Array()
		var box := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		var step := STRIPE * 2.0 * sqrt(2.0)
		var w := STRIPE * sqrt(2.0)
		var reach := size.x + size.y
		var d := 0.0
		while d < reach:
			# A band between the lines x + y = d and x + y = d + w.
			var band_poly := PackedVector2Array([
				Vector2(d, 0), Vector2(d + w, 0), Vector2(d + w - reach, reach), Vector2(d - reach, reach)])
			for piece in Geometry2D.intersect_polygons(box, band_poly):
				var base := pts.size()
				for t in Geometry2D.triangulate_polygon(piece):
					idx.append(base + t)
				pts.append_array(piece)
			d += step
		var bright := PackedColorArray()
		bright.resize(pts.size())
		bright.fill(Color(1, 1, 1, STRIPE_ALPHA))
		var dark := PackedColorArray()
		dark.resize(pts.size())
		dark.fill(Color(dim(PlayUi.WHITE), STRIPE_ALPHA))
		return [pts, idx, bright, dark]

	func _draw_shape(c: Vector2, k: float) -> void:
		var fill := tint(_color)
		var ink := tint(PlayUi.PURPLE_DEEP)
		var pts: PackedVector2Array
		match _shape:
			MinigameCatalog.Shape.CIRCLE:
				draw_circle(c, 18.0 * k, fill, true, -1.0, true)
				draw_circle(c, 18.0 * k, ink, false, 3.0 * k, true)
				return
			MinigameCatalog.Shape.SQUARE:
				var sb := PlayUi.box(fill, ink, int(round(3.0 * k)), int(round(6.0 * k)))
				draw_style_box(sb, Rect2(c - Vector2(16, 16) * k, Vector2(32, 32) * k))
				return
			MinigameCatalog.Shape.TRIANGLE:
				pts = PackedVector2Array([Vector2(0, -20), Vector2(19, 14), Vector2(-19, 14)])
			_:
				pts = PackedVector2Array([Vector2(-18, -6), Vector2(0, -20), Vector2(18, -6), Vector2(11, 16), Vector2(-11, 16)])
		for i in pts.size():
			pts[i] = c + pts[i] * k
		draw_colored_polygon(pts, fill)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, ink, 3.0 * k, true)
