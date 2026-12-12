## TOTEM's play area at 1280 x 720: the softened backdrop photo with its
## living layer (gulls, light on the river, foam and spray on the beach),
## one bobbing cargo ship per seat carrying its container totem, the
## cowgirl sitting on top (picking her nose, sad and waving at STOP), the
## landing, nose-pick and flick once a seat finishes, the water, and the
## X (wrong) and O (finished) marks with the player's name.
## From the prototype's draw(), drawBackdrop(), drawWater() and vignette().
## Where each ship stands and how big it is drawn comes from [TotemLayout]:
## alone, the totem is large in the middle; two, side by side; more, the
## local player's in the middle and the others smaller (and darkened) beside it.
##
## Display only: [TotemView] feeds it the server and its clock, and tells
## it when a seat dropped a level ([method on_hit]) or finished
## ([method on_finish]).
##
## Example:
##   var world := TotemWorld.new(cfg, server, 1)
##   stage.add_child(world)
##   world.clock = t                  # every frame, seconds
##   world.on_hit(slot)
class_name TotemWorld
extends Control

const W := 1280.0
const H := 720.0
## The deck line every totem stands on, and the top they are cut at.
const GROUND := 496.0
const TOP := 62.0
const WATER_TOP := GROUND + 17.0
const WATER_BOTTOM := GROUND + 50.0
## The living layer is drawn at the prototype's 320 x 180, scaled up.
const LIVE := Vector2(320, 180)
## The photo is softened by shrinking it to this and back (a 4 px blur).
const SOFT := Vector2i(256, 144)

var config: TotemConfig
var server: TotemServer
## Seconds, from the view; drives every animation.
var clock := 0.0
## STOP and the results: totems wobble, cowgirls wave.
var stopped := false
## The results are up: winners dance.
var results := false
## Slots that won (dance at the results).
var champs: Array[int] = []

## The local player's slot (drawn in the middle).
var local_slot := 1
## Where each seat stands, by seat index (from [method setup]).
var layout: TotemLayout

var _photo: Texture2D
var _photo_id := ""
var _tint := Color(0, 0, 0, 0)
var _vignette: GradientTexture2D
var _water: GradientTexture2D
## Per slot (clock seconds): last drop, finish.
var _drop_at := {}
var _finish_at := {}
var _miss_at := {}
var _flicked := {}
## Flicked boogers: {from, v, at}.
var _fx: Array[Dictionary] = []


## [param p_local_slot]: the local player's slot.
func _init(p_config: TotemConfig, p_server: TotemServer, p_local_slot: int = 1) -> void:
	config = p_config
	server = p_server
	local_slot = p_local_slot
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(W, H)
	_vignette = CekihLook.gradient(PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0.03, 0.5)]),
			PackedFloat32Array([0.0, 0.48, 1.0]), true, Vector2(0.5, 0.46), Vector2(1.08, 0.46))
	_water = CekihLook.gradient(PackedColorArray([Color(0.25, 0.55, 0.67, 0.9), Color(0.1, 0.33, 0.46, 0.94),
			Color(0.04, 0.16, 0.26, 0.96), Color(0.03, 0.09, 0.17, 0.0)]), PackedFloat32Array([0.0, 0.3, 0.8, 1.0]))
	setup()


## Lays the lanes out for the server's seats and softens the round's photo.
func setup() -> void:
	layout = TotemLayout.arrange(server.seats.size(), local_slot - 1, config)
	_drop_at.clear()
	_finish_at.clear()
	_miss_at.clear()
	_flicked.clear()
	_fx.clear()
	champs.clear()
	stopped = false
	results = false
	var bg := config.backdrop_for(server.round_seed)
	_photo = _soften(bg)
	_photo_id = config.backdrop_keys[bg] if bg >= 0 and bg < config.backdrop_keys.size() else ""


## The middle of [param slot]'s lane.
func lane_x(slot: int) -> float:
	return layout.xs[slot - 1]


## How big [param slot]'s ship is drawn (1 = the prototype's size).
func lane_scale(slot: int) -> float:
	return layout.scales[slot - 1]


## [param slot]'s drawing transform: scaled about the middle of its deck,
## raised by [param bob].
func _seat_xf(slot: int, bob: float) -> Transform2D:
	var cx := lane_x(slot)
	var k := lane_scale(slot)
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2(cx, GROUND + bob)) * Transform2D(0.0, Vector2(-cx, -GROUND))


## The cut line in [param slot]'s own (unscaled) space that lands on [constant TOP].
func _top_of(slot: int) -> float:
	return GROUND - (GROUND - TOP) / lane_scale(slot)


## The translation key of this round's backdrop ("" with none).
func backdrop_key() -> String:
	return _photo_id


## [param slot] unloaded a container: its totem drops a level.
func on_hit(slot: int) -> void:
	_drop_at[slot] = clock


## [param slot] pressed a wrong colour (the X pops in).
func on_miss(slot: int) -> void:
	_miss_at[slot] = clock


## [param slot] cleared its totem: the cowgirl lands and does her gag.
func on_finish(slot: int) -> void:
	_finish_at[slot] = clock


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


# --- Backdrop ---------------------------------------------------------------------------


## The photo cropped to the screen, shrunk and grown back (soft), brightened
## and saturated as the prototype's CSS filter. Null with no photo.
func _soften(index: int) -> Texture2D:
	_tint = Color(0, 0, 0, 0)
	if index < 0 or index >= config.backdrops.size() or config.backdrops[index] == null:
		return null
	var img := config.backdrops[index].get_image()
	if img == null:
		return config.backdrops[index]
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var crop_y := config.backdrop_crop[index] if index < config.backdrop_crop.size() else 0.5
	var sz := Vector2(img.get_size())
	var k := maxf(W / sz.x, H / sz.y)
	var cut := Vector2(W, H) / k
	var at := Vector2((sz.x - cut.x) * 0.5, (sz.y - cut.y) * crop_y)
	img = img.get_region(Rect2i(Vector2i(at), Vector2i(cut)))
	img.resize(SOFT.x, SOFT.y, Image.INTERPOLATE_LANCZOS)
	var beach := index == 1
	img.adjust_bcs(1.12 if beach else 1.0, 1.0, 1.2 if beach else 1.1)
	if beach:
		# The warm overlay: orange high, pink in the middle, violet low.
		_tint = Color(1.0, 0.55, 0.3, 0.14)
	return ImageTexture.create_from_image(img)


func _draw_backdrop() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("10142b"))
	if _photo:
		draw_texture_rect(_photo, Rect2(0, 0, W, H), false)
		if _tint.a > 0.0:
			CekihLook.gradient_polygon(self, PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(W, H), Vector2(0, H)]),
					Rect2(0, 0, W, H), CekihLook.gradient(PackedColorArray([_tint, Color(1, 0.47, 0.43, 0.08), Color(0.47, 0.24, 0.59, 0.12)]),
					PackedFloat32Array([0.0, 0.5, 1.0])))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(W / LIVE.x, H / LIVE.y))
	_draw_live(clock)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.25))


## The living layer over the photo, in 320 x 180 space.
func _draw_live(ts: float) -> void:
	var beach := _photo_id == "TOTEM_BG_BEACH"
	if beach:
		var pulse := 0.4 + 0.1 * sin(ts * 1.4)
		for i in 6:
			var r := 75.0 * (1.0 - i / 6.0)
			draw_circle(Vector2(273, -12), r, Color(1, 0.88, 0.7, pulse * 0.18), true, -1.0, true)
		_gulls(ts, 18.0, Color(0.1, 0.06, 0.16, 0.85))
		# Foam along the shoreline.
		for k in 30:
			var x := fmod(k * 29.0 + sin(ts * 0.9 + k) * 6.0, 225.0)
			var y := 68.0 + (k % 5) * 3.5 + sin(ts * 1.8 + k * 0.7) * 1.2
			var a := 0.5 + 0.5 * sin(ts * 2.2 + k * 1.3)
			if a > 0.15:
				TotemArt.fill_ellipse(self, Vector2(x, y), Vector2(2.2 + (k % 3), 0.45), Color(1, 1, 1, a * 0.55))
		# Spray off the rocks every 2.6 s.
		var sp := fmod(ts, 2.6) / 2.6
		if sp < 0.5:
			var e := sp / 0.5
			for k in 14:
				var ang := -PI * (0.15 + 0.7 * k / 13.0)
				var rad := e * (12.0 + (k % 4) * 4.0)
				var p := Vector2(122 + cos(ang) * rad * 1.4, 58 + sin(ang) * rad + e * e * 14.0)
				draw_circle(p, 0.7 + (k % 3) * 0.25, Color(1, 1, 1, (1.0 - e) * 0.45), true, -1.0, true)
		# Glints on the wet sand.
		for k in 16:
			var a := sin(ts * 3.0 + k * 2.1)
			if a >= 0.5:
				TotemArt.fill_ellipse(self, Vector2((k * 41) % 215, 150 + (k * 13) % 34), Vector2(1.4, 0.35), Color(1, 0.93, 0.75, (a - 0.5) * 1.4))
		return
	_gulls(ts, 30.0, Color(0.16, 0.17, 0.24, 0.8))
	# Light sliding over the river, skipping the middle pier.
	for k in 40:
		var spd := 5.0 + (k % 4) * 2.5
		var x := fmod(k * 53.0 + ts * spd, 340.0) - 10.0
		var y := 110.0 + (k * 37) % 66
		if x > 136.0 and x < 192.0 and y < 150.0:
			continue
		var a := sin(ts * 1.6 + k * 0.9)
		if a >= 0.0:
			TotemArt.fill_ellipse(self, Vector2(x, y), Vector2(1.6 + (k % 3), 0.28), Color(0.92, 0.96, 1, a * 0.55))


func _gulls(ts: float, y0: float, col: Color) -> void:
	var bt := fmod(ts, 13.0)
	if bt > 8.0:
		return
	for k in 3:
		var x := bt * 44.0 - 20.0 + k * 8.0
		var y := y0 + k * 3.5 + sin(ts * 2.4 + k) * 1.6
		var f := sin(ts * 9.0 + k * 1.3) * 1.3
		var left := TotemArt.quad(Vector2(x - 3, y - f), Vector2(x - 1.2, y - 1.4), Vector2(x, y), 4)
		var right := TotemArt.quad(Vector2(x, y), Vector2(x + 1.2, y - 1.4), Vector2(x + 3, y - f), 4)
		left.append_array(right.slice(1))
		draw_polyline(left, col, 0.45, true)


# --- Ships and totems -----------------------------------------------------------------


func _draw() -> void:
	_draw_backdrop()
	var marks: Array = []
	var rings: Array = []
	# The others first, darkened, then the local player's totem over them.
	var hero_seat: TotemServer.Seat = null
	for s in server.seats:
		if s.slot - 1 == layout.hero:
			hero_seat = s
		else:
			_draw_seat(s, marks, rings)
	if hero_seat:
		_draw_side_veil()
		_draw_seat(hero_seat, marks, rings)
	_draw_water()
	draw_texture_rect(_vignette, Rect2(0, 0, W, H), false)
	_draw_fx()
	for m: Array in marks:
		var s: TotemServer.Seat = m[0]
		var e := minf(1.0, (clock - _miss_at.get(s.slot, clock)) / 0.11)
		var sc := 0.5 + 0.7 * e if e < 1.0 else 1.0 + 0.04 * sin(clock * 25.0)
		TotemArt.cross_mark(self, Transform2D(), m[1], sc * _mark_scale(s.slot), s.label, TotemArt.seat_colors(s.slot, s.is_bot())[1])
	for r: Array in rings:
		var s: TotemServer.Seat = r[0]
		var e := minf(1.0, (clock - _finish_at.get(s.slot, clock) - 0.25) / 0.16)
		var sc := 0.4 + 0.75 * e if e < 1.0 else 1.04 - 0.04 * minf(1.0, (clock - _finish_at.get(s.slot, clock) - 0.41) / 0.12)
		TotemArt.ring_mark(self, Transform2D(), r[1], sc, 44.0 * _mark_scale(s.slot), s.label, TotemArt.seat_colors(s.slot, s.is_bot())[1])


## The X and O marks follow the ship's size, within reason.
func _mark_scale(slot: int) -> float:
	return clampf(lane_scale(slot), 0.75, 1.3)


## Darkens the others' lanes (3+ seats), so the local totem stands out.
func _draw_side_veil() -> void:
	if config.side_dim <= 0.0:
		return
	var hx := layout.xs[layout.hero]
	var half := layout.widths[layout.hero] * 0.5 + config.lane_gap * 0.5
	var col := Color(0.04, 0.02, 0.13, config.side_dim)
	draw_rect(Rect2(0, 0, hx - half, GROUND + 13), col)
	draw_rect(Rect2(hx + half, 0, W - hx - half, GROUND + 13), col)


## [param s]'s ship, totem and cowgirl at its lane and scale; its X (wrong)
## and O (finished) marks are added to [param marks] and [param rings].
func _draw_seat(s: TotemServer.Seat, marks: Array, rings: Array) -> void:
	var playing := server.phase == TotemServer.Phase.PLAY
	var cx := lane_x(s.slot)
	var top := _top_of(s.slot)
	var cols := TotemArt.seat_colors(s.slot, s.is_bot())
	var bob := roundf(sin(clock * 1.7 + (s.slot - 1) * 0.9) * 2.2)
	var xf := _seat_xf(s.slot, bob)
	draw_set_transform_matrix(xf)
	var rem := server.left_of(s)
	var p := minf(1.0, (clock - _drop_at.get(s.slot, -10.0)) / maxf(0.001, config.drop_seconds))
	var off := -TotemArt.BOX.y * (1.0 - p)
	TotemArt.hull(self, xf, Vector2(cx, GROUND), TotemLayout.hull_width(), TotemArt.SLOT[s.slot - 1])
	var stun := playing and server.now_ms < s.stun_until
	var shake := sin(clock * 90.0) * 3.0 if stun else 0.0
	var shown := mini(ceili(config.visible_slots / lane_scale(s.slot)), rem)
	var bottom_x := cx - TotemArt.BOX.x * 0.5 + shake
	for k in range(shown - 1, -1, -1):
		var b := s.cleared + k
		var y := GROUND - (k + 1) * TotemArt.BOX.y + off
		if y + TotemArt.BOX.y < top:
			continue
		var x := cx - TotemArt.BOX.x * 0.5
		if stopped:
			x += sin(clock * 15.0 + k * 0.55) * mini(k + 1, 7) * 0.9
		if k == 0:
			x += shake
			bottom_x = x
		_crate_cut(server.colors[b], _variant(b), Vector2(x, y), top)
	if rem > 0 and playing:
		var pul := 0.6 + 0.4 * sin(clock * 10.0)
		var ring := Rect2(bottom_x - 4, GROUND - TotemArt.BOX.y + off - 4, TotemArt.BOX.x + 8, TotemArt.BOX.y + 8)
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(4)
		sb.border_color = Color("9aa0b8") if stun else Color(1, 0.88, 0.29, pul)
		sb.anti_aliasing = true
		draw_style_box(sb, ring)
	if stun:
		marks.append([s, xf * Vector2(bottom_x + TotemArt.BOX.x * 0.5, GROUND - TotemArt.BOX.y * 0.5 + off)])
	_draw_girl(s, xf, cx, rem, off, cols[1], rings, top)
	draw_set_transform_matrix(Transform2D())


## Wear variant of container [param b] (the same box looks the same on every ship).
func _variant(b: int) -> int:
	return (b * 7 + 3) % TotemArt.VARIANTS


## A container, its part above [param top] (the seat's cut line) cut away.
func _crate_cut(color: int, variant: int, top_left: Vector2, top: float) -> void:
	if top_left.y >= top or config.crates == null:
		TotemArt.crate(self, config.crates, color, variant, top_left)
		return
	var cut := top - top_left.y
	var cell := TotemArt.BOX + Vector2.ONE * TotemArt.ATLAS_PAD * 2.0
	var k := TotemArt.ATLAS_SCALE
	var src_y := clampi(color, 0, 2) * cell.y + TotemArt.ATLAS_PAD + cut
	var src := Rect2(Vector2(variant * cell.x + TotemArt.ATLAS_PAD, src_y) * k, Vector2(TotemArt.BOX.x, TotemArt.BOX.y - cut) * k)
	draw_texture_rect_region(config.crates, Rect2(top_left.x, top, TotemArt.BOX.x, TotemArt.BOX.y - cut), src)


## The cowgirl on [param s]'s totem: sitting on top while it is low enough
## to show her, or the landing and gag once the seat has finished.
## [param top]: the seat's cut line, in its own space.
func _draw_girl(s: TotemServer.Seat, xf: Transform2D, cx: float, rem: int, off: float, col: Color, rings: Array, top: float) -> void:
	var g := {"t": clock + (s.slot - 1) * 0.7, "col": col}
	if s.is_finished():
		var e: float = clock - _finish_at.get(s.slot, clock - 10.0)
		var y := GROUND
		var sq := 0.0
		if e < 0.25:
			var k := e / 0.25
			y = GROUND - TotemArt.BOX.y * 1.6 * (1.0 - k * k)
		elif e < 0.34:
			sq = 0.2 * (1.0 - (e - 0.25) / 0.09)
		g["sq"] = sq
		var arm := "nose" if e < 0.7 else ("inspect" if e < 1.1 else ("flick" if e < config.finish_gag_seconds else "nose"))
		g["arm"] = arm
		g["look"] = -2.2 if arm == "inspect" else 0.0
		g["mood"] = "squint" if arm == "inspect" else "happy"
		if results and champs.has(s.slot):
			g["dance"] = true
			g["arm"] = "dance" if sin(clock * 1.4) > 0.0 else "nose"
		var hand := TotemArt.girl(self, xf, Vector2(cx, y), g)
		if not _flicked.has(s.slot) and e >= 1.2:
			_flicked[s.slot] = true
			_fx.append({"from": xf * hand, "v": Vector2(-170, -240), "at": clock})
		if e > 0.2:
			_finished_word(xf, cx, minf(1.0, (e - 0.2) / 0.15), lane_scale(s.slot))
		if e >= 0.25:
			rings.append([s, xf * Vector2(cx, GROUND - 38.0)])
		return
	if rem * TotemArt.BOX.y > GROUND - top - 50.0:
		return
	var top_y := GROUND - rem * TotemArt.BOX.y + off
	var wx := sin(clock * 15.0 + rem * 0.55) * mini(rem, 7) * 0.9 if stopped else 0.0
	g["sit"] = true
	g["arm"] = "wave" if stopped else "nose"
	g["mood"] = "sad" if stopped else "happy"
	TotemArt.girl(self, xf, Vector2(cx + wx, top_y), g)


## "SELESAI!" over a finished ship, popping in ([param k] 0..1); on a
## small ship ([param ship_scale] under 1) the letters grow back to readable.
func _finished_word(xf: Transform2D, cx: float, k: float, ship_scale: float) -> void:
	var fs := maxi(21, ceili(15.0 / maxf(0.1, ship_scale)))
	var text := tr("TOTEM_FINISH")
	draw_set_transform_matrix(xf * Transform2D(-0.06, Vector2(k, k), 0.0, Vector2(cx, GROUND - 122.0)))
	TotemArt.outlined(self, TotemArt.bungee(), Vector2(-150, 0), text, fs, TotemArt.YELLOW, 7, TotemArt.INK, HORIZONTAL_ALIGNMENT_CENTER, 300)
	draw_set_transform_matrix(xf)


# --- Water, boogers --------------------------------------------------------------------


func _surface(x: float) -> float:
	return WATER_TOP + sin(clock * 1.9 + x * 0.031) * 1.6 + sin(clock * 1.2 - x * 0.013) * 1.2


func _draw_water() -> void:
	var pts := PackedVector2Array([Vector2(0, WATER_BOTTOM)])
	var crest := PackedVector2Array()
	var x := 0.0
	while x <= W:
		var y := _surface(x)
		pts.append(Vector2(x, y))
		crest.append(Vector2(x, y + 0.6))
		x += 16.0
	pts.append(Vector2(W, WATER_BOTTOM))
	CekihLook.gradient_polygon(self, pts, Rect2(0, WATER_TOP - 3, W, WATER_BOTTOM - WATER_TOP + 3), _water)
	for s in server.seats:
		var cx := lane_x(s.slot)
		var hull_w := TotemLayout.hull_width() * lane_scale(s.slot)
		draw_rect(Rect2(cx - hull_w * 0.5 + 4, WATER_TOP + 2, hull_w, 10), Color(0.02, 0.05, 0.1, 0.3))
	draw_polyline(crest, Color(0.82, 0.94, 1, 0.55), 1.1, true)
	for s in server.seats:
		var cx := lane_x(s.slot)
		var hull_w := TotemLayout.hull_width() * lane_scale(s.slot)
		for k in 9:
			var fx := cx - hull_w * 0.5 + fmod(k * 23.0 + clock * 14.0 + s.slot * 9.0, hull_w + 10.0)
			TotemArt.fill_ellipse(self, Vector2(fx, _surface(fx) + 1.0 + (k % 3)), Vector2(4.0 + (k % 3) * 2.0, 1.1),
					Color(0.94, 0.98, 1, 0.35 + 0.25 * sin(clock * 3.0 + k)))
	for k in 26:
		var gx := fmod(k * 131.7 + clock * (12.0 + (k % 4) * 5.0), W + 40.0) - 20.0
		var a := sin(clock * 4.0 + k * 1.7)
		if a >= 0.3:
			draw_rect(Rect2(gx, WATER_TOP + 5.0 + (k * 7) % 22, 3.0 + (k % 3) * 3.0, 0.9), Color(1, 1, 1, a * 0.6))


func _draw_fx() -> void:
	var keep: Array[Dictionary] = []
	for f in _fx:
		var e: float = clock - f.at
		if e >= 0.9:
			continue
		keep.append(f)
		var at: Vector2 = f.from + f.v * e + Vector2(0, 450.0 * e * e)
		var a := minf(1.0, (0.9 - e) / 0.12)
		TotemArt.fill_ellipse(self, at, Vector2(3.4, 2.8), Color(0.61, 0.83, 0.35, a))
		TotemArt.stroke_ellipse(self, at, Vector2(3.4, 2.8), Color(TotemArt.INK, a), 1.4)
		draw_line(at + Vector2(-4, 0), at + Vector2(-12, 2), Color(1, 1, 1, 0.7 * a), 1.4, true)
	_fx = keep
