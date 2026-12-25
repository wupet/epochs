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
## Never overshoots the target.
##
## Acceleration and deceleration are scaled so that reaching full speed (or stopping from it)
## takes the same time at any modifier:
##   - Normally the scale is `modifier`: the top speed is base x modifier, so a rate of
##     acceleration x modifier covers it in base / acceleration seconds at any modifier.
##   - If the player is going faster than the top speed for the modifier (the modifier just
##     dropped, to a slow or to 0), the scale is max(modifier, 1, speed / base) instead. A rate
##     scaled by the modifier alone would freeze (modifier 0) or crawl (a strong slow). A rate
##     scaled by the speed alone (speed / base) would fall as the player slows and leave an
##     endless exponential tail, never reaching a stop. The floor of 1 keeps the rate constant
##     once the speed is below `base`, so the braking is linear and ends in finite time. At a
##     speed above `base` (a 1.5x runner) the rate is proportionally higher, matching that
##     runner's normal stop. The only cost is a step in the rate where the speed falls back to
##     the modifier's top speed.
##   - Slowing down (no input, or a target below the current speed) uses the deceleration;
##     everything else uses the acceleration. `turning` (0 to 1, from turn_share) blends either
##     one into the turn acceleration. With `in_air` the air acceleration does all of it.
static func next_velocity(current: Vector3, direction: Vector3, tuning: FeelTuning, modifier: float, delta: float, turning: float = 0.0, in_air: bool = false) -> Vector3:
	var flat: Vector3 = Vector3(current.x, 0.0, current.z)
	var m: float = maxf(modifier, 0.0)
	var top_speed: float = effective_speed(tuning.move_speed, m)
	var target: Vector3 = Vector3(direction.x, 0.0, direction.z) * top_speed
	var speed: float = flat.length()
	var slowing: bool = target.length() < speed - EPSILON
	var rate: float = tuning.deceleration if slowing else tuning.acceleration
	rate = lerpf(rate, tuning.turn_acceleration, clampf(turning, 0.0, 1.0))
	if in_air:
		rate = tuning.air_acceleration
	var scale: float = m
	if speed > top_speed + EPSILON:
		scale = maxf(m, maxf(1.0, speed / maxf(tuning.move_speed, EPSILON)))
	return flat.move_toward(target, rate * scale * delta)


## How much of a turn the player is making, 0 to 1: 0 when `direction` is the way it moves, 0.5 for
## a right angle, 1 for right round. A turn right round passes through a standstill, where there is
## no angle left to see, so the caller hands back the last result as `previous` and the share holds
## until the velocity gets to `direction` at `top_speed`, or nothing is held.
static func turn_share(current: Vector3, direction: Vector3, top_speed: float, previous: float) -> float:
	var held: Vector3 = Vector3(direction.x, 0.0, direction.z)
	var flat: Vector3 = Vector3(current.x, 0.0, current.z)
	if held.length() < EPSILON or flat.is_equal_approx(held * top_speed):
		return 0.0
	if flat.length() < EPSILON:
		return previous
	return maxf(previous, (1.0 - flat.normalized().dot(held.normalized())) * 0.5)


## The normal to use for slope_velocity. A capsule's round bottom tilts the `contact` normal at any
## edge, so it only counts as a slope if it is the normal of the face under the player's middle,
## both `here` and where the tick will take it (`ahead`). Vector3.ZERO means there is nothing there.
static func slope_normal(contact: Vector3, here: Vector3, ahead: Vector3) -> Vector3:
	if contact.dot(here) > 0.999 and contact.dot(ahead) > 0.999:
		return contact
	return Vector3.UP


## The horizontal velocity to give a body on a floor with this normal so that it covers `flat` over
## the ground, seen from above, whichever way the slope runs. The body keeps its speed along the
## slope (Godot's floor_constant_speed), which by itself would make it slower over the ground.
static func slope_velocity(flat: Vector3, floor_normal: Vector3) -> Vector3:
	if floor_normal.y < EPSILON or flat.length() < EPSILON:
		return flat
	var along: Vector3 = Vector3(flat.x, -(flat.x * floor_normal.x + flat.z * floor_normal.z) / floor_normal.y, flat.z)
	# The horizontal direction that Godot flattens onto the slope as `along`.
	var push: Vector3 = along - floor_normal * (along.y / floor_normal.y)
	return Vector3(push.x, 0.0, push.z).normalized() * along.length()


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
