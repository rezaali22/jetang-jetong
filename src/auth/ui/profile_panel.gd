## Step 3 for a new player (and for guests): pick a jagoan and a nickname.
## Both come pre-filled (the nickname from the Google name, or the dice), so
## a player who likes what they see is one tap from playing.
class_name ProfilePanel
extends AuthPanel

signal character_picked(id: String)
signal nickname_edited(text: String)
signal dice_rolled
signal submitted(nickname: String, character_id: String, button: Button)

## The visible top of each sticker in a tile (the head and shoulders).
const PORTRAIT_FRACTION := 0.4

var _character_id: String
var _field: LineEdit
var _error: Label
var _dice: Button
var _dice_icon: JJIcon
var _submit: Button


func _init(p_config: AuthConfig, nickname: String, character_id: String, is_guest: bool) -> void:
	super(p_config)
	_character_id = character_id
	add_theme_constant_override("separation", 14)
	add_child(JJUi.title(tr("AUTH_PROFILE_TITLE")))

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var group := ButtonGroup.new()
	var n := 0
	for id in config.character_ids:
		n += 1
		var tile := make_tile(config, id, 100)
		tile.button_group = group
		tile.button_pressed = id == character_id
		tile.accessibility_name = tr("AUTH_CHARACTER_N").format({"n": n})
		tile.pressed.connect(_pick.bind(id, tile))
		grid.add_child(tile)
	add_child(grid)

	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 6)
	name_box.add_child(JJUi.label(tr("AUTH_NICKNAME_LABEL"), 20, JJPalette.INK, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_field = JJUi.field(tr("AUTH_NICKNAME_LABEL"))
	_field.text = nickname
	_field.max_length = config.nickname_max + 4
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.accessibility_name = tr("AUTH_NICKNAME_LABEL")
	_field.text_changed.connect(_on_text)
	_field.text_submitted.connect(func(_t: String) -> void: _try_submit())
	row.add_child(_field)
	_dice = JJUi.button("", JJUi.Kind.SECONDARY, JJUi.FIELD_HEIGHT)
	_dice.custom_minimum_size = Vector2(76, JJUi.FIELD_HEIGHT)
	_dice.accessibility_name = tr("AUTH_DICE")
	_dice.tooltip_text = tr("AUTH_DICE")
	_dice_icon = JJIcon.new(JJIcon.Kind.DICE)
	_dice_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dice_icon.offset_left = 12
	_dice_icon.offset_right = -12
	_dice_icon.offset_top = 8
	_dice_icon.offset_bottom = -8
	_dice_icon.offset_transform_enabled = true
	_dice.add_child(_dice_icon)
	_dice.pressed.connect(func() -> void: dice_rolled.emit())
	row.add_child(_dice)
	name_box.add_child(row)
	_error = JJUi.label("", 19, JJUi.ERROR_TEXT, true)
	_error.visible = false
	name_box.add_child(_error)
	add_child(name_box)

	if is_guest:
		add_child(JJUi.label(tr("AUTH_GUEST_NOTE"), 18, JJUi.TEXT_MUTED))
	add_child(make_banner())
	_submit = JJUi.button(tr("AUTH_PROFILE_SUBMIT"), JJUi.Kind.PRIMARY)
	_submit.pressed.connect(_try_submit)
	add_child(_submit)
	_validate(false)


## A square character tile: the sticker's head and shoulders, yellow with a
## check when chosen (the check means colour is not the only cue).
static func make_tile(cfg: AuthConfig, id: String, side: int) -> Button:
	var tile := Button.new()
	tile.toggle_mode = true
	tile.custom_minimum_size = Vector2(side, side)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.focus_mode = Control.FOCUS_ALL
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.clip_contents = true
	var off := JJUi.box(JJUi.CHIP_BG, Color(JJPalette.INK, 0.35), 3, 20)
	var hover := JJUi.box(JJPalette.WHITE, JJPalette.INK, 3, 20)
	var on := JJUi.box(JJPalette.YELLOW, JJPalette.INK, JJUi.OUTLINE, 20, Vector2(0, 5))
	tile.add_theme_stylebox_override("normal", off)
	tile.add_theme_stylebox_override("hover", hover)
	tile.add_theme_stylebox_override("pressed", on)
	tile.add_theme_stylebox_override("hover_pressed", on)
	tile.add_theme_stylebox_override("focus", JJUi.focus_ring(20))
	var tex := cfg.texture_for(id)
	if tex:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		var full := tex.get_size()
		var h := minf(full.y * PORTRAIT_FRACTION, full.x * 1.05)
		atlas.region = Rect2(0, 0, full.x, h)
		var face := TextureRect.new()
		face.texture = atlas
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.offset_left = 8
		face.offset_right = -8
		face.offset_top = 8
		face.offset_bottom = -6
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(face)
	var badge := _CheckBadge.new()
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.offset_left = -34
	badge.offset_right = -4
	badge.offset_top = 4
	badge.offset_bottom = 34
	badge.visible = tile.button_pressed
	tile.add_child(badge)
	tile.offset_transform_enabled = true
	tile.toggled.connect(func(on_now: bool) -> void: badge.visible = on_now)
	JJUi.press_feedback(tile)
	return tile


## Replaces the nickname (the dice) with a little roll of the die.
func set_nickname(text: String) -> void:
	_field.text = text
	_validate(true)
	if not JJUi.reduce_motion():
		_dice_icon.offset_transform_rotation = 0.0
		var t := _dice_icon.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(_dice_icon, "offset_transform_rotation", TAU, 0.4)
	_dice_icon.dice_face = (_dice_icon.dice_face % 6) + 1


func nickname() -> String:
	return AuthRules.clean_nickname(_field.text)


func _pick(id: String, tile: Button) -> void:
	_character_id = id
	JJUi.pop(tile, 0.85, 0.25)
	character_picked.emit(id)


func _on_text(text: String) -> void:
	_validate(true)
	nickname_edited.emit(AuthRules.clean_nickname(text))


## Live check. An empty field just disables the button; any other problem
## is spelled out.
func _validate(show_error: bool) -> bool:
	var key := AuthRules.validate_nickname(_field.text, config.nickname_min, config.nickname_max, config.blocked_words)
	var empty := AuthRules.clean_nickname(_field.text).is_empty()
	_submit.disabled = not key.is_empty()
	var visible_error := show_error and not key.is_empty() and not empty
	_error.visible = visible_error
	_error.text = tr(key).format({"min": config.nickname_min, "max": config.nickname_max}) if visible_error else ""
	JJUi.set_field_error(_field, visible_error)
	return key.is_empty()


func _try_submit() -> void:
	if not _validate(true):
		JJUi.shake(_field)
		return
	submitted.emit(nickname(), _character_id, _submit)


## The round check on a chosen tile.
class _CheckBadge:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, JJPalette.INK)
		draw_circle(c, r - 3.0, JJPalette.WHITE)
		var s := r * 2.0
		draw_polyline(PackedVector2Array([c + Vector2(-s * 0.22, 0), c + Vector2(-s * 0.05, s * 0.17), c + Vector2(s * 0.24, -s * 0.17)]), JJPalette.INK, 3.5, true)
