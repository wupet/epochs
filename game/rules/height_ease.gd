class_name HeightEase
extends RefCounted
## Eases the drawn height of the character over a step, with no nodes. The body goes up a step at
## once; the character is drawn `offset` metres above it (below, if negative), which comes to 0
## over step_smooth_time. It starts and ends gently, and stairs run into one smooth climb.

## How far above the body to draw the character, in metres.
var offset: float = 0.0

var _tuning: FeelTuning
var _speed: float = 0.0  # how fast the offset is changing, in m/s


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


## The body has just gone up by `rise` metres (down, if negative).
func moved(rise: float) -> void:
	if _tuning.step_smooth_time <= 0.0:
		reset()
		return
	offset = clampf(offset - rise, -_tuning.step_height, _tuning.step_height)


## Moves on by `delta` seconds. It is a spring that never overshoots, solved exactly, so the result
## is the same at any tick length.
func advance(delta: float) -> void:
	if _tuning.step_smooth_time <= 0.0:
		reset()
		return
	var rate: float = 5.0 / _tuning.step_smooth_time  # 96% of the way in step_smooth_time
	var kept: float = exp(-rate * delta)
	var pull: float = _speed + rate * offset
	offset = (offset + pull * delta) * kept
	_speed = (_speed - rate * pull * delta) * kept


## Draws the character where the body is.
func reset() -> void:
	offset = 0.0
	_speed = 0.0
