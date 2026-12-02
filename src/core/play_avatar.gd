## A player's placeholder face: the first letter of the nickname on a
## coloured rounded square. Stands in until players pick a jagoan.
##
## Example:
##   var face := PlayAvatar.new("Dimas", PlayUi.AVATAR_COLORS[0])
##   face.custom_minimum_size = Vector2(56, 56)
class_name PlayAvatar
extends Control

## The nickname; only its first letter is drawn.
var nickname: String = "":
	set(value):
		nickname = value
		queue_redraw()
var color: Color = PlayUi.ORANGE:
	set(value):
		color = value
		queue_redraw()
## Dark ring around the square (the settings card uses one).
var ring: bool = false


func _init(p_nickname: String = "", p_color: Color = PlayUi.ORANGE) -> void:
	nickname = p_nickname
	color = p_color
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


## The letter shown for [param p_nickname]: its first letter, upper case.
static func initial(p_nickname: String) -> String:
	var n := p_nickname.strip_edges()
	return n.substr(0, 1).to_upper() if not n.is_empty() else "?"


func _draw() -> void:
	var s := minf(size.x, size.y)
	var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
	var box := PlayUi.box(color, PlayUi.PURPLE_DEEP if ring else Color(0, 0, 0, 0), 3 if ring else 0, int(s * 0.22))
	draw_style_box(box, r)
	var font := PlayUi.display_font(800)
	var font_size := int(s * 0.56)
	var text := initial(nickname)
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var base := r.get_center() + Vector2(-ts.x * 0.5, font.get_ascent(font_size) * 0.5 - font.get_descent(font_size) * 0.35)
	var ink := PlayUi.INK if color.get_luminance() > 0.6 else PlayUi.WHITE
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
