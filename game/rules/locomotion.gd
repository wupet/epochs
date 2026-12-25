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
## The same for the two clips mixed, measured the same way through the real animation tree, at run
## weights 0, 0.1, 0.2 ... 1 (the median over both feet). A straight line between the two clips'
## strides is up to 12% short in the middle, which would make the feet slide. They hold for the
## walk's start_offset of 0.2 in locomotion_tree.tres, which lines its footfalls up with the run's.
const MIXED_STRIDES: Array[float] = [WALK_STRIDE, 1.83, 2.39, 2.95, 3.54, 4.02, 4.42, 4.76, 5.07, 5.43, RUN_STRIDE]

## Where in the cycle (0 to 1) the run has the left foot down in front and the right foot coming
## through. That is how the idle stands, so a start from there needs no shuffle.
const START_PHASE: float = 0.065
## The parts of the run's cycle with a foot on the ground: the left foot from GROUND_FROM to
## GROUND_TO, and the right foot half a cycle later. In the rest, 70% of it, both are in the air.
const GROUND_FROM: float = 0.03
const GROUND_TO: float = 0.18
## How high the run lifts the lower of the two feet, in metres.
const RUN_LIFT: float = 0.25


## How much of the pose is moving rather than idle, 0 to 1. Full at the walk clip's own speed.
static func move_weight(speed: float, blend_speed: float) -> float:
	return clampf(speed / _full_walk_speed(blend_speed), 0.0, 1.0)


## How much of the moving pose is the run rather than the walk, 0 to 1. 1 from `blend_speed` up.
static func run_weight(speed: float, blend_speed: float) -> float:
	var walk: float = _full_walk_speed(blend_speed)
	return clampf((speed - walk) / (blend_speed - walk), 0.0, 1.0)


## How many cycles per second to play the blended clips at, so the planted feet move back exactly
## as fast as the ground goes by. `run` is the run weight the pose has now.
static func cycles_per_second(speed: float, blend_speed: float, run: float) -> float:
	var stride: float = stride_at(run)
	# Below full walking speed the walk is mixed with the idle, which shortens the step.
	stride *= move_weight(speed, blend_speed)
	if stride < MovementRules.EPSILON:
		return 0.0
	return speed / stride


## How much faster to play the cycle at `phase` (0 to 1), when `run` of the moving pose is the run.
## 1 while a foot is on the ground, `speedup` in the middle of the run's time in the air.
static func air_rate(phase: float, run: float, speedup: float) -> float:
	var step: float = fposmod(phase - GROUND_FROM, 0.5)
	var ground: float = GROUND_TO - GROUND_FROM
	if step <= ground:
		return 1.0
	# Ease in and out over a tenth of the time in the air, so the pose doesn't jerk.
	var air: float = (step - ground) / (0.5 - ground)
	var eased: float = smoothstep(0.0, 0.1, air) * smoothstep(1.0, 0.9, air)
	return lerpf(1.0, maxf(speedup, 1.0), eased * clampf(run, 0.0, 1.0))


## How high the lower foot should be, in metres, when the clip has it at `height` and `bounce` (0 to
## 1) of the clip's bounce is kept. Low heights go to the floor, so the foot lands earlier and
## leaves later, and the rest shrinks in proportion. At 1 it is the clip's own height.
static func flattened_height(height: float, bounce: float) -> float:
	var kept: float = clampf(bounce, 0.0, 1.0)
	var held: float = (1.0 - kept) * RUN_LIFT * 0.5
	if height <= held:
		return minf(height, 0.0) if kept < 1.0 else height
	return (height - held) * kept * RUN_LIFT / (RUN_LIFT - held)


## Metres of ground one cycle covers when the walk and run are mixed by `run` (0 to 1).
static func stride_at(run: float) -> float:
	var at: float = clampf(run, 0.0, 1.0) * (MIXED_STRIDES.size() - 1)
	var below: int = mini(int(at), MIXED_STRIDES.size() - 2)
	return lerpf(MIXED_STRIDES[below], MIXED_STRIDES[below + 1], at - below)


## The playback rate for the run clip alone, which is what a sidestep plays.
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


## How far to turn the legs now, in radians. `legs` is what step_legs gave at the start of the
## step and `amount` (0 to 1) how much of it to use. The facing may have turned toward the step
## since then, so the legs stop at the line of the step instead of pointing past it.
static func leg_turn(legs: Vector2, step_direction: Vector3, facing_yaw: float, amount: float) -> float:
	var turn: float = legs.x * amount
	var along: Vector3 = step_direction * legs.y  # backwards legs point away from the step
	var remaining: float = angle_difference(facing_yaw, atan2(-along.x, -along.z))
	if turn * remaining <= 0.0:
		return 0.0
	return signf(turn) * minf(absf(turn), absf(remaining))


## The walking velocity a sidestep hands over when it ends. Only the part of the step that goes
## the way the player is holding carries on, and never faster than `top_speed`. So holding the
## step direction runs straight on, and holding nothing (or the other way) starts from rest.
static func step_exit_velocity(step_direction: Vector3, held: Vector3, top_speed: float) -> Vector3:
	return held * (maxf(step_direction.dot(held), 0.0) * top_speed)


## The speed at which the walk has fully replaced the idle. It is the walk clip's own speed, or
## half the blend speed if that is tuned very low, so the walk always comes before the run.
static func _full_walk_speed(blend_speed: float) -> float:
	return minf(WALK_CLIP_SPEED, maxf(blend_speed, 0.01) * 0.5)
