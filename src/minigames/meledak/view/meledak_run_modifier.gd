## Poses Koboi's Mixamo-named rig, which comes in a T-pose with no
## animations: the arms are lowered to the sides, and while
## [member actor] is moving the legs swing, the knees bend, the arms swing
## opposite and the body leans in; standing, it breathes a little.
## A stand-in until the model has real clips (see the AnimationPlayer
## [method MeledakKoboi.build] adds); set [member active] false then.
##
## Each turn is about an axis of the model (X: forward and back swing, Z:
## out to the side), converted into each bone's own frame from its rest
## pose, so it works whatever the bones' local axes are.
##
## Example:
##   var mod := MeledakRunModifier.new()
##   mod.actor = actor
##   skeleton.add_child(mod)
class_name MeledakRunModifier
extends SkeletonModifier3D

## How far the arms come down from the T-pose (radians).
const ARM_DOWN := deg_to_rad(68.0)
const LEG_SWING := deg_to_rad(34.0)
const KNEE_BEND := deg_to_rad(55.0)
const ARM_SWING := deg_to_rad(30.0)
const ELBOW_BEND := deg_to_rad(28.0)
const LEAN := deg_to_rad(8.0)
const BREATH := deg_to_rad(1.5)

## The actor whose run phase and motion drive the pose.
var actor: MeledakActor

## Bone index by name, and its rest rotation and model-space rest basis.
var _bones := {}
var _rest := {}
var _global := {}
var _clock := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or actor == null:
		return
	if _bones.is_empty():
		_cache(sk)
	_clock += delta
	var moving := actor.moving and actor.alive
	var ph := actor.run_phase
	var s := sin(ph) if moving else 0.0
	var arm_swing := s * ARM_SWING
	var breath := 0.0 if moving else sin(_clock * 2.2) * BREATH
	# Arms down to the sides, swinging opposite the legs.
	_turn(sk, "LeftArm", [[Vector3.BACK, -ARM_DOWN], [Vector3.RIGHT, arm_swing]])
	_turn(sk, "RightArm", [[Vector3.BACK, ARM_DOWN], [Vector3.RIGHT, -arm_swing]])
	var elbow := ELBOW_BEND if moving else ELBOW_BEND * 0.3
	_turn(sk, "LeftForeArm", [[Vector3.RIGHT, -elbow]])
	_turn(sk, "RightForeArm", [[Vector3.RIGHT, -elbow]])
	# Legs: forward is towards +Z, a negative turn about X.
	_turn(sk, "LeftUpLeg", [[Vector3.RIGHT, -s * LEG_SWING]])
	_turn(sk, "RightUpLeg", [[Vector3.RIGHT, s * LEG_SWING]])
	_turn(sk, "LeftLeg", [[Vector3.RIGHT, maxf(0.0, -s) * KNEE_BEND if moving else 0.0]])
	_turn(sk, "RightLeg", [[Vector3.RIGHT, maxf(0.0, s) * KNEE_BEND if moving else 0.0]])
	_turn(sk, "Spine", [[Vector3.RIGHT, (LEAN if moving else 0.0) + breath]])


func _cache(sk: Skeleton3D) -> void:
	for n: String in ["LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg",
			"LeftLeg", "RightLeg", "Spine"]:
		var i := sk.find_bone(n)
		if i < 0:
			continue
		_bones[n] = i
		_rest[n] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
		_global[n] = sk.get_bone_global_rest(i).basis.orthonormalized()


## Rest rotation, then each [axis (model space), angle] in order.
func _turn(sk: Skeleton3D, bone: String, turns: Array) -> void:
	if not _bones.has(bone):
		return
	var g: Basis = _global[bone]
	var q: Quaternion = _rest[bone]
	var local := Quaternion.IDENTITY
	for t: Array in turns:
		var angle: float = t[1]
		if absf(angle) < 0.0001:
			continue
		var axis: Vector3 = (g.inverse() * (t[0] as Vector3)).normalized()
		local = Quaternion(axis, angle) * local
	sk.set_bone_pose_rotation(_bones[bone], q * local)
