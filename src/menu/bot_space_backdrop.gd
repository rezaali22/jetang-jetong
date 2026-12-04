## The night sky behind "Lawan Bot", from the clickable prototype: a
## near-black sky with stars (some twinkling), five yellow
## sparkles, and the curve of a planet rising from the bottom, its night
## side dotted with city lights that pulse softly while the land drifts
## slowly left and right.
##
## The art is drawn in the prototype's 1280x720 frame, scaled to cover the
## control and centred. Built for phones, it costs about 20 draw calls:
##   - the hundreds of stars, lights and halos are batched into a few
##     vertex-coloured meshes ([_Batch]), each one draw call;
##   - meshes are built once; a frame only fades the twinkling stars and
##     the city-light groups, and scales the sparkles;
##   - the land is clipped to the planet in geometry (no offscreen clip
##     buffer) and rebuilt only when its slow drift has moved
##     [constant DRIFT_REDRAW] px, about once a second;
##   - the haze round the planet is thin rings, so the bottom of the screen
##     is filled once by the planet.
## Under reduced motion it stands still.
##
## Example:
##   page.add_child(BotSpaceBackdrop.new())
class_name BotSpaceBackdrop
extends Control

const DESIGN := Vector2(1280, 720)
## The sky shades from near black at the top through [constant SKY_MID],
## [constant SKY_MID_AT] of the way down, to deep indigo at the bottom.
const SKY_TOP := Color("020108")
const SKY_MID := Color("07041a")
const SKY_MID_AT := 0.6
const SKY_BOTTOM := Color("120a2e")
const PLANET_CENTER := Vector2(640, 1760)
const PLANET_RADIUS := 1500.0
const PLANET := Color("3e2275")
const LAND_COLOR := Color("4b2a8a")
## Haze round the planet, outermost first: radius, colour. Each shows only
## outside the planet, so each is drawn as a ring down to the planet's edge.
const HAZE: Array = [
	[1530.0, Color(0.18, 0.769, 0.714, 0.12)],
	[1516.0, Color(0.18, 0.769, 0.714, 0.2)],
	[1506.0, Color(0.616, 0.306, 0.867, 0.55)]]
const RIM := Color(0.365, 0.855, 0.804, 0.7)
const RIM_RADIUS := 1496.0
const RIM_WIDTH := 5.0
const LIGHT_COLORS: Array[Color] = [Color("ffc93c"), Color("ffe27a"), Color("f06f0e")]
const HALO_ALPHA := 0.18
## The land drifts this far each way (px), over [constant DRIFT_TIME] s,
## rebuilt each time it has moved [constant DRIFT_REDRAW] px.
const DRIFT := 30.0
const DRIFT_TIME := 40.0
const DRIFT_REDRAW := 1.0
## City lights dim to [constant CITY_LOW] and back over [constant CITY_TIME]
## s; lights start in [constant CITY_GROUPS] groups, staggered. Twinkling
## stars are grouped the same way.
const CITY_LOW := 0.6
const CITY_TIME := 3.0
const CITY_GROUPS := 6
const TWINKLE_TIME := 2.6
const TWINKLE_GROUPS := 6
## The planet's outline: points along the top of the circle, kept while
## above this y (well below the frame).
const PLANET_CUT_Y := 900.0
const PLANET_STEPS := 360

var _time := 0.0
var _still := false
## The frame, scaled to cover the control.
var _view: Node2D
## Land and halos, then the city-light groups; rebuilt as the land drifts.
var _land: MeshInstance2D
var _cities: Array[MeshInstance2D] = []
var _drift_x := 0.0
## Twinkling stars by start time; sparkles each on their own (they grow).
var _twinkles: Array[MeshInstance2D] = []
var _sparkles: Array[Node2D] = []
## Meshes and lists built once, shared by every backdrop.
static var _sky_mesh: ArrayMesh
static var _planet_mesh: ArrayMesh
static var _twinkle_meshes: Array[ArrayMesh] = []
static var _sparkle_mesh: ArrayMesh
static var _planet: PackedVector2Array
static var _rim: PackedVector2Array
static var _group_at: Array[PackedVector2Array] = []
static var _group_r: Array[PackedFloat32Array] = []
static var _group_color: Array[PackedInt32Array] = []


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _sky_mesh == null:
		_build_static()
	_view = Node2D.new()
	add_child(_view)
	_view.add_child(_mesh_node(_sky_mesh))
	for g in TWINKLE_GROUPS:
		var n := _mesh_node(_twinkle_meshes[g])
		_view.add_child(n)
		_twinkles.append(n)
	for sp: Array in SPARKLES:
		var n := _mesh_node(_sparkle_mesh)
		n.position = Vector2(sp[0], sp[1])
		_view.add_child(n)
		_sparkles.append(n)
	_view.add_child(_mesh_node(_planet_mesh))
	_land = _mesh_node(null)
	_view.add_child(_land)
	for g in CITY_GROUPS:
		var n := _mesh_node(null)
		_view.add_child(n)
		_cities.append(n)
	var rim := Node2D.new()
	rim.draw.connect(func() -> void: rim.draw_polyline(_rim, RIM, RIM_WIDTH, true))
	_view.add_child(rim)
	_rebuild_land()


func _ready() -> void:
	_still = JJUi.reduce_motion()
	_fit()
	_animate()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _view:
		_fit()


func _process(delta: float) -> void:
	if _still or not is_visible_in_tree():
		return
	_time += delta
	_animate()


func _fit() -> void:
	# Cover: the frame always fills the control, so nothing is drawn under it.
	var k := maxf(size.x / DESIGN.x, size.y / DESIGN.y)
	_view.scale = Vector2(k, k)
	_view.position = (size - DESIGN * k) * 0.5


func _animate() -> void:
	for g in _twinkles.size():
		_twinkles[g].modulate.a = lerpf(0.3, 1.0, _wave(TWINKLE_TIME, _group_delay(g, TWINKLE_TIME, TWINKLE_GROUPS), 1.0))
	for i in _sparkles.size():
		var w := _wave(TWINKLE_TIME, float(SPARKLES[i][3]), 1.0)
		_sparkles[i].modulate.a = lerpf(0.3, 1.0, w)
		_sparkles[i].scale = Vector2.ONE * (lerpf(0.8, 1.0, w) * float(SPARKLES[i][2]))
	var x := snappedf(lerpf(-DRIFT, DRIFT, _wave(DRIFT_TIME * 2.0, 0.0, 0.5)), DRIFT_REDRAW)
	if x != _drift_x:
		_drift_x = x
		_rebuild_land()
	for g in _cities.size():
		_cities[g].modulate.a = lerpf(1.0, CITY_LOW, _wave(CITY_TIME, _group_delay(g, CITY_TIME, CITY_GROUPS), 0.0))


## 0 -> 1 -> 0 over [param period] s from [param delay]; [param rest] when
## still.
func _wave(period: float, delay: float, rest: float) -> float:
	if _still:
		return rest
	return 0.5 - 0.5 * cos(TAU * (_time - delay) / period)


static func _group_delay(g: int, period: float, groups: int) -> float:
	return (float(g) + 0.5) * period / groups


static func _group_of(delay: float, period: float, groups: int) -> int:
	return mini(int(delay / period * groups), groups - 1)


## The land, halos and city lights at the current drift, cut to the planet.
func _rebuild_land() -> void:
	var shift := Vector2(_drift_x, 0)
	var xf := Transform2D(0.0, shift)
	var land := _Batch.new()
	for outline: Array in LAND:
		for piece in Geometry2D.intersect_polygons(xf * PackedVector2Array(outline), _planet):
			land.polygon(piece, LAND_COLOR)
	for h: Vector4 in HALOS:
		var at := Vector2(h.x, h.y) + shift
		if _on_planet(at, h.z):
			land.circle(at, h.z, Color(LIGHT_COLORS[int(h.w)], HALO_ALPHA))
	_land.mesh = land.build()
	for g in CITY_GROUPS:
		var city := _Batch.new()
		var at := _group_at[g]
		var r := _group_r[g]
		var col := _group_color[g]
		for i in at.size():
			var p := at[i] + shift
			if _on_planet(p, r[i]):
				city.circle(p, r[i], LIGHT_COLORS[col[i]])
		_cities[g].mesh = city.build()


static func _mesh_node(mesh: ArrayMesh) -> MeshInstance2D:
	var n := MeshInstance2D.new()
	n.mesh = mesh
	return n


## True when a dot of radius [param r] at [param p] sits wholly on the planet.
static func _on_planet(p: Vector2, r: float) -> bool:
	return p.distance_squared_to(PLANET_CENTER) <= (PLANET_RADIUS - r) * (PLANET_RADIUS - r)


static func _build_static() -> void:
	_planet = _arc(PLANET_RADIUS)
	_rim = _arc(RIM_RADIUS)
	var sky := _Batch.new()
	var mid := DESIGN.y * SKY_MID_AT
	sky.quad(Rect2(0, 0, DESIGN.x, mid), SKY_TOP, SKY_MID)
	sky.quad(Rect2(0, mid, DESIGN.x, DESIGN.y - mid), SKY_MID, SKY_BOTTOM)
	for st: Vector4 in STARS:
		sky.circle(Vector2(st.x, st.y), st.z, Color(1, 1, 1, st.w))
	_sky_mesh = sky.build()
	var tw: Array[_Batch] = []
	for g in TWINKLE_GROUPS:
		tw.append(_Batch.new())
	for t: Array in TWINKLES:
		tw[_group_of(t[4], TWINKLE_TIME, TWINKLE_GROUPS)].circle(Vector2(t[0], t[1]), t[2], Color(1, 1, 1, t[3]))
	for b in tw:
		_twinkle_meshes.append(b.build())
	var sparkle := _Batch.new()
	sparkle.polygon(_sparkle(), PlayUi.YELLOW)
	_sparkle_mesh = sparkle.build()
	var planet := _Batch.new()
	for h: Array in HAZE:
		planet.polygon(_ring(h[0], PLANET_RADIUS), h[1])
	planet.polygon(_planet, PLANET)
	_planet_mesh = planet.build()
	for g in CITY_GROUPS:
		_group_at.append(PackedVector2Array())
		_group_r.append(PackedFloat32Array())
		_group_color.append(PackedInt32Array())
	for l: Array in LIGHTS:
		var g := _group_of(l[4], CITY_TIME, CITY_GROUPS)
		_group_at[g].append(Vector2(l[0], l[1]))
		_group_r[g].append(l[2])
		_group_color[g].append(l[3])


## The planet's top edge at [param radius], as far down as
## [constant PLANET_CUT_Y]. Filled, its ends join below the frame.
static func _arc(radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in PLANET_STEPS + 1:
		var a := PI + PI * float(i) / PLANET_STEPS
		var p := PLANET_CENTER + Vector2(cos(a), sin(a)) * radius
		if p.y <= PLANET_CUT_Y:
			pts.append(p)
	return pts


## The band between radius [param outer] and [param inner]: the outer edge
## left to right, then the inner edge back.
static func _ring(outer: float, inner: float) -> PackedVector2Array:
	var pts := _arc(outer)
	var back := _arc(inner)
	back.reverse()
	pts.append_array(back)
	return pts


## A four-point sparkle, 18 px across.
static func _sparkle() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var tips := [Vector2(0, -9), Vector2(9, 0), Vector2(0, 9), Vector2(-9, 0)]
	for i in 4:
		var a: Vector2 = tips[i]
		var b: Vector2 = tips[(i + 1) % 4]
		var ctrl := (a + b) * (1.5 / 9.0)
		for j in 8:
			var t := float(j) / 8.0
			pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	return pts


## Many coloured shapes in one triangle mesh: one draw call for all of
## them. Circles get a soft one-pixel edge, like antialiased drawing.
class _Batch:
	## Width of a circle's soft edge, in frame pixels.
	const FEATHER := 1.0

	var _verts := PackedVector2Array()
	var _colors := PackedColorArray()

	## A rectangle shading from [param top] to [param bottom].
	func quad(r: Rect2, top: Color, bottom: Color) -> void:
		var a := r.position
		var b := Vector2(r.end.x, r.position.y)
		var c := r.end
		var d := Vector2(r.position.x, r.end.y)
		_tri(a, b, c, top, top, bottom)
		_tri(a, c, d, top, bottom, bottom)

	## A filled polygon (convex or not).
	func polygon(pts: PackedVector2Array, color: Color) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		for i in range(0, idx.size(), 3):
			_tri(pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]], color, color, color)

	func circle(c: Vector2, r: float, color: Color) -> void:
		var n := clampi(int(r * 4.0), 10, 32)
		var inner := maxf(r - FEATHER * 0.5, 0.0)
		var outer := r + FEATHER * 0.5
		var clear := Color(color, 0.0)
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var d0 := Vector2(cos(a0), sin(a0))
			var d1 := Vector2(cos(a1), sin(a1))
			_tri(c, c + d0 * inner, c + d1 * inner, color, color, color)
			_tri(c + d0 * inner, c + d0 * outer, c + d1 * outer, color, clear, clear)
			_tri(c + d0 * inner, c + d1 * outer, c + d1 * inner, color, clear, color)

	## The mesh, or null when nothing was added.
	func build() -> ArrayMesh:
		if _verts.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _verts
		arrays[Mesh.ARRAY_COLOR] = _colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

	func _tri(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
		_verts.append(a)
		_verts.append(b)
		_verts.append(c)
		_colors.append(ca)
		_colors.append(cb)
		_colors.append(cc)


# --- the art, from the prototype's SVG -------------------------------------------

## Still stars: x, y, radius, opacity.
const STARS: Array[Vector4] = [
	Vector4(993, 68, 1.2, 0.91), Vector4(646, 166, 2.6, 0.99), Vector4(343, 264, 1.2, 0.87), Vector4(117, 162, 1.2, 0.80),
	Vector4(1253, 177, 1.8, 0.58), Vector4(860, 90, 2.6, 0.92), Vector4(707, 54, 2.6, 0.69), Vector4(526, 72, 1.2, 0.77),
	Vector4(412, 225, 1.2, 0.56), Vector4(1238, 197, 1.2, 0.67), Vector4(756, 205, 1.2, 0.95), Vector4(193, 280, 1.2, 0.57),
	Vector4(18, 189, 1.8, 0.61), Vector4(435, 81, 2.6, 0.76), Vector4(951, 174, 1.2, 0.96), Vector4(88, 129, 1.2, 0.90),
	Vector4(866, 215, 1.8, 0.70), Vector4(260, 15, 1.2, 0.56), Vector4(773, 144, 1.8, 0.98), Vector4(324, 75, 1.2, 0.80),
	Vector4(780, 29, 1.8, 0.90), Vector4(419, 217, 2.6, 0.51), Vector4(833, 64, 1.8, 0.63), Vector4(584, 197, 1.2, 0.83),
	Vector4(1063, 113, 1.2, 0.62), Vector4(422, 137, 1.2, 0.65), Vector4(1160, 81, 1.2, 0.59), Vector4(480, 213, 1.2, 0.91),
	Vector4(863, 111, 1.2, 0.60), Vector4(341, 161, 1.8, 0.59), Vector4(1023, 193, 1.8, 0.92), Vector4(923, 133, 1.2, 0.92),
	Vector4(694, 116, 1.2, 0.92), Vector4(1177, 116, 1.2, 0.57), Vector4(149, 53, 1.8, 0.60), Vector4(402, 94, 1.8, 1.00),
	Vector4(1138, 275, 1.2, 0.56), Vector4(235, 201, 1.2, 0.76), Vector4(805, 161, 1.2, 0.59), Vector4(174, 34, 2.6, 0.98),
	Vector4(266, 152, 1.2, 0.66), Vector4(768, 20, 1.2, 0.88), Vector4(1061, 228, 1.8, 0.87), Vector4(199, 154, 1.2, 0.90),
	Vector4(361, 241, 1.8, 0.72), Vector4(706, 231, 1.2, 0.98), Vector4(600, 123, 1.8, 0.54), Vector4(253, 136, 1.8, 0.90),
	Vector4(596, 186, 1.8, 0.70), Vector4(715, 119, 1.8, 0.88), Vector4(645, 101, 1.8, 0.89), Vector4(573, 214, 1.2, 0.79),
	Vector4(714, 199, 1.8, 0.59), Vector4(375, 88, 1.2, 0.72), Vector4(476, 174, 2.6, 0.63), Vector4(633, 59, 1.2, 0.74),
	Vector4(983, 137, 1.2, 0.66), Vector4(904, 231, 1.2, 0.72)]

## Twinkling stars: x, y, radius, opacity, delay (s).
const TWINKLES: Array = [
	[1020, 140, 1.2, 0.72, 0.76], [276, 48, 1.8, 0.76, 0.11], [805, 154, 1.2, 0.60, 0.04], [886, 60, 1.2, 0.58, 2.49],
	[76, 116, 1.2, 0.69, 2.45], [564, 72, 1.2, 0.61, 2.9], [1210, 271, 1.8, 0.96, 0.58], [254, 109, 1.2, 0.79, 2.84],
	[596, 188, 1.8, 0.71, 0.19], [978, 245, 1.8, 0.90, 2.74], [1123, 157, 2.6, 0.51, 0.09], [212, 203, 1.2, 0.77, 2.82],
	[1039, 197, 1.8, 0.52, 1.72], [1026, 288, 2.6, 0.66, 1.02], [144, 188, 1.8, 0.90, 2.59], [165, 230, 2.6, 0.82, 1.72],
	[99, 229, 1.2, 0.54, 0.39], [995, 119, 1.8, 0.88, 2.28], [912, 248, 2.6, 0.99, 0.28], [1170, 65, 1.8, 0.52, 1.42],
	[42, 151, 1.2, 0.74, 2.58], [386, 50, 1.8, 0.80, 2.76], [531, 208, 1.8, 0.60, 2.01], [720, 167, 2.6, 0.82, 1.36],
	[705, 22, 1.8, 0.94, 0.59], [1132, 148, 1.8, 0.66, 2.6]]

## Four-point sparkles: x, y, scale, delay (s).
const SPARKLES: Array = [
	[560, 70, 1.2, 0], [1130, 140, 1, 1.1], [860, 30, 0.8, 0.6], [230, 200, 0.9, 1.6],
	[1010, 230, 0.7, 0.3]]

## The land, in the order drawn.
## Each outline is a list of Vector2.
const LAND: Array = [
	[
		Vector2(76.6, 400.5), Vector2(77.3, 416.0), Vector2(73.0, 425.7), Vector2(71.5, 435.6), Vector2(73.1, 446.2), Vector2(77.6, 455.6),
		Vector2(84.3, 463.1), Vector2(90.4, 467.1), Vector2(110.7, 473.2), Vector2(120.3, 491.4), Vector2(128.7, 501.8), Vector2(139.1, 510.4),
		Vector2(150.9, 516.7), Vector2(163.7, 520.7), Vector2(177.1, 522.0), Vector2(190.5, 520.7), Vector2(203.3, 516.9), Vector2(215.2, 510.6),
		Vector2(225.6, 502.1), Vector2(234.1, 491.8), Vector2(240.5, 479.9), Vector2(245.5, 460.1), Vector2(245.4, 446.6), Vector2(242.8, 433.5),
		Vector2(234.3, 415.7), Vector2(224.1, 402.5), Vector2(223.5, 381.1), Vector2(218.3, 366.6), Vector2(213.0, 358.6), Vector2(205.9, 351.6),
		Vector2(193.1, 343.8), Vector2(178.2, 340.1), Vector2(168.2, 340.1), Vector2(156.3, 342.4), Vector2(137.3, 339.8), Vector2(120.0, 342.4),
		Vector2(108.6, 347.1), Vector2(94.3, 357.8), Vector2(83.7, 372.2), Vector2(77.7, 389.0)],
	[
		Vector2(444.9, 265.2), Vector2(441.3, 270.1), Vector2(427.6, 275.6), Vector2(414.7, 285.2), Vector2(405.2, 298.2), Vector2(399.9, 312.9),
		Vector2(399.1, 329.0), Vector2(402.9, 344.6), Vector2(411.4, 358.8), Vector2(423.3, 369.5), Vector2(432.8, 374.6), Vector2(442.8, 377.6),
		Vector2(459.2, 378.4), Vector2(474.8, 374.4), Vector2(484.3, 369.3), Vector2(494.6, 360.7), Vector2(499.1, 359.6), Vector2(502.8, 360.7),
		Vector2(514.0, 368.8), Vector2(522.9, 372.6), Vector2(532.5, 374.5), Vector2(542.5, 374.5), Vector2(552.1, 372.6), Vector2(564.8, 366.5),
		Vector2(572.4, 360.4), Vector2(578.8, 352.6), Vector2(584.8, 339.8), Vector2(586.8, 329.9), Vector2(586.1, 315.8), Vector2(583.3, 306.5),
		Vector2(574.8, 292.3), Vector2(570.6, 276.3), Vector2(565.8, 267.4), Vector2(559.6, 259.9), Vector2(549.8, 252.0), Vector2(538.8, 236.9),
		Vector2(530.1, 229.7), Vector2(515.7, 222.9), Vector2(504.6, 220.7), Vector2(488.7, 221.5), Vector2(477.9, 224.8), Vector2(464.3, 233.0),
		Vector2(456.3, 240.9), Vector2(448.1, 254.6)],
	[
		Vector2(826.6, 347.9), Vector2(817.5, 358.6), Vector2(813.7, 359.7), Vector2(797.6, 355.6), Vector2(783.0, 357.0), Vector2(772.4, 362.0),
		Vector2(762.1, 372.4), Vector2(756.2, 386.3), Vector2(756.2, 401.3), Vector2(761.8, 415.2), Vector2(772.4, 425.9), Vector2(782.6, 430.8),
		Vector2(794.2, 432.5), Vector2(805.0, 430.9), Vector2(817.4, 425.1), Vector2(821.9, 425.0), Vector2(825.2, 426.9), Vector2(834.7, 436.8),
		Vector2(843.3, 442.5), Vector2(853.2, 446.6), Vector2(863.7, 448.8), Vector2(880.1, 447.9), Vector2(899.4, 441.1), Vector2(920.2, 447.8),
		Vector2(938.2, 448.7), Vector2(960.8, 445.3), Vector2(976.2, 438.1), Vector2(984.7, 431.0), Vector2(991.5, 422.8), Vector2(998.7, 407.4),
		Vector2(1000.9, 396.5), Vector2(1000.1, 380.4), Vector2(996.9, 369.7), Vector2(992.8, 361.6), Vector2(989.8, 344.1), Vector2(984.9, 332.2),
		Vector2(977.5, 321.2), Vector2(968.4, 312.1), Vector2(957.6, 304.9), Vector2(945.7, 300.0), Vector2(933.1, 297.6), Vector2(920.6, 297.6),
		Vector2(901.5, 302.4), Vector2(885.3, 312.1), Vector2(874.5, 322.5), Vector2(859.4, 327.2), Vector2(849.8, 334.5), Vector2(834.3, 341.6)],
	[
		Vector2(1120.9, 485.8), Vector2(1112.8, 505.1), Vector2(1098.1, 515.9), Vector2(1089.1, 528.0), Vector2(1083.8, 542.6), Vector2(1083.0, 558.5),
		Vector2(1085.0, 568.2), Vector2(1088.9, 577.8), Vector2(1098.4, 590.6), Vector2(1110.8, 599.7), Vector2(1120.4, 603.7), Vector2(1130.2, 605.6),
		Vector2(1146.0, 604.8), Vector2(1166.7, 597.3), Vector2(1170.4, 598.3), Vector2(1182.2, 605.5), Vector2(1190.7, 608.1), Vector2(1203.4, 608.6),
		Vector2(1215.8, 605.5), Vector2(1229.5, 596.3), Vector2(1241.3, 580.5), Vector2(1264.5, 576.6), Vector2(1276.0, 571.8), Vector2(1286.2, 564.9),
		Vector2(1294.7, 556.4), Vector2(1301.6, 546.1), Vector2(1306.4, 534.7), Vector2(1308.9, 522.6), Vector2(1308.9, 509.8), Vector2(1306.4, 497.6),
		Vector2(1298.7, 481.2), Vector2(1290.5, 471.3), Vector2(1275.6, 460.3), Vector2(1253.9, 452.9), Vector2(1244.8, 442.6), Vector2(1232.3, 433.3),
		Vector2(1222.4, 429.1), Vector2(1211.9, 427.0), Vector2(1201.3, 427.0), Vector2(1190.8, 429.0), Vector2(1180.9, 433.1), Vector2(1172.0, 439.0),
		Vector2(1164.4, 446.5), Vector2(1157.1, 456.4), Vector2(1140.2, 464.6), Vector2(1130.9, 472.2)],
	[
		Vector2(275.3, 670.8), Vector2(281.4, 671.7), Vector2(290.9, 680.7), Vector2(301.4, 687.6), Vector2(313.0, 692.4), Vector2(325.3, 694.8),
		Vector2(344.1, 693.8), Vector2(356.1, 690.2), Vector2(371.3, 681.5), Vector2(384.1, 680.4), Vector2(399.2, 677.0), Vector2(414.8, 679.8),
		Vector2(432.8, 678.8), Vector2(452.2, 671.7), Vector2(462.8, 670.7), Vector2(470.5, 668.4), Vector2(483.9, 659.5), Vector2(489.3, 653.0),
		Vector2(494.4, 642.1), Vector2(496.1, 630.5), Vector2(495.3, 622.1), Vector2(491.1, 610.8), Vector2(486.6, 604.1), Vector2(477.5, 595.2),
		Vector2(467.7, 578.7), Vector2(461.8, 563.5), Vector2(455.1, 553.4), Vector2(441.1, 540.7), Vector2(423.8, 532.5), Vector2(411.4, 530.1),
		Vector2(399.3, 530.1), Vector2(380.6, 534.8), Vector2(364.5, 544.5), Vector2(355.7, 553.4), Vector2(347.5, 565.4), Vector2(342.9, 567.8),
		Vector2(325.3, 567.3), Vector2(310.2, 569.8), Vector2(306.6, 568.3), Vector2(290.5, 555.9), Vector2(279.3, 551.3), Vector2(261.4, 548.5),
		Vector2(248.9, 549.8), Vector2(237.3, 553.3), Vector2(226.6, 559.1), Vector2(217.2, 566.8), Vector2(209.5, 576.2), Vector2(203.8, 587.0),
		Vector2(200.3, 598.6), Vector2(199.2, 610.7), Vector2(200.4, 622.8), Vector2(204.0, 634.4), Vector2(209.7, 645.1), Vector2(217.5, 654.5),
		Vector2(226.9, 662.1), Vector2(237.6, 667.8), Vector2(249.3, 671.3), Vector2(261.4, 672.5)],
	[
		Vector2(687.9, 620.4), Vector2(701.8, 624.0), Vector2(704.3, 628.8), Vector2(700.2, 644.2), Vector2(699.3, 654.3), Vector2(700.3, 664.5),
		Vector2(705.3, 678.5), Vector2(711.0, 687.0), Vector2(718.1, 694.2), Vector2(726.9, 700.1), Vector2(736.4, 703.9), Vector2(751.5, 706.1),
		Vector2(761.2, 705.2), Vector2(771.3, 702.3), Vector2(781.3, 703.0), Vector2(794.3, 701.3), Vector2(811.3, 706.8), Vector2(823.0, 708.0),
		Vector2(834.3, 706.8), Vector2(851.4, 701.6), Vector2(867.3, 708.8), Vector2(883.3, 710.3), Vector2(894.9, 707.3), Vector2(905.2, 701.0),
		Vector2(913.2, 692.1), Vector2(918.3, 681.2), Vector2(920.0, 669.7), Vector2(919.2, 661.3), Vector2(916.8, 653.7), Vector2(910.8, 643.7),
		Vector2(904.9, 637.7), Vector2(898.2, 633.3), Vector2(890.8, 630.3), Vector2(877.3, 627.1), Vector2(867.6, 612.9), Vector2(854.9, 601.5),
		Vector2(839.5, 594.3), Vector2(822.6, 591.8), Vector2(811.7, 592.9), Vector2(800.8, 596.2), Vector2(779.9, 608.7), Vector2(761.2, 603.1),
		Vector2(743.7, 601.9), Vector2(740.5, 599.7), Vector2(738.7, 596.3), Vector2(740.0, 577.2), Vector2(737.2, 566.0), Vector2(733.4, 558.9),
		Vector2(728.1, 552.5), Vector2(718.9, 545.6), Vector2(711.1, 542.4), Vector2(703.3, 540.9), Vector2(687.5, 542.5), Vector2(673.5, 550.0),
		Vector2(663.5, 562.4), Vector2(659.0, 577.6), Vector2(660.6, 593.4), Vector2(668.2, 607.3), Vector2(680.5, 617.4)]]

## Glow round the bigger city lights: x, y, radius, colour index.
const HALOS: Array[Vector4] = [
	Vector4(968.2, 533.9, 7.9, 1), Vector4(848.1, 524.2, 7.6, 1), Vector4(942.1, 573.8, 8.1, 1), Vector4(1014.4, 543.8, 7.3, 0),
	Vector4(996.6, 569.7, 8.3, 1), Vector4(1020.8, 534.2, 7.4, 0), Vector4(980.5, 532.2, 7.8, 0), Vector4(1022.1, 568.8, 7.5, 0),
	Vector4(959, 579, 8.0, 1), Vector4(949.1, 573.6, 8.9, 0), Vector4(946.1, 572.4, 7.9, 1), Vector4(1034.5, 583.6, 7.8, 2),
	Vector4(913, 597.6, 7.3, 0), Vector4(807.5, 572.9, 7.3, 1), Vector4(878, 564.3, 8.5, 1), Vector4(905.2, 554.9, 7.4, 0),
	Vector4(999.1, 554.2, 8.0, 2), Vector4(870, 577, 7.2, 1), Vector4(781.9, 555.1, 7.6, 0), Vector4(889, 596.7, 9.1, 2),
	Vector4(1051.7, 629.9, 8.6, 0), Vector4(975.5, 584.2, 8.6, 1), Vector4(854.9, 578.3, 8.9, 0), Vector4(991.2, 587.4, 8.8, 0),
	Vector4(1009.3, 580.1, 8.0, 2), Vector4(937.6, 563.7, 7.6, 0), Vector4(789.9, 563.4, 7.6, 1), Vector4(1293.3, 583.7, 8.9, 0),
	Vector4(1230.5, 552.3, 7.5, 0), Vector4(1159.1, 614.4, 9.7, 1), Vector4(1250, 599.6, 9.4, 0), Vector4(1316.1, 600.1, 9.5, 2),
	Vector4(1251.8, 577, 7.5, 0), Vector4(1321.2, 600.2, 7.7, 2), Vector4(1297.7, 593, 7.5, 0), Vector4(1172.1, 589.8, 7.7, 0),
	Vector4(1162.9, 630.4, 8.2, 1), Vector4(1258.7, 569.8, 7.3, 2), Vector4(1175.9, 589.4, 9.2, 1), Vector4(1226.8, 648, 8.4, 2),
	Vector4(1229.3, 582.6, 8.2, 2), Vector4(1252.7, 572.1, 8.0, 0), Vector4(1268.2, 616.4, 8.9, 1), Vector4(1242.6, 552.5, 7.7, 2),
	Vector4(1243.3, 573.7, 7.2, 0), Vector4(1248.4, 565.4, 7.7, 0), Vector4(1229, 602.6, 7.6, 2), Vector4(300.7, 596.4, 8.0, 2),
	Vector4(275.8, 627.2, 9.2, 1), Vector4(351, 632.9, 7.4, 1), Vector4(161.5, 612.2, 8.3, 0), Vector4(295.7, 570.2, 8.8, 0),
	Vector4(249, 598.6, 8.3, 0), Vector4(180.8, 563.9, 7.6, 0), Vector4(368.2, 584.7, 8.6, 0), Vector4(282.9, 599.2, 7.9, 0),
	Vector4(151.3, 585.3, 8.7, 0), Vector4(244.5, 609.2, 9.3, 1), Vector4(424.4, 567, 8.3, 2), Vector4(105.4, 655.8, 8.9, 0),
	Vector4(353.2, 628, 7.7, 1), Vector4(187.4, 588.3, 9.2, 1), Vector4(200.5, 588.6, 8.7, 0), Vector4(269.4, 629, 9.9, 2),
	Vector4(292.1, 576.2, 7.7, 2), Vector4(114.7, 518.5, 7.4, 2), Vector4(205, 587.7, 9.2, 0), Vector4(268.1, 587.6, 7.7, 0),
	Vector4(307.5, 629.7, 9.0, 1), Vector4(248.3, 606.6, 9.3, 1), Vector4(317.9, 597.8, 9.4, 0), Vector4(259, 560.4, 7.8, 0),
	Vector4(336, 623, 7.3, 1), Vector4(371.1, 627.6, 10.2, 0), Vector4(243.3, 559.7, 7.6, 2), Vector4(198.8, 616.2, 9.3, 0),
	Vector4(325.2, 587.9, 7.5, 2), Vector4(383.6, 610.2, 9.3, 0), Vector4(304.4, 636.8, 8.3, 2), Vector4(196, 575.9, 7.3, 2),
	Vector4(218.9, 613.3, 8.5, 1), Vector4(356.3, 620.4, 7.9, 2), Vector4(335.4, 634.2, 9.3, 1), Vector4(236.5, 591.2, 7.9, 1),
	Vector4(333.2, 625.4, 9.3, 2), Vector4(244.7, 643.2, 8.6, 0), Vector4(280.7, 572, 8.7, 0), Vector4(246.3, 633.2, 9.6, 0)]

## City lights: x, y, radius, colour index, delay (s).
const LIGHTS: Array = [
	[815.7, 498, 2.8, 0, 1.78], [917.2, 517.2, 2.3, 0, 1.57], [881.9, 479.7, 2.1, 0, 2.44], [763.4, 452.8, 2.5, 0, 0.96],
	[767, 479.4, 2.2, 0, 1.7], [830, 466.2, 2.4, 0, 0.97], [861.7, 481.4, 2.5, 0, 1.65], [840.1, 453.7, 2.2, 1, 0.5],
	[931.9, 498.7, 2.3, 1, 2.2], [793.3, 475.4, 2.3, 2, 1.63], [838.6, 472.9, 2.1, 1, 2.77], [839.3, 446.1, 2.4, 1, 2.73],
	[826.7, 493.9, 2.3, 0, 2.76], [767.8, 476.1, 2.4, 0, 1.57], [689.2, 503.4, 2.3, 1, 2.95], [806.1, 450.1, 2.4, 0, 0.93],
	[779.8, 483.3, 2.7, 2, 1.37], [819.9, 480, 2.2, 0, 0.42], [777.9, 471.1, 2.2, 1, 1.39], [904.3, 505.2, 2.4, 0, 0.1],
	[877.3, 480.9, 2.3, 0, 2.26], [1085.1, 415.9, 2.2, 0, 0.93], [1202.1, 416.1, 1.8, 1, 1.81], [1055.8, 414.1, 2.1, 0, 1.43],
	[1109.1, 440.2, 2.3, 0, 2.72], [1168, 388.2, 1.8, 0, 2.81], [1132.4, 426.2, 2.1, 1, 1.71], [1091.2, 407.3, 2.0, 0, 2.04],
	[1014.3, 411.7, 2.1, 0, 2.35], [1117.3, 440.7, 2.0, 0, 1.36], [1071.2, 403.5, 1.9, 0, 1.22], [1018.6, 427.5, 2.0, 1, 1.3],
	[1108.4, 426.5, 2.2, 0, 2.02], [1120.7, 423.3, 1.9, 2, 0.83], [1092.6, 420.3, 2.0, 0, 1.91], [1051.6, 391.8, 1.9, 0, 2.27],
	[1072.9, 418.5, 1.8, 2, 1.73], [1102.2, 431.7, 2.1, 0, 1.77], [1083.8, 404.7, 1.8, 2, 0.61], [968.2, 533.9, 3.3, 1, 0.86],
	[848.1, 524.2, 3.2, 1, 1.56], [867, 544.6, 2.7, 0, 0.98], [965.3, 535.8, 2.9, 0, 0.61], [923.4, 584.4, 2.7, 0, 2.78],
	[942.1, 573.8, 3.4, 1, 0.74], [1014.4, 543.8, 3.0, 0, 0.28], [1040.1, 544.1, 2.6, 1, 0.38], [976.2, 581.6, 2.8, 0, 2.71],
	[906, 572.3, 2.7, 2, 2.03], [978.8, 591.4, 2.8, 1, 0.78], [996.6, 569.7, 3.5, 1, 1.56], [976.9, 551.5, 2.5, 2, 0.39],
	[1020.8, 534.2, 3.1, 0, 0.53], [980.5, 532.2, 3.3, 0, 0.73], [1087.2, 549.7, 2.8, 0, 0.02], [1059.6, 526.8, 3.0, 2, 1.51],
	[1051.6, 558.2, 2.8, 1, 2.82], [972, 564.4, 2.6, 0, 2.97], [1022.1, 568.8, 3.1, 0, 1.31], [943.4, 539.6, 2.5, 2, 0.46],
	[959, 579, 3.3, 1, 1.73], [906.1, 580.5, 2.6, 2, 2.1], [949.1, 573.6, 3.7, 0, 0.17], [1011.3, 540.9, 2.4, 2, 0.76],
	[922.7, 443.3, 2.1, 1, 0.89], [927.8, 469.5, 2.6, 2, 2.88], [1004, 460.9, 2.5, 2, 2.41], [932.9, 481.6, 2.3, 0, 1.81],
	[902.4, 462.1, 2.5, 2, 1.14], [969, 462, 2.1, 2, 1.87], [842, 461.6, 2.6, 0, 2.67], [906.2, 457.4, 2.5, 1, 0.61],
	[874.4, 450.9, 2.3, 0, 0.6], [941.1, 468.4, 2.1, 2, 0.38], [974.6, 468.6, 2.1, 1, 0.79], [951.6, 436.6, 2.2, 0, 1.27],
	[969.4, 437.8, 2.2, 0, 1.2], [1042.3, 457.4, 2.1, 0, 2.16], [916.8, 445.1, 2.1, 1, 2.63], [934.4, 421.8, 1.9, 2, 2.97],
	[965.1, 439.5, 2.4, 2, 0.48], [880.7, 422.8, 2.0, 0, 1.78], [902.5, 477.3, 2.6, 2, 1.69], [946.1, 572.4, 3.3, 1, 1.28],
	[1034.5, 583.6, 3.2, 2, 1.69], [913, 597.6, 3.0, 0, 2.98], [807.5, 572.9, 3.0, 1, 0.53], [911.8, 549.2, 3.0, 1, 2.62],
	[997.4, 555.1, 2.8, 1, 0.95], [878, 564.3, 3.5, 1, 2.84], [905.2, 554.9, 3.1, 0, 1.49], [973.4, 565.6, 2.7, 0, 1.1],
	[999.1, 554.2, 3.3, 2, 0.99], [870, 577, 3.0, 1, 2.88], [781.9, 555.1, 3.2, 0, 2.33], [944.4, 574.7, 2.7, 0, 0.36],
	[927.9, 563.7, 2.7, 1, 0.89], [889, 596.7, 3.8, 2, 0.18], [1051.7, 629.9, 3.6, 0, 0.29], [975.5, 584.2, 3.6, 1, 2.61],
	[915, 567.3, 2.7, 0, 0.97], [854.9, 578.3, 3.7, 0, 0.04], [991.2, 587.4, 3.6, 0, 1.54], [920.2, 572.6, 2.9, 2, 0.26],
	[1009.3, 580.1, 3.3, 2, 1.32], [937.6, 563.7, 3.2, 0, 2.85], [789.9, 563.4, 3.2, 1, 2.12], [967.2, 550.1, 2.9, 1, 2.89],
	[947.2, 579.5, 2.9, 0, 1.83], [500.4, 314.2, 1.5, 1, 0.2], [462.6, 311.1, 1.4, 0, 2.66], [569.7, 301.9, 1.4, 0, 1.92],
	[509.8, 321.3, 1.4, 2, 1.48], [466.8, 316.1, 1.5, 0, 2.74], [484.2, 310.9, 1.4, 2, 2.78], [438.7, 298.8, 1.4, 0, 2.14],
	[485.3, 312.8, 1.5, 1, 0.77], [495.8, 309.7, 1.5, 1, 2.29], [469.1, 305, 1.5, 2, 2.15], [480.3, 320, 1.5, 1, 0.3],
	[539.8, 309.1, 1.4, 1, 1.68], [1245.4, 573.7, 2.9, 1, 3], [1197.1, 546.9, 2.7, 1, 2.75], [1293.3, 583.7, 3.7, 0, 1.79],
	[1257.2, 580, 2.7, 2, 0.15], [1230.5, 552.3, 3.1, 0, 1.85], [1159.1, 614.4, 4.0, 1, 1.6], [1309.9, 577.5, 2.8, 0, 1.23],
	[1250, 599.6, 3.9, 0, 1.04], [1316.1, 600.1, 4.0, 2, 0.05], [1251.8, 577, 3.1, 0, 1.84], [1321.2, 600.2, 3.2, 2, 2.15],
	[1297.7, 593, 3.1, 0, 0.84], [1172.1, 589.8, 3.2, 0, 0.88], [1162.9, 630.4, 3.4, 1, 2.71], [1258.7, 569.8, 3.0, 2, 1.95],
	[1175.9, 589.4, 3.9, 1, 2.39], [1226.8, 648, 3.5, 2, 2.12], [1229.3, 582.6, 3.4, 2, 0.18], [1252.7, 572.1, 3.3, 0, 0.96],
	[1268.2, 616.4, 3.7, 1, 1.85], [1242.6, 552.5, 3.2, 2, 1.39], [1330.2, 566.7, 2.6, 0, 1.87], [1294.1, 583.2, 2.7, 2, 2.32],
	[1243.3, 573.7, 3.0, 0, 1.46], [1248.4, 565.4, 3.2, 0, 2.03], [1229, 602.6, 3.2, 2, 1.38], [300.7, 596.4, 3.3, 2, 0.66],
	[275.8, 627.2, 3.8, 1, 1.06], [351, 632.9, 3.1, 1, 2.67], [161.5, 612.2, 3.5, 0, 0.96], [295.7, 570.2, 3.7, 0, 1.09],
	[249, 598.6, 3.5, 0, 0.86], [214.8, 563.4, 2.7, 0, 0.88], [180.8, 563.9, 3.2, 0, 2.95], [160.5, 596.4, 3.0, 1, 1.11],
	[169, 577.1, 2.9, 0, 0.07], [368.2, 584.7, 3.6, 0, 0.7], [282.9, 599.2, 3.3, 0, 1.21], [297.9, 577.9, 2.7, 0, 1.39],
	[151.3, 585.3, 3.6, 0, 2.52], [244.5, 609.2, 3.9, 1, 2.18], [424.4, 567, 3.5, 2, 2.02], [271.4, 566.3, 2.9, 0, 0.47],
	[105.4, 655.8, 3.7, 0, 2.04], [353.2, 628, 3.2, 1, 1.52], [187.4, 588.3, 3.8, 1, 2.27], [200.5, 588.6, 3.6, 0, 1.32],
	[342.7, 591.3, 2.9, 0, 0.92], [318.6, 564.4, 2.8, 0, 2.82], [269.4, 629, 4.1, 2, 1.28], [190.7, 564.6, 2.6, 2, 1.05],
	[292.1, 576.2, 3.2, 2, 2.16], [241.3, 610.3, 3.0, 1, 0.12], [387.5, 477.3, 2.2, 1, 1.96], [284.5, 485.1, 2.6, 0, 0.77],
	[379.7, 462.3, 2.3, 0, 2.03], [443.3, 503, 2.2, 0, 1.48], [279.9, 514.6, 2.4, 2, 2.88], [436.8, 469.2, 2.5, 0, 0.95],
	[361.9, 461.2, 2.2, 0, 2.31], [417.6, 489.1, 2.5, 0, 2.03], [369.9, 453.4, 2.0, 0, 0.93], [383.6, 486.6, 2.8, 0, 2.05],
	[330.6, 479, 2.6, 0, 1.78], [310.7, 492.8, 2.6, 1, 2.59], [491.5, 502.8, 2.2, 0, 2.55], [310.7, 469.8, 2.5, 0, 1.98],
	[394.5, 480.6, 2.5, 0, 1.36], [382.4, 519.7, 2.7, 2, 2.15], [344.1, 500.6, 2.4, 2, 0.57], [442.9, 495.3, 2.4, 0, 1.09],
	[322.7, 495.2, 2.2, 2, 1.6], [349.3, 490.4, 2.5, 1, 0.66], [459.6, 508.9, 2.5, 1, 2.66], [1128.6, 486.6, 2.7, 0, 2.4],
	[1249.6, 446, 2.4, 0, 0.79], [1170.8, 458, 2.4, 0, 2.5], [1090.6, 471.7, 2.3, 2, 2.87], [1054.2, 495, 2.7, 0, 2.03],
	[1095.3, 432.7, 1.8, 0, 0.83], [1179.5, 459.1, 2.2, 1, 2.17], [1106.6, 507, 2.9, 0, 1.89], [1163.6, 496.2, 2.8, 1, 2.28],
	[1094.9, 468.8, 2.2, 2, 0.99], [1042.7, 470.6, 2.3, 0, 0.86], [1093.6, 467.2, 2.3, 0, 1.49], [1141.6, 470.6, 2.4, 2, 1.38],
	[1133.9, 479.6, 2.7, 1, 2.01], [1138.2, 486.6, 2.6, 1, 0.76], [1092.2, 443.8, 2.1, 2, 1.97], [1016.4, 472.8, 2.1, 0, 1.92],
	[1042.5, 490.6, 2.3, 1, 1.39], [1065.2, 470, 2.2, 0, 1.97], [1085.4, 483.2, 2.3, 2, 2.2], [1049.1, 459.7, 2.6, 2, 1.73],
	[382.1, 408.5, 2.0, 0, 0.74], [374.5, 447.4, 2.4, 2, 1.31], [365.7, 408.1, 1.7, 1, 0.88], [359.3, 439.3, 1.9, 1, 2.7],
	[323, 409.6, 1.9, 2, 0.5], [345.5, 413.7, 2.1, 0, 2.03], [376.9, 453.2, 2.2, 1, 1.16], [395.1, 400.5, 1.7, 2, 0.81],
	[358, 389.8, 1.7, 2, 1.25], [357.5, 418.8, 2.2, 0, 0.59], [328, 426.6, 2.2, 2, 2.19], [332.2, 421.3, 1.8, 0, 1.76],
	[435.1, 434.9, 2.3, 2, 1.49], [293.1, 402.8, 1.9, 0, 0.48], [346.2, 423.7, 1.9, 0, 0.34], [339.8, 416, 1.9, 1, 0.72],
	[324.8, 422, 2.1, 2, 2.56], [334.1, 408.3, 1.9, 1, 0.72], [148, 381.2, 1.7, 2, 1.77], [112.2, 402.1, 1.9, 2, 1.79],
	[148.3, 386.5, 1.7, 2, 2.66], [61.8, 383.9, 1.9, 0, 0.7], [124.5, 392.5, 1.7, 0, 0.02], [124.4, 377.5, 1.6, 1, 1.5],
	[125.4, 378.8, 1.8, 0, 2.52], [89.1, 398.8, 2.0, 0, 2.79], [188, 376.6, 1.9, 2, 1.04], [146.1, 411.2, 2.0, 1, 0.7],
	[145.3, 402.8, 2.1, 0, 0.59], [42, 401.1, 1.9, 0, 2.92], [101.5, 379.1, 1.9, 2, 2.78], [50, 392.8, 1.9, 0, 1.67],
	[67.7, 401.6, 1.9, 0, 0.88], [318.4, 373, 1.8, 0, 1.08], [373.9, 349.3, 1.6, 0, 2.9], [386, 362.2, 1.8, 0, 0.89],
	[306.7, 341.7, 1.6, 1, 2.51], [294.1, 352.3, 1.7, 1, 0.84], [361, 339.9, 1.5, 2, 2.16], [372.7, 368.2, 1.8, 0, 0.74],
	[314.4, 372.3, 1.8, 2, 1], [385.2, 359.7, 1.6, 2, 2.42], [333.3, 393.4, 2.0, 0, 2.25], [337.2, 397.8, 1.9, 0, 1.82],
	[374.8, 354.1, 1.7, 0, 0.11], [323.2, 371.4, 1.6, 1, 2.46], [368.5, 343.2, 1.6, 2, 0.15], [358.6, 353.5, 1.7, 2, 0.81],
	[47.8, 461.9, 2.2, 0, 1], [84, 505.3, 2.5, 0, 0.33], [65.7, 467, 2.4, 2, 1.08], [81.3, 507.6, 2.7, 0, 1.27],
	[106.2, 493.4, 2.3, 0, 2.06], [54.8, 517.3, 2.7, 2, 0.74], [75.3, 503.9, 2.7, 0, 0.27], [65.1, 463.5, 2.6, 1, 1.92],
	[189.8, 490, 2.5, 0, 2.72], [114.7, 518.5, 3.1, 2, 0.2], [96, 468.1, 2.5, 2, 1.4], [111, 496, 2.4, 0, 1.47],
	[155.6, 491.1, 2.7, 0, 0.91], [121.8, 482, 2.7, 0, 2.64], [80.7, 506.2, 2.7, 0, 2.33], [98, 470.4, 2.6, 0, 0.38],
	[52.1, 484.2, 2.3, 2, 1.49], [103.5, 485.4, 2.6, 2, 0.44], [76.3, 491.7, 2.8, 1, 1.51], [186.9, 470.6, 2.1, 1, 1.49],
	[172.7, 480.4, 2.3, 1, 1.41], [205, 587.7, 3.8, 0, 2.66], [268.1, 587.6, 3.2, 0, 0.85], [307.5, 629.7, 3.8, 1, 1.52],
	[248.3, 606.6, 3.9, 1, 0.71], [317.9, 597.8, 3.9, 0, 0.07], [259, 560.4, 3.3, 0, 1.15], [336, 623, 3.0, 1, 0.2],
	[371.1, 627.6, 4.2, 0, 1.69], [243.3, 559.7, 3.2, 2, 1.01], [198.8, 616.2, 3.9, 0, 2.39], [325.2, 587.9, 3.1, 2, 2.78],
	[383.6, 610.2, 3.9, 0, 2.02], [304.4, 636.8, 3.5, 2, 0.23], [268.9, 566.6, 2.8, 0, 0.37], [280.5, 548.2, 2.7, 1, 1.53],
	[196, 575.9, 3.0, 2, 0.12], [218.9, 613.3, 3.6, 1, 1.08], [188.2, 577.8, 3.0, 0, 0.01], [319.3, 587, 2.7, 1, 0.21],
	[356.3, 620.4, 3.3, 2, 0.63], [335.4, 634.2, 3.9, 1, 0.26], [236.5, 591.2, 3.3, 1, 2.2], [333.2, 625.4, 3.9, 2, 0.35],
	[296.3, 580.7, 2.7, 2, 1.96], [244.7, 643.2, 3.6, 0, 0.62], [280.7, 572, 3.6, 0, 2.73], [246.3, 633.2, 4.0, 0, 2.47],
	[1203.2, 416.2, 2.0, 1, 0.32], [1140.7, 405.5, 2.1, 1, 2.34], [1202.7, 430.2, 2.2, 0, 1.58], [1149.7, 392, 1.8, 0, 2.93],
	[1185.5, 409.5, 1.8, 0, 2.55], [1246.6, 417.9, 2.0, 0, 2.21], [1224.8, 434.3, 2.1, 1, 0.65], [1195, 438.2, 2.0, 2, 2.57],
	[1128, 439.6, 2.1, 0, 1.53], [1174.9, 436.9, 1.9, 1, 1.88], [1205.9, 432.2, 2.0, 1, 0.95], [1168.3, 410.3, 2.1, 2, 1.12],
	[1136.3, 395.9, 2.0, 2, 1.02], [1221.1, 407.8, 2.1, 2, 2.69], [1200.8, 420, 2.0, 0, 0.37], [1147, 401.1, 1.8, 2, 0.73],
	[772.5, 505.5, 2.3, 2, 1.04], [585, 503.4, 2.6, 1, 1.09], [862.9, 493.1, 2.6, 0, 2.72], [766.2, 526.6, 2.6, 1, 2.82],
	[683.7, 507.8, 2.9, 0, 2.11], [695.7, 494.1, 2.5, 2, 1.1], [664.8, 511.3, 2.4, 2, 0.83], [812, 511.7, 2.7, 1, 0.84],
	[826.4, 467.4, 2.2, 0, 0.06], [681.7, 468, 2.0, 1, 0.88], [758.4, 475.4, 2.6, 1, 2.29], [695.3, 488.1, 2.5, 0, 2.77],
	[732.8, 499.4, 2.2, 0, 2.96], [740.9, 537.3, 2.9, 1, 2.09], [647.4, 476.4, 2.2, 0, 0.15], [735.8, 491.2, 2.1, 0, 2.18],
	[696.6, 496.4, 2.6, 0, 2], [673.1, 476.9, 2.4, 0, 2.91], [867, 484.2, 2.6, 0, 2.83], [718, 498.4, 2.4, 0, 2.95],
	[632.6, 509.8, 2.3, 1, 2.29], [778.4, 505.5, 2.4, 0, 2.55]]
