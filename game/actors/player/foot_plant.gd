class_name FootPlant
extends SkeletonModifier3D
## Puts the character's feet on the floor. After the animation each frame it lifts any foot that
## would be below the floor, and holds a foot that is on the ground in place (FootLock), by bending
## the leg (LegIk). If a held foot is too far away for the leg, the hips come down a little, and if
## that isn't enough the foot steps. Each foot has its own ground (FootGround), so the two can stand
## on different steps. It also takes most of the bounce out of the run.

## The physics layer of the world.
const GROUND_LAYER: int = 1
## How many places on a swinging foot's way are looked at for a step.
const LOOKS_AHEAD: int = 3
## A foot on the ground will leave it soon once it is no further in front of the body than this, in
## metres. A step this far in front of the foot is in its way then.
const LEAVING: float = 0.15
const STEP_CLOSE: float = 0.15
## How far in front of the toes a step already counts as under them, in metres.
const TOE_ROOM: float = 0.02
## How the skeleton names the two sides.
const SIDES: Array[String] = ["l", "r"]
## The back of the heel, in metres behind the ankle. It describes the body model.
const HEEL_BACK: float = 0.05
## How far the sole reaches below the body model's own floor level, in metres.
const SOLE_DEPTH: float = 0.0095

## Whether the player stands on something. The ground of a landing is taken at once: easing to it from
## where the feet were a moment ago, in the air, would keep them up while the body is already down.
var grounded: bool = false:
	set(value):
		if value and not grounded:
			for ground: FootGround in _grounds:
				ground.reset()
		grounded = value
## How much of the pose is moving rather than standing, 0 to 1.
var moving: float = 0.0
## Whether the player stands still.
var still: bool = true
## How fast the player moves over the ground, and which way.
var velocity: Vector3 = Vector3.ZERO
## The node whose origin is at the player's feet, as drawn. Its parent is the body itself, which goes
## up a step at once.
var body: Node3D = null

var _tuning: FeelTuning = FeelTuning.load_shared()
var _locks: Array[FootLock] = []
var _grounds: Array[FootGround] = []
var _on_floor: float = 0.0  # eases to 0 in the air, so a foot that was lifted out of the floor doesn't drop
var _flatten: float = 0.0  # how much of the bounce is being taken out: 0 none, 1 all that is tuned
var _standing: float = 1.0  # how far the hips may come down to a foot on lower ground: only when standing
var _drop: float = 0.0  # how far the hips have come down for the feet, eased
var _pelvis: int = -1
var _legs: Array[Array] = []  # per side: the thigh, calf, foot and ball bones
var _soles: Array[Array] = []  # per side: heel (from the foot bone), ball and toe (from the ball bone)


func _ready() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	_pelvis = skeleton.find_bone(&"pelvis")
	for side: String in SIDES:
		_locks.append(FootLock.new(_tuning))
		_grounds.append(FootGround.new(_tuning))
		var bones: Array[int] = []
		for bone: String in ["thigh_", "calf_", "foot_", "ball_"]:
			bones.append(skeleton.find_bone(bone + side))
		_legs.append(bones)
		# In the rest pose the body stands on the floor, so the sole is straight below the bones.
		var depth: Vector3 = Vector3.DOWN * SOLE_DEPTH
		var foot: Transform3D = skeleton.get_bone_global_rest(bones[2])
		var ball: Transform3D = skeleton.get_bone_global_rest(bones[3])
		var toe: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone("ball_leaf_" + side)).origin
		var under: Vector3 = Vector3(1.0, 0.0, 1.0)
		_soles.append([foot.affine_inverse() * (foot.origin * under + Vector3.FORWARD * HEEL_BACK + depth),
				ball.affine_inverse() * (ball.origin * under + depth), ball.affine_inverse() * (toe * under + depth)])


## Forgets where the feet were, for a player who has been moved.
func reset() -> void:
	_flatten = 0.0
	_standing = 1.0
	_drop = 0.0
	for i: int in range(SIDES.size()):
		_locks[i].reset()
		_grounds[i].reset()


## Whether foot 0 or 1 is on the ground and held there.
func is_planted(foot: int) -> bool:
	return _locks[foot].state == FootLock.State.PLANTED


## Whether foot 0 or 1 is in front of the body, the way it moves.
func is_in_front(foot: int) -> bool:
	var ball: Vector3 = get_skeleton().get_bone_global_pose(_legs[foot][3] as int).origin
	return velocity.dot(get_skeleton().get_global_transform_interpolated() * ball - body.get_global_transform_interpolated().origin) > 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var to_world: Transform3D = skeleton.get_global_transform_interpolated()
	var to_skeleton: Basis = to_world.basis.inverse()
	var floor_point: Vector3 = body.get_global_transform_interpolated().origin
	var lag: float = (body.get_parent() as Node3D).get_global_transform_interpolated().origin.y - floor_point.y
	var soles: Array[PackedVector3Array] = []  # per foot: heel, ball and toe, in the world
	var heights: Array[float] = []  # each foot's height above a floor level with the player's own
	for i: int in range(SIDES.size()):
		var foot: Transform3D = to_world * skeleton.get_bone_global_pose(_legs[i][2] as int)
		var ball: Transform3D = to_world * skeleton.get_bone_global_pose(_legs[i][3] as int)
		var sole: PackedVector3Array = [foot * (_soles[i][0] as Vector3), ball * (_soles[i][1] as Vector3), ball * (_soles[i][2] as Vector3)]
		soles.append(sole)
		heights.append(minf(minf(sole[0].y, sole[1].y), sole[2].y) - floor_point.y)

	# Take the bounce out of the run: the whole body comes down while both feet are up, and the hips
	# stay up while a foot carries it.
	var ease_step: float = delta / maxf(_tuning.foot_step_time, 0.001)
	_flatten = move_toward(_flatten, moving if grounded else 0.0, ease_step)
	_on_floor = move_toward(_on_floor, 1.0 if grounded else 0.0, ease_step)
	_standing = move_toward(_standing, 1.0 - moving, ease_step)
	var bounce: float = lerpf(1.0, _tuning.run_bounce, _flatten)
	var lower: float = minf(heights[0], heights[1])
	var sink: float = lower - Locomotion.flattened_height(lower, bounce)
	var hips: Transform3D = skeleton.get_bone_global_pose(_pelvis)
	var rise: float = (1.0 - bounce) * maxf(_tuning.run_hip_height - ((to_world * hips.origin).y - floor_point.y), 0.0)
	hips.origin += to_skeleton * Vector3.UP * (rise - sink)

	var ankles: Array[Transform3D] = []  # where each foot bone should end up, in the skeleton's space
	var moved: bool = rise > 0.0005 or sink > 0.0005
	var drop: float = 0.0
	var most: float = 0.0
	for i: int in range(SIDES.size()):
		var may_step: bool = _locks[1 - i].state != FootLock.State.STEPPING
		var move: Vector3 = _locks[i].update(soles[i][1], heights[i] - sink, grounded and _grounds[i].found, still, may_step, delta)
		var ball: Vector3 = soles[i][1] + move
		# A foot in the air starts to rise before it gets to a step, or it would go through its side.
		# One that is still down rises on the spot, once the body is nearly over it and a step is right in front.
		var ahead: Vector3 = velocity * _tuning.foot_step_time
		if _locks[i].state == FootLock.State.PLANTED:
			ahead = ahead.limit_length(STEP_CLOSE if (ball - floor_point).dot(velocity.normalized()) < LEAVING else 0.0)
		var under: PackedFloat32Array = _look_down(_grounds[i], soles[i], move, ahead, floor_point, lag, delta)
		# The clip's floor is level with the player. Move the foot by as much as its own ground is
		# higher or lower, and then lift any part of the sole that would be in that ground.
		var ground: float = _grounds[i].height_at(ball) - floor_point.y
		var buried: float = 0.0
		for k: int in range(3):
			var at: Vector3 = soles[i][k] + Vector3(move.x, 0.0, move.z)
			buried = maxf(buried, maxf(_grounds[i].height_at(at), under[k]) - (at.y + ground - sink))
		move.y += ground - sink + buried * _on_floor
		moved = moved or move.length() > 0.0005

		var bones: Array = _legs[i]
		var thigh: Vector3 = skeleton.get_bone_global_pose(bones[0] as int).origin
		var knee: Vector3 = skeleton.get_bone_global_pose(bones[1] as int).origin
		var ankle: Transform3D = skeleton.get_bone_global_pose(bones[2] as int)
		var length: float = thigh.distance_to(knee) + knee.distance_to(ankle.origin)
		ankle.origin += to_skeleton * move
		ankles.append(ankle)
		var needed: float = LegIk.drop_to_reach(thigh + to_skeleton * Vector3.UP * (rise - sink), ankle.origin, length)
		var lower_by: float = _tuning.foot_hip_drop + maxf(-ground, 0.0) * _standing
		var allowed: float = rise + lower_by
		most = maxf(most, lower_by)
		if needed > allowed:
			_locks[i].step(move)
		drop = maxf(drop, minf(needed, allowed))
	# Down no faster than the most the hips may drop in a third of foot_step_time, and gently up.
	if drop > _drop:
		_drop = move_toward(_drop, drop, most * 3.0 * ease_step)
	else:
		_drop = lerpf(drop, _drop, exp(-3.0 * ease_step))
	if not moved and _drop < 0.0005:
		return
	hips.origin.y -= _drop
	skeleton.set_bone_global_pose(_pelvis, hips)
	for i: int in range(SIDES.size()):
		_put_foot(skeleton, _legs[i], ankles[i])


## Finds the ground for a foot whose sole (heel, ball, toe) is at `sole` moved by `move`: what is
## under the ball, or the top of the highest step that is under another part of it or that it gets to
## within `ahead`. Returns the height right under each part, -INF for nothing.
func _look_down(ground: FootGround, sole: PackedVector3Array, move: Vector3, ahead: Vector3, floor_point: Vector3, lag: float,
		delta: float) -> PackedFloat32Array:
	var under: PackedFloat32Array = [-INF, -INF, -INF]
	var hit: Vector3 = Vector3.INF
	var normal: Vector3 = Vector3.UP
	if grounded:
		var found: Dictionary = _ray_down(sole[1] + move, floor_point.y, lag)
		if not found.is_empty():
			hit = found["position"] as Vector3
			normal = found["normal"] as Vector3
			under[1] = hit.y
			var others: PackedVector3Array = [sole[0] + move, sole[2] + move + velocity.normalized() * TOE_ROOM]
			if ahead.length() > 0.01:
				for part: int in range(1, LOOKS_AHEAD + 1):
					others.append(sole[2] + move + ahead * part / LOOKS_AHEAD)
			for k: int in range(others.size()):
				var next: Dictionary = _ray_down(others[k], floor_point.y, lag)
				if next.is_empty():
					continue
				var top: Vector3 = next["position"] as Vector3
				if k < 2:
					under[k * 2] = top.y
				if FootGround.is_step_up(hit, normal, top, next["normal"] as Vector3):
					hit.y = top.y
	ground.look(sole[1] + move, floor_point, hit, normal, grounded, delta, lag)
	return under


## What a ray straight down at `at` hits, as far above and below the player as the feet reach.
## `level` is where the player is drawn and `lag` how far below the body that is.
func _ray_down(at: Vector3, level: float, lag: float) -> Dictionary:
	return body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(at.x, level + maxf(lag, 0.0) + _tuning.foot_ground_reach, at.z),
			Vector3(at.x, level + minf(lag, 0.0) - _tuning.foot_ground_reach, at.z), GROUND_LAYER))


## Puts a foot at `target` (in the skeleton's space) by bending its leg.
func _put_foot(skeleton: Skeleton3D, bones: Array, target: Transform3D) -> void:
	var thigh: Transform3D = skeleton.get_bone_global_pose(bones[0] as int)
	var calf: Transform3D = skeleton.get_bone_global_pose(bones[1] as int)
	var foot: Transform3D = skeleton.get_bone_global_pose(bones[2] as int)
	var leg: Array[Vector3] = LegIk.reach(thigh.origin, calf.origin, foot.origin, target.origin)
	thigh.basis = _turned(calf.origin - thigh.origin, leg[0] - thigh.origin) * thigh.basis
	calf.basis = _turned(foot.origin - calf.origin, leg[1] - leg[0]) * calf.basis
	calf.origin = leg[0]
	foot = Transform3D(target.basis, leg[1])
	skeleton.set_bone_global_pose(bones[0] as int, thigh)
	skeleton.set_bone_global_pose(bones[1] as int, calf)
	skeleton.set_bone_global_pose(bones[2] as int, foot)


func _turned(from: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(from.normalized(), to.normalized()))
