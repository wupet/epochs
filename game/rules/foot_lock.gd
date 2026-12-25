class_name FootLock
extends RefCounted
## Keeps one foot where it was put down, with no nodes. The animation says where the foot would be;
## this says how far to move it from there. A foot on the ground stays exactly in place until the
## animation lifts it. Starting, stopping and turning would otherwise drag it over the floor.

enum State { FREE, PLANTED, STEPPING }

## The animated foot counts as on the ground within this height, in metres. It describes the
## clips: their planted feet move up and down by about this much.
const CONTACT_HEIGHT: float = 0.03
## A foot that has been this high has swung forward for a step, in metres. It describes the
## clips too: the slowest walk lifts them 7 to 10 cm, the run 13 or more.
const SWING_HEIGHT: float = 0.05

var state: State = State.FREE
## How many steps the foot has taken: times it came down after a swing. A foot that is only put back in
## place, or that touches down again for a moment as it leaves, has taken none.
var steps: int = 0

var _tuning: FeelTuning
var _spot: Vector3 = Vector3.ZERO  # where the foot was put down
var _left_by: Vector3 = Vector3.ZERO  # the correction when it was last let go
var _since: float = 0.0  # seconds since then
var _swung: bool = false  # has been up at SWING_HEIGHT since it last came down


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


## Moves on by `delta` and returns the correction: sideways in x and z, a lift in y. `foot` is the
## animated foot in the world and `height` its height above the floor. `grounded` is whether the
## player stands on something, `still` whether they stand still. With `may_step` a foot that was
## left out of place may step back under a player who has stopped (one foot at a time).
func update(foot: Vector3, height: float, grounded: bool, still: bool, may_step: bool, delta: float) -> Vector3:
	var down: bool = grounded and height <= CONTACT_HEIGHT
	_swung = _swung or height >= SWING_HEIGHT
	if state == State.PLANTED:
		var pulled: Vector3 = _flat(_spot - foot)
		if not down:
			_let_go(State.FREE, pulled)
		elif pulled.length() > _tuning.foot_reach \
				or (still and may_step and pulled.length() > _tuning.foot_settle_distance):
			_let_go(State.STEPPING, pulled)
		else:
			return pulled
	_since += delta
	var share: float = clampf(_since / maxf(_tuning.foot_step_time, 0.001), 0.0, 1.0)
	var correction: Vector3 = _left_by * (1.0 - smoothstep(0.0, 1.0, share))
	if state == State.STEPPING and share < 1.0:
		return correction + Vector3.UP * (_tuning.foot_step_height * sin(PI * share))
	state = State.FREE
	if down:
		state = State.PLANTED
		_spot = foot + correction
		steps += int(_swung)
		_swung = false
	return correction


## Makes a foot that is being held step back to where the animation has it, from `correction` away.
func step(correction: Vector3) -> void:
	if state == State.PLANTED:
		_let_go(State.STEPPING, _flat(correction))


## Forgets where the foot was, for a player who has been moved.
func reset() -> void:
	_let_go(State.FREE, Vector3.ZERO)
	_swung = false


func _let_go(to: State, correction: Vector3) -> void:
	state = to
	_left_by = correction
	_since = 0.0


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
