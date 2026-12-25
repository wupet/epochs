class_name DustTriggers
extends RefCounted
## When running makes a puff of dust, with no nodes: on starts, stops and sharp turns. Jumps, landings
## and sidesteps always make one, so they only have to say so with made().
## It goes by how the player really moved. Pushing against a wall is standing still, however often
## the key is pressed.

enum Puff { NONE, START, STOP, TURN }

## Slower than this share of running speed is standing.
const STANDING: float = 0.05

var _tuning: FeelTuning
var _last: Vector3 = Vector3.ZERO  # the velocity of the tick before
var _stood: bool = true  # stood still since the last start
var _turning: bool = false  # in a sharp turn that has been noticed
var _since: float = INF  # seconds since the last puff


func _init(tuning: FeelTuning) -> void:
	_tuning = tuning


## Takes in one tick and says what puff it makes. `velocity` is how the player really moved over the
## ground, `held` the direction asked for, `running_speed` the speed they would run at, and `on_foot`
## false in the air and during a sidestep.
func advance(delta: float, velocity: Vector3, held: Vector3, running_speed: float, on_foot: bool) -> Puff:
	_since += delta
	var before: Vector3 = _last
	_last = velocity
	if not on_foot:
		_last = Vector3.ZERO
		_stood = false
		_turning = false
		return Puff.NONE
	var least: float = running_speed * _tuning.dust_least_speed
	var speed: float = velocity.length()
	var asked: bool = held != Vector3.ZERO
	var puff: Puff = Puff.NONE

	# Against the velocity of the tick before: this tick has already begun to turn it.
	var sharp: bool = asked and before.length() >= least \
			and rad_to_deg(before.angle_to(held)) >= _tuning.dust_turn_deg - 0.01
	if sharp and not _turning:
		puff = Puff.TURN
	elif not asked and before.length() >= least and speed < least:
		puff = Puff.STOP
	elif _stood and speed >= least and speed > 0.0:
		puff = Puff.START
	_turning = sharp
	_stood = speed < running_speed * STANDING or (_stood and speed < least)

	if puff == Puff.NONE or _since < _tuning.dust_least_gap:
		return Puff.NONE
	_since = 0.0
	return puff


## Something else made a puff.
func made() -> void:
	_since = 0.0


## Forgets everything, for a player who has been moved.
func reset() -> void:
	_last = Vector3.ZERO
	_stood = true
	_turning = false
	_since = INF
