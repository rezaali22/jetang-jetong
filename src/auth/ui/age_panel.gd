## Step 1 (first launch only): the birth year, in two taps (decade, then
## year) with no keyboard. Neutral on purpose: no default year, no hint of
## which ages get what.
class_name AgePanel
extends AuthPanel

signal year_chosen(year: int)

var _this_year: int
var _hint: Label
var _grid: GridContainer
var _change_decade: Button
var _pending_year: int = 0
var _pending_token: int = 0


func _init(p_config: AuthConfig, this_year: int) -> void:
	super(p_config)
	_this_year = this_year
	add_child(JJUi.title(tr("AUTH_AGE_TITLE")))
	_hint = JJUi.label(tr("AUTH_AGE_HINT_DECADE"), JJUi.FONT_BODY, JJUi.TEXT_MUTED)
	add_child(_hint)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	add_child(_grid)
	_change_decade = JJUi.button(tr("AUTH_AGE_CHANGE_DECADE"), JJUi.Kind.LINK, 52)
	_change_decade.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_change_decade.add_theme_font_size_override("font_size", 20)
	_change_decade.pressed.connect(_show_decades)
	add_child(_change_decade)
	_show_decades()


## Opens the years of [param decade], as tapping its chip does (dev demos,
## tests).
func pick_decade(decade: int) -> void:
	_show_years(decade)


func _show_decades() -> void:
	_pending_token += 1
	_hint.text = tr("AUTH_AGE_HINT_DECADE")
	_change_decade.visible = false
	_clear_grid()
	var group := ButtonGroup.new()
	for d in AuthRules.decades(_this_year, config.oldest_age):
		var chip := JJUi.chip(tr("AUTH_DECADE").format({"decade": d}))
		chip.button_group = group
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.pressed.connect(_show_years.bind(d))
		_grid.add_child(chip)


func _show_years(decade: int) -> void:
	_hint.text = tr("AUTH_AGE_HINT_YEAR")
	_change_decade.visible = true
	_clear_grid()
	var group := ButtonGroup.new()
	var first: Button
	for y in AuthRules.years_in_decade(decade, _this_year, config.oldest_age):
		var chip := JJUi.chip(str(y))
		chip.button_group = group
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.pressed.connect(_pick_year.bind(y, chip))
		_grid.add_child(chip)
		JJUi.pop(chip, 0.85, 0.2)
		if first == null:
			first = chip
	if first and get_viewport() and get_viewport().gui_get_focus_owner() != null:
		first.grab_focus()


## A short pause before moving on, so a slip of the finger can be fixed by
## tapping another year.
func _pick_year(year: int, chip: Button) -> void:
	_pending_year = year
	_pending_token += 1
	var token := _pending_token
	JJUi.pop(chip, 0.85, 0.2)
	await get_tree().create_timer(config.year_confirm_seconds).timeout
	if token == _pending_token and is_inside_tree():
		year_chosen.emit(_pending_year)


func _clear_grid() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
