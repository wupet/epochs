class_name FootGround
extends RefCounted
## What is under one foot, with no nodes: the surface a ray found, or a floor level with the
## player's own if there is nothing to stand on. When the surface changes (the edge of a step, a
## ledge) the foot goes from one to the other over a moment instead of jumping.

## Faces steeper than this can't be stood on: the y of a 45 degree normal, as for the player.
const WALKABLE: float = 0.7

## Whether there is ground for the foot to stand on.
var found: bool = false

var _tuning: FeelTuning
var _point: Vector3 = Vector3.ZERO  # a point of the surface, and its normal
var _normal: Vector3 = Vector3.UP
var _known: bool = false  # false until the first look
var _behind: float = 0.0  # how far above the surface the foot still is, from the one before
var _left: float = 0.0  # what it was when the surface last changed, and how fast it was changing
var _left_speed: float = 0.0
var _since: float = 0.0


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


## Takes in what a ray straight down through the foot at `foot` hit: `hit` (Vector3.INF for
## nothing) and the normal of the face. `body` is where the player is drawn, at the feet, and `lag`
## how far that still is below the real height (above, if negative) after going up a step.
func look(foot: Vector3, body: Vector3, hit: Vector3, normal: Vector3, grounded: bool, delta: float, lag: float = 0.0) -> void:
	var had: bool = found
	var before: float = _plane_height(foot)
	found = grounded and hit.is_finite() and normal.y >= WALKABLE \
			and hit.y - body.y <= _tuning.foot_ground_reach + maxf(lag, 0.0) \
			and body.y - hit.y <= _tuning.foot_ground_reach + maxf(-lag, 0.0)
	_point = hit if found else body
	_normal = normal if found else Vector3.UP
	_since += delta
	# Hanging free, the floor falls with the player: that is not a new surface.
	if _known and (had or found):
		var jump: float = before - _plane_height(foot)
		if absf(jump) > 0.005:
			# Carry the speed over, or on a flight of steps the foot would never catch up.
			_left_speed = _speed_of_easing(_since - delta)
			_left = _behind + jump
			_since = delta
	_known = true
	var time: float = maxf(_tuning.foot_step_time, 0.001)
	var share: float = clampf(_since / time, 0.0, 1.0)
	_behind = _left * (1.0 - smoothstep(0.0, 1.0, share)) + _left_speed * time * share * (1.0 - share) * (1.0 - share)


## How high the ground is at `at`.
func height_at(at: Vector3) -> float:
	return _plane_height(at) + _behind


## Whether the ground at `next` is a step up from the ground at `here`: a level floor higher up, and
## not just further along a slope.
static func is_step_up(here: Vector3, here_normal: Vector3, next: Vector3, next_normal: Vector3) -> bool:
	return next.y > here.y + 0.01 and here_normal.y > 0.99 and next_normal.y > 0.99


## Forgets the last surface, for a player who has been moved.
func reset() -> void:
	found = false
	_known = false
	_behind = 0.0
	_left = 0.0
	_left_speed = 0.0


## How fast `_behind` was changing `since` seconds after the surface changed.
func _speed_of_easing(since: float) -> float:
	var time: float = maxf(_tuning.foot_step_time, 0.001)
	var share: float = clampf(since / time, 0.0, 1.0)
	return -6.0 * _left / time * share * (1.0 - share) + _left_speed * (1.0 - share) * (1.0 - 3.0 * share)


func _plane_height(at: Vector3) -> float:
	return _point.y - ((at.x - _point.x) * _normal.x + (at.z - _point.z) * _normal.z) / _normal.y
