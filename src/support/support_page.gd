## The Settings > Dukungan pages, as drawn on the design canvas (boards
## "Kirim masukan", "Kebijakan privasi", "Syarat layanan", "Donasi"): the
## dimmed sky, the page title in white at the top right, a 960 x 548 card
## and the X in its corner, like Settings itself. Every word on the page
## comes from the database (table app_pages, via [SupportContent]); the
## translation keys here are only used while it loads or when a field is
## missing.
##   DOCUMENT  Kebijakan Privasi, Syarat Layanan: the text, scrolling
##   FEEDBACK  Kirim Masukan: category, message, screenshot, device info
##   DONATE    Donasi: an amount, paid through Google Play ([PlayBilling])
##
## Example:
##   var page := SupportPage.new("privacy", SupportPage.Kind.DOCUMENT, content, "id")
##   page.closed.connect(func() -> void: print("closed"))
##   add_child(page)
class_name SupportPage
extends Control

## The page was closed.
signal closed
## Kirim masukan was opened without a session; the caller should start sign-in.
signal sign_in_requested

enum Kind { DOCUMENT, FEEDBACK, DONATE }

## The design's card, at the 1280 x 720 design size.
const CARD_WIDTH := 960.0
const CARD_TOP := 120.0
const CARD_HEIGHT := 548.0
## 40 px of padding inside the 6 px frame.
const PADDING := 46
const PADDING_BOTTOM := 34
## The design's colours that PlayUi has no name for.
const DATE_COLOR := Color("6b5a8a")
const CHIP_LINE := Color("dcd3ec")
const COUNTER_COLOR := Color("8a7fa6")
const ACTION_BG := Color("d9600b")
const THUMB_COLOR := Color("cfc6e2")
## Gap kept between the typing area and the on-screen keyboard.
const KEYBOARD_GAP := 12.0
## Used when the feedback page's data has no value of its own.
const DEFAULT_MIN_LENGTH := 10
const DEFAULT_MAX_LENGTH := 1000
const DEFAULT_SCREENSHOT_SIDE := 1280
## Category icon names (app_pages data) -> drawn icons.
const ICONS := {
	"bug": PlayIcon.Kind.BUG, "wifi": PlayIcon.Kind.WIFI, "bulb": PlayIcon.Kind.BULB,
	"heart": PlayIcon.Kind.HEART_LINE, "megaphone": PlayIcon.Kind.MEGAPHONE, "user": PlayIcon.Kind.USER,
	"flag": PlayIcon.Kind.FLAG, "dots": PlayIcon.Kind.DOTS,
}

var slug: String
var kind: Kind
var locale: String
var content: SupportContent
## Kirim masukan and Donasi need these (who sends or gives).
var service: AuthService
var store: AccountStore

var _stage: Control
var _title: Label
var _close: Button
var _body: Control
var _toast: PlayToast
var _page: Dictionary = {}
var _data: Dictionary = {}
## How far the page is raised for the on-screen keyboard, in design pixels.
var _lift: float = 0.0
var _busy: bool = false

# Kirim masukan
var _chips: Array[Button] = []
var _category_ids: PackedStringArray = []
var _category: int = 0
var _message: TextEdit
var _counter: Label
var _error: Label
var _send: Button
var _attach: Button
var _attach_icon: PlayIcon
var _attach_thumb: TextureRect
var _attach_label: Label
var _screenshot: PackedByteArray = PackedByteArray()
var _device_box: Button
var _device_on: bool = true
var _min_length: int = DEFAULT_MIN_LENGTH
var _max_length: int = DEFAULT_MAX_LENGTH

# Donasi
var _amounts: Array[Dictionary] = []
var _amount_buttons: Array[Button] = []
var _amount: int = 0
var _donate: Button
var _billing: PlayBilling


func _init(p_slug: String, p_kind: Kind, p_content: SupportContent, p_locale: String,
		p_service: AuthService = null, p_store: AccountStore = null) -> void:
	slug = p_slug
	kind = p_kind
	content = p_content
	locale = p_locale
	service = p_service
	store = p_store
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	if service == null and store != null and kind != Kind.DOCUMENT:
		service = AuthServices.make(load(AccountScreen.DEFAULT_CONFIG), store, get_tree())
	_build()
	_load()
	# Keyboard and gamepad players start on the close button.
	if get_viewport() and get_viewport().gui_get_focus_owner() != null:
		_close.grab_focus.call_deferred()


## Closes the page. Returns true (the Back press is used up).
func handle_back() -> bool:
	close()
	return true


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		handle_back()


## While the message is typed, raises the page just enough that the text
## box sits above the on-screen keyboard (never so far that its top leaves
## the screen).
func _process(_delta: float) -> void:
	var want := 0.0
	var kb := DisplayServer.virtual_keyboard_get_height()
	if kb > 0 and is_instance_valid(_message) and _message.has_focus():
		var view_h := get_viewport_rect().size.y
		var keyboard_top := view_h - float(kb) * view_h / float(DisplayServer.window_get_size().y)
		# Positions as they would be with the page not raised.
		var r := _message.get_global_rect()
		want = keyboard_lift(r.position.y + _lift, r.end.y + _lift + 24.0, keyboard_top)
	_lift = want if absf(want - _lift) < 0.5 else lerpf(_lift, want, 0.35)
	_stage.offset_top = -360.0 - _lift
	_stage.offset_bottom = 360.0 - _lift


## How far to raise content spanning [param top]..[param bottom] (screen
## y, not raised) so its bottom clears [param keyboard_top] by
## [param gap]; never so far that [param top] goes above [param gap].
static func keyboard_lift(top: float, bottom: float, keyboard_top: float, gap: float = KEYBOARD_GAP) -> float:
	return clampf(bottom + gap - keyboard_top, 0.0, maxf(0.0, top - gap))


# --- Frame -----------------------------------------------------------------------


func _build() -> void:
	var sky := PlayBackdrop.new()
	sky.dimmed = true
	add_child(sky)
	_stage = PlayUi.make_stage(self)

	# The page's name, white, its right edge on the card's.
	_title = PlayUi.heading("", 40, PlayUi.WHITE)
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title.position = Vector2(160, 36)
	_title.size = Vector2(CARD_WIDTH, 52)
	_title.add_theme_color_override("font_shadow_color", PlayUi.PURPLE_DEEP)
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 4)
	_stage.add_child(_title)

	var frame := Control.new()
	frame.position = Vector2(160, CARD_TOP)
	frame.size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(frame)
	var card := PanelContainer.new()
	var look := PlayUi.box(PlayUi.CARD, PlayUi.FRAME, 6, 28, Vector2(0, 12))
	look.content_margin_left = PADDING
	look.content_margin_right = PADDING
	look.content_margin_top = PADDING
	look.content_margin_bottom = PADDING_BOTTOM
	card.add_theme_stylebox_override("panel", look)
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	# A tap on the card outside the text box puts the keyboard away.
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and is_instance_valid(_message) and _message.has_focus():
			_message.release_focus())
	frame.add_child(card)
	_body = MarginContainer.new()
	card.add_child(_body)

	# The X, as in Settings: 16 px inside the 6 px frame.
	var inset := 6 + PlayUi.CORNER_INSET
	_close = PlayUi.back_button("UI_CLOSE", PlayIcon.Kind.CLOSE)
	_close.position = Vector2(CARD_WIDTH - inset - PlayUi.CORNER_BUTTON, inset)
	_close.size = Vector2(PlayUi.CORNER_BUTTON, PlayUi.CORNER_BUTTON)
	_close.pressed.connect(close)
	frame.add_child(_close)

	_toast = PlayToast.new()
	add_child(_toast)


# --- Loading ---------------------------------------------------------------------


func _load() -> void:
	_clear_body()
	_title.text = tr(_fallback_title_key())
	_body.add_child(_text(tr("UI_PAGE_LOADING"), 15, PlayUi.MUTED, 600))
	var r: Dictionary = await content.fetch_page(slug, locale)
	if not is_inside_tree():
		return
	_clear_body()
	if not r.ok:
		_show_unavailable(r.offline)
		return
	_page = r.page
	_data = _page.data
	if not String(_page.title).is_empty():
		_title.text = _page.title
	if r.from_cache:
		_toast.show_message(tr("UI_PAGE_CACHED"))
	match kind:
		Kind.DOCUMENT:
			_build_document()
		Kind.FEEDBACK:
			_build_feedback()
		Kind.DONATE:
			_build_donate()


func _show_unavailable(offline: bool) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.add_child(PlayUi.label("UI_PAGE_OFFLINE" if offline else "UI_PAGE_FAILED", 16, PlayUi.MUTED, 600, true, true))
	var retry := PlayUi.button("UI_PAGE_RETRY", PlayUi.Kind.OUTLINE, 48)
	retry.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	retry.pressed.connect(_load)
	box.add_child(retry)
	_body.add_child(box)


func _fallback_title_key() -> String:
	match slug:
		"privacy":
			return "UI_SET_PRIVACY"
		"terms":
			return "UI_SET_TERMS"
		"donate":
			return "UI_SET_DONATE"
		"feedback":
			return "UI_SET_FEEDBACK"
	return ""


func _clear_body() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_message = null
	_send = null
	_donate = null
	_chips.clear()
	_amount_buttons.clear()


## A text from the page's data, else the translation of [param fallback_key].
func _word(key: String, fallback_key: String) -> String:
	var v: Variant = _data.get(key)
	return String(v) if v is String and not String(v).is_empty() else tr(fallback_key)


# --- Kebijakan Privasi, Syarat Layanan ---------------------------------------------


func _build_document() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scrollbar(scroll.get_v_scroll_bar())
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.mouse_filter = Control.MOUSE_FILTER_PASS
	# 18 px between the text and the scroll bar, as on the design.
	inset.add_theme_constant_override("margin_right", 18)
	inset.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(inset)
	# The scroll bar starts below the X in the corner.
	var below_close := MarginContainer.new()
	below_close.add_theme_constant_override("margin_top", 6 + PlayUi.CORNER_INSET + PlayUi.CORNER_BUTTON + 4 - PADDING)
	below_close.add_child(scroll)
	var doc := VBoxContainer.new()
	doc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doc.mouse_filter = Control.MOUSE_FILTER_PASS
	doc.add_theme_constant_override("separation", 0)
	inset.add_child(doc)
	_body.add_child(below_close)

	var months := tr("UI_MONTHS").split(",")
	var date := SupportContent.long_date(_page.updated_at, months)
	if not date.is_empty():
		doc.add_child(_text(tr("UI_PAGE_UPDATED") % date, 13, DATE_COLOR, 700))
		doc.add_child(_gap(4))
	var run := PackedStringArray()
	for block: Dictionary in SupportContent.parse_blocks(_page.body):
		if block.kind == "h":
			_flush(doc, run)
			doc.add_child(_gap(18))
			var h := _heading_label(String(block.text).replace("**", ""), 20, PlayUi.PURPLE)
			h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			doc.add_child(h)
			doc.add_child(_gap(6))
		elif block.kind == "li":
			run.append("[indent]•  %s[/indent]" % SupportContent.inline_bbcode(block.text, PlayUi.PURPLE_DEEP))
		else:
			_flush(doc, run)
			run.append(SupportContent.inline_bbcode(block.text, PlayUi.PURPLE_DEEP))
	_flush(doc, run)


## Paragraphs and bullets collected since the last heading, as one text.
func _flush(doc: VBoxContainer, run: PackedStringArray) -> void:
	if run.is_empty():
		return
	doc.add_child(_rich("\n".join(run), 15))
	run.clear()


# --- Kirim Masukan ---------------------------------------------------------------


func _build_feedback() -> void:
	if service == null or store == null or not AuthServices.has_session(service, store):
		var ask := VBoxContainer.new()
		ask.add_theme_constant_override("separation", 16)
		ask.add_child(PlayUi.label("UI_FB_SIGN_IN", 16, PlayUi.MUTED, 600, true, true))
		var sign_in := LoginDialog.google_button("AUTH_GOOGLE")
		sign_in.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sign_in.pressed.connect(func() -> void:
			sign_in_requested.emit()
			close())
		ask.add_child(sign_in)
		_body.add_child(ask)
		return

	_min_length = maxi(1, int(_data.get("min_length", DEFAULT_MIN_LENGTH)))
	_max_length = maxi(_min_length, int(_data.get("max_length", DEFAULT_MAX_LENGTH)))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	_body.add_child(page)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	page.add_child(cols)

	# Left: what it is about.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.add_theme_constant_override("separation", 12)
	left.add_child(_heading_label(_word("question", "UI_FB_TYPE"), 22, PlayUi.PURPLE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_category_ids = PackedStringArray()
	var raw: Variant = _data.get("categories", [])
	for c: Variant in (raw if raw is Array else []):
		if c is Dictionary and c.get("id") is String and c.get("label") is String:
			var icon: PlayIcon.Kind = ICONS.get(String(c.get("icon", "")), PlayIcon.Kind.DOTS)
			var chip := _chip(c.label, icon, _category_ids.size())
			_category_ids.append(c.id)
			_chips.append(chip)
			grid.add_child(chip)
	_category = 0
	_style_chips()
	left.add_child(grid)
	cols.add_child(left)

	# Right: the story, a screenshot, device info, where the reply goes.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.1
	right.add_theme_constant_override("separation", 12)
	right.add_child(_heading_label(_word("message_label", "UI_FB_MESSAGE"), 22, PlayUi.PURPLE))
	right.add_child(_message_box())
	if ImagePicker.available():
		right.add_child(_attach_button())
	right.add_child(_device_toggle())
	if not store.email.is_empty():
		var reply := _word("reply_to", "UI_FB_REPLY_TO")
		var bb := SupportContent.inline_bbcode(reply).replace("{email}", "[color=#%s][b]%s[/b][/color]" % [
				PlayUi.PURPLE_DEEP.to_html(false), store.email.replace("[", "[lb]")])
		var line := _rich(bb, 13)
		line.add_theme_color_override("default_color", PlayUi.MUTED)
		right.add_child(line)
	cols.add_child(right)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(spacer)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	_error = _text("", 14, PlayUi.RED, 700)
	_error.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_error.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(_error)
	_send = _action_button(_word("send", "UI_FB_SEND"), 52, 28)
	_send.pressed.connect(_on_send)
	bottom.add_child(_send)
	page.add_child(bottom)
	_on_message_changed()


## A category button: icon and name; the chosen one is burnt orange.
func _chip(label_text: String, icon: PlayIcon.Kind, index: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = label_text
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(14))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -10
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := PlayIcon.new(icon, PlayUi.PURPLE)
	mark.custom_minimum_size = Vector2(22, 22)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var name_label := _text(label_text, 14, PlayUi.INK, 700)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# A long name ("Donasi & pembayaran") takes two lines, as on the design.
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.max_lines_visible = 2
	name_label.add_theme_constant_override("line_spacing", -3)
	row.add_child(name_label)
	b.add_child(row)
	b.set_meta(&"icon", mark)
	b.set_meta(&"label", name_label)
	b.pressed.connect(func() -> void:
		_category = index
		_style_chips())
	return b


func _style_chips() -> void:
	for i in _chips.size():
		var b := _chips[i]
		var on := i == _category
		var look := PlayUi.box(PlayUi.ORANGE_DARK, Color(0, 0, 0, 0), 0, 14) if on \
				else PlayUi.box(PlayUi.WHITE, CHIP_LINE, 2, 14)
		var hover := look if on else PlayUi.box(PlayUi.TRACK, CHIP_LINE, 2, 14)
		b.add_theme_stylebox_override("normal", look)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", look)
		b.add_theme_stylebox_override("hover_pressed", look)
		(b.get_meta(&"icon") as PlayIcon).color = PlayUi.WHITE if on else PlayUi.PURPLE
		(b.get_meta(&"label") as Label).add_theme_color_override("font_color", PlayUi.WHITE if on else PlayUi.INK)


## The 168 px text box with its character count in the corner.
func _message_box() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 168)
	_message = TextEdit.new()
	_message.set_anchors_preset(Control.PRESET_FULL_RECT)
	_message.placeholder_text = _word("placeholder", "UI_FB_PLACEHOLDER")
	_message.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_message.emoji_menu_enabled = false
	_message.accessibility_name = _word("message_label", "UI_FB_MESSAGE")
	_message.add_theme_font_override("font", PlayUi.text_font(600))
	_message.add_theme_font_size_override("font_size", 15)
	_message.add_theme_color_override("font_color", PlayUi.INK)
	_message.add_theme_color_override("font_placeholder_color", PlayUi.DISABLED_TEXT)
	_message.add_theme_color_override("caret_color", PlayUi.PURPLE)
	_message.add_theme_constant_override("line_spacing", 6)
	var normal := PlayUi.box(PlayUi.WHITE, PlayUi.LINE, 2, 14)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 12
	normal.content_margin_bottom = 26
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = PlayUi.PURPLE
	_message.add_theme_stylebox_override("normal", normal)
	_message.add_theme_stylebox_override("focus", focus)
	_message.text_changed.connect(_on_message_changed)
	holder.add_child(_message)
	_counter = _text("", 12, COUNTER_COLOR, 700)
	_counter.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter.offset_left = -120
	_counter.offset_right = -12
	_counter.offset_top = -26
	_counter.offset_bottom = -6
	holder.add_child(_counter)
	return holder


## "Lampirkan tangkapan layar": a dashed outline; after picking, the
## picture's thumbnail and "terlampir".
func _attach_button() -> Button:
	_attach = Button.new()
	_attach.custom_minimum_size = Vector2(0, 44)
	_attach.focus_mode = Control.FOCUS_ALL
	_attach.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var flat := PlayUi.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 12)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		_attach.add_theme_stylebox_override(state, flat)
	_attach.add_theme_stylebox_override("focus", PlayUi.focus_ring(12))
	_attach.draw.connect(func() -> void:
		PlayUi.draw_dashed_rect(_attach, Rect2(Vector2.ZERO, _attach.size), PlayUi.FRAME, 2.0, 12.0, 6.0, 4.0))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach_icon = PlayIcon.new(PlayIcon.Kind.IMAGE, PlayUi.PURPLE)
	_attach_icon.custom_minimum_size = Vector2(20, 20)
	_attach_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_attach_icon)
	_attach_thumb = TextureRect.new()
	_attach_thumb.custom_minimum_size = Vector2(28, 28)
	_attach_thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_attach_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_attach_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_attach_thumb.visible = false
	row.add_child(_attach_thumb)
	_attach_label = _text(_word("attach", "UI_FB_ATTACH"), 14, PlayUi.PURPLE_DEEP, 700)
	_attach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attach_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_attach_label)
	_attach.add_child(row)
	_attach.accessibility_name = _attach_label.text
	_attach.pressed.connect(_on_attach)
	return _attach


## "Sertakan info perangkat & log": a 20 px tick box, on by default.
func _device_toggle() -> Button:
	_device_box = Button.new()
	_device_box.custom_minimum_size = Vector2(0, 32)
	_device_box.focus_mode = Control.FOCUS_ALL
	_device_box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var flat := PlayUi.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 6)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		_device_box.add_theme_stylebox_override(state, flat)
	_device_box.add_theme_stylebox_override("focus", PlayUi.focus_ring(6))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tick := PanelContainer.new()
	tick.custom_minimum_size = Vector2(20, 20)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var check := PlayIcon.new(PlayIcon.Kind.CHECK, PlayUi.WHITE)
	tick.add_child(check)
	row.add_child(tick)
	var words := _word("device_info", "UI_FB_DEVICE_INFO")
	var l := _text(words, 14, PlayUi.INK, 700)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	_device_box.add_child(row)
	_device_box.accessibility_name = words
	var paint := func() -> void:
		tick.add_theme_stylebox_override("panel", PlayUi.box(PlayUi.ORANGE_DARK, Color(0, 0, 0, 0), 0, 4) if _device_on \
				else PlayUi.box(PlayUi.WHITE, PlayUi.LINE, 2, 4))
		check.visible = _device_on
	paint.call()
	_device_box.pressed.connect(func() -> void:
		_device_on = not _device_on
		paint.call())
	# Grow with the label when it wraps.
	l.resized.connect(func() -> void: _device_box.custom_minimum_size.y = maxf(32.0, l.size.y + 4.0))
	return _device_box


func _on_message_changed() -> void:
	if _message.text.length() > _max_length:
		_message.text = _message.text.left(_max_length)
		_message.set_caret_line(_message.get_line_count() - 1)
		_message.set_caret_column(_message.get_line(_message.get_line_count() - 1).length())
	_counter.text = "%d/%d" % [_message.text.length(), _max_length]
	if _message.text.strip_edges().length() >= _min_length:
		_error.text = ""


func _on_attach() -> void:
	if _busy:
		return
	var side := int(_data.get("screenshot_max_side", DEFAULT_SCREENSHOT_SIDE))
	var r: Dictionary = await ImagePicker.new().pick(side)
	if not is_inside_tree() or not is_instance_valid(_attach):
		return
	if not r.ok:
		if r.code != "cancelled":
			_toast.show_message(tr("UI_FB_ATTACH_FAILED"))
		return
	_screenshot = r.jpeg
	var image := Image.new()
	if image.load_jpg_from_buffer(_screenshot) == OK:
		_attach_thumb.texture = ImageTexture.create_from_image(image)
	_attach_thumb.visible = _attach_thumb.texture != null
	_attach_icon.visible = not _attach_thumb.visible
	_attach_label.text = _word("attached", "UI_FB_ATTACHED")
	_attach.accessibility_name = _attach_label.text


func _on_send() -> void:
	if _busy:
		return
	var text := _message.text.strip_edges()
	if text.length() < _min_length:
		_error.text = tr("UI_FB_TOO_SHORT") % _min_length
		_message.grab_focus()
		return
	var category := _category_ids[_category] if _category < _category_ids.size() else "other"
	var meta := {
		"app_version": String(ProjectSettings.get_setting("application/config/version", "")),
		"platform": OS.get_name(),
		"locale": locale,
	}
	if _device_on:
		meta["device"] = device_info()
		meta["log"] = log_tail()
	_set_busy(true)
	var r: AuthResult = await service.send_feedback(category, text, meta, _screenshot)
	if not is_inside_tree():
		return
	_set_busy(false)
	match r.status:
		AuthResult.Status.OK:
			_show_thanks()
		AuthResult.Status.OFFLINE:
			_toast.show_message(tr("UI_FB_OFFLINE"))
		AuthResult.Status.TOO_MANY:
			_toast.show_message(tr("UI_FB_TOO_MANY"))
		AuthResult.Status.NO_SESSION:
			_clear_body()
			_build_feedback()
		_:
			_toast.show_message(tr("UI_FB_FAILED"))


## What "Sertakan info perangkat" sends.
static func device_info() -> Dictionary:
	var screen := DisplayServer.screen_get_size()
	return {
		"model": OS.get_model_name(),
		"os": OS.get_name(),
		"os_version": OS.get_version(),
		"screen": "%dx%d" % [screen.x, screen.y],
		"renderer": RenderingServer.get_current_rendering_method(),
	}


## The end of this run's log file (user://logs/godot.log), at most
## [param max_chars] characters; "" when file logging is off.
static func log_tail(max_chars: int = 6000) -> String:
	var path := "user://logs/godot.log"
	if not FileAccess.file_exists(path):
		return ""
	var text := FileAccess.get_file_as_string(path)
	return text.right(max_chars) if text.length() > max_chars else text


func _set_busy(on: bool) -> void:
	_busy = on
	_send.disabled = on
	_send.text = tr("UI_FB_SENDING") if on else _word("send", "UI_FB_SEND")
	_message.editable = not on


func _show_thanks() -> void:
	_clear_body()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.add_child(PlayUi.heading("UI_FB_THANKS_TITLE", 28, PlayUi.PURPLE))
	box.add_child(PlayUi.label("UI_FB_THANKS_BODY", 16, PlayUi.INK, 600, true, true))
	var done := _action_button(tr("UI_CLOSE"), 52, 28)
	done.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	done.pressed.connect(close)
	box.add_child(done)
	_body.add_child(box)


# --- Donasi ----------------------------------------------------------------------


func _build_donate() -> void:
	_amounts.clear()
	var raw: Variant = _data.get("amounts", [])
	for a: Variant in (raw if raw is Array else []):
		if a is Dictionary and a.get("product_id") is String and a.get("label") is String:
			_amounts.append(a)
	_amount = clampi(int(_data.get("default_index", 0)), 0, maxi(0, _amounts.size() - 1))

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	_body.add_child(page)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var heart := PlayIcon.new(PlayIcon.Kind.HEART, PlayUi.ORANGE)
	heart.custom_minimum_size = Vector2(40, 40)
	heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(heart)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 4)
	words.add_child(_heading_label(_word("heading", "UI_SET_DONATE"), 28, PlayUi.INK))
	if not String(_page.body).is_empty():
		var p := _text(String(_page.body).replace("**", ""), 15, PlayUi.MUTED, 600)
		p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.custom_minimum_size.x = 600
		words.add_child(p)
	head.add_child(words)
	page.add_child(head)

	page.add_child(_gap(22))
	page.add_child(_heading_label(_word("amount_label", "UI_DONATE_AMOUNT"), 20, PlayUi.PURPLE))
	page.add_child(_gap(10))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for i in _amounts.size():
		var b := Button.new()
		b.text = String(_amounts[i].label)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", PlayUi.display_font(800))
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_stylebox_override("focus", PlayUi.focus_ring(16))
		b.pressed.connect(func() -> void:
			_amount = i
			_style_amounts())
		grid.add_child(b)
		_amount_buttons.append(b)
	page.add_child(grid)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(spacer)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 24)
	var note := _text(_word("note", "UI_DONATE_NOTE"), 13, PlayUi.MUTED, 600)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(note)
	_donate = _action_button("", 56, 26)
	_donate.pressed.connect(_on_donate)
	bottom.add_child(_donate)
	page.add_child(bottom)
	_style_amounts()


func _style_amounts() -> void:
	for i in _amount_buttons.size():
		var b := _amount_buttons[i]
		var on := i == _amount
		var look := PlayUi.box(PlayUi.ORANGE, PlayUi.PURPLE_DEEP, 4, 16, Vector2(0, 4)) if on \
				else PlayUi.box(PlayUi.WHITE, CHIP_LINE, 2, 16)
		var hover := look if on else PlayUi.box(PlayUi.TRACK, CHIP_LINE, 2, 16)
		b.add_theme_stylebox_override("normal", look)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", look)
		b.add_theme_stylebox_override("hover_pressed", look)
		PlayUi.set_button_text_color(b, PlayUi.WHITE if on else PlayUi.INK)
	if _donate and not _busy:
		_donate.text = _donate_label()
		_donate.disabled = _amounts.is_empty()


func _donate_label() -> String:
	if _amounts.is_empty():
		return tr("UI_DONATE_NOT_READY")
	return _word("button", "UI_DONATE_BUTTON").replace("{amount}", String(_amounts[_amount].label))


func _on_donate() -> void:
	if _busy or _amounts.is_empty():
		return
	if not PlayBilling.available():
		_toast.show_message(tr("UI_DONATE_PLAY_ONLY"))
		return
	if _billing == null:
		_billing = PlayBilling.new()
		# Every paid donation is recorded once, also one finished late.
		_billing.purchased.connect(_record_donation)
	var choice: Dictionary = _amounts[_amount]
	_busy = true
	_donate.disabled = true
	_donate.text = tr("UI_DONATE_WAIT")
	var r: Dictionary = await _billing.connect_store()
	if r.ok and not _billing.products.has(choice.product_id):
		var ids := PackedStringArray()
		for a in _amounts:
			ids.append(String(a.product_id))
		r = await _billing.load_products(ids)
		if r.ok and not _billing.products.has(choice.product_id):
			r = {"ok": false, "code": "not_set_up", "detail": "no such product in Play Console"}
	if r.ok:
		r = await _billing.purchase(String(choice.product_id))
	if not is_inside_tree():
		return
	_busy = false
	_style_amounts()
	if r.ok:
		_toast.show_message(tr("UI_DONATE_THANKS"))
		return
	match String(r.code):
		"cancelled":
			pass
		"pending":
			_toast.show_message(tr("UI_DONATE_PENDING"))
		"offline":
			_toast.show_message(tr("UI_DONATE_OFFLINE"))
		"unavailable":
			_toast.show_message(tr("UI_DONATE_UNAVAILABLE"))
		"not_set_up":
			_toast.show_message(tr("UI_DONATE_NOT_READY"))
		_:
			_toast.show_message(tr("UI_DONATE_FAILED"))


func _record_donation(product_id: String, order_id: String, token: String) -> void:
	var amount := 0
	for a in _amounts:
		if a.product_id == product_id:
			amount = int(a.get("idr", 0))
	if service == null or store == null or not AuthServices.has_session(service, store):
		return
	var r: AuthResult = await service.record_donation(product_id, order_id, token, amount)
	if not r.ok():
		push_warning("Donation %s paid but not recorded (%s)" % [order_id, AuthResult.Status.keys()[r.status]])


# --- Pieces ----------------------------------------------------------------------


## The design's main button: burnt orange, 4 px dark-purple border and shadow.
func _action_button(label_text: String, height: int, padding: int) -> Button:
	var b := Button.new()
	b.text = label_text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_vertical = Control.SIZE_SHRINK_END
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := PlayUi.pad(PlayUi.box(ACTION_BG, PlayUi.PURPLE_DEEP, 4, 14, Vector2(0, 5)), padding, 0)
	var hover := PlayUi.pad(PlayUi.box(PlayUi.ORANGE, PlayUi.PURPLE_DEEP, 4, 14, Vector2(0, 5)), padding, 0)
	var down := PlayUi.pad(PlayUi.box(PlayUi.ORANGE, PlayUi.PURPLE_DEEP, 4, 14, Vector2(0, 1)), padding, 0)
	var off := PlayUi.pad(PlayUi.box(PlayUi.DISABLED_BG, PlayUi.PURPLE_DEEP, 4, 14, Vector2(0, 5)), padding, 0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", PlayUi.focus_ring(14))
	b.add_theme_font_override("font", PlayUi.display_font(800))
	b.add_theme_font_size_override("font_size", 22)
	PlayUi.set_button_text_color(b, PlayUi.WHITE)
	b.add_theme_color_override("font_disabled_color", PlayUi.DISABLED_TEXT)
	JJUi.press_feedback(b)
	return b


func _heading_label(text: String, font_size: int, color: Color) -> Label:
	var l := _text(text, font_size, color, 800)
	l.add_theme_font_override("font", PlayUi.display_font(800))
	return l


func _text(text: String, font_size: int, color: Color, weight: int) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override("font", PlayUi.text_font(weight))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _rich(bbcode: String, font_size: int) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.selection_enabled = false
	# Let a drag on the text reach the ScrollContainer (STOP, the default,
	# keeps it, and the page would not scroll by touch).
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t.add_theme_font_override("normal_font", PlayUi.text_font(600))
	t.add_theme_font_override("bold_font", PlayUi.text_font(700))
	t.add_theme_font_size_override("normal_font_size", font_size)
	t.add_theme_font_size_override("bold_font_size", font_size)
	t.add_theme_color_override("default_color", PlayUi.INK)
	t.add_theme_constant_override("line_separation", 5)
	t.text = bbcode
	return t


func _gap(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## The design's thin lilac scroll bar.
func _style_scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 10
	var none := PlayUi.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 6)
	bar.add_theme_stylebox_override("scroll", none)
	bar.add_theme_stylebox_override("scroll_focus", none)
	bar.add_theme_stylebox_override("grabber", PlayUi.box(THUMB_COLOR, Color(0, 0, 0, 0), 0, 6))
	bar.add_theme_stylebox_override("grabber_highlight", PlayUi.box(PlayUi.FRAME, Color(0, 0, 0, 0), 0, 6))
	bar.add_theme_stylebox_override("grabber_pressed", PlayUi.box(PlayUi.FRAME, Color(0, 0, 0, 0), 0, 6))
