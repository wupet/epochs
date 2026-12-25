extends SceneTest
## The player in the real arena: speed, sidestep, ramp and ledge, and the character's animation.

const SKELETON: String = "Model/Body/Armature/Skeleton3D"


func test_reaches_the_effective_speed_at_every_modifier() -> void:
	for modifier: float in [0.5, 1.0, 1.5]:
		await stand(Vector3(-6.0, 0.0, 14.0))
		player.speed_modifier = modifier
		hold(&"move_forward")
		await ticks(30)
		assert_almost_eq(player.ground_speed(), 5.0 * modifier, 0.02, "speed at %sx" % modifier)
		assert_lt(player.velocity.z, 0.0, "W runs away from the camera")
		release_all()
		await ticks(30)
		assert_almost_eq(player.ground_speed(), 0.0, 0.001, "stops at %sx" % modifier)


func test_the_character_faces_the_way_it_runs() -> void:
	await stand(OPEN_FLOOR)
	hold(&"move_right")
	await ticks(40)
	assert_gt(player.facing_direction().dot(Vector3.RIGHT), 0.999)
	# The clips face the model's front, so its toes must point the way it faces.
	var skeleton: Skeleton3D = player.get_node(SKELETON) as Skeleton3D
	var ankle: Vector3 = skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone("foot_l")).origin
	var toe: Vector3 = skeleton.global_transform * skeleton.get_bone_global_rest(skeleton.find_bone("ball_l")).origin
	assert_gt((toe - ankle).normalized().dot(Vector3.RIGHT), 0.5)


func test_sidestep_covers_its_distance_and_keeps_the_facing() -> void:
	for action: StringName in ACTIONS:
		await stand(OPEN_FLOOR)
		await ticks(2)
		hold(action)
		player.request_sidestep()
		await get_tree().physics_frame
		release_all()
		await ticks(20)
		assert_almost_eq(flat_distance(player.global_position, OPEN_FLOOR), 2.0, 0.02, "distance: %s" % action)
		assert_almost_eq(player.facing_yaw, 0.0, 0.0001, "facing kept: %s" % action)


func test_sidestep_with_nothing_held_goes_backwards_and_stops() -> void:
	await stand(OPEN_FLOOR, 90.0)  # facing -X, so backwards is +X
	await ticks(2)
	player.request_sidestep()
	await ticks(16)
	assert_almost_eq(player.global_position.x, OPEN_FLOOR.x + 2.0, 0.02)
	assert_almost_eq(player.ground_speed(), 0.0, 0.001, "no velocity carried out of the step")


func test_sidestep_ignores_the_speed_modifier() -> void:
	await stand(OPEN_FLOOR)
	player.speed_modifier = 0.5
	await ticks(2)
	player.request_sidestep()
	await ticks(20)
	assert_almost_eq(flat_distance(player.global_position, OPEN_FLOOR), 2.0, 0.02)


func test_sidestep_held_the_same_way_runs_straight_on_at_walking_speed() -> void:
	await stand(OPEN_FLOOR)
	await ticks(2)
	hold(&"move_forward")
	player.request_sidestep()
	await ticks(2)
	while player.is_sidestepping():
		await get_tree().physics_frame
	for i: int in range(10):
		await get_tree().physics_frame
		assert_almost_eq(player.ground_speed(), 5.0, 0.02, "tick %d after the step" % i)


func test_running_on_out_of_a_step_never_has_a_short_tick() -> void:
	for duration: float in [0.2, 0.21, 0.22, 0.225]:
		for modifier: float in [0.5, 1.0, 1.5]:
			tuning.sidestep_duration = duration
			await stand(OPEN_FLOOR)
			player.speed_modifier = modifier
			hold(&"move_forward")
			await ticks(25)
			player.request_sidestep()
			await ticks(1)
			var walking: float = 5.0 * modifier / 60.0
			var last: Vector3 = player.global_position
			var shortest: float = INF
			for i: int in range(20):
				await ticks(1)
				shortest = minf(shortest, flat_distance(player.global_position, last))
				last = player.global_position
			assert_gt(shortest, walking * 0.999, "step of %s s at %sx" % [duration, modifier])
			release_all()


func test_gravity_comes_from_the_tuning() -> void:
	for gravity: float in [5.0, 20.0]:
		tuning.gravity = gravity
		await stand(OPEN_FLOOR + Vector3.UP * 6.0)
		await ticks(1)
		var before: float = player.velocity.y
		await ticks(30)
		assert_almost_eq(before - player.velocity.y, gravity * 0.5, 0.01)


func test_the_hips_never_point_past_the_run_after_a_sideways_step() -> void:
	var twist: LegTwist = player.get_node("Model/Body/Armature/Skeleton3D/LegTwist") as LegTwist
	await stand(OPEN_FLOOR)
	await ticks(2)
	hold(&"move_left")
	player.request_sidestep()
	var most: float = 0.0
	for i: int in range(40):
		await ticks(1)
		most = maxf(most, rad_to_deg(player.facing_yaw + twist.angle))
	assert_between(most, 85.0, 90.1, "the hips reach the run direction and stop there")


func test_sidestep_is_refused_during_recovery_then_allowed() -> void:
	await stand(OPEN_FLOOR)
	await ticks(2)
	player.request_sidestep()
	await ticks(18)  # 0.3 s: past the step, inside the recovery
	assert_false(player.is_sidestepping(), "the step is over")
	var rested: Vector3 = player.global_position
	player.request_sidestep()
	await ticks(3)
	assert_false(player.is_sidestepping(), "refused during recovery")
	assert_almost_eq(flat_distance(player.global_position, rested), 0.0, 0.001)
	await ticks(20)
	assert_almost_eq(flat_distance(player.global_position, rested), 0.0, 0.001, "and not saved up")
	player.request_sidestep()
	await ticks(3)
	assert_true(player.is_sidestepping(), "allowed after recovery")


func test_a_wall_stops_a_sidestep() -> void:
	await stand(Vector3(0.0, 0.0, 19.0))  # facing away from the south wall, 1 m from it
	await ticks(2)
	player.request_sidestep()
	await ticks(20)
	assert_between(player.global_position.z, 19.5, 19.66, "stopped by the wall, a capsule's radius away")


func test_climbs_the_ramp_and_falls_off_the_ledge() -> void:
	await stand(Vector3(2.0, 0.0, -10.0), -90.0)
	await ticks(2)
	hold(&"move_forward")
	var lost_floor: int = 0
	for i: int in range(200):
		await get_tree().physics_frame
		if player.global_position.x > 12.0:
			break
		lost_floor += 0 if player.is_on_floor() else 1
	assert_eq(lost_floor, 0, "sticks to the ramp all the way up")
	assert_almost_eq(player.global_position.y, 2.0, 0.03, "on top of the ledge")
	# Back down the ramp.
	release_all()
	hold(&"move_back")
	for i: int in range(200):
		await get_tree().physics_frame
		if player.global_position.x < 3.0:
			break
		lost_floor += 0 if player.is_on_floor() else 1
	assert_eq(lost_floor, 0, "sticks to the ramp all the way down")
	assert_almost_eq(player.global_position.y, 0.0, 0.03)
	# Off the east side of the ledge.
	release_all()
	await stand(Vector3(16.5, 2.0, -10.0), -90.0)
	await ticks(2)
	hold(&"move_forward")
	await ticks(90)
	assert_almost_eq(player.global_position.y, 0.0, 0.03, "fell to the floor")
	assert_true(player.is_on_floor())


func test_the_character_has_the_three_clips_and_every_track_resolves() -> void:
	var animations: AnimationPlayer = player.get_node("Model/AnimationPlayer") as AnimationPlayer
	var body: Node = player.get_node("Model/Body")
	for clip: StringName in [Locomotion.IDLE_CLIP, Locomotion.WALK_CLIP, Locomotion.RUN_CLIP]:
		assert_true(animations.has_animation(clip), "has %s" % clip)
		var animation: Animation = animations.get_animation(clip)
		assert_eq(animation.loop_mode, Animation.LOOP_LINEAR, "%s loops" % clip)
		assert_gt(animation.get_track_count(), 0)
		for track: int in range(animation.get_track_count()):
			var path: NodePath = animation.track_get_path(track)
			var skeleton: Skeleton3D = body.get_node_or_null(NodePath(path.get_concatenated_names())) as Skeleton3D
			assert_true(skeleton != null and skeleton.find_bone(path.get_concatenated_subnames()) >= 0,
					"%s track %s resolves" % [clip, path])
	assert_almost_eq(animations.get_animation(Locomotion.WALK_CLIP).length, Locomotion.WALK_CLIP_LENGTH, 0.001)
	assert_almost_eq(animations.get_animation(Locomotion.RUN_CLIP).length, Locomotion.RUN_CLIP_LENGTH, 0.001)


## The planted foot must stay still on the ground: relative to the body it moves back at the
## ground speed.
func test_the_feet_do_not_slide_at_any_modifier_or_blend() -> void:
	var model_body: Node3D = player.get_node("Model/Body") as Node3D
	var skeleton: Skeleton3D = player.get_node(SKELETON) as Skeleton3D
	var tree: AnimationTree = player.get_node("Model/AnimationTree") as AnimationTree
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# x: speed modifier, y: walk_run_blend_speed. Covers all run, and mixes from light to heavy.
	for c: Vector2 in [Vector2(0.5, 2.5), Vector2(0.5, 5.0), Vector2(0.5, 8.0), Vector2(1.0, 5.0),
			Vector2(1.0, 8.0), Vector2(1.5, 5.0), Vector2(1.5, 8.0)]:
		var modifier: float = c.x
		tuning.walk_run_blend_speed = c.y
		await stand(Vector3(-6.0, 0.0, 18.0))
		player.speed_modifier = modifier
		hold(&"move_forward")
		await ticks(30)
		var speed: float = player.ground_speed()
		assert_almost_eq(speed, 5.0 * modifier, 0.02)
		# The playback rate is steady now, so step the pose by hand through one whole cycle.
		var delta: float = 1.0 / ((tree.get(&"parameters/cadence/scale") as float) * 480.0)
		var speeds: Array[float] = []
		for foot: String in ["ball_l", "ball_r"]:
			var bone: int = skeleton.find_bone(foot)
			var points: Array[Vector3] = []
			var lowest: float = INF
			for i: int in range(481):
				tree.advance(delta)
				var at: Vector3 = model_body.basis * skeleton.get_bone_global_pose(bone).origin
				points.append(at)
				lowest = minf(lowest, at.y)
			for i: int in range(points.size() - 1):
				if maxf(points[i].y, points[i + 1].y) < lowest + 0.02:
					speeds.append((points[i + 1].z - points[i].z) / delta)
		speeds.sort()
		var label: String = "%sx, blend %s" % [c.x, c.y]
		assert_gt(speeds.size(), 50, "the feet touch down at %s" % label)
		var slip: float = 0.0
		for foot_speed: float in speeds:
			slip += absf(foot_speed - speed) / speeds.size()
		assert_almost_eq(speeds[speeds.size() / 2], speed, speed * 0.04, "planted feet at %s" % label)
		assert_lt(slip, speed * 0.08, "average slip at %s" % label)
		release_all()


func test_lean_tilts_the_model_into_the_step_but_not_the_body() -> void:
	await stand(OPEN_FLOOR, 90.0)
	await ticks(2)
	hold(&"move_forward")  # the camera is behind the player, so forward is -X
	player.request_sidestep()
	await ticks(9)
	var up: Vector3 = (player.get_node("Model") as Node3D).global_basis.y
	assert_almost_eq(up.dot(Vector3.LEFT), sin(deg_to_rad(tuning.sidestep_lean_deg)), 0.01)
	assert_eq(player.global_basis, Basis.IDENTITY, "the capsule stays upright")
	release_all()
	await ticks(60)
	assert_almost_eq((player.get_node("Model") as Node3D).global_basis.y.y, 1.0, 0.0001, "upright again")
