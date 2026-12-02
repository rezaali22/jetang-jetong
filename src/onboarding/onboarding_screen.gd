## First-launch questions, one card each over the purple sky:
##   1. "Kapan kamu lahir?"  decade, then year (two taps, no keyboard)
##   2. "Siapa namamu?"      the display name, typed by hand; only when the
##                           Google account gave no name
## then the menu. A player who has answered both goes straight to the
## menu; one who closed the app after the year resumes at the name.
##
## The year is neutral on purpose: nothing is pre-chosen and nothing hints
## which ages get what. Sign-in is not asked here: the title's
## LoginDialog already required Google before the player got this far
## (sign-in required, decided 2026-12-02; replaced guest-first).
##
## Opened by the loading screen (boot_config next_scene_path).
##
## Dev shortcuts (after "--"):
##   --onboard-reset            forget the year and the name first
##   --onboard-step=age|name    open at that card
##   --onboard-demo=year|error  act on the first card (screenshots)
class_name OnboardingScreen
extends Control

enum Step { AGE, NAME }

const DEFAULT_CONFIG := "res://assets/data/auth_config.tres"
const AGE_CARD_WIDTH := 760.0
const NAME_CARD_WIDTH := 620.0
const GRID_COLUMNS := 5

## Injected config; the default file is loaded when none is set. Uses the
## age range and the nickname rules.
@export var config: AuthConfig
## Injectable for tests; user://account.cfg otherwise.
var store: AccountStore
## Injectable for tests; picked by [AuthServices] otherwise.
var service: AuthService
## Injectable for tests; the system clock otherwise.
var this_year: int = 0

var _step: Step = Step.AGE
var _holder: Control
var _card: PanelContainer
var _toast: PlayToast
var _decade_grid: GridContainer
var _year_grid: GridContainer
var _year_hint: Label
var _continue: Button
var _year: int = 0
var _field: LineEdit
var _count: Label
var _error: Label
var _go: Button
var _leaving: bool = false
var _dev_step: int = -1
var _dev_demo: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	GameSettings.load_and_apply(get_viewport())
	if config == null:
		config = load(DEFAULT_CONFIG)
	if store == null:
		store = AccountStore.new()
		store.load_from_disk()
	if this_year == 0:
		this_year = int(Time.get_date_dict_from_system()["year"])
	_read_dev_args()
	if store.onboarded() and _dev_step < 0:
		FrontNav.go_to(get_tree(), FrontNav.MENU_SCENE)
		return
	_build()
	var first := Step.AGE if store.birth_year == 0 else Step.NAME
	if _dev_step >= 0:
		first = _dev_step as Step
	_show(first)
	_run_demo()
	# Only phones and tablets have an on-screen keyboard to dodge.
	set_process(DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD))


func _build() -> void:
	var sky := PlayBackdrop.new()
	sky.dimmed = true
	add_child(sky)
	_holder = CenterContainer.new()
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_holder)
	_toast = PlayToast.new()
	add_child(_toast)


func _show(step: Step) -> void:
	_step = step
	if _card:
		_holder.remove_child(_card)
		_card.queue_free()
	_card = _build_age() if step == Step.AGE else _build_name()
	_holder.add_child(_card)
	_card.offset_transform_enabled = true
	_card.resized.connect(func() -> void: _card.offset_transform_pivot = _card.size * 0.5)
	JJUi.pop(_card, 0.94, 0.22)


# --- Card 1: birth year -------------------------------------------------------


func _build_age() -> PanelContainer:
	var card := PlayUi.card()
	card.custom_minimum_size = Vector2(AGE_CARD_WIDTH, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	col.add_child(PlayUi.step_dots(0, 2, tr("UI_STEP_1_OF_2")))
	var title := PlayUi.heading("UI_AGE_TITLE", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := PlayUi.label("UI_AGE_SUB", PlayUi.FONT_BODY, PlayUi.MUTED, 600, true, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	col.add_child(PlayUi.label("UI_AGE_DECADE", PlayUi.FONT_SMALL, PlayUi.MUTED, 700))
	_decade_grid = _grid()
	var decades := ButtonGroup.new()
	for d in AuthRules.decades(this_year, config.oldest_age):
		var chip := PlayUi.chip(tr("AUTH_DECADE").format({"decade": d}), 48)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.button_group = decades
		chip.pressed.connect(_show_years.bind(d))
		_decade_grid.add_child(chip)
	col.add_child(_decade_grid)

	col.add_child(PlayUi.label("UI_AGE_YEAR", PlayUi.FONT_SMALL, PlayUi.MUTED, 700))
	var years_box := VBoxContainer.new()
	# Room for two rows of years, so the card does not jump on the first tap.
	years_box.custom_minimum_size = Vector2(0, 104)
	_year_hint = PlayUi.label("UI_AGE_PICK_DECADE", PlayUi.FONT_SMALL, PlayUi.DISABLED_TEXT, 600)
	years_box.add_child(_year_hint)
	_year_grid = _grid()
	years_box.add_child(_year_grid)
	col.add_child(years_box)

	_continue = PlayUi.button("UI_CONTINUE", PlayUi.Kind.PRIMARY, 58)
	_continue.disabled = true
	UiSfxPlayer.mark(_continue, UiSfxPlayer.Kind.SELECT)
	_continue.pressed.connect(_confirm_year)
	col.add_child(_continue)
	_year = 0
	return card


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = GRID_COLUMNS
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	return g


## Lists the years of [param decade]; a year picked in another decade is
## dropped, so "Lanjut" waits for a year in this one.
func _show_years(decade: int) -> void:
	_year_hint.visible = false
	_year = 0
	_continue.disabled = true
	for c in _year_grid.get_children():
		_year_grid.remove_child(c)
		c.queue_free()
	var group := ButtonGroup.new()
	for y in AuthRules.years_in_decade(decade, this_year, config.oldest_age):
		var chip := PlayUi.chip(str(y), 48)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.button_group = group
		chip.pressed.connect(_pick_year.bind(y))
		_year_grid.add_child(chip)
		JJUi.pop(chip, 0.85, 0.18)


func _pick_year(year: int) -> void:
	_year = year
	_continue.disabled = false


func _confirm_year() -> void:
	if _year == 0:
		return
	store.birth_year = _year
	store.save()
	# The display name normally comes from the Google account at sign-in;
	# the name card is only for an account that had none.
	if store.nickname.is_empty():
		_show(Step.NAME)
	else:
		_leaving = true
		_go_to_menu()


# --- Card 2: name ---------------------------------------------------------------


func _build_name() -> PanelContainer:
	var card := PlayUi.card()
	card.custom_minimum_size = Vector2(NAME_CARD_WIDTH, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	# Back chevron on the left, the step dots centred, on one row.
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 40)
	var back := PlayUi.back_button("UI_BACK")
	# 16 px inside the 6 px frame; the card's padding is 40 x 30.
	back.position = Vector2(6 + PlayUi.CORNER_INSET - 40, 6 + PlayUi.CORNER_INSET - 30)
	back.size = Vector2(PlayUi.CORNER_BUTTON, PlayUi.CORNER_BUTTON)
	back.pressed.connect(func() -> void: _show(Step.AGE))
	top.add_child(back)
	var dots := PlayUi.step_dots(1, 2, tr("UI_STEP_2_OF_2"))
	dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.add_child(dots)
	col.add_child(top)

	var title := PlayUi.heading("UI_NAME_TITLE", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := PlayUi.label("UI_NAME_SUB", PlayUi.FONT_BODY, PlayUi.MUTED, 600, true, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	col.add_child(PlayUi.label("UI_NAME_LABEL", PlayUi.FONT_SMALL, PlayUi.MUTED, 700))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_field = PlayUi.field()
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.max_length = config.nickname_max + 4
	_field.accessibility_name = tr("UI_NAME_LABEL")
	# The account's name when there is one; otherwise typed by hand.
	_field.text = store.nickname
	_field.text_changed.connect(func(_t: String) -> void: _validate(true))
	_field.text_submitted.connect(func(_t: String) -> void: _submit())
	row.add_child(_field)
	col.add_child(row)

	var under := HBoxContainer.new()
	_error = PlayUi.label("", PlayUi.FONT_SMALL, PlayUi.RED, 700, true, true)
	_error.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	under.add_child(_error)
	_count = PlayUi.label("", 14, PlayUi.MUTED, 600, false)
	_count.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	under.add_child(_count)
	col.add_child(under)

	_go = PlayUi.button("UI_NAME_GO", PlayUi.Kind.PRIMARY, 58)
	UiSfxPlayer.mark(_go, UiSfxPlayer.Kind.SELECT)
	_go.pressed.connect(_submit)
	col.add_child(_go)
	_validate(false)
	return card


## Live check. An empty field only disables the button; any other problem
## is spelled out under the field.
func _validate(show_error: bool) -> bool:
	var clean := AuthRules.clean_nickname(_field.text)
	var key := AuthRules.validate_nickname(_field.text, config.nickname_min, config.nickname_max, config.blocked_words)
	_count.text = "%d/%d" % [clean.length(), config.nickname_max]
	_go.disabled = not key.is_empty()
	var visible_error := show_error and not key.is_empty() and not clean.is_empty()
	_error.text = tr(key).format({"min": config.nickname_min, "max": config.nickname_max}) if visible_error else ""
	PlayUi.set_field_error(_field, visible_error)
	return key.is_empty()


func _submit() -> void:
	if _leaving:
		return
	if not _validate(true):
		JJUi.shake(_field)
		return
	_leaving = true
	store.nickname = AuthRules.clean_nickname(_field.text)
	store.save()
	# Also on the account, so it follows the player to another phone. Not
	# waited for: offline, the name stays on this phone and Kelola Akun
	# saves it again on the next edit.
	if service == null:
		service = AuthServices.make(config, store, get_tree())
	service.save_profile(PlayerProfile.make(store.nickname, ""))
	_go_to_menu()


func _go_to_menu() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void: FrontNav.go_to(get_tree(), FrontNav.MENU_SCENE))


# --- Back, keyboard, dev ------------------------------------------------------


func _go_back(from_system: bool) -> void:
	if _leaving:
		return
	if _step == Step.NAME:
		_show(Step.AGE)
	elif from_system:
		AppQuit.quit_gracefully(get_tree())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			AppQuit.quit_gracefully(get_tree())
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_go_back(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		accept_event()
		_go_back(false)


## Lifts the card above the on-screen keyboard while the name is typed.
func _process(_delta: float) -> void:
	if _holder == null:
		return
	var kb := DisplayServer.virtual_keyboard_get_height()
	var lift := 0.0
	if kb > 0:
		var scale := get_viewport_rect().size.y / float(DisplayServer.window_get_size().y)
		lift = minf(float(kb) * scale * 0.6, 240.0)
	_holder.offset_top = lerpf(_holder.offset_top, -lift, 0.3)
	_holder.offset_bottom = _holder.offset_top


func _read_dev_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--onboard-reset":
			store.reset_all()
		elif arg.begins_with("--onboard-step="):
			_dev_step = Step.NAME if arg.get_slice("=", 1) == "name" else Step.AGE
		elif arg.begins_with("--onboard-demo="):
			_dev_demo = arg.get_slice("=", 1)


func _run_demo() -> void:
	match _dev_demo:
		"year":
			if _step == Step.AGE:
				var decades := AuthRules.decades(this_year, config.oldest_age)
				var i := decades.find(1990)
				var chip := _decade_grid.get_child(maxi(i, 0)) as Button
				chip.button_pressed = true
				_show_years(decades[maxi(i, 0)])
				var year := _year_grid.get_child(mini(7, _year_grid.get_child_count() - 1)) as Button
				year.button_pressed = true
				_pick_year(int(year.text))
		"error":
			if _step == Step.NAME:
				_field.text = "Jo"
				_validate(true)
