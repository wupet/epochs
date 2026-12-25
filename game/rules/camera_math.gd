class_name CameraMath
extends RefCounted
## Camera maths with no nodes.


## Clamps a pitch in degrees. Negative looks down on the player from above.
static func clamp_pitch(pitch_deg: float, min_deg: float, max_deg: float) -> float:
	return clampf(pitch_deg, min_deg, max_deg)


## Clamps a camera distance in metres.
static func clamp_distance(distance: float, min_distance: float, max_distance: float) -> float:
	return clampf(distance, min_distance, max_distance)


## Frame-rate-independent exponential smoothing: moves `current` toward `target`, closing
## 1 - e^(-rate) of the gap each second whatever the tick length. Never overshoots.
static func smooth_float(current: float, target: float, rate: float, delta: float) -> float:
	return lerpf(current, target, _blend(rate, delta))


## Follows a target that moved from `target_from` to `target_to` at a steady speed during `delta`.
## This is the exact answer, not an approximation per frame, so the trail behind a steady target is
## its speed divided by `rate`, whatever the frame rate and however uneven the frames.
static func follow_float(current: float, target_from: float, target_to: float, rate: float, delta: float) -> float:
	if delta <= 0.0 or rate <= 0.0:
		return current
	var trail: float = (target_to - target_from) / (rate * delta)
	return target_to - trail + (current - target_from + trail) * exp(-rate * delta)


## The same for a Vector3, with its own rate for height.
static func follow_vector3(current: Vector3, target_from: Vector3, target_to: Vector3, rate: float, height_rate: float, delta: float) -> Vector3:
	return Vector3(
			follow_float(current.x, target_from.x, target_to.x, rate, delta),
			follow_float(current.y, target_from.y, target_to.y, height_rate, delta),
			follow_float(current.z, target_from.z, target_to.z, rate, delta))


static func _blend(rate: float, delta: float) -> float:
	return 1.0 - exp(-maxf(rate, 0.0) * maxf(delta, 0.0))
