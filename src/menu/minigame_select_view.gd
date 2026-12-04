## "PILIH MINIGAME": every minigame as a striped tile in three columns,
## from the clickable prototype's Stage screen. Tapping a tile marks it
## (white and orange ring, a "Main" badge) and starts it. Shared by
## Main Sendiri and Lawan Bot; the pill in the header says which.
## Lives inside the menu screen, over the plain sky.
##
## Example:
##   var pick := MinigameSelectView.new(catalog, tr("UI_MENU_SOLO"))
##   pick.chosen.connect(func(id: String) -> void: print(id))
##   pick.back.connect(pick.queue_free)
##   add_child(pick)
class_name MinigameSelectView
extends Control

## The player tapped minigame [param id].
signal chosen(id: String)
## Back button, Back key or Escape.
signal back

const TILE_SIZE := Vector2(384, 116)
const COLUMN_GAP := 24
const GRID_TOP := 120.0
const GRID_WIDTH := 1200.0
const FADE_HEIGHT := 70.0

var catalog: MinigameCatalog

var _header: MenuHeader
var _tiles: Array[Tile] = []
var _selected := -1


## [param chip_text] is the mode pill ("Main Sendiri", "Lawan Bot · Sedang").
## [param selected_id] starts marked (the last minigame played), or "".
func _init(p_catalog: MinigameCatalog, chip_text: String, selected_id: String = "") -> void:
	catalog = p_catalog
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var stage := PlayUi.make_stage(self)
	_header = MenuHeader.new("UI_PICK_TITLE", chip_text)
	_header.position = Vector2(40, 26)
	_header.size = Vector2(GRID_WIDTH, PlayUi.TAP)
	_header.back_pressed.connect(func() -> void: back.emit())
	stage.add_child(_header)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, GRID_TOP)
	scroll.size = Vector2(GRID_WIDTH, 720.0 - GRID_TOP)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	stage.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", COLUMN_GAP)
	grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(grid)
	for i in catalog.count():
		var id := catalog.ids[i]
		var tile := Tile.new(id, catalog.color_of(i), catalog.shape_of(i), catalog.is_new(id))
		tile.custom_minimum_size = TILE_SIZE
		tile.pressed.connect(_on_tile.bind(i))
		UiSfxPlayer.mark(tile, UiSfxPlayer.Kind.SELECT)
		grid.add_child(tile)
		_tiles.append(tile)
	# The last row fades into the sky, as in the prototype.
	var fade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(PlayUi.BG, 0.0))
	g.set_color(1, PlayUi.BG)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 64
	fade.texture = tex
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = -FADE_HEIGHT
	add_child(fade)
	select(catalog.ids.find(selected_id))


func _ready() -> void:
	var first := _tiles[maxi(_selected, 0)] if not _tiles.is_empty() else null
	if first and get_viewport().gui_get_focus_owner() != null:
		first.grab_focus()


## Marks the tile at [param index] (-1 marks none) without starting it.
func select(index: int) -> void:
	_selected = index
	for i in _tiles.size():
		_tiles[i].selected = i == index


## The marked minigame's id, or "".
func selected_id() -> String:
	return catalog.ids[_selected] if _selected >= 0 else ""


## The Back key: leave the page. Returns true (the press is used up).
func handle_back() -> bool:
	back.emit()
	return true


func _on_tile(index: int) -> void:
	select(index)
	chosen.emit(catalog.ids[index])


## One minigame tile: diagonal stripes on its colour, a white round icon,
## the name in outlined capitals; marked tiles get a ring and "Main".
## Also the banner at the top of a round ([MinigameRoundView]).
##
## Example:
##   var t := MinigameSelectView.Tile.new(id, catalog.color_of(i), catalog.shape_of(i), false)
class Tile:
	extends Button

	const ICON_SIDE := 66.0
	const PAD := 22.0
	const STRIPE := 14.0
	const STRIPE_ALPHA := 0.14
	const NAME_SIZE := 36

	var selected: bool = false:
		set(value):
			selected = value
			_badge.visible = value
			queue_redraw()

	var _id: String
	var _color: Color
	var _shape: MinigameCatalog.Shape
	var _name: Label
	var _badge: PanelContainer

	func _init(id: String, color: Color, shape: MinigameCatalog.Shape, is_new: bool) -> void:
		_id = id
		_color = color
		_shape = shape
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_contents = true
		var clear := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(s, clear)
		var ring := PlayUi.focus_ring(0)
		ring.set_expand_margin_all(-4)
		ring.border_color = PlayUi.YELLOW
		add_theme_stylebox_override("focus", ring)

		_name = PlayUi.heading("", NAME_SIZE, PlayUi.WHITE)
		_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_name.add_theme_color_override("font_outline_color", PlayUi.PURPLE_DEEP)
		_name.add_theme_constant_override("outline_size", 10)
		_name.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
		_name.add_theme_constant_override("shadow_offset_x", 0)
		_name.add_theme_constant_override("shadow_offset_y", 4)
		_name.add_theme_constant_override("shadow_outline_size", 10)
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_name)

		_badge = PanelContainer.new()
		_badge.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.WHITE, Color(0, 0, 0, 0), 0, 999), 12, 1))
		_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var play := PlayIcon.new(PlayIcon.Kind.PLAY, PlayUi.ORANGE_DARK)
		play.custom_minimum_size = Vector2(12, 12)
		play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(play)
		row.add_child(PlayUi.heading("UI_PICK_PLAY", 16, PlayUi.ORANGE_DARK))
		_badge.add_child(row)
		_badge.visible = false
		add_child(_badge)

		if is_new:
			var tag := PlayUi.tag("UI_PICK_NEW", PlayUi.YELLOW, PlayUi.INK, 14, PlayUi.PURPLE_DEEP)
			tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			tag.offset_right = -12
			tag.offset_top = 10
			add_child(tag)

		mouse_entered.connect(func() -> void: self_modulate = Color(1.1, 1.1, 1.1))
		mouse_exited.connect(func() -> void: self_modulate = Color.WHITE)
		JJUi.press_feedback(self)
		_retext()

	func _notification(what: int) -> void:
		match what:
			NOTIFICATION_RESIZED:
				_layout()
			NOTIFICATION_TRANSLATION_CHANGED:
				if _name:
					_retext()

	func _retext() -> void:
		var shown := tr(MinigameCatalog.name_key(_id))
		_name.text = shown.to_upper()
		accessibility_name = shown
		_layout()

	func _layout() -> void:
		if _name == null:
			return
		var left := PAD + ICON_SIDE + 14.0
		var room := size.x - left - 16.0
		_name.add_theme_font_size_override("font_size", NAME_SIZE)
		PlayUi.fit_text(_name, room, 22)
		_name.position = Vector2(left, 0)
		_name.size = Vector2(room, size.y)
		_badge.reset_size()
		_badge.position = size - _badge.size - Vector2(16, 14)
		offset_transform_pivot = size * 0.5

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, _color)
		_draw_stripes(r)
		var c := Vector2(PAD + ICON_SIDE * 0.5, size.y * 0.5)
		var k := ICON_SIDE / 56.0
		draw_circle(c, 26.0 * k, PlayUi.WHITE, true, -1.0, true)
		draw_circle(c, 26.0 * k, PlayUi.PURPLE_DEEP, false, 4.0 * k, true)
		_draw_shape(c, k)
		if selected:
			draw_rect(r.grow(-3.0), PlayUi.WHITE, false, 6.0)
			draw_rect(r.grow(-8.5), PlayUi.ORANGE, false, 5.0)

	## Light bands at 135°, 14 px on and 14 px off, cut to the tile.
	func _draw_stripes(r: Rect2) -> void:
		var band := Color(1, 1, 1, STRIPE_ALPHA)
		var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var step := STRIPE * 2.0 * sqrt(2.0)
		var w := STRIPE * sqrt(2.0)
		var reach := r.size.x + r.size.y
		var d := 0.0
		while d < reach:
			# A band between the lines x + y = d and x + y = d + w.
			var band_poly := PackedVector2Array([
				Vector2(d, 0), Vector2(d + w, 0), Vector2(d + w - reach, reach), Vector2(d - reach, reach)])
			for piece in Geometry2D.intersect_polygons(box, band_poly):
				draw_colored_polygon(piece, band)
			d += step

	func _draw_shape(c: Vector2, k: float) -> void:
		var pts: PackedVector2Array
		match _shape:
			MinigameCatalog.Shape.CIRCLE:
				draw_circle(c, 18.0 * k, _color, true, -1.0, true)
				draw_circle(c, 18.0 * k, PlayUi.PURPLE_DEEP, false, 3.0 * k, true)
				return
			MinigameCatalog.Shape.SQUARE:
				var sb := PlayUi.box(_color, PlayUi.PURPLE_DEEP, int(round(3.0 * k)), int(round(6.0 * k)))
				draw_style_box(sb, Rect2(c - Vector2(16, 16) * k, Vector2(32, 32) * k))
				return
			MinigameCatalog.Shape.TRIANGLE:
				pts = PackedVector2Array([Vector2(0, -20), Vector2(19, 14), Vector2(-19, 14)])
			_:
				pts = PackedVector2Array([Vector2(-18, -6), Vector2(0, -20), Vector2(18, -6), Vector2(11, 16), Vector2(-11, 16)])
		for i in pts.size():
			pts[i] = c + pts[i] * k
		draw_colored_polygon(pts, _color)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, PlayUi.PURPLE_DEEP, 3.0 * k, true)
