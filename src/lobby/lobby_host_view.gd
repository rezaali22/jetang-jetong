## The host's room ("Buat room"): the room code with copy and invite
## buttons, eight player slots, and the room settings (rounds, minigame
## mode, privacy). "Mulai main!" lights up once every guest is ready.
## Lives inside the menu screen.
##
## Example:
##   var lobby := LobbyHostView.new(config, service, "Dimas", toast)
##   lobby.left.connect(_back_to_menu)
##   add_child(lobby)
class_name LobbyHostView
extends Control

## The host left the room (back chevron, "Keluar room" or Back).
signal left
## The host pressed "Mulai main!" with everyone ready.
signal started

const CARD_SIZE := Vector2(1170, 620)
const SLOT_SIZE := Vector2(164, 156)
const SIDE_WIDTH := 300.0

var config: LobbyConfig
var service: RoomService

var _toast: PlayToast
var _room: RoomState
var _frame: Control
var _slots: GridContainer
var _count: Label
var _minutes: Label
var _mode_note: Label
var _start: Button
var _status: Label
var _rounds: PlaySegmented


## [param toast] is the screen's toast, shared so messages stay on top.
func _init(p_config: LobbyConfig, p_service: RoomService, host_nickname: String, toast: PlayToast) -> void:
	config = p_config
	service = p_service
	_toast = toast
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_room = service.create_room(host_nickname)
	service.changed.connect(_refresh)
	_build()
	_refresh()


func _ready() -> void:
	JJUi.pop(_frame, 0.94, 0.22)


## Leaves the room. Returns true (the Back press is used up).
func handle_back() -> bool:
	_leave()
	return true


func _leave() -> void:
	service.leave()
	left.emit()


func _build() -> void:
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_CENTER)
	_frame.offset_left = -CARD_SIZE.x * 0.5
	_frame.offset_right = CARD_SIZE.x * 0.5
	_frame.offset_top = -CARD_SIZE.y * 0.5
	_frame.offset_bottom = CARD_SIZE.y * 0.5
	_frame.offset_transform_enabled = true
	_frame.resized.connect(func() -> void: _frame.offset_transform_pivot = _frame.size * 0.5)
	add_child(_frame)
	var card := PlayUi.card()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	card.add_child(col)
	col.add_child(_build_header())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	col.add_child(body)
	_slots = GridContainer.new()
	_slots.columns = 4
	_slots.add_theme_constant_override("h_separation", 16)
	_slots.add_theme_constant_override("v_separation", 16)
	_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_slots)
	var line := VSeparator.new()
	var line_style := StyleBoxLine.new()
	line_style.color = PlayUi.LINE
	line_style.vertical = true
	line_style.thickness = 2
	line.add_theme_stylebox_override("separator", line_style)
	body.add_child(line)
	body.add_child(_build_side())


func _build_header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var back := PlayUi.back_button("UI_LOBBY_LEAVE")
	back.pressed.connect(_leave)
	row.add_child(back)
	var title := PlayUi.heading("UI_LOBBY_ROOM", 34)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var code := PlayUi.heading(_room.code, 34, PlayUi.ORANGE_DARK)
	code.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	code.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	code.accessibility_name = tr("UI_LOBBY_CODE_SPOKEN").format({"code": " ".join(_room.code.split(""))})
	row.add_child(code)
	var copy := PlayUi.button("UI_LOBBY_COPY", PlayUi.Kind.SECONDARY, 46)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.pressed.connect(_copy_code)
	row.add_child(copy)
	var share := PlayUi.button("UI_LOBBY_SHARE", PlayUi.Kind.SECONDARY, 46)
	share.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	share.pressed.connect(_share)
	row.add_child(share)
	var count_tag := PanelContainer.new()
	count_tag.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.TRACK, Color(0, 0, 0, 0), 0, 999), 14, 4))
	count_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_count = PlayUi.label("", PlayUi.FONT_SMALL, PlayUi.PURPLE, 700, false)
	count_tag.add_child(_count)
	row.add_child(count_tag)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var leave := PlayUi.link("UI_LOBBY_LEAVE", PlayUi.RED, PlayUi.FONT_SMALL)
	# A link draws its text at the top of its box; with no extra height it
	# lines up with the buttons in the row.
	leave.custom_minimum_size = Vector2.ZERO
	leave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	leave.pressed.connect(_leave)
	row.add_child(leave)
	if service.is_mock():
		var mock := PlayUi.tag("UI_LOBBY_MOCK", PlayUi.YELLOW, PlayUi.INK, 13)
		mock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mock)
	return row


func _build_side() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	col.add_theme_constant_override("separation", 8)
	col.add_child(PlayUi.section("UI_LOBBY_SETTINGS"))

	var rounds_row := HBoxContainer.new()
	var rounds_label := PlayUi.label("UI_LOBBY_ROUNDS", PlayUi.FONT_SMALL, PlayUi.INK, 700)
	rounds_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rounds_row.add_child(rounds_label)
	_minutes = PlayUi.label("", 14, PlayUi.PURPLE, 700, false)
	rounds_row.add_child(_minutes)
	col.add_child(rounds_row)
	var options := PackedStringArray()
	for r in config.round_options:
		options.append(str(r))
	_rounds = PlaySegmented.new(options, config.round_options.find(_room.rounds), false)
	_rounds.accessibility_name = tr("UI_LOBBY_ROUNDS")
	_rounds.changed.connect(func(i: int) -> void: service.set_rounds(config.round_options[i]))
	col.add_child(_rounds)

	col.add_child(_gap(4))
	col.add_child(PlayUi.label("UI_LOBBY_MODE", PlayUi.FONT_SMALL, PlayUi.INK, 700))
	var mode := PlaySegmented.new(PackedStringArray(["UI_LOBBY_MODE_RANDOM", "UI_LOBBY_MODE_HOST"]), int(_room.mode))
	mode.changed.connect(func(i: int) -> void: service.set_mode(i as RoomState.Mode))
	col.add_child(mode)
	_mode_note = PlayUi.label("", 14, PlayUi.MUTED, 600, true, true)
	col.add_child(_mode_note)

	col.add_child(_gap(4))
	col.add_child(PlayUi.label("UI_LOBBY_PRIVACY", PlayUi.FONT_SMALL, PlayUi.INK, 700))
	var privacy := PlaySegmented.new(PackedStringArray(["UI_LOBBY_PRIVATE", "UI_LOBBY_PUBLIC"]), 0)
	privacy.disable_option(1, "UI_COMING_SOON_SHORT")
	col.add_child(privacy)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	_start = PlayUi.button("UI_LOBBY_START", PlayUi.Kind.PRIMARY, 60)
	UiSfxPlayer.mark(_start, UiSfxPlayer.Kind.SELECT)
	_start.pressed.connect(_on_start)
	col.add_child(_start)
	_status = PlayUi.label("", 14, PlayUi.ORANGE_DARK, 700, false)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)
	return col


## Redraws everything that depends on the room (players, counts, button).
func _refresh() -> void:
	var room := service.room()
	if room == null:
		return
	_room = room
	for c in _slots.get_children():
		_slots.remove_child(c)
		c.queue_free()
	for p in room.players:
		_slots.add_child(_player_slot(p))
	for i in range(room.players.size(), config.max_players):
		var empty := _EmptySlot.new()
		empty.custom_minimum_size = SLOT_SIZE
		empty.pressed.connect(_share)
		_slots.add_child(empty)
	_count.text = tr("UI_LOBBY_COUNT").format({"n": room.players.size(), "max": config.max_players})
	_minutes.text = tr("UI_LOBBY_MINUTES").format({"n": LobbyRules.minutes_estimate(room.rounds, config.minutes_per_round)})
	_mode_note.text = tr("UI_LOBBY_MODE_RANDOM_NOTE" if room.mode == RoomState.Mode.RANDOM else "UI_LOBBY_MODE_HOST_NOTE")
	var waiting := LobbyRules.waiting_count(room)
	var ok := LobbyRules.can_start(room, config.min_players)
	_start.disabled = not ok
	if room.players.size() < config.min_players:
		_status.text = tr("UI_LOBBY_NEED_PLAYERS").format({"n": config.min_players - room.players.size()})
		_status.add_theme_color_override("font_color", PlayUi.ORANGE_DARK)
	elif waiting > 0:
		_status.text = tr("UI_LOBBY_WAITING").format({"n": waiting})
		_status.add_theme_color_override("font_color", PlayUi.ORANGE_DARK)
	else:
		_status.text = tr("UI_LOBBY_ALL_READY")
		_status.add_theme_color_override("font_color", PlayUi.GREEN)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _count:
		_refresh()


func _player_slot(p: RoomState.Player) -> Control:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = SLOT_SIZE
	var border := PlayUi.GREEN if p.ready else PlayUi.LINE
	slot.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.WHITE, border, 2, 16), 8, 14))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	slot.add_child(col)
	var face := PlayAvatar.new(p.nickname, PlayUi.AVATAR_COLORS[p.color_index % PlayUi.AVATAR_COLORS.size()])
	face.custom_minimum_size = Vector2(56, 56)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(face)
	var name_label := PlayUi.label(p.nickname, PlayUi.FONT_BODY, PlayUi.INK, 800, false)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	PlayUi.fit_text(name_label, SLOT_SIZE.x - 18, 13)
	col.add_child(name_label)
	var status := HBoxContainer.new()
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	status.add_theme_constant_override("separation", 4)
	if p.ready:
		var tick := PlayIcon.new(PlayIcon.Kind.CHECK, PlayUi.GREEN)
		tick.custom_minimum_size = Vector2(16, 16)
		tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status.add_child(tick)
	status.add_child(PlayUi.label("UI_LOBBY_READY" if p.ready else "UI_LOBBY_NOT_READY", 14, PlayUi.GREEN if p.ready else PlayUi.MUTED, 700))
	col.add_child(status)
	slot.accessibility_name = "%s, %s" % [p.nickname, tr("UI_LOBBY_READY" if p.ready else "UI_LOBBY_NOT_READY")]
	if p.is_host:
		# "Host" sits on the top edge of the slot, like a name badge.
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.custom_minimum_size = Vector2.ZERO
		var badge := PlayUi.tag("UI_LOBBY_HOST", PlayUi.YELLOW, PlayUi.INK, 13, PlayUi.PURPLE_DEEP)
		holder.add_child(badge)
		badge.position = Vector2(SLOT_SIZE.x * 0.5 - 30, -27)
		col.add_child(holder)
		col.move_child(holder, 0)
	return slot


func _copy_code() -> void:
	DisplayServer.clipboard_set(_room.code)
	_toast.show_message(tr("UI_LOBBY_COPIED").format({"code": _room.code}))


## There is no share sheet in the engine; the invite text goes to the
## clipboard, ready to paste in a chat.
func _share() -> void:
	DisplayServer.clipboard_set(tr("UI_LOBBY_INVITE_TEXT").format({"code": _room.code}))
	_toast.show_message(tr("UI_LOBBY_INVITE_COPIED"))


func _on_start() -> void:
	if service.start():
		started.emit()


func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## An open seat: a dashed outline with "+ Undang". Tapping it invites.
class _EmptySlot:
	extends Button

	const DASH := 9.0
	const GAP := 7.0

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		accessibility_name = TranslationServer.translate("UI_LOBBY_INVITE")
		var clear := StyleBoxEmpty.new()
		for s in ["normal", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(s, clear)
		add_theme_stylebox_override("hover", PlayUi.box(Color(PlayUi.PURPLE, 0.05), Color(0, 0, 0, 0), 0, 16))
		add_theme_stylebox_override("focus", PlayUi.focus_ring(16))
		var col := VBoxContainer.new()
		col.set_anchors_preset(Control.PRESET_FULL_RECT)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 8)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var circle := Panel.new()
		circle.custom_minimum_size = Vector2(48, 48)
		circle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		circle.add_theme_stylebox_override("panel", PlayUi.box(PlayUi.TRACK, Color(0, 0, 0, 0), 0, 999))
		circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		PlayUi.add_icon(circle, PlayIcon.Kind.PLUS, PlayUi.PURPLE_LIGHT, 0.24)
		col.add_child(circle)
		var label := PlayUi.label("UI_LOBBY_INVITE", PlayUi.FONT_SMALL, PlayUi.MUTED, 700)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(label)
		add_child(col)
		JJUi.press_feedback(self)

	func _draw() -> void:
		var r := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		var col := Color(PlayUi.FRAME, 0.6)
		var edges := [
			[r.position, Vector2(r.end.x, r.position.y)],
			[Vector2(r.end.x, r.position.y), r.end],
			[r.end, Vector2(r.position.x, r.end.y)],
			[Vector2(r.position.x, r.end.y), r.position],
		]
		for e in edges:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var length := a.distance_to(b)
			var dir := (b - a) / length
			var t := 10.0
			while t < length - 10.0:
				draw_line(a + dir * t, a + dir * minf(t + DASH, length - 10.0), col, 2.0, true)
				t += DASH + GAP
		# Rounded corners as quarter arcs.
		var rad := 12.0
		draw_arc(r.position + Vector2(rad, rad), rad, PI, PI * 1.5, 8, col, 2.0, true)
		draw_arc(Vector2(r.end.x - rad, r.position.y + rad), rad, -PI * 0.5, 0.0, 8, col, 2.0, true)
		draw_arc(r.end - Vector2(rad, rad), rad, 0.0, PI * 0.5, 8, col, 2.0, true)
		draw_arc(Vector2(r.position.x + rad, r.end.y - rad), rad, PI * 0.5, PI, 8, col, 2.0, true)
