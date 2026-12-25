class_name MovementRules
extends RefCounted
## Movement maths with no nodes: speed, camera-relative direction, acceleration and turning.
##
## Facing convention (Godot): yaw is a rotation in radians about +Y. Yaw 0 faces -Z, a positive
## yaw turns left (counter-clockwise seen from above): +90 deg faces -X, 180 deg faces +Z,
## -90 deg faces +X. A facing vector for a yaw is (-sin yaw, 0, -cos yaw).

const EPSILON: float = 0.0001


## The speed the player moves at: base speed times the speed modifier. Always use this; never a
## fixed number. A modifier of 0 or below means standing still.
static func effective_speed(base: float, modifier: float) -> float:
	return maxf(base * modifier, 0.0)


## Turns movement input into a world direction relative to the camera's yaw.
## `input` is as Input.get_vector gives it: x right, y back (so W is (0, -1)).
## Returns a unit vector on the ground plane, or Vector3.ZERO for no input.
static func camera_relative_direction(input: Vector2, camera_yaw: float) -> Vector3:
	if input.length() < EPSILON:
		return Vector3.ZERO
	var s: float = sin(camera_yaw)
	var c: float = cos(camera_yaw)
	# The camera's right is (cos yaw, 0, -sin yaw) and its back is (sin yaw, 0, cos yaw).
	var world: Vector3 = Vector3(c * input.x + s * input.y, 0.0, -s * input.x + c * input.y)
	return world.normalized()


## The horizontal velocity for the next tick. `current` and the result are horizontal only (y is
## ignored and returned as 0). The target is `direction` (unit or zero) times the effective speed.
## Acceleration and deceleration are scaled by `modifier`, so reaching full speed (or stopping)
## takes the same time at any modifier. Slowing down (no input, or a lower target speed) uses
## the deceleration; everything else uses the acceleration. Never overshoots the target.
static func next_velocity(current: Vector3, direction: Vector3, tuning: FeelTuning, modifier: float, delta: float) -> Vector3:
	var flat: Vector3 = Vector3(current.x, 0.0, current.z)
	var speed: float = effective_speed(tuning.move_speed, modifier)
	var target: Vector3 = Vector3(direction.x, 0.0, direction.z) * speed
	var slowing: bool = target.length() < flat.length() - EPSILON
	var rate: float = tuning.deceleration if slowing else tuning.acceleration
	return flat.move_toward(target, rate * maxf(modifier, 0.0) * delta)


## Turns `current_yaw` toward the facing for `direction` at up to `turn_speed_deg` degrees per
## second, the short way round, without overshooting. A direction with no horizontal part keeps
## the current yaw. The result is not wrapped: it is current_yaw plus the turn made.
static func turn_toward(current_yaw: float, direction: Vector3, turn_speed_deg: float, delta: float) -> float:
	if Vector2(direction.x, direction.z).length() < EPSILON:
		return current_yaw
	var target_yaw: float = atan2(-direction.x, -direction.z)
	var diff: float = angle_difference(current_yaw, target_yaw)
	var max_turn: float = deg_to_rad(turn_speed_deg) * delta
	if absf(diff) <= max_turn:
		return current_yaw + diff
	return current_yaw + signf(diff) * max_turn
