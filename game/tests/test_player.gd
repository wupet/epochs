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


func test_a_slow_shortens_the_sidestep_and_a_boost_does_not_lengthen_it() -> void:
	var cases: Dictionary[float, float] = {0.0: 0.0, 0.5: 1.0, 1.5: 2.0}  # modifier: metres
	for modifier: float in cases:
		await stand(OPEN_FLOOR)
		player.speed_modifier = modifier
		await ticks(2)
		player.request_sidestep()
		await ticks(20)
		assert_almost_eq(flat_distance(player.global_position, OPEN_FLOOR), cases[modifier], 0.02, "%sx" % modifier)


func test_sidestep_held_the_same_way_runs_straight_on_slower_until_the_recovery_ends() -> void:
	await stand(OPEN_FLOOR)
	await ticks(2)
	hold(&"move_forward")
	player.request_sidestep()
	await ticks(2)
	while player.is_sidestepping():
		await get_tree().physics_frame
	for i: int in range(16):  # the recovery is 18 ticks long and starts within a tick
		await get_tree().physics_frame
		assert_almost_eq(player.ground_speed(), 5.0 * 0.4, 0.02, "tick %d after the step" % i)
	await ticks(20)
	assert_almost_eq(player.ground_speed(), 5.0, 0.02, "full speed after the recovery")


func test_the_recovery_slows_the_player_in_the_air_too() -> void:
	await stand(Vector3(17.0, 2.0, -10.0), -90.0)  # 1 m from the ledge's edge
	await ticks(2)
	hold(&"move_forward")
	player.request_sidestep()
	await ticks(18)
	assert_false(player.is_on_floor(), "off the ledge")
	assert_almost_eq(player.ground_speed(), 5.0 * 0.4, 0.02)


## The average speed of sidestepping again the instant it is allowed, holding the same way.
func _chain_average(modifier: float) -> float:
	await stand(Vector3(-9.0, 0.0, 19.0))
	player.speed_modifier = modifier
	hold(&"move_forward")
	await ticks(2)
	var starts: int = 0
	var was: bool = false
	var from: Vector3 = Vector3.ZERO
	var count: int = 0
	for i: int in range(600):
		player.request_sidestep()
		var before: Vector3 = player.global_position
		await ticks(1)
		var now: bool = player.is_sidestepping()
		if now and not was:
			starts += 1
			if starts == 1:
				from = before
				count = 0
			elif starts == 7:
				release_all()
				return flat_distance(before, from) * 60.0 / count
		was = now
		count += 1
	return -1.0


func test_chained_sidesteps_average_a_little_under_running_speed() -> void:
	tuning.copy_values_from(FeelTuning.new())
	for modifier: float in [0.5, 1.0]:
		var share: float = await _chain_average(modifier) / (tuning.move_speed * modifier)
		assert_between(share, 0.86, 0.94, "about 90%% of running at %sx" % modifier)
	assert_between(await _chain_average(1.5) / (tuning.move_speed * 1.5), 0.6, 0.99, "never faster at 1.5x")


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
			var walking: float = 5.0 * 0.4 * modifier / 60.0  # the recovery's speed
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


func test_turning_right_round_is_nearly_instant_at_every_modifier() -> void:
	tuning.copy_values_from(FeelTuning.new())
	for modifier: float in [0.5, 1.0, 1.5]:
		await stand(Vector3(-6.0, 0.0, 14.0))
		player.speed_modifier = modifier
		hold(&"move_forward")
		await ticks(30)
		release_all()
		hold(&"move_back")
		await ticks(8)  # 7 ticks of movement, 0.117 s
		assert_almost_eq(player.velocity.z, 5.5 * modifier, 0.02, "full speed the other way at %sx" % modifier)
		assert_almost_eq(player.facing_direction(), Vector3.BACK, Vector3.ONE * 0.001, "and facing that way")
		release_all()


func test_ground_speed_on_the_ramp_is_the_running_speed_every_way() -> void:
	# Where to start and which way to face: up, down, across, and slantwise.
	var runs: Dictionary[String, Vector4] = {
		"up": Vector4(5.2, 0.27, -10.0, -90.0), "down": Vector4(9.6, 1.87, -10.0, 90.0),
		"across": Vector4(7.0, 0.93, -8.6, 0.0), "slantwise up": Vector4(5.5, 0.38, -8.8, -45.0),
		"slantwise down": Vector4(8.8, 1.58, -8.8, 45.0),
	}
	for modifier: float in [0.5, 1.0, 1.5]:
		for run: String in runs:
			var at: Vector4 = runs[run]
			await stand(Vector3(at.x, at.y, at.z), at.w)
			player.speed_modifier = modifier
			await ticks(5)
			hold(&"move_forward")
			await ticks(14)
			var checked: int = 0
			while player.get_floor_normal().y < 0.99 and player.is_on_floor() and checked < 5:
				assert_almost_eq(player.ground_speed(), 5.0 * modifier, 0.005 * 5.0 * modifier, "%s at %sx" % [run, modifier])
				checked += 1
				await ticks(1)
			assert_gt(checked, 2, "%s at %sx was on the ramp" % [run, modifier])
			release_all()


func test_no_hop_and_no_change_of_speed_at_the_ends_of_the_ramp() -> void:
	tuning.copy_values_from(FeelTuning.new())
	for modifier: float in [0.5, 1.0, 1.5]:
		for down: bool in [false, true]:
			await stand(Vector3(13.0, 2.0, -10.0) if down else Vector3(2.0, 0.0, -10.0), 90.0 if down else -90.0)
			player.speed_modifier = modifier
			await ticks(2)
			hold(&"move_forward")
			await ticks(10)
			var highest: float = 0.0
			var slowest: float = INF
			var fastest: float = 0.0
			for i: int in range(300):
				await ticks(1)
				if (player.global_position.x < 2.5) if down else (player.global_position.x > 12.5):
					break
				assert_true(player.is_on_floor(), "on the floor at x %s" % player.global_position.x)
				var ramp: float = clampf((player.global_position.x - 4.505) * tan(deg_to_rad(20.0)), 0.0, 2.0)
				highest = maxf(highest, player.global_position.y - ramp)
				slowest = minf(slowest, player.ground_speed())
				fastest = maxf(fastest, player.ground_speed())
			var label: String = "%s at %sx" % ["down" if down else "up", modifier]
			assert_lt(highest, 0.05, "no hop going %s" % label)
			assert_between(slowest, 5.5 * modifier * 0.92, 5.5 * modifier + 0.02, "slowest going %s" % label)
			assert_lt(fastest, 5.5 * modifier * 1.07, "fastest going %s" % label)
			release_all()


## The sole under the ball of each foot, in the world. It is recorded every tick from the
## finished pose: Godot puts the skeleton back after the modifiers have run.
class FootWatch extends RefCounted:
	var slid: float = 0.0  # metres slid by feet that were on the floor
	var lowest: float = INF
	var landed: int = 0
	var highest: float = -INF  # the lower foot, at its highest
	var in_air: int = 0  # ticks with both feet off the floor
	var _skeleton: Skeleton3D
	var _last: Array[Vector3] = [Vector3.UP, Vector3.UP]

	func _init(skeleton: Skeleton3D) -> void:
		_skeleton = skeleton
		_skeleton.skeleton_updated.connect(_look)

	func start() -> void:
		slid = 0.0
		lowest = INF
		landed = 0
		highest = -INF
		in_air = 0
		_last = [Vector3.UP, Vector3.UP]

	func _look() -> void:
		var lower: float = INF
		for i: int in range(2):
			var bone: int = _skeleton.find_bone(["ball_l", "ball_r"][i])
			var pose: Transform3D = _skeleton.get_global_transform_interpolated() * _skeleton.get_bone_global_pose(bone)
			var rest: Transform3D = _skeleton.get_bone_global_rest(bone)
			var sole: Vector3 = pose * (rest.affine_inverse() * (rest.origin * Vector3(1, 0, 1)))
			lowest = minf(lowest, sole.y)
			var toe: Vector3 = _skeleton.get_bone_global_rest(_skeleton.find_bone(["ball_leaf_l", "ball_leaf_r"][i])).origin
			var foot: int = _skeleton.find_bone(["foot_l", "foot_r"][i])
			var foot_rest: Transform3D = _skeleton.get_bone_global_rest(foot)
			var heel: Vector3 = _skeleton.get_global_transform_interpolated() * _skeleton.get_bone_global_pose(foot) \
					* (foot_rest.affine_inverse() * (foot_rest.origin * Vector3(1, 0, 1) + Vector3(0, 0, -0.05)))
			lower = minf(lower, minf(minf(sole.y, heel.y), (pose * (rest.affine_inverse() * (toe * Vector3(1, 0, 1)))).y))
			if sole.y < 0.02 and _last[i].y < 0.02:
				slid += Vector2(sole.x - _last[i].x, sole.z - _last[i].z).length()
			elif sole.y < 0.02 and _last[i].y >= 0.02:
				landed += 1
			_last[i] = sole
		highest = maxf(highest, lower)
		in_air += int(lower > 0.02)


## Poses the character once every physics tick instead of every drawn frame, so nothing is missed
## at the speed the tests run at.
func _watch_every_tick() -> FootWatch:
	var skeleton: Skeleton3D = player.get_node(SKELETON) as Skeleton3D
	(player.get_node("Model/AnimationTree") as AnimationTree).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	return FootWatch.new(skeleton)


func test_the_feet_stay_put_and_on_the_floor_when_starting_running_stopping_and_turning() -> void:
	tuning.copy_values_from(FeelTuning.new())
	var watch: FootWatch = _watch_every_tick()
	for modifier: float in [0.5, 1.0, 1.5]:
		for wait: int in [40, 52]:  # turns and stops at different moments of the stride
			await stand(Vector3(-6.0, 0.0, 14.0))
			player.speed_modifier = modifier
			await ticks(5)
			var label: String = "%sx after %d ticks" % [modifier, wait]
			watch.start()
			hold(&"move_forward")
			await ticks(wait)
			assert_lt(watch.slid, 0.02, "start and run at %s" % label)
			assert_gt(watch.landed, 1, "the feet land at %s" % label)
			watch.start()
			release_all()
			hold(&"move_back")
			await ticks(20)
			assert_lt(watch.slid, 0.02, "turn at %s" % label)
			watch.start()
			release_all()
			await ticks(40)
			assert_lt(watch.slid, 0.02, "stop at %s" % label)
			assert_gt(watch.lowest, -0.015, "never in the floor at %s" % label)
			for i: int in range(2):
				assert_between(watch._last[i].y, -0.005, 0.02, "both feet on the floor at rest at %s" % label)


## It must stay a run: both feet leave the floor, but briefly and not far.
func test_the_run_stays_close_to_the_ground_without_becoming_a_shuffle() -> void:
	tuning.copy_values_from(FeelTuning.new())
	var watch: FootWatch = _watch_every_tick()
	for modifier: float in [0.5, 1.0, 1.5]:
		await stand(Vector3(-6.0, 0.0, 16.0))
		player.speed_modifier = modifier
		hold(&"move_forward")
		await ticks(20)
		watch.start()
		await ticks(80)
		assert_between(watch.highest, 0.03, 0.08, "the lower foot at its highest at %sx" % modifier)
		assert_between(watch.in_air / 80.0, 0.05, 0.36, "share of the time off the ground at %sx" % modifier)
		assert_lt(watch.slid, 0.05, "the feet still don't slide at %sx" % modifier)
		release_all()


## The clips themselves must match the ground speed, before FootPlant holds the feet: relative to
## the body the planted foot moves back at the ground speed.
func test_the_clips_match_the_ground_speed_at_any_modifier_or_blend() -> void:
	(player.get_node(SKELETON + "/FootPlant") as FootPlant).active = false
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
		# Step the pose by hand through one whole cycle, at the rate for a foot on the ground.
		var rate: float = Locomotion.cycles_per_second(speed, c.y, Locomotion.run_weight(speed, c.y))
		tree.set(&"parameters/cadence/scale", rate)
		var delta: float = 1.0 / (rate * 480.0)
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
