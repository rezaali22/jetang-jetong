## Builds P1's Koboi from the rigged GLB ([member MeledakConfig.koboi_model]):
## scaled up ([member MeledakConfig.koboi_scale]), posed and run by a
## [MeledakRunModifier], with an AnimationPlayer holding empty "idle",
## "run" and "hit" clips ready for real ones. Returns null when the model is
## missing, so the chibi stays.
##
## Example:
##   var body := MeledakKoboi.build(config, actor)
##   if body:
##       actor.use_body(body, MeledakKoboi.head_height(body, config))
class_name MeledakKoboi
extends RefCounted

const CLIPS: Array[StringName] = [&"idle", &"run", &"hit"]
## Head middle above the Head bone's root, in model units.
const HEAD_ABOVE_BONE := 0.12


## The posed model for [param actor], or null.
static func build(config: MeledakConfig, actor: MeledakActor) -> Node3D:
	if config.koboi_model == null:
		return null
	var model := config.koboi_model.instantiate() as Node3D
	if model == null:
		return null
	model.scale = Vector3.ONE * config.koboi_scale
	var sk := find_skeleton(model)
	if sk:
		var mod := MeledakRunModifier.new()
		mod.name = "RunModifier"
		mod.actor = actor
		sk.add_child(mod)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for clip in CLIPS:
		var a := Animation.new()
		a.length = 1.0
		a.loop_mode = Animation.LOOP_LINEAR if clip != &"hit" else Animation.LOOP_NONE
		lib.add_animation(clip, a)
	player.add_animation_library(&"", lib)
	model.add_child(player)
	for m in meshes(model):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model


## How high the head's middle is over the feet once scaled.
static func head_height(model: Node3D, config: MeledakConfig) -> float:
	var sk := find_skeleton(model)
	if sk == null:
		return MeledakActor.HEAD_Y * config.koboi_scale
	var i := sk.find_bone("Head")
	if i < 0:
		return MeledakActor.HEAD_Y * config.koboi_scale
	return (sk.get_bone_global_rest(i).origin.y + HEAD_ABOVE_BONE) * config.koboi_scale


static func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := find_skeleton(c)
		if s:
			return s
	return null


static func meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(meshes(c))
	return out
