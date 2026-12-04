## A room's lobby, for the host and for guests: the room code with copy and
## invite buttons, eight player slots, and the room settings (rounds,
## minigame mode, privacy).
##
## The host changes the settings and presses "Mulai main!" once every guest
## is ready; guests see the settings locked and press "Siap!" / "Batal
## siap". During a match the host gets "Kembali ke lobi". The role follows
## the room: when the host leaves, the next player becomes host here too.
##
## The room must already be made or joined in [param service]; the lobby
## shows [method RoomService.room] and redraws on every change.
## Lives inside the menu screen.
##
## Example:
##   var r: RoomResult = await service.create_room("Dimas")
##   if r.ok():
##       var lobby := LobbyView.new(config, service, toast)
##       lobby.left.connect(_back_to_menu)
##       add_child(lobby)
class_name LobbyView
extends Control

## The player left the room (back chevron, "Keluar room" or Back).
signal left
## The player is out of the room without leaving it: it closed, they were
## removed, or the connection stayed down.
signal closed(reason: RoomResult.Status)
## The match began (the host pressed "Mulai main!").
signal started
## An empty seat was tapped and the service reaches real accounts.
signal invite_requested

const CARD_SIZE := Vector2(1170, 620)
const SLOT_SIZE := Vector2(164, 156)
const SIDE_WIDTH := 300.0

var config: LobbyConfig
var service: RoomService

var _toast: PlayToast
var _room: RoomState
var _frame: Control
var _slots: GridContainer
var _code: Label
var _count: Label
var _minutes: Label
var _mode_note: Label
var _lock_note: Control
var _action: Button
var _status: Label
var _rounds: PlaySegmented
var _mode: PlaySegmented
var _busy := false
var _was_host := false
var _last_status: RoomState.Status = RoomState.Status.OPEN


## [param toast] is the screen's toast, shared so messages stay on top.
func _init(p_config: LobbyConfig, p_service: RoomService, toast: PlayToast) -> void:
	config = p_config
	service = p_service
	_toast = toast
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_room = service.room()
	_was_host = service.is_host()
	_last_status = _room.status
	service.changed.connect(_refresh)
	service.closed.connect(_on_closed)
	_build()
	_refresh()


func _ready() -> void:
	JJUi.pop(_frame, 0.94, 0.22)


func _exit_tree() -> void:
	if service.changed.is_connected(_refresh):
		service.changed.disconnect(_refresh)
	if service.closed.is_connected(_on_closed):
		service.closed.disconnect(_on_closed)


## Leaves the room. Returns true (the Back press is used up).
func handle_back() -> bool:
	_leave()
	return true


func _leave() -> void:
	service.leave()
	left.emit()


func _on_closed(reason: RoomResult.Status) -> void:
	closed.emit(reason)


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
	_code = PlayUi.heading(_room.code, 34, PlayUi.ORANGE_DARK)
	_code.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_code.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_code.accessibility_name = tr("UI_LOBBY_CODE_SPOKEN").format({"code": " ".join(_room.code.split(""))})
	row.add_child(_code)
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
	_rounds = PlaySegmented.new(options, maxi(0, config.round_options.find(_room.rounds)), false)
	_rounds.accessibility_name = tr("UI_LOBBY_ROUNDS")
	_rounds.changed.connect(_on_rounds)
	col.add_child(_rounds)

	col.add_child(_gap(4))
	col.add_child(PlayUi.label("UI_LOBBY_MODE", PlayUi.FONT_SMALL, PlayUi.INK, 700))
	_mode = PlaySegmented.new(PackedStringArray(["UI_LOBBY_MODE_RANDOM", "UI_LOBBY_MODE_HOST"]), int(_room.mode))
	_mode.changed.connect(_on_mode)
	col.add_child(_mode)
	_mode_note = PlayUi.label("", 14, PlayUi.MUTED, 600, true, true)
	col.add_child(_mode_note)

	col.add_child(_gap(4))
	col.add_child(PlayUi.label("UI_LOBBY_PRIVACY", PlayUi.FONT_SMALL, PlayUi.INK, 700))
	var privacy := PlaySegmented.new(PackedStringArray(["UI_LOBBY_PRIVATE", "UI_LOBBY_PUBLIC"]), 0)
	privacy.disable_option(1, "UI_COMING_SOON_SHORT")
	col.add_child(privacy)

	var lock := HBoxContainer.new()
	lock.add_theme_constant_override("separation", 6)
	var lock_icon := PlayIcon.new(PlayIcon.Kind.LOCK, PlayUi.MUTED)
	lock_icon.custom_minimum_size = Vector2(16, 16)
	lock_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lock.add_child(lock_icon)
	# One line, so the card keeps its size for guests too.
	var lock_text := PlayUi.label(tr("UI_LOBBY_HOST_ONLY"), 14, PlayUi.MUTED, 600, false)
	PlayUi.fit_text(lock_text, SIDE_WIDTH - 22, 11)
	lock.add_child(lock_text)
	_lock_note = lock
	col.add_child(lock)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	_action = PlayUi.button("UI_LOBBY_START", PlayUi.Kind.PRIMARY, 60)
	UiSfxPlayer.mark(_action, UiSfxPlayer.Kind.SELECT)
	_action.pressed.connect(_on_action)
	col.add_child(_action)
	_status = PlayUi.label("", 14, PlayUi.ORANGE_DARK, 700, false)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)
	return col


## Redraws everything that depends on the room (players, counts, roles,
## settings, the main button).
func _refresh() -> void:
	var room := service.room()
	if room == null:
		return
	_room = room
	var host := service.is_host()
	if host and not _was_host:
		_toast.show_message(tr("UI_LOBBY_YOU_ARE_HOST"))
	_was_host = host
	if room.status == RoomState.Status.PLAYING and _last_status != RoomState.Status.PLAYING:
		started.emit()
	_last_status = room.status

	_code.text = room.code
	for c in _slots.get_children():
		_slots.remove_child(c)
		c.queue_free()
	for p in room.players:
		_slots.add_child(_player_slot(p))
	for i in range(room.players.size(), room.max_players):
		var empty := _EmptySlot.new()
		empty.custom_minimum_size = SLOT_SIZE
		empty.pressed.connect(_on_empty_slot)
		_slots.add_child(empty)
	_count.text = tr("UI_LOBBY_COUNT").format({"n": room.players.size(), "max": room.max_players})
	_minutes.text = tr("UI_LOBBY_MINUTES").format({"n": LobbyRules.minutes_estimate(room.rounds, config.minutes_per_round)})
	_mode_note.text = tr("UI_LOBBY_MODE_RANDOM_NOTE" if room.mode == RoomState.Mode.RANDOM else "UI_LOBBY_MODE_HOST_NOTE")

	var can_edit := host and room.status == RoomState.Status.OPEN
	_rounds.select(maxi(0, config.round_options.find(room.rounds)))
	_mode.select(int(room.mode))
	_set_segmented_enabled(_rounds, config.round_options.size(), can_edit)
	_set_segmented_enabled(_mode, 2, can_edit)
	_lock_note.visible = not host
	_refresh_action(room, host)


## The main button and the line under it, for this player's role and the
## room's state.
func _refresh_action(room: RoomState, host: bool) -> void:
	var me := room.find(service.my_id())
	var playing := room.status == RoomState.Status.PLAYING
	var waiting := LobbyRules.waiting_count(room)
	var color := PlayUi.ORANGE_DARK
	if playing:
		_action.text = "UI_LOBBY_BACK_TO_LOBBY" if host else "UI_LOBBY_PLAYING_GUEST"
		_style_action(PlayUi.ORANGE_DARK, PlayUi.WHITE)
		_action.disabled = _busy or not host
		_status.text = tr("UI_LOBBY_PLAYING")
		color = PlayUi.PURPLE
	elif host:
		_action.text = "UI_LOBBY_START"
		_style_action(PlayUi.ORANGE_DARK, PlayUi.WHITE)
		_action.disabled = _busy or not LobbyRules.can_start(room, config.min_players)
		if room.players.size() < config.min_players:
			_status.text = tr("UI_LOBBY_NEED_PLAYERS").format({"n": config.min_players - room.players.size()})
		elif waiting > 0:
			_status.text = tr("UI_LOBBY_WAITING").format({"n": waiting})
		else:
			_status.text = tr("UI_LOBBY_ALL_READY")
			color = PlayUi.GREEN
	else:
		var ready := me != null and me.ready
		_action.text = "UI_LOBBY_UNREADY" if ready else "UI_LOBBY_SET_READY"
		if ready:
			_style_action(PlayUi.WHITE, PlayUi.GREEN, PlayUi.GREEN)
		else:
			_style_action(PlayUi.GREEN, PlayUi.WHITE)
		_action.disabled = _busy
		_status.text = tr("UI_LOBBY_WAIT_HOST")
		color = PlayUi.GREEN if ready else PlayUi.MUTED
	_status.add_theme_color_override("font_color", color)


func _style_action(bg: Color, fg: Color, border: Color = Color(0, 0, 0, 0)) -> void:
	var bw := 3 if border.a > 0 else 0
	var normal := PlayUi.pad(PlayUi.box(bg, border, bw, PlayUi.RADIUS, Vector2(0, 5)), 20, 6)
	var hover := PlayUi.pad(PlayUi.box(bg.lightened(0.08), border, bw, PlayUi.RADIUS, Vector2(0, 5)), 20, 6)
	var pressed := PlayUi.pad(PlayUi.box(bg.lightened(0.08), border, bw, PlayUi.RADIUS, Vector2(0, 1.5)), 20, 6)
	_action.add_theme_stylebox_override("normal", normal)
	_action.add_theme_stylebox_override("hover", hover)
	_action.add_theme_stylebox_override("pressed", pressed)
	_action.add_theme_stylebox_override("hover_pressed", pressed)
	PlayUi.set_button_text_color(_action, fg)


func _set_segmented_enabled(seg: PlaySegmented, count: int, on: bool) -> void:
	for i in count:
		var b := seg.button(i)
		b.disabled = not on
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
		# The chosen option stays orange while locked, so guests can read it.
		if b.button_pressed:
			b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("pressed"))
			b.add_theme_color_override("font_disabled_color", PlayUi.WHITE)
		else:
			b.add_theme_stylebox_override("disabled", PlayUi.pad(PlayUi.box(Color(0, 0, 0, 0)), 8, 2))
			b.add_theme_color_override("font_disabled_color", PlayUi.DISABLED_TEXT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _count:
		_refresh()


func _player_slot(p: RoomState.Player) -> Control:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = SLOT_SIZE
	var border := PlayUi.GREEN if p.ready else PlayUi.LINE
	var me := p.id == service.my_id()
	slot.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.WHITE, PlayUi.PURPLE if me and not p.ready else border, 3 if me else 2, 16), 8, 14))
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
	slot.accessibility_name = "%s%s, %s" % [p.nickname, " (%s)" % tr("UI_LOBBY_YOU") if me else "",
			tr("UI_LOBBY_READY" if p.ready else "UI_LOBBY_NOT_READY")]
	# "Host" or "Kamu" sits on the top edge of the slot, like a name badge.
	var badge_key := "UI_LOBBY_HOST" if p.is_host else ("UI_LOBBY_YOU" if me else "")
	if not badge_key.is_empty():
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.custom_minimum_size = Vector2.ZERO
		var badge := PlayUi.tag(badge_key, PlayUi.YELLOW if p.is_host else PlayUi.PURPLE,
				PlayUi.INK if p.is_host else PlayUi.WHITE, 13, PlayUi.PURPLE_DEEP)
		holder.add_child(badge)
		badge.position = Vector2(SLOT_SIZE.x * 0.5 - 30, -27)
		col.add_child(holder)
		col.move_child(holder, 0)
	return slot


func _on_rounds(i: int) -> void:
	var r: RoomResult = await service.set_rounds(config.round_options[i])
	_after_change(r)


func _on_mode(i: int) -> void:
	var r: RoomResult = await service.set_mode(i as RoomState.Mode)
	_after_change(r)


## A refused change: say why and show the room's real settings again.
func _after_change(r: RoomResult) -> void:
	if not is_inside_tree():
		return
	if not r.ok():
		_toast.show_message(tr(r.message_key()))
	_refresh()


func _on_action() -> void:
	if _busy or service.room() == null:
		return
	var room := service.room()
	var host := service.is_host()
	_busy = true
	_action.disabled = true
	var r: RoomResult
	if room.status == RoomState.Status.PLAYING:
		r = await service.end_match()
	elif host:
		r = await service.start()
	else:
		var me := room.find(service.my_id())
		r = await service.set_ready(not (me != null and me.ready))
	_busy = false
	_after_change(r)


func _on_empty_slot() -> void:
	if service.can_invite_accounts():
		invite_requested.emit()
	else:
		_share()


func _copy_code() -> void:
	DisplayServer.clipboard_set(_room.code)
	_toast.show_message(tr("UI_LOBBY_COPIED").format({"code": _room.code}))


## There is no share sheet in the engine; the invite text goes to the
## clipboard, ready to paste in a chat.
func _share() -> void:
	DisplayServer.clipboard_set(tr("UI_LOBBY_INVITE_TEXT").format({"code": _room.code}))
	_toast.show_message(tr("UI_LOBBY_INVITE_COPIED"))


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
