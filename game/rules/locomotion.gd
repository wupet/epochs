class_name Locomotion
extends RefCounted
## How the character's pose follows its movement, with no nodes: which clips to blend, how fast to
## play them so the feet don't slide, the lean, and which way the legs go in a sidestep.

# What the clips themselves do (Quaternius UAL1 v3.0, on the F.1 body). These describe the clips;
# they are not feel numbers. Measured from the ball-of-foot bones while planted (within 2 cm of
# their lowest point): how fast the planted foot moves back under the body. That is the ground
# speed at which the foot stands still. (The author's root-motion version moves at 0.975 and
# 5.36 m/s; the run's planted feet would slide at that speed.)
const WALK_CLIP: StringName = &"Walk"
const WALK_CLIP_SPEED: float = 1.03   # m/s
const WALK_CLIP_LENGTH: float = 1.3333  # seconds for one cycle (two steps)
const RUN_CLIP: StringName = &"Jog_Fwd"
const RUN_CLIP_SPEED: float = 6.24    # m/s
const RUN_CLIP_LENGTH: float = 0.9333  # seconds for one cycle (two steps)
const IDLE_CLIP: StringName = &"Idle"

## Metres of ground one cycle of each clip covers.
const WALK_STRIDE: float = WALK_CLIP_SPEED * WALK_CLIP_LENGTH
const RUN_STRIDE: float = RUN_CLIP_SPEED * RUN_CLIP_LENGTH


## How much of the pose is moving rather than idle, 0 to 1. Full at the walk clip's own speed.
static func move_weight(speed: float, blend_speed: float) -> float:
	return clampf(speed / _full_walk_speed(blend_speed), 0.0, 1.0)


## How much of the moving pose is the run rather than the walk, 0 to 1. 1 from `blend_speed` up.
static func run_weight(speed: float, blend_speed: float) -> float:
	var walk: float = _full_walk_speed(blend_speed)
	return clampf((speed - walk) / (blend_speed - walk), 0.0, 1.0)


## How many cycles per second to play the blended clips at, so the planted feet move back exactly
## as fast as the ground goes by.
static func cycles_per_second(speed: float, blend_speed: float) -> float:
	var stride: float = lerpf(WALK_STRIDE, RUN_STRIDE, run_weight(speed, blend_speed))
	# Below full walking speed the walk is mixed with the idle, which shortens the step.
	stride *= move_weight(speed, blend_speed)
	if stride < MovementRules.EPSILON:
		return 0.0
	return speed / stride


## The same for the run clip alone, which is what a sidestep plays.
static func run_cycles_per_second(speed: float) -> float:
	return speed / RUN_STRIDE


## The rotation that tips an upright character toward `lean` (a world-space horizontal vector of
## length 0 to 1) by `max_deg` times its length. Multiply it onto the left of the facing.
static func lean_basis(lean: Vector3, max_deg: float) -> Basis:
	var flat: Vector3 = Vector3(lean.x, 0.0, lean.z)
	if flat.length() < MovementRules.EPSILON:
		return Basis.IDENTITY
	return Basis(Vector3.UP.cross(flat.normalized()), deg_to_rad(max_deg * flat.length()))


## How the legs run in a sidestep. x: how far to turn them from the facing, in radians (positive
## is left, never more than about 90 degrees). y: 1 to play the run forwards, -1 to play it
## backwards (for a step behind the character).
static func step_legs(step_direction: Vector3, facing_yaw: float) -> Vector2:
	var step_yaw: float = atan2(-step_direction.x, -step_direction.z)
	var angle: float = angle_difference(facing_yaw, step_yaw)
	if absf(angle) <= PI * 0.5 + 0.01:
		return Vector2(angle, 1.0)
	return Vector2(angle - signf(angle) * PI, -1.0)


## The walking velocity a sidestep hands over when it ends. Only the part of the step that goes
## the way the player is holding carries on, and never faster than `top_speed`. So holding the
## step direction runs straight on, and holding nothing (or the other way) starts from rest.
static func step_exit_velocity(step_direction: Vector3, held: Vector3, top_speed: float) -> Vector3:
	return held * (maxf(step_direction.dot(held), 0.0) * top_speed)


## The speed at which the walk has fully replaced the idle. It is the walk clip's own speed, or
## half the blend speed if that is tuned very low, so the walk always comes before the run.
static func _full_walk_speed(blend_speed: float) -> float:
	return minf(WALK_CLIP_SPEED, maxf(blend_speed, 0.01) * 0.5)
