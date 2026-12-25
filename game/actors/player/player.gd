class_name Player
extends CharacterBody3D
## The player's body: input, walking, sidestepping, jumping. The rules are in game/rules and
## BodyMover moves the capsule; this puts them together and tells the model what happened.
##
## The capsule never turns. `facing_yaw` is the way the character faces, and the model shows it.

## The feet have left the ground: by a jump, or (false) by going off an edge.
signal took_off(by_jump: bool)
## The feet are back on the ground, after falling at `fall_speed` m/s. It follows every took_off,
## unless F5 comes first.
signal landed(fall_speed: float)

## Multiplies the base move speed. Later set by stats, buffs and slows; for now the F1 panel sets
## it. F5 leaves it alone.
var speed_modifier: float = 1.0
## The camera's yaw in radians. Movement input is relative to it. The camera rig sets it.
var view_yaw: float = 0.0
## The way the character faces, in radians about +Y (0 faces -Z).
var facing_yaw: float = 0.0

@onready var _model: CharacterModel = $Model
@onready var _effects: FootEffects = $Effects
@onready var _shape: CollisionShape3D = $Shape

var _tuning: FeelTuning = FeelTuning.load_shared()
var _sidestep: Sidestep = Sidestep.new(_tuning)
var _sidestep_requested: bool = false
var _jump: Jump = Jump.new(_tuning)
var _height: HeightEase = HeightEase.new(_tuning)
var _bend: LandingBend = LandingBend.new(_tuning)
var _mover: BodyMover = null
var _velocity_over_ground: Vector3 = Vector3.ZERO  # what the last tick really did, horizontal
var _walk_velocity: Vector3 = Vector3.ZERO  # horizontal, over the ground
var _turning: float = 0.0  # MovementRules.turn_share of the turn being made


func _ready() -> void:
	_mover = BodyMover.new(self, (_shape.shape as CapsuleShape3D).radius, _tuning)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sidestep"):
		request_sidestep()
	elif event.is_action_pressed(&"jump"):
		request_jump()


func _physics_process(delta: float) -> void:
	var from: Vector3 = global_position
	_mover.look()
	var was_grounded: bool = _mover.grounded
	var held: Vector3 = MovementRules.camera_relative_direction(
			Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back"), view_yaw)

	# A sidestep needs a foot on the ground. A press in the air is dropped, not saved up.
	if _sidestep_requested and was_grounded:
		_sidestep.try_start(held, facing_direction(), speed_modifier)
	_sidestep_requested = false

	var step_velocity: Vector3 = _sidestep.advance(delta)
	var stepped: bool = _sidestep.step_share > 0.0
	var climb: float = _jump.advance(delta, was_grounded, not stepped)
	var in_air: bool = _jump.started or not was_grounded
	# Recovering from a sidestep slows the player down, on the ground and in the air.
	var modifier: float = speed_modifier * _sidestep.walk_share()
	var top_speed: float = MovementRules.effective_speed(_tuning.move_speed, modifier)
	# On the tick a step ends, the rest of the tick is walking at the velocity it hands over.
	var exit_velocity: Vector3 = Locomotion.step_exit_velocity(_sidestep.step_direction, held, top_speed)
	var horizontal: Vector3 = step_velocity + exit_velocity * (1.0 - _sidestep.step_share)
	if stepped:
		_turning = 0.0
	else:
		_turning = MovementRules.turn_share(_walk_velocity, held, top_speed, _turning)
		horizontal = MovementRules.next_velocity(_walk_velocity, held, _tuning, modifier, delta, _turning, in_air)
		facing_yaw = MovementRules.turn_toward(facing_yaw, held, _tuning.turn_speed_deg, delta)

	if in_air:
		_mover.fly(horizontal, climb, delta, top_speed)
	else:
		_mover.walk(horizontal, delta, top_speed)

	if stepped:
		_walk_velocity = exit_velocity
	elif _mover.blocked:
		_turning = 0.0  # the wall has taken the velocity that was being turned
		_walk_velocity = _mover.flat_velocity.limit_length(horizontal.length())
	else:
		_walk_velocity = horizontal
	_velocity_over_ground = Vector3(global_position.x - from.x, 0.0, global_position.z - from.z) / delta

	_height.advance(delta)
	if absf(_mover.step_rise) > StepRules.SLACK:
		_height.moved(_mover.step_rise)
	_bend.advance(delta)
	_tell(was_grounded, climb)
	_model.update_motion(ground_speed(), facing_yaw, _sidestep, is_grounded(), _height.offset - _bend.depth, vertical_speed())
	_effects.follow(delta, _velocity_over_ground, held, MovementRules.effective_speed(_tuning.move_speed, speed_modifier),
			_mover.floor_normal(), is_grounded() and not in_air, stepped)


## Says when the feet leave the ground and come back to it. `climb` is the vertical velocity that the
## last move asked for.
func _tell(was_grounded: bool, climb: float) -> void:
	if _jump.started or (was_grounded and not is_grounded()):
		took_off.emit(_jump.started)
	if is_grounded():
		var fall_speed: float = _jump.land()
		if _jump.started or not was_grounded:
			_bend.land(fall_speed)
			landed.emit(fall_speed)
	elif _mover.hit_ceiling():
		_jump.stop_rising()
	elif climb < 0.0 and velocity.y > climb + StepRules.SLACK:
		_jump.slow_fall(-velocity.y)  # sliding down over something
	velocity = Vector3(_walk_velocity.x, _jump.speed, _walk_velocity.z)


## Asks for a sidestep on the next physics tick.
func request_sidestep() -> void:
	_sidestep_requested = true


## Asks for a jump. It counts for a moment (jump_buffer_time) if the player can't jump at once.
func request_jump() -> void:
	_jump.press()


## Whether the player stands on something, the edge of a step included. Use it instead of
## is_on_floor(), which only knows about flat enough contacts.
func is_grounded() -> bool:
	return _mover.grounded


## How fast the player rises, in m/s. Negative is falling, and 0 is on the ground.
func vertical_speed() -> float:
	return _jump.speed


func is_sidestepping() -> bool:
	return _sidestep.is_stepping()


## The way the character faces, as a unit vector on the ground plane.
func facing_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, facing_yaw)


## How fast the player really moved over the ground in the last tick, in m/s. Pushing against a
## wall is 0.
func ground_speed() -> float:
	return _velocity_over_ground.length()


## Where the character is drawn, at the feet, between two ticks. It eases over steps, which the
## body goes up at once. The knee-bend of a landing is left out, so the camera doesn't dip with it.
func drawn_position() -> Vector3:
	var bend: float = lerpf(_bend.last_depth, _bend.depth, Engine.get_physics_interpolation_fraction())
	return _model.get_global_transform_interpolated().origin + Vector3.UP * bend


## Fades the character when the camera is too close to it: 0 is solid, 1 is hidden.
func set_fade(amount: float) -> void:
	_model.set_fade(amount)


## Puts the player at `start`, facing the way it points, standing still with no sidestep or jump.
## Keeps the speed modifier. Call it inside a physics tick: only then does the drawn position follow
## at once, which the camera needs.
func reset_to(start: Transform3D) -> void:
	global_position = start.origin
	facing_yaw = start.basis.get_euler().y
	velocity = Vector3.ZERO
	_walk_velocity = Vector3.ZERO
	_turning = 0.0
	_sidestep = Sidestep.new(_tuning)
	_sidestep_requested = false
	_jump.reset()
	_height.reset()
	_bend.reset()
	_effects.clear()
	_mover.reset()
	_velocity_over_ground = Vector3.ZERO
	_model.reset_pose(facing_yaw)
	reset_physics_interpolation()
