## One MELEDAK player in the arena: a chibi in the player's colour with a
## yellow hard hat (the prototype's figure, in 3D shapes), its floor ring and
## contact shadow, a run cycle, blinking after a respawn, and the caught
## look (charred, dizzy stars, hat flying off). Names and arrows over the
## head are drawn flat by [MeledakMarks].
##
## The look of P1 (Koboi) can be swapped for a rigged model with
## [method use_body]; everything else stays.
##
## Cheap to draw: the parts are built one by one, then merged into one mesh
## for the body and one for the hat (colours in the vertices, materials
## shared by every chibi); only the legs, which step, stay apart.
##
## Example:
##   var actor := MeledakActor.new(2)
##   world.add_child(actor)
##   actor.sync(state.player(2), state.player(2).pos, delta, false)
class_name MeledakActor
extends Node3D

## The prototype's sizes in screen pixels, over 54 px a unit across and
## 38.6 px a unit up (a 44.4 degree camera).
const HEAD_Y := 0.98
const HEAD_R := 0.24
## The hard hat sits this far over the head's middle, tipped back so the
## brim reads as the prototype's band and leaves the eyes clear.
const HAT_Y := 0.22
const HAT_TILT := -0.5
## Run cycle speed (radians a second while moving).
const RUN_RATE := 14.0
## Hidden this long after being caught (smoke puffs then).
const DEAD_SHOW_SECONDS := 0.9
const SKIN := Color("f6cba2")
const LEGS := Color("2a2340")
const CHARRED := Color("2a2340")
const CHARRED_DARK := Color("1e1a2e")
const HAT := Color("ffc93c")
const HAT_BRIM := Color("f0a81e")
## Hair colour per character (Koboi, Mafia, Futuris, Bang Distorsi,
## Kepang, Pak Kumis, Kutu Buku, Kuncir).
const HAIR: Array[Color] = [Color("ff7ab8"), Color("1e1a2e"), Color("edebff"), Color("6b2fa0"),
	Color("f28c28"), Color("f6cba2"), Color("7a4a2a"), Color("2ea86b")]

var index: int
var color: Color
## True when [method use_body] replaced the chibi.
var custom_body := false
## The run cycle phase (radians), for a custom body to read.
var run_phase := 0.0
var moving := false
var alive := true
## The head's height over the feet (a custom body sets its own).
var head_y := HEAD_Y

var _figure: Node3D
var _body_root: Node3D
var _legs: Array[MeshInstance3D] = []
var _hat: Node3D
var _stars: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _shadow: MeshInstance3D
var _mats: Array[StandardMaterial3D] = []
var _tints: Array[Color] = []
var _charred := false
## A custom body's meshes; their overlay is the outline or the char.
var _overlay_meshes: Array[MeshInstance3D] = []
var _char_overlay: StandardMaterial3D
var _hat_z := 0.0
var _hat_v := 0.0
var _dead_time := 0.0
var _bob_seed: float
## The merged body and hat (their charred look is a surface override).
var _baked: Array[MeshInstance3D] = []

## Shared materials for merged parts: [outlined, charred] -> material.
static var _merged_mats := {}


func _init(p_index: int) -> void:
	index = p_index
	color = MeledakLook.PLAYER_COLORS[p_index % MeledakLook.PLAYER_COLORS.size()]
	name = "Actor%d" % p_index
	_bob_seed = p_index * 1.3
	_build_floor_marks()
	_figure = Node3D.new()
	_figure.name = "Figure"
	add_child(_figure)
	_body_root = Node3D.new()
	_figure.add_child(_body_root)
	_build_chibi(p_index % HAIR.size())
	_bake()
	_build_stars()


## Replaces the chibi with [param body] (a rigged model facing +Z, feet at
## its origin) whose head's middle is [param head] units up. The hard hat
## goes (the model wears its own); ring, stars and marks stay. Caught, the
## model is charred with a dark overlay.
func use_body(body: Node3D, head: float) -> void:
	for c in _body_root.get_children():
		c.queue_free()
	_legs.clear()
	_mats.clear()
	_tints.clear()
	_baked.clear()
	_body_root.add_child(body)
	custom_body = true
	head_y = head
	_hat.visible = false
	_overlay_meshes = MeledakKoboi.meshes(body)
	var outline := MeledakLook.outline_material(0.022 / body.scale.x)
	for m in _overlay_meshes:
		m.material_overlay = outline


## The head's height over the feet (units); marks hang off it.
func head_height() -> float:
	return head_y


## False while hidden (blinking after a respawn, or gone after being caught).
func is_figure_visible() -> bool:
	return _figure.visible


## Puts the actor where player [param p] is: [param pos] is its (possibly
## interpolated) tile position. [param now] is the view clock (seconds).
func sync(p: MeledakArenaState.Player, pos: Vector2, delta: float, now: float) -> void:
	position = MeledakWorld.tile_point(pos)
	moving = p.alive and p.moving
	if moving:
		run_phase += delta * RUN_RATE
	_figure.rotation.y = _yaw(p.facing)
	if p.alive != alive:
		alive = p.alive
		_dead_time = 0.0
		if not alive:
			_hat_z = 0.0
			_hat_v = 260.0 / 38.6
		_set_charred(not alive)
	_ring.visible = alive
	if not alive:
		_dead_time += delta
		_figure.visible = _dead_time < DEAD_SHOW_SECONDS
		_shadow.visible = _figure.visible
		_animate_dead(now, delta)
		return
	# Blinks while it can't be caught.
	_figure.visible = not (p.invulnerable > 0.0 and int(p.invulnerable * 12.0) % 2 == 1)
	_shadow.visible = _figure.visible
	for s in _stars:
		s.visible = false
	_hat.position = Vector3(0, HEAD_Y + HAT_Y, 0)
	_hat.rotation = Vector3(HAT_TILT, 0, 0)
	if custom_body:
		_body_root.position.y = 0.0
		return
	var bob := absf(sin(run_phase)) * 3.0 / 38.6 if moving else sin(now * 3.0 + _bob_seed) * 0.8 / 38.6
	_body_root.position.y = bob
	var lift := sin(run_phase) * 3.0 / 38.6 if moving else 0.0
	if _legs.size() == 2:
		_legs[0].position.y = 0.115 + maxf(0.0, lift) - bob
		_legs[1].position.y = 0.115 + maxf(0.0, -lift) - bob


## Facing [param d] as a turn about Y (the model faces +Z, down the screen).
static func _yaw(d: Vector2i) -> float:
	if d == Vector2i.RIGHT:
		return PI * 0.5
	if d == Vector2i.LEFT:
		return -PI * 0.5
	if d == Vector2i.UP:
		return PI
	return 0.0


func _animate_dead(now: float, delta: float) -> void:
	# The hat pops up, spins and drifts off; it falls back to the floor.
	_hat_z += _hat_v * delta
	_hat_v -= 900.0 / 38.6 * delta
	if _hat_z < 0.0:
		_hat_z = 0.0
		_hat_v = 0.0
	_hat.position = Vector3(_dead_time * 20.0 / 54.0, HEAD_Y + HAT_Y + _hat_z, 0)
	_hat.rotation = Vector3(HAT_TILT, 0, -_dead_time * 9.0)
	for i in _stars.size():
		var a := now * 6.0 + i * 2.09
		_stars[i].visible = true
		_stars[i].position = Vector3(cos(a) * 16.0 / 54.0, head_y + 0.42 + sin(a) * 5.0 / 38.6, 0.3)
		_stars[i].rotation.z = a


func _set_charred(on: bool) -> void:
	_charred = on
	for i in _mats.size():
		_mats[i].albedo_color = (CHARRED_DARK if _tints[i].v < 0.3 else CHARRED) if on else _tints[i]
	for n in _baked:
		for i in n.mesh.get_surface_count():
			var outlined := n.mesh.surface_get_material(i) == _merged_material(true, false)
			n.set_surface_override_material(i, _merged_material(outlined, true) if on else null)
	if _overlay_meshes.is_empty():
		return
	if _char_overlay == null:
		_char_overlay = StandardMaterial3D.new()
		_char_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_char_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_char_overlay.albedo_color = Color(CHARRED, 0.88)
		_char_overlay.next_pass = _overlay_meshes[0].material_overlay
	var outline := _char_overlay.next_pass
	for m in _overlay_meshes:
		m.material_overlay = _char_overlay if on else outline


# --- Building ------------------------------------------------------------------


func _build_floor_marks() -> void:
	# The prototype's ring: a 20 x 8 px ellipse, 4 px line, faint fill
	# (38 px a unit deep on screen).
	_ring = _floor_quad(MeledakLook.ring_texture(), color, Vector2(0.81, 0.53), 0.007, -5)
	_shadow = _floor_quad(MeledakLook.blob_texture(), Color(MeledakLook.INK, 0.35), Vector2(0.48, 0.27), 0.008, -4)


func _floor_quad(tex: Texture2D, c: Color, size: Vector2, y: float, priority: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	q.orientation = PlaneMesh.FACE_Y
	var m := MeledakLook.decal_material(tex, c)
	m.render_priority = priority
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.position.y = y
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func _part(mesh: PrimitiveMesh, c: Color, at: Vector3, outline: bool = true, parent: Node3D = null) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if outline:
		m.next_pass = MeledakLook.outline_material(0.022)
	mesh.material = m
	_mats.append(m)
	_tints.append(c)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else _body_root).add_child(n)
	return n


static func _sphere(r: float, hemi: bool = false) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r if hemi else r * 2.0
	s.is_hemisphere = hemi
	# Enough for its size on screen (a head is about 26 px across).
	s.radial_segments = 16 if r >= 0.12 else 8
	s.rings = 8 if r >= 0.12 else 4
	return s


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _build_chibi(ch: int) -> void:
	for x: float in [-0.09, 0.09]:
		_legs.append(_part(_box(Vector3(0.11, 0.23, 0.12)), LEGS, Vector3(x, 0.115, 0)))
	var body := CapsuleMesh.new()
	body.radius = 0.2
	body.height = 0.5
	body.radial_segments = 16
	body.rings = 4
	var b := _part(body, color, Vector3(0, 0.44, 0))
	b.scale = Vector3(1.0, 1.0, 0.78)
	for x: float in [-0.22, 0.22]:
		_part(_sphere(0.065), SKIN, Vector3(x, 0.39, 0.02))
	var head_skin := SKIN
	var head := _part(_sphere(HEAD_R), head_skin, Vector3(0, HEAD_Y, 0))
	head.scale = Vector3(1.0, 0.96, 0.92)
	_build_hair(ch)
	_build_face(ch)
	_hat = Node3D.new()
	_hat.name = "Hat"
	_figure.add_child(_hat)
	_hat.position = Vector3(0, HEAD_Y + HAT_Y, 0)
	_hat.rotation.x = HAT_TILT
	_part(_sphere(0.17, true), HAT, Vector3.ZERO, true, _hat)
	var brim := CylinderMesh.new()
	brim.top_radius = 0.21
	brim.bottom_radius = 0.21
	brim.height = 0.05
	brim.radial_segments = 16
	brim.rings = 1
	_part(brim, HAT_BRIM, Vector3(0, 0.0, 0.01), true, _hat)


## The prototype's hair shapes, roughly: each character reads apart.
func _build_hair(ch: int) -> void:
	var c := HAIR[ch]
	match ch:
		0: # Koboi: long pink hair down both sides.
			_part(_sphere(HEAD_R + 0.02), c, Vector3(0, HEAD_Y + 0.02, -0.05)).scale = Vector3(1.02, 1.0, 0.9)
			for x: float in [-0.22, 0.22]:
				_part(_box(Vector3(0.09, 0.32, 0.16)), c, Vector3(x, HEAD_Y - 0.12, -0.02))
		1: # Mafia: slicked black cap of hair.
			_part(_sphere(HEAD_R + 0.015, true), c, Vector3(0, HEAD_Y + 0.02, -0.02))
		2: # Futuris: white bob.
			_part(_sphere(HEAD_R + 0.025), c, Vector3(0, HEAD_Y + 0.03, -0.06)).scale = Vector3(1.05, 0.95, 0.9)
		3: # Bang Distorsi: purple spikes out to the sides.
			for s: float in [-1.0, 1.0]:
				for k in 2:
					var cone := CylinderMesh.new()
					cone.top_radius = 0.0
					cone.bottom_radius = 0.07
					cone.height = 0.24
					cone.radial_segments = 8
					cone.rings = 1
					var n := _part(cone, c, Vector3(s * (0.24 + k * 0.03), HEAD_Y + 0.04 - k * 0.12, -0.03))
					n.rotation.z = -s * (1.1 + k * 0.4)
		4: # Kepang: orange hair, a braid bun each side.
			_part(_sphere(HEAD_R + 0.015, true), c, Vector3(0, HEAD_Y + 0.02, -0.02))
			for x: float in [-0.28, 0.28]:
				_part(_sphere(0.075), c, Vector3(x, HEAD_Y - 0.12, 0))
				_part(_sphere(0.06), c, Vector3(x * 1.05, HEAD_Y - 0.28, 0))
		5: # Pak Kumis: bald under the hat.
			pass
		6: # Kutu Buku: brown fringe.
			_part(_sphere(HEAD_R + 0.015, true), c, Vector3(0, HEAD_Y + 0.0, -0.01))
		7: # Kuncir: green with a ponytail.
			_part(_sphere(HEAD_R + 0.015, true), c, Vector3(0, HEAD_Y + 0.02, -0.02))
			_part(_sphere(0.1), c, Vector3(0.2, HEAD_Y + 0.12, -0.2))


func _build_face(ch: int) -> void:
	var z := HEAD_R * 0.86
	match ch:
		1: # Sunglasses.
			_part(_box(Vector3(0.36, 0.09, 0.05)), Color("1e1a2e"), Vector3(0, HEAD_Y + 0.0, z), false)
		2: # Teal visor.
			_part(_box(Vector3(0.4, 0.1, 0.06)), Color("5df0e2"), Vector3(0, HEAD_Y + 0.01, z))
		_:
			for x: float in [-0.075, 0.075]:
				_part(_sphere(0.035), Color("2a1650"), Vector3(x, HEAD_Y - 0.02, z), false)
			if ch == 6: # Glasses.
				for x: float in [-0.075, 0.075]:
					var t := TorusMesh.new()
					t.inner_radius = 0.06
					t.outer_radius = 0.08
					t.rings = 16
					t.ring_segments = 6
					_part(t, MeledakLook.INK, Vector3(x, HEAD_Y - 0.02, z + 0.02), false).rotation.x = PI * 0.5
			if ch == 5: # Moustache.
				for s: float in [-1.0, 1.0]:
					var m := _part(_sphere(0.06), Color("5a3a20"), Vector3(s * 0.06, HEAD_Y - 0.12, z - 0.01), false)
					m.scale = Vector3(1.4, 0.6, 0.7)
					m.rotation.z = s * 0.3


## Merges the parts that never move apart: the body's (all but the legs)
## into one mesh and the hat's into another. Outlined and plain parts
## become two surfaces.
func _bake() -> void:
	var legs: Array[StandardMaterial3D] = []
	for leg in _legs:
		legs.append((leg.mesh as PrimitiveMesh).material)
	for parent: Node3D in [_body_root, _hat]:
		var parts: Array[MeshInstance3D] = []
		for c in parent.get_children():
			if c is MeshInstance3D and not _legs.has(c):
				parts.append(c)
		var n := MeshInstance3D.new()
		n.name = "Merged"
		n.mesh = _merge(parts)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for part in parts:
			parent.remove_child(part)
			part.free()
		parent.add_child(n)
		_baked.append(n)
	# Only the legs still tint one by one.
	_mats.assign(legs)
	_tints.clear()
	for m in legs:
		_tints.append(m.albedo_color)


## [param parts] (children of one node) as one mesh, their colours in the vertices.
static func _merge(parts: Array[MeshInstance3D]) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for outlined: bool in [true, false]:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for part in parts:
			var pm := part.mesh as PrimitiveMesh
			var mat := pm.material as StandardMaterial3D
			if (mat.next_pass != null) != outlined:
				continue
			var a := pm.get_mesh_arrays()
			var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var pi: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var t := part.transform
			var nb := t.basis.inverse().transposed()
			var base := verts.size()
			for k in pv.size():
				verts.append(t * pv[k])
				normals.append((nb * pn[k]).normalized())
				colors.append(mat.albedo_color)
			if pi.is_empty():
				for k in pv.size():
					indices.append(base + k)
			else:
				for k in pi:
					indices.append(base + k)
		if verts.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _merged_material(outlined, false))
	return mesh


## The material merged parts share: vertex colours (sRGB, as the parts'
## own colours were), or flat charred; with the ink outline or without.
static func _merged_material(outlined: bool, charred: bool) -> StandardMaterial3D:
	var k := int(outlined) * 2 + int(charred)
	if not _merged_mats.has(k):
		var m := StandardMaterial3D.new()
		m.roughness = 0.85
		if charred:
			m.albedo_color = CHARRED
		else:
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
		if outlined:
			m.next_pass = MeledakLook.outline_material(0.022)
		_merged_mats[k] = m
	return _merged_mats[k]


func _build_stars() -> void:
	for i in 3:
		var q := QuadMesh.new()
		q.size = Vector2(0.2, 0.2)
		var m := MeledakLook.decal_material(MeledakLook.star_texture(), MeledakLook.YELLOW_LIGHT, true)
		q.material = m
		var n := MeshInstance3D.new()
		n.mesh = q
		n.visible = false
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_stars.append(n)
