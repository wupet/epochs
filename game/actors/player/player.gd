class_name Player
extends CharacterBody3D
## The player's body: input, walking, sidestepping, gravity. The rules are in game/rules; this
## moves the capsule by them and tells the model what happened.
##
## The capsule never turns. `facing_yaw` is the way the character faces, and the model shows it.

## How far above and below the player's feet to look for the face they stand on, in metres.
const FACE_REACH: float = 0.3

## Multiplies the base move speed. Later set by stats, buffs and slows; for now the F1 panel sets
## it. F5 leaves it alone.
var speed_modifier: float = 1.0
## The camera's yaw in radians. Movement input is relative to it. The camera rig sets it.
var view_yaw: float = 0.0
## The way the character faces, in radians about +Y (0 faces -Z).
var facing_yaw: float = 0.0

@onready var _model: CharacterModel = $Model
@onready var _shape: CollisionShape3D = $Shape

var _tuning: FeelTuning = FeelTuning.load_shared()
var _sidestep: Sidestep = Sidestep.new(_tuning)
var _sidestep_requested: bool = false
var _walk_velocity: Vector3 = Vector3.ZERO  # horizontal, over the ground
var _turning: float = 0.0  # MovementRules.turn_share of the turn being made


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sidestep"):
		request_sidestep()


func _physics_process(delta: float) -> void:
	var held: Vector3 = MovementRules.camera_relative_direction(
			Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back"), view_yaw)

	# A sidestep needs a foot on the ground. A press in the air is dropped, not saved up.
	if _sidestep_requested and is_on_floor():
		_sidestep.try_start(held, facing_direction(), speed_modifier)
	_sidestep_requested = false

	var step_velocity: Vector3 = _sidestep.advance(delta)
	var stepped: bool = _sidestep.step_share > 0.0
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
		horizontal = MovementRules.next_velocity(_walk_velocity, held, _tuning, modifier, delta, _turning)
		facing_yaw = MovementRules.turn_toward(facing_yaw, held, _tuning.turn_speed_deg, delta)

	var push: Vector3 = horizontal
	var fall: float = velocity.y - _tuning.gravity * delta
	if is_on_floor():
		var contact: Vector3 = get_floor_normal()
		# On a slope the capsule's round bottom touches uphill of its middle, and gets to the top first.
		var touching: Vector3 = Vector3(-contact.x, 0.0, -contact.z) * (_shape.shape as CapsuleShape3D).radius
		push = MovementRules.slope_velocity(horizontal, MovementRules.slope_normal(
				contact, _face_below(Vector3.ZERO), _face_below(touching + horizontal * delta)))
		fall = 0.0
	velocity = Vector3(push.x, fall, push.z)
	move_and_slide()

	if stepped:
		_walk_velocity = exit_velocity
	elif is_on_wall():
		_turning = 0.0  # the wall has taken the velocity that was being turned
		_walk_velocity = Vector3(velocity.x, 0.0, velocity.z).limit_length(horizontal.length())
	else:
		_walk_velocity = horizontal
	_model.update_motion(ground_speed(), facing_yaw, _sidestep, is_on_floor())


## The normal of the face under the player's middle, moved by `offset`, or Vector3.ZERO if there is
## none within a step's height.
func _face_below(offset: Vector3) -> Vector3:
	var from: Vector3 = global_position + offset + Vector3.UP * FACE_REACH
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * FACE_REACH * 2.0, collision_mask)
	return get_world_3d().direct_space_state.intersect_ray(ray).get("normal", Vector3.ZERO) as Vector3


## Asks for a sidestep on the next physics tick.
func request_sidestep() -> void:
	_sidestep_requested = true


func is_sidestepping() -> bool:
	return _sidestep.is_stepping()


## The way the character faces, as a unit vector on the ground plane.
func facing_direction() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, facing_yaw)


## How fast the player really moved over the ground in the last tick, in m/s. Pushing against a
## wall is 0.
func ground_speed() -> float:
	var real: Vector3 = get_real_velocity()
	return Vector2(real.x, real.z).length()


## Fades the character when the camera is too close to it: 0 is solid, 1 is hidden.
func set_fade(amount: float) -> void:
	_model.set_fade(amount)


## Puts the player at `start`, facing the way it points, standing still with no sidestep running.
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
	_model.reset_pose(facing_yaw)
	reset_physics_interpolation()
