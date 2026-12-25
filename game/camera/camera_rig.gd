class_name CameraRig
extends Node3D
## The third-person camera. This node is the yaw pivot and follows the player at shoulder height;
## under it are the pitch pivot, a spring arm that stops at walls, and the camera.
##
## It works per drawn frame, not per physics tick, so the mouse is never a tick late: physics
## interpolation is off for the rig, and it follows the player's interpolated position instead.
## F.2's lock-on can steer it by calling look() each frame in place of the mouse.

## The arm's sphere must be thinner than the player's capsule (0.35 m), or it would start inside
## the wall a player is hugging.
const MAX_ARM_RADIUS: float = 0.3

@export var target: Player

## False while something else (a released mouse, a menu) has the mouse.
var mouse_enabled: bool = true
## Radians. 0 looks along -Z.
var yaw: float = 0.0
## Degrees. Negative looks down on the player.
var pitch_deg: float = 0.0

@onready var _pitch_pivot: Node3D = $PitchPivot
@onready var _arm: SpringArm3D = $PitchPivot/Arm
@onready var _camera: Camera3D = $PitchPivot/Arm/Camera

var _tuning: FeelTuning = FeelTuning.load_shared()
var _sphere: SphereShape3D = SphereShape3D.new()
var _zoom_offset: float = 0.0  # what the wheel has added to the tuned distance
var _seen_distance: float = 0.0  # the tuned distance last frame, to notice a tuning change
var _distance: float = 0.0     # gliding toward wanted_distance()
var _pulled_in: float = 0.0    # how much of _distance walls are taking away
var _last_follow_point: Vector3 = Vector3.ZERO  # where the followed point was last frame


func _ready() -> void:
	if target == null:
		# Opened on its own, with nobody to follow.
		set_process(false)
		set_process_unhandled_input(false)
		return
	_arm.shape = _sphere
	_arm.add_excluded_object(target.get_rid())
	# The arm normally casts once per physics tick, which would let the camera swing through a wall
	# between ticks. _cast_arm() does it every frame instead.
	_arm.set_physics_process_internal(false)
	reset_behind_target()


func _unhandled_input(event: InputEvent) -> void:
	if not mouse_enabled:
		return
	if event is InputEventMouseMotion:
		var moved: Vector2 = (event as InputEventMouseMotion).screen_relative * _tuning.mouse_sensitivity
		look(yaw - deg_to_rad(moved.x), pitch_deg - moved.y)
	elif event.is_action_pressed(&"camera_zoom_in"):
		zoom(-_tuning.camera_zoom_step)
	elif event.is_action_pressed(&"camera_zoom_out"):
		zoom(_tuning.camera_zoom_step)


func _process(delta: float) -> void:
	look(yaw, pitch_deg)  # the pitch limits may have been tuned
	_notice_tuned_distance()
	_distance = CameraMath.smooth_float(_distance, wanted_distance(), _tuning.camera_zoom_speed, delta)
	_pulled_in = CameraMath.smooth_float(_pulled_in, 0.0, _tuning.camera_return_speed, delta)
	var from: Vector3 = _last_follow_point
	_last_follow_point = _follow_point()
	_place(CameraMath.follow_vector3(global_position, from, _last_follow_point,
			_tuning.camera_follow_speed, _tuning.camera_height_follow_speed, delta))


## Points the camera. The one place the yaw and pitch are set.
func look(new_yaw: float, new_pitch_deg: float) -> void:
	yaw = wrapf(new_yaw, -PI, PI)
	pitch_deg = CameraMath.clamp_pitch(new_pitch_deg, _tuning.pitch_min_deg, _tuning.pitch_max_deg)
	rotation = Vector3(0.0, yaw, 0.0)
	_pitch_pivot.rotation = Vector3(deg_to_rad(pitch_deg), 0.0, 0.0)
	target.view_yaw = yaw


## Moves the camera out (positive) or in by `metres`, within the limits.
func zoom(metres: float) -> void:
	_zoom_offset = _clamp_distance(wanted_distance() + metres) - _tuning.camera_distance


## The distance the camera wants when nothing is in the way, always within the tuned limits.
func wanted_distance() -> float:
	return _clamp_distance(_tuning.camera_distance + _zoom_offset)


## Behind the player at the default pitch, with no easing. The wheel's zoom stays. If the player has
## just been moved, call it inside the same physics tick.
func reset_behind_target() -> void:
	_notice_tuned_distance()
	look(target.facing_yaw, _tuning.camera_start_pitch_deg)
	snap()


## Goes straight to where the camera wants to be, with no easing.
func snap() -> void:
	_distance = wanted_distance()
	_pulled_in = 0.0
	_last_follow_point = _follow_point()
	_place(_last_follow_point)


## Tuning the default distance (the F1 panel) starts from that distance: the wheel's offset goes.
func _notice_tuned_distance() -> void:
	if _tuning.camera_distance != _seen_distance:
		_seen_distance = _tuning.camera_distance
		_zoom_offset = 0.0


## What the camera follows: the character as drawn, which eases over steps.
func _follow_point() -> Vector3:
	return target.drawn_position() + Vector3.UP * _tuning.camera_height


## The same point over the player's body. The body fits where it stands, so this is always clear of
## walls and ceilings; the drawn character can be a step above or below it.
func _clear_point() -> Vector3:
	return target.get_global_transform_interpolated().origin + Vector3.UP * _tuning.camera_height


func _clamp_distance(distance: float) -> float:
	# Someone may tune the minimum above the maximum.
	return CameraMath.clamp_distance(distance,
			minf(_tuning.camera_distance_min, _tuning.camera_distance_max),
			maxf(_tuning.camera_distance_min, _tuning.camera_distance_max))


func _place(pivot: Vector3) -> void:
	_camera.fov = _tuning.camera_fov
	_sphere.radius = clampf(_tuning.camera_collision_margin, _near_plane_reach(), MAX_ARM_RADIUS)
	# The pivot trails the player, so round a corner it could cut through the corner. Stop it there.
	var from: Vector3 = _clear_point()
	global_position = from + (pivot - from) * _clear_fraction(from, pivot)
	var hit: float = _cast_arm(_distance - _pulled_in)
	_pulled_in = maxf(_distance - hit, 0.0)
	_fade_target()


## Runs the spring arm now, up to `length` metres. It puts the camera at its end. Returns how far
## it got.
func _cast_arm(length: float) -> float:
	_arm.spring_length = maxf(length, 0.0)
	_arm.notification(NOTIFICATION_INTERNAL_PHYSICS_PROCESS)
	return _arm.get_hit_length()


## How much of the way from `from` to `to` the arm's sphere can go before it touches the world.
func _clear_fraction(from: Vector3, to: Vector3) -> float:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _sphere
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = to - from
	query.collision_mask = _arm.collision_mask
	return get_world_3d().direct_space_state.cast_motion(query)[0]


## Distance from the camera to the furthest corner of its near plane. The sphere must hold it.
func _near_plane_reach() -> float:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var half_height: float = _camera.near * tan(deg_to_rad(_camera.fov) * 0.5)
	var half_width: float = half_height * size.x / maxf(size.y, 1.0)
	return Vector3(half_width, half_height, _camera.near).length() + 0.01


func _fade_target() -> void:
	var feet: Vector3 = target.drawn_position()
	var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
			_camera.global_position, feet + Vector3.UP * 0.2, feet + Vector3.UP * 1.7)
	var gap: float = _camera.global_position.distance_to(nearest)
	var hidden_at: float = _tuning.camera_fade_end
	var solid_at: float = maxf(_tuning.camera_fade_start, hidden_at + 0.01)
	target.set_fade(clampf(inverse_lerp(solid_at, hidden_at, gap), 0.0, 1.0))
