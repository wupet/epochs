class_name Jump
extends RefCounted
## Jumping and falling, with no nodes: the player's vertical speed, and which presses count.
##
## The jump is tuned by its height and by the times up and down; the pull of gravity comes from
## those. A press counts for jump_buffer_time, and the ground counts for jump_coyote_time after the
## player has run off it. Each press gives at most one jump, and so does each time on the ground.
## There is no protection of any kind in it.

## Vertical speed at the end of the last tick, in m/s. Positive is up.
var speed: float = 0.0
## Whether the last advance() began a jump.
var started: bool = false

var _tuning: FeelTuning
var _since_press: float = INF  # seconds; INF when no press is waiting
var _since_ground: float = INF  # seconds; INF once the ground has been used for a jump


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


## Takes a press of the jump key. It counts from the next advance().
func press() -> void:
	_since_press = 0.0


## Moves on by one tick and returns the average vertical velocity during it, so that velocity x
## delta is exactly right at any tick length. `grounded` is whether the player stands on something
## as the tick begins, and `free` is false while something else, a sidestep, rules out a jump.
func advance(delta: float, grounded: bool, free: bool) -> float:
	_since_ground = 0.0 if grounded else _since_ground + delta
	started = free and _counts(_since_press, _tuning.jump_buffer_time) \
			and _counts(_since_ground, _tuning.jump_coyote_time)
	if free:  # a press during a sidestep waits for its end, however early it came
		_since_press += delta
	if started:
		_since_press = INF
		_since_ground = INF
		speed = 2.0 * _tuning.jump_height / _tuning.jump_rise_time
	elif grounded:
		speed = 0.0
		return 0.0
	return _fly(delta) / delta if delta > 0.0 else speed


## Puts the player on the ground and returns how fast they were falling, in m/s.
func land() -> float:
	var fell: float = maxf(-speed, 0.0)
	speed = 0.0
	return fell


## Something overhead has stopped the rise.
func stop_rising() -> void:
	speed = minf(speed, 0.0)


## Something has slowed the fall to `fall_speed`.
func slow_fall(fall_speed: float) -> void:
	speed = maxf(speed, -maxf(fall_speed, 0.0))


## Forgets everything, for a player who has been moved.
func reset() -> void:
	speed = 0.0
	started = false
	_since_press = INF
	_since_ground = INF


static func _counts(since: float, allowed: float) -> bool:
	return since <= allowed + MovementRules.EPSILON


## The height gained in `delta`, solved exactly: first up to the top, then down, then at full speed.
func _fly(delta: float) -> float:
	var left: float = delta
	var height: float = 0.0
	if speed > 0.0:
		var slowing: float = _gravity(_tuning.jump_rise_time)
		var rising: float = minf(left, speed / slowing)
		height += speed * rising - 0.5 * slowing * rising * rising
		speed = maxf(speed - slowing * rising, 0.0)
		left -= rising
	if left > 0.0:
		var gravity: float = _gravity(_tuning.jump_fall_time)
		var gaining: float = clampf((_tuning.max_fall_speed + speed) / gravity, 0.0, left)
		height += speed * gaining - 0.5 * gravity * gaining * gaining
		speed = maxf(speed - gravity * gaining, -_tuning.max_fall_speed)
		height += speed * (left - gaining)
	return height


## The steady pull that covers the jump's height in `time`, from or to a standstill.
func _gravity(time: float) -> float:
	return 2.0 * _tuning.jump_height / (time * time)
