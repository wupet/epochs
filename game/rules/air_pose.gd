class_name AirPose
extends RefCounted
## Which pose the character has in the air, with no nodes. It mixes two moments of the library's jump
## clips: Jump_Start goes from the push-off to the tuck as the jump rises, and the first moment of
## Jump_Land has the legs reaching for the ground. The pose follows the jump; the jump never waits for it.

const RISE_CLIP: StringName = &"Jump_Start"
const FALL_CLIP: StringName = &"Jump_Land"
## These describe the clip: when the feet have just pushed off, and when the legs are pulled up the
## most, in seconds. Before that it crouches, which would make the jump look late.
const PUSH_OFF_AT: float = 0.1
const TUCK_AT: float = 0.35

## How much of the pose is the air pose, 0 to 1.
var weight: float = 0.0
## The moment of RISE_CLIP to show, in seconds.
var rise_at: float = PUSH_OFF_AT
## How much of the air pose is reaching for the ground rather than rising, 0 to 1.
var reach: float = 0.0

var _tuning: FeelTuning
var _rose: bool = false  # whether this flight went up, so it was a jump
var _falling: float = 0.0  # seconds since going off an edge without a jump


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


## Moves on by `delta` seconds, once per drawn frame. `vertical_speed` is positive while rising.
func advance(delta: float, in_air: bool, vertical_speed: float) -> void:
	_falling = _falling + delta if in_air and vertical_speed <= 0.0 and not _rose else 0.0
	var change: float = delta / maxf(_tuning.air_blend_time, 0.001)
	var fresh: bool = weight == 0.0
	if not in_air:
		weight = move_toward(weight, 0.0, delta / maxf(_tuning.landing_blend_time, 0.001))
		_rose = false
		return
	if vertical_speed > 0.0:
		_rose = true
	if _rose:
		weight = move_toward(weight, 1.0, change)
	else:  # a short fall off something low leaves the stride alone
		var due: float = clampf(_falling - _tuning.fall_pose_delay, 0.0, delta)
		if due == 0.0:
			weight = move_toward(weight, 0.0, delta / maxf(_tuning.landing_blend_time, 0.001))
			return
		weight = move_toward(weight, 1.0, due / maxf(_tuning.fall_blend_time, 0.001))
	# A jump loses its speed evenly, so the speed says how far through the rise it is.
	var take_off_speed: float = 2.0 * _tuning.jump_height / _tuning.jump_rise_time
	var risen: float = 1.0 - clampf(vertical_speed / take_off_speed, 0.0, 1.0)
	var wanted_rise: float = lerpf(PUSH_OFF_AT, TUCK_AT, risen)
	var wanted_reach: float = smoothstep(0.0, _tuning.air_reach_speed, -vertical_speed) if _rose else 1.0
	if fresh:
		rise_at = wanted_rise
		reach = wanted_reach
		return
	# A new jump starts from its push-off. Otherwise no faster than twice the clip's own way up, so
	# bumping into a ceiling doesn't snap the legs up.
	var fastest: float = 2.0 * (TUCK_AT - PUSH_OFF_AT) / _tuning.jump_rise_time
	rise_at = minf(move_toward(rise_at, wanted_rise, fastest * delta), wanted_rise)
	reach = move_toward(reach, wanted_reach, change)


## On the ground at once.
func reset() -> void:
	weight = 0.0
	rise_at = PUSH_OFF_AT
	reach = 0.0
	_rose = false
	_falling = 0.0
