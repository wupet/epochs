class_name StepRules
extends RefCounted
## What counts as a step the player can take without jumping, with no nodes. The player is a capsule:
## its round bottom touches an edge before its middle is over it, so the normal of a contact says
## where on the bottom it is, and not only how steep the ground is.

## The steepest ground that can be stood on: the y of a 45 degree normal, like the player's body.
const WALKABLE: float = 0.7071
## How far off a height may be and still count, in metres. It covers the gap that the physics
## engine keeps between bodies.
const SLACK: float = 0.01


## How high a capsule standing at `feet` is touched, when it is touched with this normal.
static func touch_height(feet: float, normal: Vector3, radius: float) -> float:
	return feet + radius * (1.0 - normal.y)


## Whether a contact with this normal holds the player up.
static func walkable(normal: Vector3) -> bool:
	return normal.y >= WALKABLE - 0.001


## Whether something with its top at `top` can be stepped onto from ground at `base`.
static func low_enough(top: float, base: float, step_height: float) -> bool:
	return top <= base + step_height + SLACK


## The way off an edge that touches the round bottom with this normal, far enough to clear it. An edge
## that slopes along its length takes a bit further than a level one.
static func way_off(normal: Vector3, radius: float) -> Vector3:
	var out: Vector3 = Vector3(normal.x, 0.0, normal.z)
	if out.length() < MovementRules.EPSILON:
		return Vector3.ZERO
	return out.normalized() * (radius * (1.0 - out.length()) * 1.5 + SLACK)


## How far a move `across` the ground goes up on a floor with this normal.
static func slope_rise(across: Vector3, normal: Vector3) -> float:
	return -(across.x * normal.x + across.z * normal.z) / maxf(normal.y, MovementRules.EPSILON)
