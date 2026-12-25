extends SceneTest
## The weight of the character in the real game: footsteps when a foot really lands, dust where it
## belongs, the pose in the air, and a knee-bend that changes nothing but the looks.

const TICK: float = 1.0 / 60.0
const SKELETON: String = "Model/Body/Armature/Skeleton3D"

var _effects: FootEffects = null
var _skeleton: Skeleton3D = null
var _heard: Array[String] = []  # the sounds since _listen(), in order
var _heard_at: Array[int] = []  # and the ticks they came in
var _down_at: Array[int] = []  # ticks in which a sole came down on the floor, as drawn
var _tick: int = 0
var _pose: Callable = Callable()  # poses the character, every tick
var _voice: int = 0
var _up: Array[bool] = [false, false]


func before_each() -> void:
	await super.before_each()
	tuning.copy_values_from(FeelTuning.new())
	_effects = player.get_node("Effects") as FootEffects
	_skeleton = player.get_node(SKELETON) as Skeleton3D
	# Pose the character once every tick, so nothing is missed at the speed the tests run at.
	(player.get_node("Model/AnimationTree") as AnimationTree).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	player._model.set_process(false)
	_pose = func() -> void: player._model.ease_pose(TICK)
	get_tree().physics_frame.connect(_pose)
	player.tree_exiting.connect(func() -> void: get_tree().physics_frame.disconnect(_pose))
	_up = [false, false]
	_listen()
	_skeleton.skeleton_updated.connect(_look)


## Once a tick, after the feet are placed: which soles came down, and what was heard.
func _look() -> void:
	_tick += 1
	for i: int in range(2):
		# The heel comes down first in a slow run, the ball of the foot in a fast one.
		var height: float = minf(_sole("ball_" + FootPlant.SIDES[i], 0.0).y, _sole("foot_" + FootPlant.SIDES[i], FootPlant.HEEL_BACK).y)
		if height > 0.03:
			_up[i] = true
		elif height < 0.015 and _up[i]:
			_up[i] = false
			_down_at.append(_tick)
	while _voice != _effects._next_voice:
		_heard.append(_effects._voices[_voice].stream.resource_path.get_file().get_basename())
		_heard_at.append(_tick)
		_voice = (_voice + 1) % FootEffects.VOICES


## Where the sole under a bone is, `back` metres behind it.
func _sole(bone_name: String, back: float) -> Vector3:
	var bone: int = _skeleton.find_bone(bone_name)
	var rest: Transform3D = _skeleton.get_bone_global_rest(bone)
	return _skeleton.get_global_transform_interpolated() * _skeleton.get_bone_global_pose(bone) \
			* (rest.affine_inverse() * (rest.origin * Vector3(1, 0, 1) + Vector3.FORWARD * back))


## Poses the character `fps` times a second instead, for frame rates other than the ticks'.
func _pose_at(fps: float) -> void:
	get_tree().physics_frame.disconnect(_pose)
	var tree: AnimationTree = player.get_node("Model/AnimationTree") as AnimationTree
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var owed: Array[float] = [0.0]
	_pose = func() -> void:
		owed[0] += TICK * fps
		while owed[0] >= 1.0:
			owed[0] -= 1.0
			player._model.ease_pose(1.0 / fps)
			tree.advance(1.0 / fps)
			_skeleton.advance(1.0 / fps)
	get_tree().physics_frame.connect(_pose)


func _listen() -> void:
	_voice = _effects._next_voice
	_heard.clear()
	_heard_at.clear()
	_down_at.clear()


func _steps() -> int:
	return _heard.filter(func(sound: String) -> bool: return sound.begins_with("step")).size()


func _dust() -> int:
	return _effects._dust.cloud.showing


func test_a_step_sounds_when_a_foot_lands_at_every_speed() -> void:
	for modifier: float in [0.2, 0.5, 1.0, 1.5]:  # 0.2 is a walk
		await stand(Vector3(-6.0, 0.0, 17.0))
		player.speed_modifier = modifier
		hold(&"move_forward")
		await ticks(20)
		_listen()
		await ticks(roundi(120.0 / modifier))
		var label: String = "at %sx" % modifier
		gut.p("%s: heard %d steps, saw %d" % [label, _steps(), _down_at.size()])
		assert_gt(_steps(), 4, label)
		assert_almost_eq(_steps(), _down_at.size(), 1, "as many as are seen %s" % label)
		assert_eq(_steps(), _heard.size(), "and nothing else")
		for at: int in _heard_at:
			var nearest: int = 99
			for seen: int in _down_at:
				nearest = mini(nearest, absi(seen - at))
			assert_lt(nearest, 4, "with the foot, tick %d %s" % [at, label])
		for i: int in range(1, _heard.size()):
			assert_ne(_heard[i], _heard[i - 1], "never the same twice in a row")
		release_all()


func test_steps_and_the_ramp_sound_too() -> void:
	for start: Vector3 in [Vector3(1.0, 0, -10.0), Vector3(5.0, 0, 0)]:
		await stand(start, -90.0)
		hold(&"move_forward")
		await ticks(15)
		_listen()
		await ticks(55)
		assert_between(_steps(), 3, 7, "steps from %s" % start)
		release_all()


func test_the_same_steps_sound_at_any_frame_rate_on_the_flat_and_down_the_stairs() -> void:
	# Where from, which way, how fast, and for how many ticks.
	for run: Array in [[Vector3(10.1, 0.9, 0.0), 90.0, 1.0, 85], [Vector3(10.1, 0.9, 0.0), 90.0, 0.5, 144],
			[Vector3(-6.0, 0.0, 17.0), 0.0, 0.5, 140], [Vector3(-6.0, 0.0, 17.0), 0.0, 1.0, 105], [Vector3(-6.0, 0.0, 17.0), 0.0, 1.5, 85]]:
		var counts: Array[int] = []
		for fps: float in [30.0, 60.0, 144.0]:
			_pose_at(fps)
			await stand(run[0] as Vector3, run[1] as float)
			player.speed_modifier = run[2] as float
			await ticks(12)  # the pose of the run before is gone
			_listen()
			hold(&"move_forward")
			await ticks(run[3] as int)
			counts.append(_steps())
			release_all()
			await ticks(2)
		var label: String = "from %s at %sx: %s" % [run[0], run[2], counts]
		gut.p(label)
		assert_gt(counts[1], 3, label)
		assert_eq(counts[0], counts[1], label)
		assert_eq(counts[2], counts[1], label)


func test_the_feet_do_not_jump_after_a_short_drop() -> void:
	var platform: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4.0, 1.0, 4.0)
	platform.add_child(shape)
	main.add_child(platform)
	var last: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var most: Array[float] = [0.0]
	_skeleton.skeleton_updated.connect(func() -> void:
		for i: int in range(2):
			var beside: Vector3 = _sole("ball_" + FootPlant.SIDES[i], 0.0) - _skeleton.get_global_transform_interpolated().origin
			if last[i].is_finite():
				most[0] = maxf(most[0], beside.distance_to(last[i]))
			last[i] = beside)
	for drop: float in [0.42, 0.5, 0.6, 0.75, 0.9]:
		for run_up: float in [1.0, 1.3, 1.6]:
			platform.global_position = OPEN_FLOOR + Vector3(0.0, drop - 0.5, 0.0)
			await ticks(2)
			await stand(OPEN_FLOOR + Vector3(0.0, drop, -2.0 + run_up))
			hold(&"move_forward")
			await ticks(12)
			most[0] = 0.0
			await ticks(35)
			assert_almost_eq(player.global_position.y, 0.0, 0.02, "down")
			gut.p("drop %s, run-up %s: %.2f m" % [drop, run_up, most[0]])
			assert_lt(most[0], 0.3, "biggest move of a foot in a tick, drop %s, run-up %s" % [drop, run_up])
			last = [Vector3.INF, Vector3.INF]
			release_all()


## Runs from `start` for `count` ticks. Returns the fastest fall, in m/s.
func _run_off(start: Vector3, yaw: float, modifier: float, count: int) -> float:
	await stand(start, yaw)
	player.speed_modifier = modifier
	await ticks(12)
	hold(&"move_forward")
	await ticks(12)
	_listen()
	var fastest: float = 0.0
	for i: int in range(count):
		await ticks(1)
		fastest = maxf(fastest, -player.vertical_speed())
	release_all()
	return fastest


func test_running_over_a_low_rock_is_only_footsteps() -> void:
	for modifier: float in [0.5, 1.0, 1.5]:
		for back: float in [0.0, 0.4, 0.8]:
			var pose: Array[float] = [0.0]
			var watch: Callable = func() -> void: pose[0] = maxf(pose[0], player._model._air.weight)
			_skeleton.skeleton_updated.connect(watch)
			var fell: float = await _run_off(Vector3(-13.4, 0.0, -1.5 + back), 0.0, modifier, roundi(50.0 / modifier))
			_skeleton.skeleton_updated.disconnect(watch)
			var label: String = "at %sx from %s: fell at %.1f, pose %.2f, %s" % [modifier, back, fell, pose[0], _heard]
			gut.p(label)
			assert_lt(player.global_position.z, -4.6, "over it %s" % label)
			assert_eq(_steps(), _heard.size(), label)
			assert_gt(_steps(), 1, label)
			assert_lt(pose[0], 0.25, "the arms stay in the stride %s" % label)
			assert_eq(_dust(), 0, label)


func test_a_real_drop_still_lands_with_a_thud_and_dust() -> void:
	# The 0.9 m platform off its side, and the 2 m ledge.
	for run: Array in [[Vector3(10.1, 0.9, 0.0), 0.0], [Vector3(14.0, 2.0, -9.4), 180.0]]:
		await stand(run[0] as Vector3, run[1] as float)
		await ticks(12)
		hold(&"move_forward")
		while player.is_grounded():
			await ticks(1)
		_listen()
		var highest: float = 0.0
		while not player.is_grounded():
			await ticks(1)
			highest = maxf(highest, player._model._air.weight)
		await ticks(2)
		gut.p("from %s: pose %.2f, %s" % [run[0], highest, _heard])
		assert_eq(_heard, ["land"] as Array[String])
		assert_gt(_dust(), 0)
		assert_gt(highest, 0.5, "the legs reach for the ground")
		release_all()


func test_a_jump_up_onto_something_still_lands() -> void:
	await stand(OPEN_FLOOR)
	player.request_jump()
	await ticks(3)
	_listen()
	player.landed.emit(3.0)
	await ticks(2)
	assert_eq(_heard, ["land"] as Array[String])


func test_every_standing_backstep_makes_one_step_sound() -> void:
	for wait: int in [0, 7, 30]:
		await stand(OPEN_FLOOR)
		await ticks(12)
		_listen()
		for i: int in range(5):
			player.request_sidestep()
			await ticks(2)
			while player._sidestep.state != Sidestep.State.READY:
				await ticks(1)
			await ticks(wait)
			gut.p("wait %d, sidestep %d: %s at %s" % [wait, i, _heard, _heard_at])
		await ticks(40)
		assert_eq(_steps(), 5, "%s with %d ticks between" % [_heard, wait])


func test_standing_settling_and_f5_are_silent_and_leave_nothing() -> void:
	await stand(OPEN_FLOOR)
	_listen()
	await ticks(30)
	assert_eq(_heard, [] as Array[String], "standing")
	hold(&"move_forward")
	await ticks(33)
	release_all()
	await ticks(5)
	_listen()
	await ticks(40)
	assert_eq(_heard, [] as Array[String], "the feet finding their places after a stop")
	player.request_jump()
	await ticks(4)
	assert_gt(_dust(), 0)
	main.reset_arena()
	assert_eq(_dust(), 0, "no dust")
	for voice: AudioStreamPlayer3D in _effects._voices:
		assert_false(voice.playing, "no sound")
	assert_eq(player._bend.depth, 0.0)
	assert_eq(player._model._air.weight, 0.0)
	_listen()
	await ticks(40)
	assert_eq(_heard, [] as Array[String], "and no landing after it")


func test_dust_and_sounds_of_a_start_a_turn_a_stop_and_a_sidestep() -> void:
	await stand(OPEN_FLOOR)
	hold(&"move_forward")
	await ticks(5)
	assert_gt(_dust(), 0, "a start")
	var blob: Vector3 = _effects._dust.cloud._from[0]
	assert_lt(flat_distance(blob, OPEN_FLOOR), 0.5, "where it began")
	await ticks(25)
	assert_eq(_dust(), 0, "gone, and none while running")
	assert_eq(_effects._dust.cloud._from[0], blob, "it did not move along")
	_listen()
	release_all()
	hold(&"move_back")
	await ticks(4)
	assert_gt(_dust(), 0, "right round")
	assert_true(_heard.has("scuff"))
	await ticks(40)
	assert_eq(_dust(), 0)
	_listen()
	release_all()
	await ticks(6)
	assert_gt(_dust(), 0, "a stop")
	assert_true(_heard.has("scuff"))
	await ticks(40)
	player.request_sidestep()
	await ticks(3)
	assert_gt(_dust(), 0, "a sidestep")


func test_tapping_into_a_wall_makes_neither_dust_nor_sound() -> void:
	await stand(Vector3(-6.0, 0.0, 19.4), 180.0)  # the south wall is at 20
	hold(&"move_forward")
	await ticks(40)
	release_all()
	await ticks(60)
	_listen()
	for i: int in range(8):
		hold(&"move_forward")
		await ticks(5)
		release_all()
		await ticks(5)
		assert_eq(_dust(), 0, "tap %d" % i)
	assert_eq(_heard, [] as Array[String])


func test_a_jump_leaves_at_once_and_lands_with_weight_but_without_slowing() -> void:
	await stand(Vector3(-6.0, 0.0, 15.0))
	hold(&"move_forward")
	await ticks(30)
	_listen()
	player.request_jump()
	await ticks(2)  # one for the press to be taken in, as before there was a pose
	assert_gt(player.global_position.y, 0.1, "the body doesn't wait for the pose")
	assert_gt(player._model._air.weight, 0.0)
	assert_eq(_heard, ["jump"] as Array[String])
	await ticks(16)
	assert_eq(player._model._air.weight, 1.0)
	assert_eq(_steps(), 0, "no steps in the air")
	while not player.is_grounded():
		await ticks(1)
	await ticks(1)
	assert_eq(_heard, ["jump", "land"] as Array[String], "one sound for the landing")
	assert_gt(_dust(), 0)
	var deepest: float = 0.0
	for i: int in range(15):
		await ticks(1)
		deepest = maxf(deepest, player.global_position.y - player._model.position.y)
		assert_almost_eq(player.ground_speed(), 5.5, 0.05, "at full speed")
	var full: float = LandingBend.weight(2.0 * tuning.jump_height / tuning.jump_fall_time, tuning) * tuning.landing_bend_depth
	assert_almost_eq(deepest, full, 0.03)


func test_the_camera_does_not_dip_with_the_knees() -> void:
	await stand(OPEN_FLOOR)
	player._bend.land(tuning.landing_full_speed)
	var deepest: float = 0.0
	for i: int in range(40):
		await get_tree().process_frame
		deepest = maxf(deepest, -player._model.get_global_transform_interpolated().origin.y)
		assert_almost_eq(player.drawn_position().y, 0.0, 0.005, "frame %d" % i)
	assert_gt(deepest, tuning.landing_bend_depth * 0.7, "while the character does")


func test_the_feet_stay_on_the_floor_in_the_knee_bend() -> void:
	await stand(OPEN_FLOOR)
	player.request_jump()
	await ticks(5)
	while not player.is_grounded():
		await ticks(1)
	var lowest: Array[float] = [INF]
	var highest: Array[float] = [-INF]
	await ticks(3)
	_skeleton.skeleton_updated.connect(func() -> void:
		for bone_name: String in ["ball_l", "ball_r"]:
			var sole: Vector3 = _sole(bone_name, 0.0)
			lowest[0] = minf(lowest[0], sole.y)
			highest[0] = maxf(highest[0], sole.y))
	await ticks(25)
	assert_between(lowest[0], -0.02, 0.03)
	assert_between(highest[0], -0.02, 0.05)


func test_a_drop_just_over_a_step_has_next_to_no_weight() -> void:
	var fall: float = sqrt(2.0 * 2.0 * tuning.jump_height / pow(tuning.jump_fall_time, 2.0) * (tuning.step_height + 0.05))
	assert_lt(LandingBend.weight(fall, tuning) * tuning.landing_bend_depth, 0.025)


func test_the_sound_files_are_clean() -> void:
	for sound: AudioStream in FootEffects.STEPS + [FootEffects.LAND, FootEffects.JUMP, FootEffects.SCUFF]:
		var wav: AudioStreamWAV = sound as AudioStreamWAV
		var label: String = wav.resource_path.get_file()
		assert_false(wav.stereo, "%s is mono" % label)
		assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS, label)
		assert_lt(wav.get_length(), 0.5, label)
		var loudest: int = 0
		var total: int = 0
		var count: int = wav.data.size() / 2
		for i: int in range(count):
			var sample: int = wav.data.decode_s16(i * 2)
			loudest = maxi(loudest, absi(sample))
			total += sample
		assert_between(loudest, 16000, 30000, "%s is loud enough and doesn't clip" % label)
		assert_lt(absf(total / float(count)), 10.0, "%s has no offset" % label)
		assert_lt(absi(wav.data.decode_s16(0)), 50, "%s begins silent" % label)
		assert_lt(absi(wav.data.decode_s16(count * 2 - 2)), 50, "%s ends silent" % label)
