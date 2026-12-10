## The MELEDAK arena in 3D: an orthographic camera tipped ~44 degrees so a
## tile reads as the prototype's 54 x 38 px, the cement floor, the brick
## walls and stone-topped pillars (one mesh), and the crates (one node each,
## since they break). It draws only what never moves on its own; players,
## dynamite and effects are added by [MeledakView] as children.
##
## 1 tile = 1 unit. Tile (c, r) is centred at (c + 0.5, 0, r + 0.5): columns
## run along +X, rows along +Z (towards the camera, down the screen).
##
## Example:
##   var world := MeledakWorld.new(state)
##   add_child(world)
##   world.tile_point(Vector2(3.5, 2.5))  # -> Vector3(3.5, 0, 2.5)
class_name MeledakWorld
extends Node3D

## Pixels per tile across, on the 1280 x 720 design frame (the prototype's TW).
const PX_PER_TILE := 54.0
## A tile's depth on screen over its width (the prototype's TD / TW).
const DEPTH_RATIO := 0.70
## Where the arena's far wall top and near edge sit on the design frame.
const ARENA_TOP_PX := 28.0
const ARENA_BOTTOM_PX := 704.0
const WALL_HEIGHT := 0.9
## Inner pillars stand lower than the walls: at the walls' height their brick
## front covered nearly all of the floor row in front, so the side lanes
## between pillar rows read as blocked.
const PILLAR_HEIGHT := 0.5
const CRATE_HEIGHT := 0.7
## A crate's footprint (it sits a little inside its tile, as in the prototype).
const CRATE_SIZE := Vector2(0.85, 0.8)
const DESIGN := Vector2(1280, 720)

var state: MeledakArenaState
var camera: Camera3D
## Camera shake left (fades out); set by effects.
var shake := 0.0

var _blocks: MeshInstance3D
var _crates := {}
var _crate_mesh: ArrayMesh
var _crate_shadow: ArrayMesh
var _pillar_mesh: ArrayMesh
## Landed pillars per top variant: { node: MultiMeshInstance3D, cells }.
var _landed := {}
var _shake_rng := RandomNumberGenerator.new()


func _init(p_state: MeledakArenaState) -> void:
	state = p_state
	name = "MeledakWorld"
	_build_camera()
	_build_light()
	_build_floor()
	_crate_mesh = _block_mesh(CRATE_SIZE.x, CRATE_SIZE.y, CRATE_HEIGHT,
			MeledakLook.flat_material(MeledakLook.crate_top_texture()),
			MeledakLook.flat_material(MeledakLook.crate_front_texture()))
	_crate_shadow = _crate_shadow_mesh()
	_pillar_mesh = _block_mesh(1.0, 1.0, PILLAR_HEIGHT,
			MeledakLook.flat_material(MeledakLook.pillar_top_texture(0)),
			MeledakLook.flat_material(MeledakLook.brick_texture(PILLAR_HEIGHT)))
	rebuild_blocks()
	for r in state.rows:
		for c in state.cols:
			if state.tile_at(Vector2i(c, r)) == MeledakArenaState.Tile.CRATE:
				_add_crate(Vector2i(c, r))


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()


func _process(delta: float) -> void:
	if shake > 0.0:
		shake = maxf(0.0, shake - delta)
		var a := shake * 22.0 / PX_PER_TILE
		camera.h_offset = (_shake_rng.randf() - 0.5) * a
		camera.v_offset = (_shake_rng.randf() - 0.5) * a
	elif camera.h_offset != 0.0 or camera.v_offset != 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


## The world point over tile position [param pos] (in tiles, centres at +0.5).
static func tile_point(pos: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(pos.x, height, pos.y)


## The middle of tile [param cell] on the floor.
static func cell_point(cell: Vector2i, height: float = 0.0) -> Vector3:
	return Vector3(cell.x + 0.5, height, cell.y + 0.5)


## Where [param point] is on the screen, in the view's own coordinates.
func screen_point(point: Vector3) -> Vector2:
	return camera.unproject_position(point)


## The crate node standing on [param cell], or null.
func crate_at(cell: Vector2i) -> Node3D:
	return _crates.get(cell)


## Takes the crate on [param cell] away (it finished breaking).
func remove_crate(cell: Vector2i) -> void:
	var n: Node3D = _crates.get(cell)
	if n:
		_crates.erase(cell)
		n.queue_free()


## A loose pillar (falling in sudden death); the caller moves it.
func make_pillar() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _pillar_mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## A pillar landed on [param cell]: it stays there, with the stone top the
## arena mesh would give that tile. Landed pillars are drawn as one
## MultiMesh per top (a couple of draws for all of them), and the arena
## mesh is not re-made (a hitch on a phone): the faces it still has behind
## a new pillar are hidden by it.
func add_pillar(cell: Vector2i) -> void:
	var v := _pillar_variant(cell)
	if not _landed.has(v):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _block_mesh(1.0, 1.0, PILLAR_HEIGHT,
				MeledakLook.flat_material(MeledakLook.pillar_top_texture(v)),
				MeledakLook.flat_material(MeledakLook.brick_texture(PILLAR_HEIGHT)))
		var n := MultiMeshInstance3D.new()
		n.name = "Landed%d" % v
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_landed[v] = {"node": n, "cells": [] as Array[Vector2i]}
	var e: Dictionary = _landed[v]
	var cells: Array[Vector2i] = e.cells
	cells.append(cell)
	var mm2: MultiMesh = (e.node as MultiMeshInstance3D).multimesh
	mm2.instance_count = cells.size()
	for i in cells.size():
		mm2.set_instance_transform(i, Transform3D(Basis.IDENTITY, cell_point(cells[i])))


## Which of the four stone tops tile [param cell] gets.
static func _pillar_variant(cell: Vector2i) -> int:
	return (cell.x * 7 + cell.y * 13 + (cell.x * cell.y) % 5) % 4


## Re-makes the walls-and-pillars mesh from the grid.
func rebuild_blocks() -> void:
	if _blocks:
		_blocks.queue_free()
	var surfaces := {}
	var wall_top := MeledakLook.flat_material(MeledakLook.wall_top_texture())
	var brick := MeledakLook.flat_material(MeledakLook.brick_texture(WALL_HEIGHT))
	var pillar_brick := MeledakLook.flat_material(MeledakLook.brick_texture(PILLAR_HEIGHT))
	var tops: Array[StandardMaterial3D] = []
	for v in 4:
		tops.append(MeledakLook.flat_material(MeledakLook.pillar_top_texture(v)))
	for r in state.rows:
		for c in state.cols:
			var cell := Vector2i(c, r)
			var t := state.tile_at(cell)
			if t != MeledakArenaState.Tile.WALL and t != MeledakArenaState.Tile.PILLAR:
				continue
			var is_wall := t == MeledakArenaState.Tile.WALL
			var top: StandardMaterial3D = wall_top if is_wall else tops[_pillar_variant(cell)]
			var h := WALL_HEIGHT if is_wall else PILLAR_HEIGHT
			_quad_top(_tool(surfaces, top), Vector3(c, 0, r), 1.0, 1.0, h)
			# The front shows only where the tile in front is lower (the near
			# wall's front is the arena's bottom edge).
			if r + 1 >= state.rows or not state.is_solid(Vector2i(c, r + 1)):
				_quad_front(_tool(surfaces, brick if is_wall else pillar_brick), Vector3(c, 0, r), 1.0, 1.0, h)
	var mesh := ArrayMesh.new()
	for mat: Material in surfaces:
		var st: SurfaceTool = surfaces[mat]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	_blocks = MeshInstance3D.new()
	_blocks.name = "Blocks"
	_blocks.mesh = mesh
	_blocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blocks)


# --- Building ------------------------------------------------------------------


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var a := asin(DEPTH_RATIO)
	camera.basis = Basis(Vector3.RIGHT, -a)
	camera.near = 0.5
	camera.far = 80.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MeledakLook.BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	camera.environment = env
	camera.current = true
	add_child(camera)


## The whole arena on screen as in the prototype: 54 px a tile across on a
## 16:9 frame; wider screens add room at the sides, taller ones above and below.
func _fit_camera() -> void:
	var view := get_viewport().get_visible_rect().size
	var a := asin(DEPTH_RATIO)
	var design_aspect := DESIGN.x / DESIGN.y
	if view.x / maxf(1.0, view.y) >= design_aspect:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.size = DESIGN.y / PX_PER_TILE
	else:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.size = DESIGN.x / PX_PER_TILE
	# The near floor edge at ARENA_BOTTOM_PX, with the frame's middle 360 px.
	var bottom := -(ARENA_BOTTOM_PX - DESIGN.y * 0.5) / PX_PER_TILE
	var target := Vector3(state.cols * 0.5, 0.0, state.rows + bottom / sin(a))
	camera.position = target + camera.basis.z * 30.0


func _build_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# From the upper left, as the prototype's highlights fall.
	sun.basis = Basis.looking_at(Vector3(0.55, -1.0, -0.35).normalized(), Vector3.UP)
	sun.light_energy = 0.75
	sun.shadow_enabled = false
	add_child(sun)


func _build_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(state.cols, state.rows)
	var mat := MeledakLook.flat_material(MeledakLook.floor_texture(state.cols, state.rows, state.is_solid, state.rng.seed))
	# Nothing is ever under the floor; not writing depth lets effects drawn
	# "behind" a tile (pushed away from the camera) still show over it.
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -10
	plane.material = mat
	var floor := MeshInstance3D.new()
	floor.name = "Floor"
	floor.mesh = plane
	floor.position = Vector3(state.cols * 0.5, 0.0, state.rows * 0.5)
	floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor)


func _add_crate(cell: Vector2i) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _crate_mesh
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = cell_point(cell)
	var shadow := MeshInstance3D.new()
	shadow.name = "Shadow"
	shadow.mesh = _crate_shadow
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(shadow)
	add_child(n)
	_crates[cell] = n


## A box of footprint [param w] x [param d] and height [param h], centred
## on its origin on the floor: only the top and the front show from here.
func _block_mesh(w: float, d: float, h: float, top: Material, front: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var corner := Vector3(-w * 0.5, 0.0, -d * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad_top(st, corner, w, d, h)
	st.commit(mesh)
	mesh.surface_set_material(0, top)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad_front(st, corner, w, d, h)
	st.commit(mesh)
	mesh.surface_set_material(1, front)
	return mesh


## The prototype's crate shadow: a band down the right side and one under the front.
func _crate_shadow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.004
	_flat_rect(st, Rect2(0.5 - 0.074, -0.395, 0.148, 0.84), y)
	_flat_rect(st, Rect2(-0.426, 0.5 - 0.105, 0.852, 0.158), y)
	var mat := MeledakLook.color_material(Color(MeledakLook.INK, 0.16))
	mat.render_priority = -8
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


func _tool(surfaces: Dictionary, mat: Material) -> SurfaceTool:
	if not surfaces.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[mat] = st
	return surfaces[mat]


## The top face of a box from [param at] (its far-left floor corner).
static func _quad_top(st: SurfaceTool, at: Vector3, w: float, d: float, h: float) -> void:
	_quad(st, at + Vector3(0, h, 0), at + Vector3(w, h, 0), at + Vector3(w, h, d), at + Vector3(0, h, d), Vector3.UP)


## The face towards the camera (+Z) of a box from [param at].
static func _quad_front(st: SurfaceTool, at: Vector3, w: float, d: float, h: float) -> void:
	_quad(st, at + Vector3(0, h, d), at + Vector3(w, h, d), at + Vector3(w, 0, d), at + Vector3(0, 0, d), Vector3.BACK)


## A flat rectangle on the floor at height [param y] ([param r] in x/z).
static func _flat_rect(st: SurfaceTool, r: Rect2, y: float) -> void:
	_quad(st, Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
			Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP)


## A quad a-b-c-d (texture top-left, top-right, bottom-right, bottom-left).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	var uv: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var p: Array[Vector3] = [a, b, c, d]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_color(Color.WHITE)
		st.set_uv(uv[i])
		st.add_vertex(p[i])
