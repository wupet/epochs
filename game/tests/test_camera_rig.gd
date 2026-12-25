extends SceneTest
## The camera in the real arena: it never shows the inside or the far side of anything solid, it
## keeps up with the player, and the mouse and wheel work.

const GAP: float = 0.36  # a capsule's radius, just clear of the surface

## Calls `hook` every drawn frame: before the camera moves for a negative priority, after it for a
## positive one.
class FrameHook extends Node:
	var hook: Callable

	func _init(priority: int) -> void:
		process_priority = priority

	func _process(_delta: float) -> void:
		hook.call()


var _bad: Array[String] = []
var _frames: int = 0
var _where: String = ""
var _turn_per_frame: float = 0.0


func before_each() -> void:
	await super.before_each()
	_bad.clear()
	_frames = 0


func _near_plane_corners() -> Array[Vector3]:
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var up: float = camera.near * tan(deg_to_rad(camera.fov) * 0.5)
	var right: float = up * size.x / size.y
	var out: Array[Vector3] = [camera.global_position]
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		out.append(camera.global_transform * Vector3(corner.x * right, corner.y * up, -camera.near))
	return out


func _is_inside_a_solid(point: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group("solid"):
		var shape: CollisionShape3D = node.get_node("Shape") as CollisionShape3D
		if not shape.shape is BoxShape3D:
			continue
		var local: Vector3 = shape.global_transform.affine_inverse() * point
		if AABB((shape.shape as BoxShape3D).size * -0.5, (shape.shape as BoxShape3D).size).has_point(local):
			return true
	var here: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()  # the rocks
	here.position = point
	here.collision_mask = 1
	return not player.get_world_3d().direct_space_state.intersect_point(here, 1).is_empty()


## Notes a problem if the near plane is inside a solid, or a solid is between it and the player.
## With `trailing`, the line goes by way of the point the camera orbits: that point can trail metres
## behind, and then the camera may look past a pillar at the player without having gone through it.
func _check_camera(label: String, trailing: bool = false) -> void:
	var head: Vector3 = player.get_global_transform_interpolated().origin + Vector3.UP * tuning.camera_height
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if trailing:
		var pivot_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(head, rig.global_position, 1)
		if _is_inside_a_solid(rig.global_position) or not space.intersect_ray(pivot_ray).is_empty():
			_bad.append("%s: orbiting a point behind a solid" % label)
			return
		head = rig.global_position
	for corner: Vector3 in _near_plane_corners():
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(head, corner, 1)
		ray.hit_from_inside = true
		if _is_inside_a_solid(corner):
			_bad.append("%s: inside a solid at %s" % [label, corner])
			return
		if not space.intersect_ray(ray).is_empty():
			_bad.append("%s: behind a solid at %s" % [label, corner])
			return


func _spots() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {
		"north wall": Vector3(5, 0, -20 + GAP), "south wall": Vector3(5, 0, 20 - GAP),
		"east wall": Vector3(20 - GAP, 0, 5), "west wall": Vector3(-20 + GAP, 0, -5),
		"corner": Vector3(-20 + GAP, 0, 20 - GAP),
		"inner wall, north": Vector3(-3, 0, -3.25 - GAP), "inner wall, south": Vector3(-3, 0, -2.75 + GAP),
		"inner wall, end": Vector3(2 + GAP, 0, -3),
		"between the pair": Vector3(-12, 0, 10),
		"pillar and wall": Vector3(-19.5, 0, 4.5 + GAP),
		"ledge, north": Vector3(14, 0, -13 - GAP), "ledge, south": Vector3(14, 0, -7 + GAP),
		"ledge, east": Vector3(18 + GAP, 0, -10), "on the ledge edge": Vector3(17.9, 2, -10),
		"ramp, low": Vector3(5.5, tan(deg_to_rad(20.0)) * (5.5 - 4.505) + 0.03, -10),
		"ramp, middle": Vector3(7.25, 1.03, -10),
		"ramp, high side": Vector3(9.5, tan(deg_to_rad(20.0)) * (9.5 - 4.505) + 0.03, -8.1),
		"beside the ramp": Vector3(7.25, 0, -8 + GAP),
		"open floor": OPEN_FLOOR,
		"between the platforms": Vector3(13.15, 0, 0), "on a step": Vector3(7.4, 0.2, 0),
		"on the platform's edge": Vector3(11.5, 0.9, 0), "low wall": Vector3(-15, 0, -8.8 + GAP),
		"beside a high rock": Vector3(-15.4, 0, -4.35),
	}
	for pillar: String in ["PillarFar", "PillarCentre", "PillarPair1", "PillarPair2", "PillarByWall"]:
		var at: Vector3 = (main.get_node("Arena/" + pillar) as Node3D).global_position * Vector3(1, 0, 1)
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			if pillar == "PillarByWall" and side == Vector3.LEFT:
				continue  # the gap to the wall is too narrow to stand in
			out["%s %s" % [pillar, side]] = at + side * (0.5 + GAP)
	return out


func test_the_camera_never_goes_into_or_behind_anything_solid() -> void:
	player.set_physics_process(false)  # hold it exactly in place
	var spots: Dictionary[String, Vector3] = _spots()
	for spot: String in spots:
		_bad.clear()
		await stand(spots[spot])
		assert_lt(flat_distance(rig.global_position, spots[spot]), 0.01, "the camera is at %s" % spot)
		for distance: float in [tuning.camera_distance_min, 4.5, tuning.camera_distance_max]:
			tuning.camera_distance = distance
			for pitch: float in [tuning.pitch_min_deg, -30.0, -10.0, 0.0, tuning.pitch_max_deg]:
				for yaw_deg: int in range(0, 360, 6):
					rig.look(deg_to_rad(yaw_deg), pitch)
					rig.snap()
					_check_camera("yaw %d pitch %s distance %s" % [yaw_deg, pitch, distance])
		assert_eq(_bad.size(), 0, "%s: %s" % [spot, "" if _bad.is_empty() else _bad[0]])


## Turns the camera by _turn_per_frame before every drawn frame, and checks the frame after the camera has moved.
func _orbit_and_check(trailing: bool = false) -> void:
	var turn: FrameHook = FrameHook.new(-100)
	turn.hook = func() -> void: rig.look(rig.yaw + _turn_per_frame, rig.pitch_deg)
	main.add_child(turn)
	var check: FrameHook = FrameHook.new(100)
	check.hook = func() -> void:
		_frames += 1
		_check_camera("%s, player at %s" % [_where, player.global_position], trailing)
	main.add_child(check)


## Runs and sidesteps past everything that can get between the camera and the player.
func _tour() -> void:
	# x, y, z of the start and the way the player faces, in degrees.
	var legs: Dictionary[String, Vector4] = {
		"round a pillar": Vector4(4.0 + 0.5 + GAP, 0.0, 9.5, 0.0),
		"other side of the pillar": Vector4(4.0 - 0.5 - GAP, 0.0, 6.5, 180.0),
		"between the pair": Vector4(-12.0, 0.0, 13.0, 0.0),
		"up the ramp": Vector4(2.5, 0.0, -8.5, -90.0),
		"beside the ramp": Vector4(4.0, 0.0, -8.0 + GAP, -90.0),
		"off the ledge, east": Vector4(15.0, 2.0, -10.0, -90.0),
		"off the ledge, south": Vector4(14.0, 2.0, -9.0, 180.0),
		"into the south wall": Vector4(0.0, 0.0, 17.5, 180.0),
		"into the inner wall": Vector4(-3.0, 0.0, -1.0, 0.0),
		"round the inner wall's end": Vector4(2.0 + GAP, 0.0, -1.0, 0.0),
		"up the steps": Vector4(6.0, 0.0, 1.0, -90.0),
		"down the steps": Vector4(10.0, 0.9, -1.0, 90.0),
		"over the rocks": Vector4(-13.3, 0.0, 0.5, 0.0),
	}
	for leg: String in legs:
		_where = leg
		var at: Vector4 = legs[leg]
		await stand(Vector3(at.x, at.y, at.z), at.w)
		hold(&"move_forward")
		for i: int in range(4):
			player.request_sidestep()
			await ticks(20)
		release_all()
		player.request_sidestep()  # backwards, off whatever it ran into
		await ticks(20)


func test_the_camera_stays_clear_while_running_and_stepping() -> void:
	player.speed_modifier = 1.5
	_orbit_and_check()
	for turn: float in [0.03, -0.12]:
		_turn_per_frame = turn
		await _tour()
	assert_gt(_frames, 200, "frames were checked")
	assert_eq(_bad.size(), 0, "" if _bad.is_empty() else "%d frames, first %s" % [_bad.size(), _bad[0]])


func test_the_camera_stays_clear_with_extreme_tuning() -> void:
	tuning.move_speed = 12.0
	tuning.sidestep_distance = 6.0
	tuning.camera_follow_speed = 1.0
	tuning.camera_height = 0.5
	tuning.camera_fov = 100.0
	tuning.camera_collision_margin = 0.1
	tuning.camera_return_speed = 20.0
	tuning.camera_distance = 12.0
	tuning.camera_distance_max = 20.0
	tuning.camera_start_pitch_deg = 5.0
	player.speed_modifier = 1.5
	_turn_per_frame = 0.05
	_orbit_and_check(true)
	await _tour()
	assert_gt(_frames, 100, "frames were checked")
	assert_eq(_bad.size(), 0, "" if _bad.is_empty() else "%d frames, first %s" % [_bad.size(), _bad[0]])


func test_a_trailing_camera_does_not_cut_through_a_corner() -> void:
	# With a very soft follow, the point the camera orbits can be left on the far side of a pillar.
	tuning.camera_follow_speed = 1.0
	player.set_physics_process(false)
	await stand(Vector3(4.0 + 0.5 + GAP, 0.0, 8.0), -90.0)  # the camera looks along +X
	rig.global_position = Vector3(3.0, tuning.camera_height, 8.0)
	rig._process(0.001)
	_check_camera("pivot left behind PillarCentre")
	assert_eq(_bad.size(), 0, "" if _bad.is_empty() else _bad[0])


func test_the_drawn_camera_keeps_the_player_near_the_centre() -> void:
	tuning.camera_follow_speed = 25.0
	await stand(Vector3(-6.0, 0.0, 18.0))
	player.speed_modifier = 1.5
	var lag: Array[float] = [0.0]
	var frame: FrameHook = FrameHook.new(100)
	frame.hook = func() -> void:
		lag[0] = maxf(lag[0], flat_distance(rig.global_position, player.get_global_transform_interpolated().origin))
	main.add_child(frame)
	hold(&"move_forward")
	await ticks(60)
	assert_almost_eq(player.ground_speed(), 7.5, 0.02)
	assert_gt(lag[0], 0.05, "the follow is smoothed")
	assert_lt(lag[0], 7.5 / 25.0 + 0.01, "it never trails by more than speed / follow speed")
	assert_gt(lag[0], 7.5 / 25.0 - 0.01, "nor by less, at whatever frame rate this runs")


func test_a_wall_pulls_the_camera_in_at_once_and_lets_it_out_gently() -> void:
	tuning.camera_distance = 4.5
	await stand(OPEN_FLOOR)
	await get_tree().process_frame
	assert_almost_eq(camera.position.z, 4.5, 0.01, "full distance in the open")
	player.set_physics_process(false)
	player.reset_to(Transform3D(Basis.IDENTITY, Vector3(5, 0, 18)))
	rig.global_position = Vector3(5, tuning.camera_height, 18)
	rig._last_follow_point = rig.global_position  # it was there last frame too
	rig._process(0.001)
	assert_lt(camera.position.z, 2.3, "pulled in within one frame")
	var pulled: float = camera.position.z
	rig.look(PI, 0.0)  # nothing behind the camera now
	rig._process(0.016)
	assert_between(camera.position.z, pulled, pulled + 0.3, "no snap back out")
	for i: int in range(300):
		rig._process(0.016)
	assert_almost_eq(camera.position.z, 4.5, 0.05, "back to the full distance")


func test_the_distance_stays_inside_the_limits() -> void:
	await stand(OPEN_FLOOR)
	for i: int in range(40):
		rig.zoom(1.0)
	assert_eq(rig.wanted_distance(), tuning.camera_distance_max)
	rig.zoom(-1.0)
	assert_almost_eq(rig.wanted_distance(), tuning.camera_distance_max - 1.0, 0.001, "no wind-up past the limit")
	for i: int in range(40):
		rig.zoom(-1.0)
	assert_eq(rig.wanted_distance(), tuning.camera_distance_min)
	tuning.camera_distance_min = 6.0
	tuning.camera_distance_max = 3.0
	assert_between(rig.wanted_distance(), 3.0, 6.0, "minimum tuned above the maximum")


func test_the_character_hides_when_the_camera_is_pushed_into_it() -> void:
	var body: MeshInstance3D = player.get_node("Model/Body/Armature/Skeleton3D/SuperHero_Male") as MeshInstance3D
	await stand(OPEN_FLOOR)
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "solid in the open")
	await stand(Vector3(5, 0, 20 - GAP))
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "hidden against a wall")
	await stand(OPEN_FLOOR)
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "solid again")


func _move_mouse(by: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = by
	event.screen_relative = by
	get_viewport().push_input(event)


func test_the_mouse_turns_the_camera_at_once_and_only_while_captured() -> void:
	await stand(OPEN_FLOOR)
	mouse.capture()
	_move_mouse(Vector2(100, 0))
	var turned: float = deg_to_rad(-100.0 * tuning.mouse_sensitivity)
	assert_almost_eq(rig.global_rotation.y, turned, 0.0001, "turned before any physics tick")
	assert_almost_eq(player.view_yaw, turned, 0.0001, "and so did the movement direction")
	_move_mouse(Vector2(0, 100000))
	assert_almost_eq(rig.pitch_deg, tuning.pitch_min_deg, 0.001, "mouse down looks down, to the limit")
	mouse.release()
	_move_mouse(Vector2(100, 0))
	assert_almost_eq(rig.global_rotation.y, turned, 0.0001, "released: no orbit")


## How far the camera is from the point it orbits.
func _camera_distance() -> float:
	return camera.global_position.distance_to(rig.global_position)


func _wait_frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().process_frame


func test_the_start_gives_the_camera_its_full_distance_with_room_to_zoom_out() -> void:
	await _wait_frames(10)
	assert_almost_eq(_camera_distance(), tuning.camera_distance, 0.01, "full distance at the start")
	rig.zoom(tuning.camera_distance_max)
	await _wait_frames(120)
	assert_almost_eq(_camera_distance(), tuning.camera_distance_max, 0.01, "and zooming out works from the start")


func test_after_f5_the_camera_has_its_full_distance_and_can_zoom_out_to_the_maximum() -> void:
	await stand(OPEN_FLOOR)
	rig.zoom(1.5)
	var event: InputEventAction = InputEventAction.new()
	event.action = &"reset_arena"
	event.pressed = true
	get_viewport().push_input(event)
	await ticks(2)
	await _wait_frames(10)
	assert_almost_eq(_camera_distance(), tuning.camera_distance + 1.5, 0.01, "the zoom is kept, with nothing in the way")
	rig.zoom(tuning.camera_distance_max)
	await _wait_frames(120)
	assert_almost_eq(_camera_distance(), tuning.camera_distance_max, 0.01, "8 m from the start point")
