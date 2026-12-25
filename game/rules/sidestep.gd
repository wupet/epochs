class_name Sidestep
extends RefCounted
## The sidestep as a small state machine: READY, then STEPPING, then RECOVERING, then READY.
## No nodes. There is no invulnerability anywhere in it, and no stamina. It does not use the
## speed modifier: distance and timing come only from the tuning.
##
## How a caller uses it each physics tick:
##   var step_velocity: Vector3 = sidestep.advance(delta)
##   if step_velocity != Vector3.ZERO:  # a step is running (or ended during this tick)
##       use step_velocity as the horizontal velocity for the whole tick
##   else:
##       walk as normal  (this includes the RECOVERING state: only another sidestep is blocked)
## The returned velocity is the average over the tick, so the distance covered (velocity x delta)
## is exact even when the tick straddles the end of the step.

enum State { READY, STEPPING, RECOVERING }

## The current state.
var state: State = State.READY
## Unit horizontal direction of the current step, or of the last one after it ends.
## Vector3.ZERO until the first step.
var step_direction: Vector3 = Vector3.ZERO
## How much of the last advance() was step, 0 to 1. Below 1 on the tick the step ends, when the
## rest of the tick is free for walking.
var step_share: float = 0.0

var _tuning: FeelTuning
# Values copied at the start of a step, so a live edit applies from the next sidestep.
var _distance: float = 0.0
var _duration: float = 0.001
var _recovery: float = 0.0
var _lean_in: float = 0.0
var _lean_out: float = 0.0
var _elapsed: float = 0.0     # seconds into the step
var _since_end: float = 0.0   # seconds since the step ended
var _start_lean: Vector3 = Vector3.ZERO  # lean vector when the step began (not 0 if the last lean was still easing out)
var _peak_lean: Vector3 = Vector3.ZERO   # lean vector at the moment the step ended


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


func is_stepping() -> bool:
	return state == State.STEPPING


## Starts a sidestep in `direction` (horizontal part used, normalised). A zero direction means
## step backwards from `facing`. Returns false, and changes nothing, if a step or its recovery
## is still running, or if there is neither a direction nor a facing to use.
func try_start(direction: Vector3, facing: Vector3) -> bool:
	if state != State.READY:
		return false
	var dir: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if dir.length() < MovementRules.EPSILON:
		dir = -Vector3(facing.x, 0.0, facing.z)
	if dir.length() < MovementRules.EPSILON:
		return false
	_start_lean = lean_vector()  # taken before the new direction is set, so the lean carries on from here
	step_direction = dir.normalized()
	_distance = _tuning.sidestep_distance
	_duration = maxf(_tuning.sidestep_duration, 0.001)
	_recovery = _tuning.sidestep_recovery
	_lean_in = _tuning.sidestep_lean_in_time
	_lean_out = _tuning.sidestep_lean_out_time
	_elapsed = 0.0
	_since_end = 0.0
	_peak_lean = Vector3.ZERO
	state = State.STEPPING
	return true


## Moves the state machine on by `delta` seconds and returns the horizontal velocity of the step
## for this tick (Vector3.ZERO unless a step ran during the tick).
func advance(delta: float) -> Vector3:
	var speed: float = _distance / _duration
	step_share = 0.0
	if state == State.STEPPING:
		step_share = 1.0
		if delta <= 0.0:
			return step_direction * speed
		var remaining: float = _duration - _elapsed
		if delta < remaining:
			_elapsed += delta
			return step_direction * speed
		# The step ends during this tick. Only `remaining` of the tick was step; the rest is recovery.
		_elapsed = _duration
		_peak_lean = _lean_at(_duration)
		_since_end = delta - remaining
		state = State.RECOVERING
		_finish_recovery_if_due()
		step_share = remaining / delta
		return step_direction * (speed * remaining / delta)
	if delta > 0.0:
		_since_end += delta
	_finish_recovery_if_due()
	return Vector3.ZERO


## How much the character should lean, from 0 (upright) to 1 (full lean, sidestep_lean_deg): the
## length of lean_vector().
func lean_amount() -> float:
	return lean_vector().length()


## The lean as a horizontal vector: it points the way the character should lean (into the step)
## and its length is the lean amount, 0 to 1. It eases in over sidestep_lean_in_time from the start
## of the step, holds, then eases out over sidestep_lean_out_time once the step ends (overlapping
## the recovery), from wherever it had got to. If a new step starts while the last lean is still
## easing out, the lean eases in from where it is now, and blends from the old direction to the
## new one, so it never jumps (an opposite step passes through upright). A time of 0 means no
## easing in that direction.
func lean_vector() -> Vector3:
	if state == State.STEPPING:
		return _lean_at(_elapsed)
	if _lean_out <= 0.0:
		return Vector3.ZERO
	return _peak_lean * (1.0 - smoothstep(0.0, 1.0, _since_end / _lean_out))


## The lean vector `time_into_step` seconds into the current step.
func _lean_at(time_into_step: float) -> Vector3:
	var eased: float = 1.0
	if _lean_in > 0.0:
		eased = smoothstep(0.0, 1.0, time_into_step / _lean_in)
	return _start_lean.lerp(step_direction, eased)


func _finish_recovery_if_due() -> void:
	if state == State.RECOVERING and _since_end >= _recovery:
		state = State.READY
