class_name LegIk
extends RefCounted
## Two-bone leg maths with no nodes: where the knee and ankle go to put the foot somewhere else.


## The leg from `hip` through `knee` to `ankle`, bent to bring the ankle to `target`. Returns
## [knee, ankle]. The bones keep their lengths and the knee keeps bending the way it did. A target
## out of reach gives a leg that is all but straight, pointing at it.
static func reach(hip: Vector3, knee: Vector3, ankle: Vector3, target: Vector3) -> Array[Vector3]:
	var thigh: float = hip.distance_to(knee)
	var shin: float = knee.distance_to(ankle)
	var before: Vector3 = (ankle - hip).normalized()
	var line: Vector3 = (target - hip).normalized()
	if before == Vector3.ZERO or line == Vector3.ZERO:
		return [knee, ankle]
	var length: float = clampf(hip.distance_to(target), absf(thigh - shin) * 1.001, (thigh + shin) * 0.9999)
	# Carry the way the knee points over to the new line, then place the knee by the cosine rule.
	var bend: Vector3 = Quaternion(before, line) * (knee - hip)
	bend = (bend - line * bend.dot(line)).normalized()
	var along: float = (thigh * thigh - shin * shin + length * length) / (2.0 * length)
	var out: float = sqrt(maxf(thigh * thigh - along * along, 0.0))
	return [hip + line * along + bend * out, hip + line * length]


## How far straight down the hip has to come for a leg of `length` to reach `target`. 0 if it
## reaches already, or if the target is too far to the side for that to help.
static func drop_to_reach(hip: Vector3, target: Vector3, length: float) -> float:
	var usable: float = length * 0.9999
	var side: float = Vector2(target.x - hip.x, target.z - hip.z).length()
	if side >= usable:
		return 0.0
	return maxf(hip.y - target.y - sqrt(usable * usable - side * side), 0.0)
