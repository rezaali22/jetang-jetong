## "Dimas ngajak kamu main!": an invite from another account, shown at the
## top of the menu with the room code, "Gabung" and "Nanti aja".
##
## Example:
##   var banner := InviteBanner.new(invite)   # a row from my_invites()
##   banner.answered.connect(func(id: String, accept: bool) -> void: ...)
##   add_child(banner)
class_name InviteBanner
extends Control

## [param accept] true for "Gabung", false for "Nanti aja".
signal answered(invite_id: String, accept: bool)

const WIDTH := 620.0
const TOP := 104.0

var invite_id: String

var _card: PanelContainer
var _join: Button
var _later: Button


## [param invite] is one row of [method RoomService.fetch_invites].
func _init(invite: Dictionary) -> void:
	invite_id = str(invite.get("id", ""))
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	_card.position = Vector2(-WIDTH * 0.5, TOP)
	_card.custom_minimum_size = Vector2(WIDTH, 0)
	_card.add_theme_stylebox_override("panel", PlayUi.pad(PlayUi.box(PlayUi.CARD, PlayUi.FRAME, 4, 22, Vector2(0, 8)), 20, 14))
	add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_card.add_child(row)
	var from := str(invite.get("from_nickname", ""))
	var face := PlayAvatar.new(from, PlayUi.ORANGE)
	face.custom_minimum_size = Vector2(52, 52)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	var who := PlayUi.heading(tr("UI_INVITE_FROM").format({"name": from}), 24, PlayUi.INK)
	who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	PlayUi.fit_text(who, 300, 16)
	text.add_child(who)
	var code := str(invite.get("code", ""))
	var at := str(invite.get("from_username", ""))
	var detail := tr("UI_INVITE_ROOM").format({"code": code})
	if not at.is_empty():
		detail += "  ·  @" + at
	text.add_child(PlayUi.label(detail, 15, PlayUi.MUTED, 700, false))
	row.add_child(text)
	_later = PlayUi.button("UI_INVITE_DECLINE", PlayUi.Kind.SECONDARY, 48)
	_later.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_later.pressed.connect(_answer.bind(false))
	row.add_child(_later)
	_join = PlayUi.button("UI_INVITE_ACCEPT", PlayUi.Kind.PRIMARY, 52)
	_join.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiSfxPlayer.mark(_join, UiSfxPlayer.Kind.SELECT)
	_join.pressed.connect(_answer.bind(true))
	row.add_child(_join)
	_card.accessibility_name = "%s %s" % [who.text, detail]
	_card.accessibility_live = AccessibilityServer.LIVE_POLITE


func _ready() -> void:
	_card.resized.connect(func() -> void: _card.offset_transform_pivot = Vector2(_card.size.x * 0.5, 0))
	JJUi.pop(_card, 0.85, 0.25)


## Greys the buttons while the answer is on its way.
func set_busy(on: bool) -> void:
	_join.disabled = on
	_later.disabled = on
	_join.text = "UI_WAIT" if on else "UI_INVITE_ACCEPT"


func _answer(accept: bool) -> void:
	answered.emit(invite_id, accept)
