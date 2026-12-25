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


## The same smoothing for a Vector3.
static func smooth_vector3(current: Vector3, target: Vector3, rate: float, delta: float) -> Vector3:
	return current.lerp(target, _blend(rate, delta))


static func _blend(rate: float, delta: float) -> float:
	return 1.0 - exp(-maxf(rate, 0.0) * maxf(delta, 0.0))
