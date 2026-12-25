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
	var pose: Callable = func() -> void: player._model.ease_pose(TICK)
	get_tree().physics_frame.connect(pose)
	player.tree_exiting.connect(func() -> void: get_tree().physics_frame.disconnect(pose))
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
	for modifier: float in [0.5, 1.0, 1.5]:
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
