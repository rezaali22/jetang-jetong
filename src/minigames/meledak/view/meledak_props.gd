## The things on MELEDAK's floor besides players: dynamite (three red
## sticks, a band, a burning fuse that shortens; it pulses and blinks white
## in its last second), power-up capsules (bobbing, with a shadow), crates
## shaking and flashing as the fire reaches them, and pillars dropping in
## sudden death. Sizes are the prototype's pixels (54 a tile across, 38.6 a
## unit up).
##
## Example:
##   var props := MeledakProps.new(world, fx)
##   world.add_child(props)
##   state.bomb_placed.connect(props.add_bomb)
##   props.update(delta, now)   # every frame
class_name MeledakProps
extends Node3D

const PX := MeledakWorld.PX_PER_TILE
const PX_UP := 38.6
const PX_DEPTH := 38.0
const STICK := Color("e23b3b")
const STICK_WHITE := Color.WHITE
const BAND := Color("b9b4c8")
const FUSE := Color("e8c27a")
## Capsule size and float height (prototype: 15 px radius + outline, 18 px up).
const ITEM_SIZE := 33.0
const ITEM_LIFT := 18.0
## A falling pillar starts this high (prototype pixels).
const PILLAR_DROP := 420.0
## A hit crate flashes white this long after the fire reaches it.
const CRATE_FLASH := 0.06
const SPARK_CHANCE := 0.35

var world: MeledakWorld
var state: MeledakArenaState
var fx: MeledakFx

## { Bomb: { node, sticks: Node3D, mat, fuse: MeshInstance3D, spark: MeshInstance3D, glow mat } }
var _bombs := {}
## { ItemDrop: { node, quad, shadow } }
var _items := {}
## { Vector2i: seconds since the fire reached it (negative: not yet) }
var _hit := {}
## { Falling: { node, shadow, shadow_mat } }
var _falls := {}
var _white: StandardMaterial3D
## Dynamite meshes and materials, made with the first stick.
var _shared := {}
var _item_shadow: QuadMesh
## Item kind -> its capsule quad.
var _item_quads := {}
var _rng := RandomNumberGenerator.new()


func _init(p_world: MeledakWorld, p_fx: MeledakFx) -> void:
	world = p_world
	state = world.state
	fx = p_fx
	name = "Props"
	_rng.randomize()
	_white = MeledakLook.color_material(Color.WHITE)


## Dynamite placed: its model (meshes and materials shared by every stick
## of dynamite; only the nodes are its own).
func add_bomb(b: MeledakArenaState.Bomb) -> void:
	_make_shared()
	var root := Node3D.new()
	root.position = MeledakWorld.cell_point(b.cell)
	add_child(root)
	_mesh_node(root, _shared.glow, Vector3(0, 0.004, -4.0 / PX_DEPTH))
	_mesh_node(root, _shared.shadow, Vector3(0, 0.005, 0))
	var sticks := Node3D.new()
	sticks.position.y = 2.0 / PX_UP
	root.add_child(sticks)
	var stick_nodes: Array[MeshInstance3D] = []
	for i in [-1, 0, 1]:
		var mesh: CylinderMesh = _shared.stick_mid if i == 0 else _shared.stick_side
		stick_nodes.append(_mesh_node(sticks, mesh, Vector3(i * 7.0 / PX, mesh.height * 0.5, 0.0 if i == 0 else -0.02)))
	_mesh_node(sticks, _shared.band, Vector3(0, 10.5 / PX_UP, 0))
	var fuse := _mesh_node(sticks, _shared.fuse, Vector3.ZERO)
	var spark := _mesh_node(self, _shared.spark, Vector3.ZERO)
	_bombs[b] = {"node": root, "sticks": sticks, "stick_nodes": stick_nodes, "white": false, "fuse": fuse, "spark": spark}


## The dynamite's meshes and materials, made once.
func _make_shared() -> void:
	if not _shared.is_empty():
		return
	var glow_mat := MeledakLook.decal_material(MeledakLook.glow_texture(), Color(MeledakLook.YELLOW, 0.38))
	glow_mat.render_priority = -7
	glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var shadow_mat := MeledakLook.decal_material(MeledakLook.blob_texture(), Color(MeledakLook.INK, 0.35))
	shadow_mat.render_priority = -6
	shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var stick := StandardMaterial3D.new()
	stick.albedo_color = STICK
	stick.roughness = 0.6
	stick.next_pass = MeledakLook.outline_material(0.018)
	var stick_white := stick.duplicate() as StandardMaterial3D
	stick_white.albedo_color = STICK_WHITE
	var band := BoxMesh.new()
	band.size = Vector3(24.0 / PX, 5.0 / PX_UP, 0.16)
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = BAND
	band_mat.next_pass = MeledakLook.outline_material(0.012)
	band.material = band_mat
	var fuse := CylinderMesh.new()
	fuse.top_radius = 1.2 / PX
	fuse.bottom_radius = 1.2 / PX
	fuse.height = 1.0
	fuse.radial_segments = 6
	fuse.rings = 1
	var fuse_mat := StandardMaterial3D.new()
	fuse_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fuse_mat.albedo_color = FUSE
	fuse_mat.next_pass = MeledakLook.outline_material(0.012)
	fuse.material = fuse_mat
	var spark := QuadMesh.new()
	spark.size = Vector2(13.0 / PX, 13.0 / PX)
	var spark_mat := MeledakLook.decal_material(MeledakLook.star_texture(), Color.WHITE)
	spark_mat.render_priority = MeledakFx.POP_PRIORITY + 1
	spark.material = spark_mat
	_shared = {
		"glow": _flat_mesh(glow_mat, Vector2(64.0 / PX, 36.0 / PX_DEPTH)), "glow_mat": glow_mat,
		"shadow": _flat_mesh(shadow_mat, Vector2(30.0 / PX, 10.0 / PX_DEPTH)),
		"stick_mid": _stick(22.0 / PX_UP, stick), "stick_side": _stick(20.0 / PX_UP, stick),
		"stick": stick, "stick_white": stick_white,
		"band": band, "fuse": fuse, "spark": spark, "spark_mat": spark_mat,
	}


static func _stick(h: float, mat: Material) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 3.6 / PX
	c.bottom_radius = 3.6 / PX
	c.height = h
	c.radial_segments = 12
	c.rings = 1
	c.material = mat
	return c


static func _flat_mesh(mat: Material, size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	q.orientation = PlaneMesh.FACE_Y
	q.material = mat
	return q


static func _mesh_node(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


## An item appeared (from a crate, or dropped by a caught player).
func add_item(it: MeledakArenaState.ItemDrop) -> void:
	var root := Node3D.new()
	root.position = MeledakWorld.cell_point(it.cell)
	add_child(root)
	if _item_shadow == null:
		var shadow_mat := MeledakLook.decal_material(MeledakLook.blob_texture(), Color(MeledakLook.INK, 0.3))
		shadow_mat.render_priority = -6
		shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_item_shadow = _flat_mesh(shadow_mat, Vector2(24.0 / PX, 8.0 / PX_DEPTH))
	var shadow := _mesh_node(root, _item_shadow, Vector3(0, 0.005, 2.0 / PX_DEPTH))
	if not _item_quads.has(it.kind):
		var q := QuadMesh.new()
		q.size = Vector2(ITEM_SIZE / PX, ITEM_SIZE / PX)
		var m := MeledakLook.decal_material(MeledakLook.item_texture(it.kind), Color.WHITE, true)
		m.render_priority = 1
		q.material = m
		_item_quads[it.kind] = q
	var quad := _mesh_node(root, _item_quads[it.kind], Vector3.ZERO)
	_items[it] = {"node": root, "quad": quad, "shadow": shadow}
	root.visible = false


## An item left the floor (picked up or burnt; burnt ones puff).
func remove_item(it: MeledakArenaState.ItemDrop, burnt: bool = false) -> void:
	var e: Dictionary = _items.get(it, {})
	if e.is_empty():
		return
	(e.node as Node).queue_free()
	_items.erase(it)
	if burnt:
		fx.puff(MeledakWorld.cell_point(it.cell), MeledakLook.SMOKE, 3)


## The fire reaches the crate on [param cell] after [param delay] seconds.
func crate_hit(cell: Vector2i, delay: float) -> void:
	_hit[cell] = -delay


## The crate on [param cell] finished breaking.
func crate_broken(cell: Vector2i) -> void:
	_hit.erase(cell)
	world.remove_crate(cell)
	fx.splinter(cell)


## A pillar landed in sudden death: it becomes part of the arena.
func pillar_landed(cell: Vector2i) -> void:
	for f: MeledakArenaState.Falling in _falls.keys():
		if f.cell == cell:
			(_falls[f].node as Node).queue_free()
			_falls.erase(f)
	world.add_pillar(cell)
	world.shake = maxf(world.shake, 0.1)
	fx.puff(MeledakWorld.cell_point(cell), MeledakLook.DUST, 2)


## Every frame.
func update(delta: float, now: float) -> void:
	_update_bombs(now)
	_update_items(now)
	_update_crates(delta)
	_update_falls()


func _update_bombs(now: float) -> void:
	if _shared.is_empty():
		return
	# Every stick's glow flickers and spark twinkles on the same clock.
	(_shared.glow_mat as StandardMaterial3D).albedo_color.a = 0.38 * (0.6 + 0.4 * sin(now * 30.0))
	(_shared.spark_mat as StandardMaterial3D).albedo_color = Color.WHITE if sin(now * 50.0) > 0.0 else MeledakLook.YELLOW_LIGHT
	var cb := world.camera.global_basis
	var ang := now * 20.0
	var spin := Basis(cb.x * cos(ang) + cb.y * sin(ang), -cb.x * sin(ang) + cb.y * cos(ang), cb.z)
	for b: MeledakArenaState.Bomb in _bombs.keys():
		var e: Dictionary = _bombs[b]
		if not state.bombs.has(b):
			(e.node as Node).queue_free()
			(e.spark as Node).queue_free()
			_bombs.erase(b)
			continue
		var k := maxf(0.0, b.fuse)
		var fr := k / b.fuse_total
		var pulse := 1.0 + 0.13 * absf(sin(k * 26.0)) if k < 1.0 else 1.0
		var white := k < 1.0 and int(k * 14.0) % 2 == 0
		(e.sticks as Node3D).scale = Vector3.ONE * pulse
		if white != e.white:
			e.white = white
			for n: MeshInstance3D in e.stick_nodes:
				n.material_override = _shared.stick_white if white else null
		# The fuse: from the middle stick's top to a tip that draws in.
		var top := Vector3(0, 22.0 / PX_UP, 0)
		var tip := Vector3((6.0 + 4.0 * fr) / PX, (22.0 + 13.0 * fr) / PX_UP, 0.02)
		var fuse: MeshInstance3D = e.fuse
		var dir := tip - top
		fuse.basis = Basis(Quaternion(Vector3.UP, dir.normalized())).scaled(Vector3(1, dir.length(), 1))
		fuse.position = (top + tip) * 0.5
		var world_tip: Vector3 = (e.node as Node3D).position + Vector3(0, 2.0 / PX_UP, 0) + tip * pulse
		(e.spark as MeshInstance3D).global_transform = Transform3D(spin, world_tip + cb.z * 0.2)
		if _rng.randf() < SPARK_CHANCE:
			fx.spark(world_tip)


func _update_items(now: float) -> void:
	for it: MeledakArenaState.ItemDrop in _items.keys():
		var e: Dictionary = _items[it]
		var s := clampf(it.age / 0.25, 0.0, 1.0)
		var root: Node3D = e.node
		root.visible = s > 0.0
		if s <= 0.0:
			continue
		var bob := sin(now * 4.0 + it.cell.x) * 3.0
		var quad: MeshInstance3D = e.quad
		quad.position = Vector3(0, (ITEM_LIFT + bob) / PX_UP, 0)
		quad.scale = Vector3.ONE * s
		(e.shadow as Node3D).scale = Vector3((12.0 - bob * 0.6) / 12.0, 1, 1)


func _update_crates(delta: float) -> void:
	for cell: Vector2i in _hit.keys():
		var t: float = _hit[cell] + delta
		_hit[cell] = t
		var crate := world.crate_at(cell) as MeshInstance3D
		if not crate:
			continue
		if t <= 0.0:
			continue
		crate.position.x = cell.x + 0.5 + (_rng.randf() - 0.5) * 4.0 / PX
		crate.material_override = _white if t < CRATE_FLASH else null


func _update_falls() -> void:
	var fall_time := state.config.pillar_fall_seconds
	for f: MeledakArenaState.Falling in state.falling:
		if not _falls.has(f):
			var p := world.make_pillar()
			add_child(p)
			var sm := MeledakLook.decal_material(MeledakLook.blob_texture(), Color(MeledakLook.INK, 0.15))
			sm.render_priority = -6
			sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			var sh := _flat(self, sm, Vector2.ONE, 0.006, MeledakWorld.cell_point(f.cell))
			_falls[f] = {"node": p, "shadow": sh, "shadow_mat": sm}
		var e: Dictionary = _falls[f]
		var k := minf(1.0, f.age / fall_time)
		(e.node as Node3D).position = MeledakWorld.cell_point(f.cell, (1.0 - k * k) * PILLAR_DROP / PX_UP)
		var sh: Node3D = e.shadow
		sh.scale = Vector3((20.0 + 32.0 * k) / PX, 1, (10.0 + 16.0 * k) / PX_DEPTH)
		(e.shadow_mat as StandardMaterial3D).albedo_color.a = 0.15 + 0.35 * k
	for f: MeledakArenaState.Falling in _falls.keys():
		if not state.falling.has(f):
			var e: Dictionary = _falls[f]
			(e.node as Node).queue_free()
			(e.shadow as Node).queue_free()
			_falls.erase(f)


func _flat(parent: Node3D, mat: Material, size: Vector2, y: float, at: Vector3) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	q.orientation = PlaneMesh.FACE_Y
	q.material = mat
	var n := MeshInstance3D.new()
	n.mesh = q
	n.position = at + Vector3(0, y, 0)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n
