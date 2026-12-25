extends SceneTest
## The camera in the real arena: it never shows the inside or the far side of anything solid, it
## keeps up with the player, and the mouse and wheel work.

const GAP: float = 0.36  # a capsule's radius, just clear of the surface

## Calls `check` at the end of every drawn frame, after the camera has moved.
class FrameCheck extends Node:
	var check: Callable

	func _init() -> void:
		process_priority = 100

	func _process(_delta: float) -> void:
		check.call()


var _bad: Array[String] = []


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
		var local: Vector3 = shape.global_transform.affine_inverse() * point
		if AABB((shape.shape as BoxShape3D).size * -0.5, (shape.shape as BoxShape3D).size).has_point(local):
			return true
	return false


## Notes a problem if the near plane is inside a solid, or a solid is between it and the player.
func _check_camera(label: String) -> void:
	var head: Vector3 = player.get_global_transform_interpolated().origin + Vector3.UP * tuning.camera_height
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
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
		player.reset_to(Transform3D(Basis.IDENTITY, spots[spot]))
		for distance: float in [tuning.camera_distance_min, 4.5, tuning.camera_distance_max]:
			tuning.camera_distance = distance
			for pitch: float in [tuning.pitch_min_deg, -30.0, -10.0, 0.0, tuning.pitch_max_deg]:
				for yaw_deg: int in range(0, 360, 6):
					rig.look(deg_to_rad(yaw_deg), pitch)
					rig.snap()
					_check_camera("yaw %d pitch %s distance %s" % [yaw_deg, pitch, distance])
		assert_eq(_bad.size(), 0, "%s: %s" % [spot, "" if _bad.is_empty() else _bad[0]])


func test_the_camera_stays_clear_while_running_and_stepping_round_pillars() -> void:
	var frame: FrameCheck = FrameCheck.new()
	frame.check = func() -> void:
		rig.look(rig.yaw + 0.03, rig.pitch_deg)
		_check_camera("player at %s" % player.global_position)
	player.speed_modifier = 1.5
	stand(Vector3(4.0 + 0.5 + GAP, 0.0, 9.5))
	main.add_child(frame)
	hold(&"move_forward")
	# The camera keeps turning, so the run curls round against PillarCentre and past it.
	for i: int in range(12):
		player.request_sidestep()
		await ticks(25)
		if i % 4 == 3:
			stand(Vector3(4.0 - 0.5 - GAP, 0.0, 9.5), 90.0 * i)
	assert_eq(_bad.size(), 0, "" if _bad.is_empty() else "%d frames, first %s" % [_bad.size(), _bad[0]])


func test_a_trailing_camera_does_not_cut_through_a_corner() -> void:
	# With a very soft follow, the point the camera orbits can be left on the far side of a pillar.
	tuning.camera_follow_speed = 1.0
	player.set_physics_process(false)
	stand(Vector3(4.0 + 0.5 + GAP, 0.0, 8.0), -90.0)  # the camera looks along +X
	rig.global_position = Vector3(3.0, tuning.camera_height, 8.0)
	rig._process(0.001)
	_check_camera("pivot left behind PillarCentre")
	assert_eq(_bad.size(), 0, "" if _bad.is_empty() else _bad[0])


func test_the_drawn_camera_keeps_the_player_near_the_centre() -> void:
	tuning.camera_follow_speed = 25.0
	stand(Vector3(-6.0, 0.0, 18.0))
	player.speed_modifier = 1.5
	var lag: Array[float] = [0.0]
	var frame: FrameCheck = FrameCheck.new()
	frame.check = func() -> void:
		lag[0] = maxf(lag[0], flat_distance(rig.global_position, player.get_global_transform_interpolated().origin))
	main.add_child(frame)
	hold(&"move_forward")
	await ticks(60)
	assert_almost_eq(player.ground_speed(), 7.5, 0.02)
	assert_gt(lag[0], 0.05, "the follow is smoothed")
	assert_lt(lag[0], 7.5 / 25.0 + 0.01, "it never trails by more than speed / follow speed")


func test_a_wall_pulls_the_camera_in_at_once_and_lets_it_out_gently() -> void:
	tuning.camera_distance = 4.5
	stand(OPEN_FLOOR)
	await get_tree().process_frame
	assert_almost_eq(camera.position.z, 4.5, 0.01, "full distance in the open")
	player.set_physics_process(false)
	player.reset_to(Transform3D(Basis.IDENTITY, Vector3(5, 0, 18)))
	rig.global_position = Vector3(5, tuning.camera_height, 18)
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
	stand(OPEN_FLOOR)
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
	stand(OPEN_FLOOR)
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "solid in the open")
	stand(Vector3(5, 0, 20 - GAP))
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "hidden against a wall")
	stand(OPEN_FLOOR)
	assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "solid again")


func _move_mouse(by: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = by
	event.screen_relative = by
	get_viewport().push_input(event)


func test_the_mouse_turns_the_camera_at_once_and_only_while_captured() -> void:
	stand(OPEN_FLOOR)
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
