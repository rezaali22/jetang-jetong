## One Main Sendiri ghost in the arena: a pastel sheet ghost (round top,
## scalloped hem, big eyes looking where it goes) floating and bobbing over
## its floor shadow, in the same ink outline as the players. It rises out
## of the floor blinking when it comes back, and is gone while blown up
## (the view puffs smoke there).
##
## Example:
##   var g := MeledakGhostActor.new(0, config.ghost_rise_seconds)
##   world.add_child(g)
##   g.sync(state.ghost(0), state.ghost(0).pos, delta, now)
class_name MeledakGhostActor
extends Node3D

## Sizes in units (a tile is 1 across).
const BODY_R := 0.3
const BODY_Y := 0.62
const SKIRT_H := 0.34
const HEM_BALLS := 7
const HEM_R := 0.075
## Floats this high over the floor, bobbing this much.
const FLOAT_Y := 0.1
const BOB := 0.05
const BOB_RATE := 3.2
## Rising out of the floor: starts this much smaller and lower.
const RISE_SCALE := 0.35
const RISE_DROP := 0.5
const EYE_WHITE := Color("ffffff")
const PUPIL := Color("1d1035")
const MOUTH := Color("3c1361")

var index: int
var color: Color
## How long a ghost rises when it comes back ([member MeledakConfig.ghost_rise_seconds]).
var rise_seconds: float

var _figure: Node3D
var _body: Node3D
var _shadow: MeshInstance3D
var _seed: float


func _init(p_index: int, p_rise_seconds: float) -> void:
	index = p_index
	rise_seconds = p_rise_seconds
	color = MeledakLook.GHOST_COLORS[p_index % MeledakLook.GHOST_COLORS.size()]
	name = "Ghost%d" % p_index
	_seed = p_index * 1.7
	_build()


## Puts the ghost where [param g] is: [param pos] is its (possibly
## interpolated) tile position. [param now] is the view clock (seconds).
func sync(g: MeledakArenaState.Ghost, pos: Vector2, _delta: float, now: float) -> void:
	position = MeledakWorld.tile_point(pos)
	visible = g.alive
	if not g.alive:
		return
	_figure.rotation.y = MeledakActor._yaw(g.dir)
	var rise := 0.0
	if g.rising > 0.0:
		rise = clampf(g.rising / maxf(0.01, rise_seconds), 0.0, 1.0)
		_figure.visible = int(g.rising * 12.0) % 2 == 0
	else:
		_figure.visible = true
	var s := lerpf(1.0, RISE_SCALE, rise)
	_figure.scale = Vector3(s, s, s)
	_figure.position.y = FLOAT_Y + sin(now * BOB_RATE + _seed) * BOB - rise * RISE_DROP
	# A little sway as it drifts along.
	_body.rotation.z = sin(now * BOB_RATE * 0.5 + _seed) * 0.08
	_shadow.scale = Vector3.ONE * lerpf(1.0, 0.5, rise)


# --- Building ------------------------------------------------------------------


func _build() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.52, 0.3)
	q.orientation = PlaneMesh.FACE_Y
	var sm := MeledakLook.decal_material(MeledakLook.blob_texture(), Color(MeledakLook.INK, 0.3))
	sm.render_priority = -4
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = sm
	_shadow = MeshInstance3D.new()
	_shadow.mesh = q
	_shadow.position.y = 0.008
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)

	_figure = Node3D.new()
	_figure.name = "Figure"
	add_child(_figure)
	_body = Node3D.new()
	_figure.add_child(_body)
	var sheet := _material(color, true)
	var head := SphereMesh.new()
	head.radius = BODY_R
	head.height = BODY_R * 2.0
	head.radial_segments = 18
	head.rings = 9
	_add(head, sheet, Vector3(0, BODY_Y, 0))
	var skirt := CylinderMesh.new()
	skirt.top_radius = BODY_R
	skirt.bottom_radius = BODY_R * 1.08
	skirt.height = SKIRT_H
	skirt.radial_segments = 18
	skirt.rings = 1
	skirt.cap_top = false
	_add(skirt, sheet, Vector3(0, BODY_Y - SKIRT_H * 0.5, 0))
	# The wavy hem: small balls round the bottom edge.
	var hem_y := BODY_Y - SKIRT_H
	for i in HEM_BALLS:
		var a := TAU * i / HEM_BALLS
		var ball := SphereMesh.new()
		ball.radius = HEM_R
		ball.height = HEM_R * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		_add(ball, sheet, Vector3(cos(a) * BODY_R * 0.98, hem_y, sin(a) * BODY_R * 0.98))
	# Little arms raised to the sides.
	for x: float in [-1.0, 1.0]:
		var arm := SphereMesh.new()
		arm.radius = 0.07
		arm.height = 0.14
		arm.radial_segments = 8
		arm.rings = 4
		var n := _add(arm, sheet, Vector3(x * (BODY_R + 0.03), BODY_Y - 0.12, 0.02))
		n.scale = Vector3(0.8, 1.3, 0.8)
		n.rotation.z = x * -0.6
	# Face on the +Z side (towards the camera when walking down).
	var white := _material(EYE_WHITE, false)
	var dark := _material(PUPIL, false)
	for x: float in [-0.1, 0.1]:
		var eye := SphereMesh.new()
		eye.radius = 0.075
		eye.height = 0.15
		eye.radial_segments = 10
		eye.rings = 5
		var e := _add(eye, white, Vector3(x, BODY_Y + 0.04, BODY_R * 0.86))
		e.scale = Vector3(0.85, 1.15, 0.6)
		var pupil := SphereMesh.new()
		pupil.radius = 0.038
		pupil.height = 0.076
		pupil.radial_segments = 8
		pupil.rings = 4
		_add(pupil, dark, Vector3(x, BODY_Y + 0.03, BODY_R * 0.86 + 0.045))
	var cheek := _material(MeledakLook.GHOST_CHEEK, false)
	for x: float in [-0.17, 0.17]:
		var c := SphereMesh.new()
		c.radius = 0.035
		c.height = 0.07
		c.radial_segments = 8
		c.rings = 4
		var n := _add(c, cheek, Vector3(x, BODY_Y - 0.06, BODY_R * 0.82))
		n.scale = Vector3(1.2, 0.7, 0.5)
	var mouth := SphereMesh.new()
	mouth.radius = 0.035
	mouth.height = 0.07
	mouth.radial_segments = 8
	mouth.rings = 4
	var m := _add(mouth, _material(MOUTH, false), Vector3(0, BODY_Y - 0.08, BODY_R * 0.9))
	m.scale = Vector3(1.0, 1.3, 0.5)


func _material(c: Color, outline: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	# A faint glow so the pastel sheet reads as a ghost on the grey floor.
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.25
	if outline:
		m.next_pass = MeledakLook.outline_material(0.022)
	return m


func _add(mesh: PrimitiveMesh, mat: Material, at: Vector3) -> MeshInstance3D:
	mesh.material = mat
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(n)
	return n
