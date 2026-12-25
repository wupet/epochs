class_name FootPlant
extends SkeletonModifier3D
## Puts the character's feet on the floor. After the animation each frame it lifts any foot that
## would be below the floor, and holds a foot that is on the ground in place (FootLock), by bending
## the leg (LegIk). If a held foot is too far away for the leg, the hips come down a little, and if
## that isn't enough the foot steps. It also takes most of the bounce out of the run.

## How the skeleton names the two sides.
const SIDES: Array[String] = ["l", "r"]
## The back of the heel, in metres behind the ankle. It describes the body model.
const HEEL_BACK: float = 0.05
## How far the sole reaches below the body model's own floor level, in metres.
const SOLE_DEPTH: float = 0.0095

## Whether the player stands on something.
var grounded: bool = false
## How much of the pose is moving rather than standing, 0 to 1.
var moving: float = 0.0
## Whether the player stands still.
var still: bool = true
## The floor's normal under the player.
var floor_normal: Vector3 = Vector3.UP
## The node whose origin is at the player's feet.
var body: Node3D = null

var _tuning: FeelTuning = FeelTuning.load_shared()
var _locks: Array[FootLock] = []
var _flatten: float = 0.0  # how much of the bounce is being taken out: 0 none, 1 all that is tuned
var _pelvis: int = -1
var _legs: Array[Array] = []  # per side: the thigh, calf, foot and ball bones
var _soles: Array[Array] = []  # per side: heel (from the foot bone), ball and toe (from the ball bone)


func _ready() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	_pelvis = skeleton.find_bone(&"pelvis")
	for side: String in SIDES:
		_locks.append(FootLock.new(_tuning))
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
	for foot: FootLock in _locks:
		foot.reset()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var to_world: Transform3D = skeleton.get_global_transform_interpolated()
	var to_skeleton: Basis = to_world.basis.inverse()
	var floor_point: Vector3 = body.get_global_transform_interpolated().origin
	var balls: Array[Vector3] = []  # the sole under each ball of the foot, in the world
	var heights: Array[float] = []  # each foot's height above the floor
	for i: int in range(SIDES.size()):
		var foot: Transform3D = to_world * skeleton.get_bone_global_pose(_legs[i][2] as int)
		var ball: Transform3D = to_world * skeleton.get_bone_global_pose(_legs[i][3] as int)
		balls.append(ball * (_soles[i][1] as Vector3))
		var height: float = INF
		for point: Vector3 in [foot * (_soles[i][0] as Vector3), balls[i], ball * (_soles[i][2] as Vector3)]:
			height = minf(height, (point - floor_point).dot(floor_normal))
		heights.append(height)

	# Take the bounce out of the run: the whole body comes down while both feet are up, and the hips
	# stay up while a foot carries it.
	_flatten = move_toward(_flatten, moving if grounded else 0.0, delta / maxf(_tuning.foot_step_time, 0.001))
	var bounce: float = lerpf(1.0, _tuning.run_bounce, _flatten)
	var lower: float = minf(heights[0], heights[1])
	var sink: float = lower - Locomotion.flattened_height(lower, bounce)
	var hips: Transform3D = skeleton.get_bone_global_pose(_pelvis)
	var hip_height: float = (to_world * hips.origin - floor_point).dot(floor_normal)
	var rise: float = (1.0 - bounce) * maxf(_tuning.run_hip_height - hip_height, 0.0)
	hips.origin += to_skeleton * Vector3.UP * (rise - sink)

	var ankles: Array[Transform3D] = []  # where each foot bone should end up, in the skeleton's space
	var moved: bool = rise > 0.0005 or sink > 0.0005
	var drop: float = 0.0
	for i: int in range(SIDES.size()):
		var bones: Array = _legs[i]
		var height: float = heights[i] - sink
		var may_step: bool = _locks[1 - i].state != FootLock.State.STEPPING
		var move: Vector3 = _locks[i].update(balls[i], height, grounded, still, may_step, delta)
		if grounded:
			# On a slope the held spot goes up and down with the floor.
			move.y += maxf(-height, 0.0) / floor_normal.y
			move.y -= (move.x * floor_normal.x + move.z * floor_normal.z) / floor_normal.y
		moved = moved or move.length() > 0.0005
		var thigh: Vector3 = skeleton.get_bone_global_pose(bones[0] as int).origin
		var knee: Vector3 = skeleton.get_bone_global_pose(bones[1] as int).origin
		var ankle: Transform3D = skeleton.get_bone_global_pose(bones[2] as int)
		var length: float = thigh.distance_to(knee) + knee.distance_to(ankle.origin)
		ankle.origin += to_skeleton * (move + Vector3.DOWN * sink)
		ankles.append(ankle)
		var needed: float = LegIk.drop_to_reach(thigh + to_skeleton * Vector3.UP * (rise - sink), ankle.origin, length)
		if needed > rise + _tuning.foot_hip_drop:
			_locks[i].step(move)
		drop = maxf(drop, minf(needed, rise + _tuning.foot_hip_drop))
	if not moved:
		return
	hips.origin.y -= drop
	skeleton.set_bone_global_pose(_pelvis, hips)
	for i: int in range(SIDES.size()):
		_put_foot(skeleton, _legs[i], ankles[i])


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
