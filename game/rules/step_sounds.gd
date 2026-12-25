class_name StepSounds
extends RefCounted
## Which sounds the feet make and how loud, with no nodes. Volumes are shares: 0 is silent, 1 is the
## sound as it was made.

var _tuning: FeelTuning
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _since: Array[float] = [INF, INF]  # seconds since each foot was last heard
var _sidestep: float = 0.0  # speed of a sidestep that hasn't been heard yet, or 0
var _last_pick: int = -1


func _init(tuning: FeelTuning, random_seed: int = 0) -> void:
	_tuning = tuning
	_random.seed = random_seed


func advance(delta: float) -> void:
	for foot: int in _since.size():
		_since[foot] += delta


## A sidestep has begun at `speed` m/s. The first foot to come down sounds like that speed, even if
## the player has stopped by then.
func sidestep(speed: float) -> void:
	_sidestep = speed


## Foot 0 or 1 has come down while the player moves at `speed` m/s. Returns how loud it is, 0 for silent.
func step(foot: int, speed: float) -> float:
	speed = maxf(speed, _sidestep)
	if speed < _tuning.footstep_least_speed or _since[foot] < _tuning.footstep_least_gap:
		return 0.0
	_since[foot] = 0.0
	_sidestep = 0.0
	return _step_loudness(speed)


## The player has landed with `weight` (LandingBend.weight). Returns how loud it is. The feet coming
## down in the landing are part of it, so they stay silent.
func land(weight: float) -> float:
	_since.fill(0.0)
	_sidestep = 0.0
	return lerpf(_tuning.landing_soft_volume, 1.0, clampf(weight, 0.0, 1.0))


## The same for coming off something low at `speed` m/s over the ground: it is only a footstep.
func land_softly(speed: float) -> float:
	land(0.0)
	return _step_loudness(speed)


## Which of `count` footsteps to play: never the same one twice in a row.
func pick(count: int) -> int:
	if count < 2:
		return 0
	var choice: int = _random.randi_range(0, count - 1)
	if _last_pick >= 0 and _last_pick < count:
		choice = (_last_pick + _random.randi_range(1, count - 1)) % count
	_last_pick = choice
	return choice


## A random pitch around 1.
func pitch() -> float:
	return 1.0 + _random.randf_range(-_tuning.sound_pitch_spread, _tuning.sound_pitch_spread)


## A random share of the full volume.
func volume() -> float:
	return 1.0 - _random.randf() * _tuning.sound_volume_spread


## Forgets when the feet were last heard, for a player who has been moved.
func reset() -> void:
	_since.fill(INF)
	_sidestep = 0.0


func _step_loudness(speed: float) -> float:
	return lerpf(_tuning.footstep_slow_volume, 1.0, clampf(speed / _tuning.move_speed, 0.0, 1.0))
