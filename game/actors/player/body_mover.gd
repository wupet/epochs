class_name BodyMover
extends RefCounted
## Moves the player's body for one tick: over the ground with walk(), through the air with fly().
## It asks the physics world what is there; what counts as a step is in StepRules.
##
## walk() is Godot's own move_and_slide() first. If that falls short because something is in the way,
## it tries the same move from up to a step higher, and comes down on whatever is there. The
## round bottom of the capsule needs a few ticks to get its middle over an edge. Until then the
## body rests on the edge itself, and it still counts as on the ground.

## How far above and below the feet to look for the face they stand on, in metres.
const FACE_REACH: float = 0.3
## A move that falls this much shorter than it should has met something, in metres.
const SHORT: float = 0.001
## The least the body looks down for the floor, in metres, so it follows a ramp down even with
## stepping turned off.
const LEAST_SNAP: float = 0.1
## How upright a contact must be for the body to be well over an edge, and not just on its lip.
const FIRM: float = 0.8

## Whether the player stands on something.
var grounded: bool = false
## Whether something stopped or turned the last move.
var blocked: bool = false
## The horizontal velocity the last move ended with.
var flat_velocity: Vector3 = Vector3.ZERO
## How much of the last move's change of height was steps rather than slope, in metres.
var step_rise: float = 0.0

var _body: CharacterBody3D
var _tuning: FeelTuning
var _radius: float
var _normal: Vector3 = Vector3.UP  # of the floor, where it touches the capsule
var _edge: Vector3 = Vector3.ZERO  # the same while resting on an edge halfway over a step, or zero
var _base: float = 0.0  # height of the ground last stood on: steps are measured from here
var _fresh: bool = true  # just put somewhere, without having looked for the ground yet
var _overhead: bool = false  # whether the step being tried met something above the lower round end
var _hit: KinematicCollision3D = KinematicCollision3D.new()


func _init(body: CharacterBody3D, radius: float, tuning: FeelTuning) -> void:
	_body = body
	_radius = radius
	_tuning = tuning


## Forgets where the body was. It looks for the ground at the next look().
func reset() -> void:
	grounded = false
	blocked = false
	flat_velocity = Vector3.ZERO
	step_rise = 0.0
	_fresh = true


## Call it as a tick begins. A player who has just been put down on the ground is on it at once.
func look() -> void:
	if not _fresh:
		return
	_fresh = false
	var at: Vector3 = _body.global_position
	if _cast(at, Vector3.DOWN * 0.05) and StepRules.walkable(_hit.get_normal()):
		_stand(at, _hit.get_normal())


## Walks at `flat` (horizontal, over the ground) for `share` of a tick of `delta` seconds.
func walk(flat: Vector3, delta: float, share: float = 1.0) -> void:
	var from: Vector3 = _body.global_position
	var wanted: Vector3 = flat * delta * share
	if _edge != Vector3.ZERO and wanted.length() < MovementRules.EPSILON:
		# Stopped on the edge of a step, with nothing under the middle: off it.
		wanted = StepRules.way_off(_edge, _radius).limit_length(_tuning.move_speed * 0.5 * delta)
	var slope: Vector3 = _slope(wanted)
	var along: Vector3 = MovementRules.slope_velocity(wanted, slope)
	# Godot follows the floor down by itself, as far as a step below the ground last stood on.
	_body.floor_snap_length = maxf(_tuning.step_height - (_base - from.y), LEAST_SNAP)
	_body.velocity = along / delta
	_body.move_and_slide()
	blocked = _body.is_on_wall()
	flat_velocity = _flat(_body.velocity) / maxf(share, 0.001)

	_no_further(from, wanted)
	var missed: float = (from + wanted - _flat_at(_body.global_position, from.y)).length()
	if missed <= SHORT:  # it only just touched something: that must not cost the player their speed
		blocked = false
		flat_velocity = flat
	if not (missed > SHORT and _step(from, wanted, missed, _tuning.step_height, _tuning.step_height)):
		if _body.is_on_floor():
			_stand(_body.global_position, _body.get_floor_normal())
		else:
			_follow_down()
	else:
		var moved: Vector3 = _flat(_body.global_position - from)
		blocked = wanted.length() - moved.length() > SHORT
		flat_velocity = moved / (delta * maxf(share, 0.001))
	step_rise = _body.global_position.y - from.y - StepRules.slope_rise(wanted, slope) if grounded else 0.0


## Flies at `flat` sideways and `climb` upwards for a tick. Coming down on something ends the
## flight, and the rest of the tick is a walk: sliding on down a slope would be faster than running.
func fly(flat: Vector3, climb: float, delta: float) -> void:
	var from: Vector3 = _body.global_position
	var motion: Vector3 = (flat + Vector3.UP * climb) * delta
	grounded = false
	step_rise = 0.0
	_edge = Vector3.ZERO
	if climb < 0.0 and _cast(from, motion) and StepRules.walkable(_hit.get_normal()):
		var share: float = 1.0 - _hit.get_travel().length() / motion.length()
		_stand(from + _hit.get_travel(), _hit.get_normal())
		walk(flat, delta, clampf(share, 0.0, 1.0))
		return
	_body.floor_snap_length = 0.0
	_body.velocity = flat + Vector3.UP * climb
	_body.move_and_slide()
	blocked = _body.is_on_wall()
	flat_velocity = _flat(_body.velocity)
	_no_further(from, flat * delta)
	if climb < 0.0 and _body.is_on_floor():
		_stand(_body.global_position, _body.get_floor_normal())
		return
	var at: Vector3 = _body.global_position
	var missing: Vector3 = flat * delta - _flat(at - from)
	if missing.length() <= SHORT:
		return
	# Something is in the way. If its top is only just above the feet, over it.
	_base = at.y
	if _step(at, missing, missing.length(), _tuning.jump_edge_help, 0.0):
		step_rise = _body.global_position.y - at.y
		blocked = false
		flat_velocity = flat
		if climb > 0.0:
			grounded = false
			_edge = Vector3.ZERO


## Whether the last move met something overhead.
func hit_ceiling() -> bool:
	return _body.is_on_ceiling()


## Tries to move from `from` by `wanted` by way of a point up to `height` higher, and then down again
## or up to `drop` lower. It must end nearer to where it should than `missed`, what the ordinary
## move managed. Returns false, with nothing changed, if that is no use.
func _step(from: Vector3, wanted: Vector3, missed: float, height: float, drop: float) -> bool:
	if height <= 0.0:
		return false
	for part: float in [1.0, 0.75, 0.5, 0.25]:  # lower only if something overhead was in the way
		var lift: float = _travel(from, Vector3.UP * height * part).y
		var at: Vector3 = from + Vector3.UP * lift
		var left: Vector3 = wanted
		_overhead = false
		for i: int in range(3):  # sliding along whatever is still in the way up there
			if not _cast(at, left):
				at += left
				break
			at += _hit.get_travel()
			_overhead = _overhead or _is_overhead(at)
			left = _flat(_hit.get_remainder())
			var off: Vector3 = _flat(_hit.get_normal()).normalized()
			left -= off * minf(left.dot(off), 0.0)
			if left.dot(wanted) <= 0.0:
				break
		if (from + wanted - _flat_at(at, from.y)).length() < missed - SHORT * 0.5 and _come_down(from, at, wanted, height, drop):
			return true
		if not _overhead:
			return false
	return false


## Sliding down over an edge pushes the body along. This takes back what goes beyond `wanted`.
func _no_further(from: Vector3, wanted: Vector3) -> void:
	var way: Vector3 = wanted.normalized()
	var extra: float = (_body.global_position - from).dot(way) - wanted.length()
	if extra > SHORT * 0.1:
		_body.global_position += _travel(_body.global_position, way * -extra)


## Puts the body down from `at`, which is up to a step above `from`, if it may stand there.
func _come_down(from: Vector3, at: Vector3, wanted: Vector3, height: float, drop: float) -> bool:
	var lift: float = at.y - from.y
	if not _cast(at, Vector3.DOWN * (lift + drop)):
		_leave_ground(Vector3(at.x, from.y, at.z))  # over it, with nothing behind it
		return true
	var down: Vector3 = at + _hit.get_travel()
	var normal: Vector3 = _hit.get_normal()
	if StepRules.walkable(normal):
		if not StepRules.low_enough(StepRules.touch_height(down.y, normal, _radius), _base, height):
			return false
		_stand(down, normal)
		return true
	if normal.dot(wanted) >= 0.0:  # going off the edge, not onto it
		_rest_or_fall(down, normal)
		return true
	# On the edge or on a steep side. It is a step if there is a place to stand just further in.
	var further: Vector3 = at - _flat(normal).normalized() * _radius
	var stopped: bool = _cast(at, further - at)
	if stopped:
		further = at + _hit.get_travel()
		_overhead = _overhead or _is_overhead(further)
	if not _cast(further, Vector3.DOWN * (lift + drop)):
		return false
	var top: float = StepRules.touch_height(further.y + _hit.get_travel().y, _hit.get_normal(), _radius)
	if not StepRules.walkable(_hit.get_normal()):
		# Something higher beside the step is in the way there, but the step itself may be flat.
		var face: Dictionary = _ray_down(further, lift)
		if stopped or face.is_empty() or not StepRules.walkable(face["normal"] as Vector3):
			return false
		top = (face["position"] as Vector3).y
		if top < StepRules.touch_height(down.y, normal, _radius) - StepRules.SLACK:
			return false
	elif stopped and _hit.get_normal().y < FIRM:
		return false  # hardly over the edge, and no further to go
	if not StepRules.low_enough(top, _base, height):
		return false
	_rest(down, normal)
	# The rest of this step, and the next one, are measured from its top. Otherwise the player could
	# get stuck halfway up the side of a ramp, where the top rises along the way.
	_base = minf(top, _base + _tuning.step_height)
	return true


## After a move that left the floor: down onto what is at most a step lower, or into the air.
func _follow_down() -> void:
	var at: Vector3 = _body.global_position
	var reach: float = _tuning.step_height - (_base - at.y) + StepRules.SLACK
	if reach <= 0.0 or not _cast(at, Vector3.DOWN * reach):
		_leave_ground(at)
	elif StepRules.walkable(_hit.get_normal()):
		_stand(at + _hit.get_travel(), _hit.get_normal())
	else:
		_rest_or_fall(at + _hit.get_travel(), _hit.get_normal())


## On an edge at `at`: rests on it if the ground beyond is at most a step below the ground before.
func _rest_or_fall(at: Vector3, normal: Vector3) -> void:
	var beyond: Vector3 = at + _travel(at, StepRules.way_off(normal, _radius))
	var reach: float = _tuning.step_height - (_base - at.y) + StepRules.SLACK
	if reach > 0.0 and _cast(beyond, Vector3.DOWN * reach) and StepRules.walkable(_hit.get_normal()):
		_rest(at, normal)
	else:
		_leave_ground(at)


func _stand(at: Vector3, normal: Vector3) -> void:
	_body.global_position = at
	grounded = true
	_normal = normal
	_edge = Vector3.ZERO
	_base = StepRules.touch_height(at.y, normal, _radius)


func _rest(at: Vector3, normal: Vector3) -> void:
	_body.global_position = at
	grounded = true
	_normal = Vector3.UP
	_edge = normal


func _leave_ground(at: Vector3) -> void:
	_body.global_position = at
	grounded = false
	_edge = Vector3.ZERO


## The normal of the slope the player walks on, or straight up if it is no slope.
func _slope(wanted: Vector3) -> Vector3:
	# Godot only follows a slope down from a floor it has found itself.
	if _normal.y > 0.9999 or not _body.is_on_floor():
		return Vector3.UP
	# On a slope the capsule's round bottom touches uphill of its middle, and gets to the top first.
	return MovementRules.slope_normal(_normal, _face_below(Vector3.ZERO),
			_face_below(_flat(-_normal) * _radius + wanted))


## The normal of the face under the player's middle, moved by `offset`, or Vector3.ZERO if there is
## none within reach.
func _face_below(offset: Vector3) -> Vector3:
	return _ray_down(_body.global_position + offset + Vector3.UP * FACE_REACH, FACE_REACH * 2.0).get("normal", Vector3.ZERO) as Vector3


## What a ray straight down from `from` hits within `reach`.
func _ray_down(from: Vector3, reach: float) -> Dictionary:
	return _body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * reach, _body.collision_mask))


## Whether the body would hit something moving from `from` by `motion`. The details are in _hit.
func _cast(from: Vector3, motion: Vector3) -> bool:
	return _body.test_move(Transform3D(_body.global_basis, from), motion, _hit)


## How far the body gets from `from` by `motion`.
func _travel(from: Vector3, motion: Vector3) -> Vector3:
	return _hit.get_travel() if _cast(from, motion) else motion


## Whether what a body at `at` has just hit is above its lower round end.
func _is_overhead(at: Vector3) -> bool:
	return _hit.get_position().y > at.y + _radius + SHORT


## `at`, moved up or down to the height `y`.
func _flat_at(at: Vector3, y: float) -> Vector3:
	return Vector3(at.x, y, at.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
