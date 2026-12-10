## MELEDAK's fire and debris, drawn the prototype's way: each blast is
## piles of round blobs in five layers (purple outline, red, orange,
## yellow, white core) that grow in 0.07 s, hold until 0.33 s and shrink
## by 0.55 s; a white pop at the middle; embers, smoke puffs, crate planks
## and fading scorch marks. Blobs face the camera and are measured in the
## prototype's screen pixels (54 to a tile across).
##
## Fire is drawn just behind its tile (pushed away from the camera), so
## walls, crates and players standing there cover it, as the prototype
## draws fire under every sprite. Smoke and debris draw over everything.
##
## Cheap to draw: every blob is one MultiMesh instance (position, size,
## colour) turned to the camera by a shader, and the five fire layers are
## five draws of the same buffer, each with its own colour and scale.
##
## Example:
##   var fx := MeledakFx.new(world)
##   world.add_child(fx)
##   fx.explode(center)            # scorch, embers, shake
##   fx.update(delta, now)         # every frame
class_name MeledakFx
extends Node3D

## Fire shape in prototype pixels.
const CORE_RADIUS := 25.0
const ARM_RADIUS := 15.0
const END_RADIUS := 14.0
const FIRE_LIFT := 8.0
## How far fire sits behind its tile (units, away from the camera).
const FIRE_PUSH := 0.9
## Fire timing (seconds into a tile's own fire).
const GROW := 0.07
const HOLD := 0.33
const GONE := 0.55
const SMOKE_AT := 0.33
const SCORCH_SECONDS := 2.0
const SCORCH_ALPHA := 0.42
## Particle gravity and bounce, prototype pixels a second.
const GRAVITY := 700.0
const PX := MeledakWorld.PX_PER_TILE
## Prototype ground pixels per tile down the screen, and per unit of height.
const PX_DEPTH := 38.0
const PX_HEIGHT := 38.6
## Most fire blobs at once (each drawn in all five layers).
const MAX_BLOBS := 1200
const MAX_PARTS := 600
## Fire layers and the pop over them sit at these draw priorities (the
## fuse spark in [MeledakProps] goes over them).
const FIRE_PRIORITY := 2
const POP_PRIORITY := 7
const SCORCH_COLOR := Color("2a1638")
const EMBER_COLORS: Array[Color] = [Color("ffe27a"), Color("f06f0e")]
const PLANK_COLORS: Array[Color] = [Color("e8c27a"), Color("e8c27a"), Color("8a5a2b")]

var world: MeledakWorld
var state: MeledakArenaState

var _fire := Batch.new()
var _pops := Batch.new()
var _discs := Batch.new()
var _rects := Batch.new()
## Particle kinds.
enum Part { SMOKE, EMBER, PLANK, SPARK }

## Live particles, one entry per particle in each array (packed: a frame
## steps them without a lookup by name). Positions and velocities are in
## prototype pixels (x across, height, y down the floor); size is a smoke
## puff's radius or a plank's length.
var _p_kind := PackedInt32Array()
var _p_pos := PackedVector3Array()
var _p_vel := PackedVector3Array()
var _p_t := PackedFloat32Array()
var _p_life := PackedFloat32Array()
var _p_size := PackedFloat32Array()
var _p_rot := PackedFloat32Array()
var _p_spin := PackedFloat32Array()
var _p_color := PackedColorArray()
var _scorches: Array[Dictionary] = []
var _smoked := {}
var _rng := RandomNumberGenerator.new()


## Camera-facing quads in one MultiMesh, filled each frame: an instance is
## a position (the transform's origin), a colour and custom data (width,
## height, turn), 20 floats. The buffer is kept between frames and only
## grows or shrinks in steps, so a frame writes 9 floats a quad and uploads
## no more than it holds.
class Batch:
	const STRIDE := 20
	const STEP := 256
	var mm := MultiMesh.new()
	var buf := PackedFloat32Array()
	var count := 0
	var _roomy_frames := 0

	func _init() -> void:
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		mm.mesh = q

	## Adds a quad [param w] x [param h] units at [param at], turned [param rot].
	@warning_ignore("integer_division")
	func add(at: Vector3, w: float, h: float, rot: float, c: Color) -> void:
		var o := count * STRIDE
		if o >= buf.size():
			_resize(buf.size() / STRIDE + STEP)
		buf[o + 3] = at.x
		buf[o + 7] = at.y
		buf[o + 11] = at.z
		buf[o + 12] = c.r
		buf[o + 13] = c.g
		buf[o + 14] = c.b
		buf[o + 15] = c.a
		buf[o + 16] = w
		buf[o + 17] = h
		buf[o + 18] = rot
		count += 1

	## Sends this frame's quads and starts the next frame empty.
	@warning_ignore("integer_division")
	func commit() -> void:
		var room := buf.size() / STRIDE
		# Shrink after a while with far more room than needed.
		_roomy_frames = _roomy_frames + 1 if room > STEP and count * 4 < room else 0
		if _roomy_frames > 90:
			_roomy_frames = 0
			_resize(maxi(STEP, (count / STEP + 1) * STEP))
			room = buf.size() / STRIDE
		if count > 0:
			if mm.instance_count != room:
				mm.instance_count = room
			mm.buffer = buf
		if count > 0 or mm.visible_instance_count != 0:
			mm.visible_instance_count = count
		count = 0

	@warning_ignore("integer_division")
	func _resize(instances: int) -> void:
		var old := buf.size() / STRIDE
		buf.resize(instances * STRIDE)
		# The basis never changes: identity (the shader faces the camera).
		for i in range(old, instances):
			var o := i * STRIDE
			buf[o] = 1.0
			buf[o + 5] = 1.0
			buf[o + 10] = 1.0


func _init(p_world: MeledakWorld) -> void:
	world = p_world
	state = world.state
	name = "Fx"
	_rng.randomize()
	for layer in MeledakLook.FIRE.size():
		var m := _material(MeledakLook.disc_texture(), false, FIRE_PRIORITY + layer, FIRE_PUSH)
		m.set_shader_parameter(&"layer", true)
		m.set_shader_parameter(&"layer_color", MeledakLook.FIRE[layer])
		m.set_shader_parameter(&"layer_scale", MeledakLook.FIRE_SCALE[layer])
		_instance(_fire, m)
	_instance(_pops, _material(MeledakLook.disc_texture(), false, POP_PRIORITY, FIRE_PUSH))
	_instance(_discs, _material(MeledakLook.disc_texture(), true, 20, 0.0))
	_instance(_rects, _material(null, true, 21, 0.0))


## A blast went off at [param center]: scorch mark and embers.
func explode(center: Vector2i) -> void:
	var at := _px(MeledakWorld.cell_point(center))
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(56.0 / PX, 26.0 / PX_DEPTH)
	q.orientation = PlaneMesh.FACE_Y
	var m := MeledakLook.decal_material(MeledakLook.scorch_texture(), Color(SCORCH_COLOR, SCORCH_ALPHA))
	m.render_priority = -9
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = m
	n.mesh = q
	n.position = MeledakWorld.cell_point(center, 0.003)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	_scorches.append({"node": n, "mat": m, "t": 0.0})
	for i in 12:
		var a := _rng.randf() * TAU
		var v := 80.0 + _rng.randf() * 160.0
		var vel := Vector3(cos(a) * v, 120.0 + _rng.randf() * 160.0, sin(a) * v * 0.6)
		_add_part(Part.EMBER, Vector3(at.x, 14.0, at.z), vel, 0.5 + _rng.randf() * 0.4, 0.0, 0.0, 0.0, EMBER_COLORS[_rng.randi() % 2])


## Smoke puffs at [param point] (world), [param n] of them.
func puff(point: Vector3, color: Color, n: int, lift: float = 10.0) -> void:
	var at := _px(point)
	for i in n:
		var a := _rng.randf() * TAU
		var vel := Vector3(cos(a) * 30.0, 20.0 + _rng.randf() * 20.0, sin(a) * 14.0)
		var life := 0.45 + _rng.randf() * 0.2
		_add_part(Part.SMOKE, Vector3(at.x + cos(a) * 8.0, lift, at.z + sin(a) * 5.0), vel, life, 7.0 + _rng.randf() * 5.0, 0.0, 0.0, color)


## A crate burst on [param cell]: planks fly and dust puffs.
func splinter(cell: Vector2i) -> void:
	var at := _px(MeledakWorld.cell_point(cell))
	for i in 6:
		var a := _rng.randf() * TAU
		var v := 90.0 + _rng.randf() * 110.0
		var vel := Vector3(cos(a) * v, 160.0 + _rng.randf() * 120.0, sin(a) * v * 0.5)
		var rot := _rng.randf() * 6.0
		var spin := _rng.randf() * 16.0 - 8.0
		_add_part(Part.PLANK, Vector3(at.x, 16.0, at.z), vel, 0.9, 14.0 + _rng.randf() * 8.0, rot, spin, PLANK_COLORS[i % 3])
	puff(MeledakWorld.cell_point(cell), MeledakLook.DUST, 3)


## A spark off a fuse at [param point] (world): a yellow fleck.
func spark(point: Vector3) -> void:
	var at := _px(point)
	var vel := Vector3(_rng.randf() * 60.0 - 30.0, _rng.randf() * 40.0, 0.0)
	_add_part(Part.SPARK, at, vel, 0.25, 0.0, 0.0, 0.0, MeledakLook.YELLOW_LIGHT)


## Drops every particle and scorch mark (dev screenshots jump ahead).
func clear() -> void:
	_resize_parts(0)
	for sc in _scorches:
		(sc.node as Node).queue_free()
	_scorches.clear()


## Every frame: fire from the state's blasts, particles, scorch marks.
func update(delta: float, now: float) -> void:
	_draw_fire(now)
	_step_parts(delta)
	_draw_parts()
	for s in _scorches.duplicate():
		s.t += delta
		var k: float = s.t / SCORCH_SECONDS
		(s.mat as StandardMaterial3D).albedo_color.a = SCORCH_ALPHA * (1.0 - k)
		if k >= 1.0:
			(s.node as Node).queue_free()
			_scorches.erase(s)


# --- Fire ---------------------------------------------------------------------------


func _draw_fire(now: float) -> void:
	var spread := state.config.spread_seconds_per_tile
	var cb := world.camera.global_basis
	# Screen pixels along the camera's right and up, in world units.
	var right := cb.x / PX
	var up := cb.y / PX
	for blast: MeledakArenaState.Blast in state.blasts:
		if blast.age > SMOKE_AT and not _smoked.has(blast):
			_smoked[blast] = true
			for cl: MeledakArenaState.Cell in blast.cells:
				if cl.end or cl.dist == 0:
					puff(MeledakWorld.cell_point(cl.cell), MeledakLook.SMOKE, 3 if cl.dist == 0 else 1, 0.0)
		for cl: MeledakArenaState.Cell in blast.cells:
			var lt := blast.age - cl.dist * spread
			if lt < 0.0 or lt > GONE:
				continue
			var sc := lt / GROW if lt < GROW else (1.0 if lt < HOLD else maxf(0.0, 1.0 - (lt - HOLD) / (GONE - HOLD)))
			if sc <= 0.0:
				continue
			# Blobs hang FIRE_LIFT px over the tile's middle.
			var base := MeledakWorld.cell_point(cl.cell) + up * FIRE_LIFT
			if cl.dist == 0:
				var r := CORE_RADIUS * sc * (1.0 + 0.07 * sin(now * 40.0))
				_blob(base, r)
				for a in 8:
					var an := a / 8.0 * TAU + now * 3.0
					_blob(base + right * (cos(an) * r * 0.75) - up * (sin(an) * r * 0.55), r * 0.45)
				if blast.age < GROW:
					var d := 72.0 / PX
					_pops.add(base, d, d, 0.0, Color(1, 1, 1, 1.0 - blast.age / GROW))
			else:
				var horiz := cl.dir.x != 0
				var length := PX if horiz else PX_DEPTH
				var step := 6.0 if horiz else 5.0
				var from := -length * 0.5 - (0.0 if horiz else 2.0)
				var to := 0.0 if cl.end else length * 0.5 + 2.0
				var sgn := float(cl.dir.x if horiz else cl.dir.y)
				var along := right * sgn if horiz else -up * sgn
				var u := from
				while u <= to:
					_blob(base + along * u, ARM_RADIUS * sc * (1.0 + 0.16 * sin(now * 45.0 + u * 0.35 + cl.dist)))
					u += step
				if cl.end:
					_blob(base, END_RADIUS * sc * (1.0 + 0.1 * sin(now * 50.0)) * 1.08)
	for b: MeledakArenaState.Blast in _smoked.keys():
		if not state.blasts.has(b):
			_smoked.erase(b)
	_fire.commit()
	_pops.commit()


## One fire blob of [param radius_px] at [param at] (all five layers draw it).
func _blob(at: Vector3, radius_px: float) -> void:
	if _fire.count < MAX_BLOBS:
		var d := radius_px * 2.0 / PX
		_fire.add(at, d, d, 0.0, Color.WHITE)


# --- Particles ------------------------------------------------------------------------


func _add_part(kind: Part, pos: Vector3, vel: Vector3, life: float, size: float, rot: float, spin: float, c: Color) -> void:
	_p_kind.append(kind)
	_p_pos.append(pos)
	_p_vel.append(vel)
	_p_t.append(0.0)
	_p_life.append(life)
	_p_size.append(size)
	_p_rot.append(rot)
	_p_spin.append(spin)
	_p_color.append(c)


func _resize_parts(n: int) -> void:
	_p_kind.resize(n)
	_p_pos.resize(n)
	_p_vel.resize(n)
	_p_t.resize(n)
	_p_life.resize(n)
	_p_size.resize(n)
	_p_rot.resize(n)
	_p_spin.resize(n)
	_p_color.resize(n)


## Moves the particles on and drops the finished ones (keeping the order).
func _step_parts(delta: float) -> void:
	var smoke_drag := pow(0.96, delta * 60.0)
	var smoke_slow := pow(0.92, delta * 60.0)
	var fall := GRAVITY * delta
	var n := _p_kind.size()
	var keep := 0
	for i in n:
		var t := _p_t[i] + delta
		if t >= _p_life[i]:
			continue
		var kind := _p_kind[i]
		var vel := _p_vel[i]
		var pos := _p_pos[i] + vel * delta
		if kind == Part.SMOKE:
			vel = Vector3(vel.x * smoke_slow, vel.y * smoke_drag, vel.z * smoke_slow)
		else:
			vel.y -= fall
			if pos.y < 0.0:
				pos.y = 0.0
				vel = Vector3(vel.x * 0.6, -vel.y * 0.3, vel.z * 0.6)
		_p_kind[keep] = kind
		_p_pos[keep] = pos
		_p_vel[keep] = vel
		_p_t[keep] = t
		_p_life[keep] = _p_life[i]
		_p_size[keep] = _p_size[i]
		_p_rot[keep] = _p_rot[i] + _p_spin[i] * delta
		_p_spin[keep] = _p_spin[i]
		_p_color[keep] = _p_color[i]
		keep += 1
	if keep != n:
		_resize_parts(keep)


func _draw_parts() -> void:
	var cb := world.camera.global_basis
	var shadow_off := cb.x * (2.0 / PX) - cb.y * (3.0 / PX)
	var shine_dir := (cb.y - cb.x) / PX
	for i in _p_kind.size():
		var t := _p_t[i]
		var a := minf(1.0, (_p_life[i] - t) / 0.2)
		var at := _world(_p_pos[i])
		var c := _p_color[i]
		match _p_kind[i]:
			Part.SMOKE:
				if _discs.count + 3 > MAX_PARTS * 3:
					continue
				var r := _p_size[i] * (1.0 + t * 1.6)
				var d := r * 2.0 / PX
				_discs.add(at + shadow_off, d, d, 0.0, Color(MeledakLook.INK, 0.55 * a))
				_discs.add(at, d, d, 0.0, Color(c, a))
				_discs.add(at + shine_dir * (r * 0.3), r * 0.8 / PX, r * 0.8 / PX, 0.0, Color(1, 1, 1, 0.3 * a))
			Part.PLANK:
				if _rects.count + 2 > MAX_PARTS * 2:
					continue
				var w := _p_size[i]
				var rot := _p_rot[i]
				_rects.add(at, (w + 2.0) / PX, 6.0 / PX, rot, Color(MeledakLook.INK, a))
				_rects.add(at, w / PX, 4.0 / PX, rot, Color(c, a))
			_:
				if _rects.count + 1 > MAX_PARTS * 2:
					continue
				_rects.add(at, 3.0 / PX, 3.0 / PX, 0.0, Color(c, a))
	_discs.commit()
	_rects.commit()


## Prototype pixels (x across, height, y down the floor) to a world point.
func _world(p: Vector3) -> Vector3:
	return Vector3(p.x / PX, p.y / PX_HEIGHT, p.z / PX_DEPTH)


## A world floor point in prototype pixels.
func _px(w: Vector3) -> Vector3:
	return Vector3(w.x * PX, w.y * PX_HEIGHT, w.z * PX_DEPTH)


# --- MultiMesh plumbing ---------------------------------------------------------------


## Faces each instance to the camera from its origin, sized and turned by
## its custom data (width, height, turn). With [code]layer[/code] on, every
## quad takes [code]layer_color[/code] (the instance colour's alpha fading
## it) and grows by [code]layer_scale[/code]: the fire's five layers are one
## buffer drawn five times. [code]push[/code] moves quads away from the
## camera. Instance colours are sRGB, like every other colour in the game
## (a StandardMaterial3D would take them as linear and wash them out).
const BILLBOARD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform%s;

uniform sampler2D tex : source_color, filter_linear_mipmap, hint_default_white;
uniform bool layer = false;
uniform vec4 layer_color = vec4(1.0);
uniform float layer_scale = 1.0;
uniform float push = 0.0;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	center.z -= push;
	vec2 v = VERTEX.xy * INSTANCE_CUSTOM.xy * (layer ? layer_scale : 1.0);
	float c = cos(INSTANCE_CUSTOM.z);
	float s = sin(INSTANCE_CUSTOM.z);
	VERTEX = center + vec3(v.x * c - v.y * s, v.x * s + v.y * c, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec4 col = layer ? vec4(layer_color.rgb, layer_color.a * COLOR.a)
			: vec4(mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb)), COLOR.a);
	ALBEDO = col.rgb * t.rgb;
	ALPHA = col.a * t.a;
}
"""

static var _shaders := {}


static func _material(tex: Texture2D, overlay: bool, priority: int, push: float) -> ShaderMaterial:
	if not _shaders.has(overlay):
		var sh := Shader.new()
		sh.code = BILLBOARD_SHADER % (", depth_test_disabled" if overlay else "")
		_shaders[overlay] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[overlay]
	m.render_priority = priority
	if tex:
		m.set_shader_parameter(&"tex", tex)
	m.set_shader_parameter(&"push", push)
	return m


func _instance(batch: Batch, mat: ShaderMaterial) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = batch.mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Quads go anywhere in the arena; never cull them by the empty box.
	n.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(40, 30, 40))
	add_child(n)
