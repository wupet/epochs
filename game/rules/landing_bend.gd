class_name LandingBend
extends RefCounted
## The small knee-bend of a landing, with no nodes. It is only for show: the character is drawn
## `depth` metres lower for a moment, and the legs bend because the feet stay on the ground.

## How far down the character is, in metres.
var depth: float = 0.0
## The same one tick earlier, for drawing between two ticks.
var last_depth: float = 0.0

var _tuning: FeelTuning
var _speed: float = 0.0  # how fast it is going down, in m/s


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


## How much weight a landing at `fall_speed` m/s has, 0 to 1. The sound and the dust use it too.
static func weight(fall_speed: float, tuning: FeelTuning) -> float:
	var full: float = maxf(tuning.landing_full_speed, tuning.landing_least_speed + 0.01)
	return clampf(inverse_lerp(tuning.landing_least_speed, full, fall_speed), 0.0, 1.0)


## The player has just landed at `fall_speed` m/s.
func land(fall_speed: float) -> void:
	if _tuning.landing_bend_time <= 0.0:
		return
	# The push down that brings the spring in advance() exactly to the tuned depth.
	_speed = maxf(_speed, weight(fall_speed, _tuning) * _tuning.landing_bend_depth * exp(1.0) / _tuning.landing_bend_time)


## Moves on by `delta` seconds. It is a spring that never overshoots, solved exactly, so the result is
## the same at any tick length. Pushed from rest, it is lowest after landing_bend_time.
func advance(delta: float) -> void:
	last_depth = depth
	if _tuning.landing_bend_time <= 0.0:
		depth = 0.0
		_speed = 0.0
		return
	var rate: float = 1.0 / _tuning.landing_bend_time
	var kept: float = exp(-rate * delta)
	var pull: float = _speed + rate * depth
	depth = clampf((depth + pull * delta) * kept, 0.0, _tuning.landing_bend_depth)
	_speed = (_speed - rate * pull * delta) * kept


## Stands up straight at once.
func reset() -> void:
	depth = 0.0
	last_depth = 0.0
	_speed = 0.0
