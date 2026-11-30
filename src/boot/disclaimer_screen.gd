## First screen: the anti-piracy notice in Indonesian and English, teal text on
## black between two white rules.
class_name DisclaimerScreen
extends BootScreen

const RULE_THICKNESS := 6.0
const RULE_INSET := 18.0
const TEXT_MARGIN_X := 90.0
const FONT_SIZE_ID := 34
const FONT_SIZE_EN := 26


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = JJPalette.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	for top: bool in [true, false]:
		var rule := ColorRect.new()
		rule.color = JJPalette.WHITE
		rule.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			rule.offset_top = RULE_INSET
			rule.offset_bottom = RULE_INSET + RULE_THICKNESS
		else:
			rule.offset_top = -RULE_INSET - RULE_THICKNESS
			rule.offset_bottom = -RULE_INSET
		add_child(rule)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = TEXT_MARGIN_X
	box.offset_right = -TEXT_MARGIN_X
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 36)
	add_child(box)

	box.add_child(make_label(config.disclaimer_text_id, FONT_SIZE_ID, JJPalette.TEAL))
	var en := make_label(config.disclaimer_text_en, FONT_SIZE_EN, JJPalette.TEAL)
	en.modulate.a = 0.8
	box.add_child(en)

	_play_timed(config.disclaimer_hold_seconds)


func _gui_input(event: InputEvent) -> void:
	if config.allow_skip and _is_tap(event) and _past_skip_guard():
		accept_event()
		_skip()
