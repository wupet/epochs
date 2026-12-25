extends GutTest
## The rules that give the character weight: the knee-bend, the air pose, when there is dust and what
## it does, and which sounds the feet make.

const TICK: float = 1.0 / 60.0
const FORWARD: Vector3 = Vector3.FORWARD

var _tuning: FeelTuning


func before_each() -> void:
	_tuning = FeelTuning.new()


# --- LandingBend ---

func test_a_harder_landing_has_more_weight_and_a_small_drop_next_to_none() -> void:
	_tuning.landing_least_speed = 5.0
	_tuning.landing_full_speed = 13.0
	assert_eq(LandingBend.weight(4.0, _tuning), 0.0)
	assert_almost_eq(LandingBend.weight(9.0, _tuning), 0.5, 0.0001)
	assert_eq(LandingBend.weight(30.0, _tuning), 1.0)
	_tuning.landing_full_speed = 4.0  # tuned the wrong way round
	assert_eq(LandingBend.weight(4.5, _tuning), 0.0)
	assert_eq(LandingBend.weight(6.0, _tuning), 1.0)


func test_the_knees_bend_to_the_tuned_depth_and_time_at_any_tick_length() -> void:
	_tuning.landing_bend_depth = 0.2
	_tuning.landing_bend_time = 0.05
	for ticks_per_second: int in [60, 200, 1000]:
		var bend: LandingBend = LandingBend.new(_tuning)
		bend.land(_tuning.landing_full_speed)
		var deepest: float = 0.0
		var when: float = 0.0
		for i: int in range(ticks_per_second / 2):
			bend.advance(1.0 / ticks_per_second)
			if bend.depth > deepest:
				deepest = bend.depth
				when = (i + 1.0) / ticks_per_second
		assert_almost_eq(deepest, 0.2, 0.001)
		assert_almost_eq(when, 0.05, 0.5 / ticks_per_second + 0.0001)
		assert_lt(bend.depth, 0.001, "up again within half a second")


func test_landing_again_and_again_never_bends_deeper_than_tuned() -> void:
	var bend: LandingBend = LandingBend.new(_tuning)
	for i: int in 30:
		bend.land(20.0)
		bend.advance(TICK)
		assert_between(bend.depth, 0.0, _tuning.landing_bend_depth + 0.0001)
	bend.reset()
	bend.advance(TICK)
	assert_eq(bend.depth, 0.0)
	assert_eq(bend.last_depth, 0.0)
	_tuning.landing_bend_time = 0.0
	bend.land(20.0)
	bend.advance(TICK)
	assert_eq(bend.depth, 0.0, "no time, no bend")


# --- AirPose ---

func test_a_jump_goes_from_the_push_off_to_the_tuck_and_then_reaches_down() -> void:
	var pose: AirPose = AirPose.new(_tuning)
	var jump: Jump = Jump.new(_tuning)
	jump.press()
	jump.advance(TICK, true, true)
	pose.advance(TICK, true, jump.speed)
	assert_gt(pose.weight, 0.0, "from the first frame")
	assert_between(pose.rise_at, AirPose.PUSH_OFF_AT, AirPose.PUSH_OFF_AT + 0.03)
	assert_eq(pose.reach, 0.0)
	var last: float = pose.rise_at
	while jump.speed > 0.0:
		jump.advance(TICK, false, true)
		pose.advance(TICK, true, jump.speed)
		assert_between(pose.rise_at - last, 0.0, 0.03, "smoothly")
		last = pose.rise_at
	assert_eq(pose.weight, 1.0)
	assert_almost_eq(pose.rise_at, AirPose.TUCK_AT, 0.02)
	assert_lt(pose.reach, 0.1, "at the top the legs are still up")
	for i: int in 13:
		jump.advance(TICK, false, true)
		pose.advance(TICK, true, jump.speed)
	assert_gt(pose.reach, 0.95, "ready for the ground")
	for i: int in ceili(_tuning.landing_blend_time / TICK) + 1:
		pose.advance(TICK, false, 0.0)
	assert_eq(pose.weight, 0.0, "back on the ground")


func test_going_off_an_edge_keeps_the_stride_for_a_moment_at_any_frame_rate() -> void:
	for rate: float in [30.0, 60.0, 144.0]:
		var pose: AirPose = AirPose.new(_tuning)
		for fall: int in 2:  # the second one waits just as long
			var time: float = 0.0
			while time < 0.18:
				time += 1.0 / rate
				pose.advance(1.0 / rate, true, -40.0 * time)
				var wanted: float = maxf(time - _tuning.fall_pose_delay, 0.0) / _tuning.fall_blend_time
				assert_almost_eq(pose.weight, wanted, 0.0001, "%.3f s off the edge at %s/s" % [time, rate])
			for i: int in 60:
				pose.advance(1.0 / rate, false, 0.0)


func test_going_off_an_edge_reaches_down_without_a_tuck_and_a_late_jump_still_tucks() -> void:
	var pose: AirPose = AirPose.new(_tuning)
	pose.advance(TICK, true, -0.5)
	pose.advance(TICK, true, 8.0)
	assert_gt(pose.weight, 0.0, "a late jump doesn't wait")
	pose.reset()
	pose.advance(_tuning.fall_pose_delay + TICK, true, -0.5)
	assert_eq(pose.reach, 1.0, "no tuck")
	for i: int in 3:
		pose.advance(TICK, true, -2.0)
	var before: float = pose.reach
	pose.advance(TICK, true, 8.0)
	assert_between(before - pose.reach, 0.01, 0.4, "eases over to the jump")
	assert_lt(pose.rise_at, 0.15, "from its push-off")
	pose.reset()
	assert_eq(pose.weight, 0.0)


# --- DustTriggers ---

## Runs the triggers over ticks of [speed share, direction moved, direction held] and returns the puffs.
func _puffs(triggers: DustTriggers, ticks: Array, on_foot: bool = true) -> Array[int]:
	var out: Array[int] = []
	for t: Array in ticks:
		var puff: int = triggers.advance(TICK, (t[1] as Vector3) * (t[0] as float) * 5.0, t[2] as Vector3, 5.0, on_foot)
		if puff != DustTriggers.Puff.NONE:
			out.append(puff)
	return out


func _run(share: float, count: int, moved: Vector3 = FORWARD, held: Vector3 = FORWARD) -> Array:
	var out: Array = []
	for i: int in count:
		out.append([share, moved, held])
	return out


func test_a_start_and_a_stop_make_one_puff_each() -> void:
	var triggers: DustTriggers = DustTriggers.new(_tuning)
	assert_eq(_puffs(triggers, _run(0.0, 5, FORWARD, Vector3.ZERO)), [] as Array[int], "standing")
	assert_eq(_puffs(triggers, _run(0.17, 1) + _run(0.34, 1) + _run(1.0, 60)), [DustTriggers.Puff.START] as Array[int])
	assert_eq(_puffs(triggers, _run(0.6, 1, FORWARD, Vector3.ZERO) + _run(0.2, 1, FORWARD, Vector3.ZERO)
			+ _run(0.0, 60, FORWARD, Vector3.ZERO)), [DustTriggers.Puff.STOP] as Array[int])


func test_only_a_sharp_turn_makes_dust_and_only_once() -> void:
	for degrees: float in [30.0, 60.0, 90.0, 135.0, 180.0]:
		var triggers: DustTriggers = DustTriggers.new(_tuning)
		_puffs(triggers, _run(0.0, 2) + _run(1.0, 60))
		var held: Vector3 = FORWARD.rotated(Vector3.UP, deg_to_rad(degrees))
		# The velocity is already on its way round after the first tick.
		# Turning right round passes through a standstill.
		var got: Array[int] = _puffs(triggers, _run(0.8, 1, FORWARD.slerp(held, 0.3) if degrees < 170.0 else FORWARD, held)
				+ _run(0.04, 1 if degrees > 170.0 else 0, held, held) + _run(1.0, 60, held, held))
		var expected: Array[int] = []
		if degrees >= 80.0:
			expected.append(DustTriggers.Puff.TURN)
		assert_eq(got, expected, "%s degrees" % degrees)


func test_pushing_into_a_wall_makes_no_dust_however_often() -> void:
	var triggers: DustTriggers = DustTriggers.new(_tuning)
	for i: int in 10:
		assert_eq(_puffs(triggers, _run(0.0, 6) + _run(0.0, 20, FORWARD, Vector3.ZERO)), [] as Array[int])
	_puffs(triggers, _run(1.0, 30))
	assert_eq(_puffs(triggers, _run(0.0, 30) + _run(0.0, 30, FORWARD, Vector3.ZERO)), [] as Array[int],
			"nor does being stopped by one")


func test_tapping_a_key_in_the_open_does_not_puff_all_the_time() -> void:
	var triggers: DustTriggers = DustTriggers.new(_tuning)
	var count: int = 0
	for i: int in 20:  # 8 ticks a tap: 2.7 s
		count += _puffs(triggers, _run(0.5, 4) + _run(0.0, 4, FORWARD, Vector3.ZERO)).size()
	assert_between(count, 3, 9)


func test_no_running_dust_in_the_air_during_a_sidestep_or_right_after_another_puff() -> void:
	var triggers: DustTriggers = DustTriggers.new(_tuning)
	_puffs(triggers, _run(0.0, 2))
	assert_eq(_puffs(triggers, _run(1.0, 60) + _run(0.0, 10, FORWARD, Vector3.ZERO) + _run(1.0, 30), false), [] as Array[int])
	assert_eq(_puffs(triggers, _run(1.0, 60)), [] as Array[int], "running on after it is no start")
	assert_eq(_puffs(triggers, _run(2.0, 5), false) + _puffs(triggers, _run(0.0, 30, FORWARD, Vector3.ZERO)), [] as Array[int],
			"nor is the end of a sidestep a stop")
	triggers.made()
	assert_eq(_puffs(triggers, _run(1.0, 10)), [] as Array[int], "a start right after another puff")
	triggers.reset()
	assert_eq(_puffs(triggers, _run(0.0, 2) + _run(1.0, 5)), [DustTriggers.Puff.START] as Array[int])


# --- DustCloud ---

func test_a_puff_bursts_out_low_to_the_ground_and_is_gone_in_time() -> void:
	var cloud: DustCloud = DustCloud.new(_tuning)
	var at: Vector3 = Vector3(10, 2, 5)
	cloud.add(at, Vector3.ZERO, Vector3.UP, 1.0)
	assert_eq(cloud.showing, DustCloud.BLOBS_PER_PUFF)
	var widest: float = 0.0
	var highest: float = 0.0
	var ticks: int = 0
	while cloud.showing > 0 and ticks < 200:
		cloud.advance(TICK)
		ticks += 1
		for i: int in DustCloud.ROOM:
			var blob: Transform3D = cloud.blob(i)
			var radius: float = blob.basis.get_scale().x * 0.5
			if radius > 0.001:
				widest = maxf(widest, Vector2(blob.origin.x - at.x, blob.origin.z - at.z).length() + radius)
				highest = maxf(highest, blob.origin.y + radius - at.y)
	assert_almost_eq(ticks * TICK, _tuning.dust_time, 0.05)
	assert_between(widest, 0.35, 0.55, "about half its width to each side")
	assert_between(highest, 0.1, 0.4)


func test_a_pushed_puff_goes_that_way_and_lies_along_a_slope() -> void:
	var cloud: DustCloud = DustCloud.new(_tuning)
	var ground: Vector3 = Vector3(0, 2, 1).normalized()  # falls toward +Z
	cloud.add(Vector3.ZERO, Vector3(0, 0, 3), ground, 1.0)
	for i: int in 6:
		cloud.advance(TICK)
	var middle: Vector3 = Vector3.ZERO
	for i: int in DustCloud.BLOBS_PER_PUFF:
		middle += cloud.blob(i).origin / DustCloud.BLOBS_PER_PUFF
	assert_gt(middle.z, 0.1)
	assert_between(ground.dot(middle), 0.0, 0.2, "along the ground")


func test_no_dust_without_a_size_and_many_puffs_take_the_oldest_places() -> void:
	var cloud: DustCloud = DustCloud.new(_tuning)
	cloud.add(Vector3.ZERO, Vector3.ZERO, Vector3.UP, 0.0)
	assert_eq(cloud.showing, 0)
	for i: int in DustCloud.PUFFS + 3:
		cloud.add(Vector3.ZERO, Vector3.ZERO, Vector3.UP, 1.0)
	assert_eq(cloud.showing, DustCloud.ROOM)
	cloud.clear()
	assert_eq(cloud.showing, 0)
	assert_eq(cloud.blob(0).basis.get_scale().x, 0.0)


# --- StepSounds ---

func test_a_foot_is_quieter_when_slow_and_silent_when_standing() -> void:
	var sounds: StepSounds = StepSounds.new(_tuning)
	assert_eq(sounds.step(0, 0.0), 0.0, "the idle settling")
	assert_almost_eq(sounds.step(0, _tuning.move_speed), 1.0, 0.0001)
	sounds.advance(1.0)
	assert_between(sounds.step(0, _tuning.move_speed * 0.5), 0.4, 0.9)
	sounds.advance(1.0)
	assert_eq(sounds.step(0, _tuning.move_speed * 2.0), 1.0, "never louder than full")


func test_one_landing_of_a_foot_sounds_once() -> void:
	var sounds: StepSounds = StepSounds.new(_tuning)
	assert_gt(sounds.step(0, 5.0), 0.0)
	sounds.advance(0.05)
	assert_eq(sounds.step(0, 5.0), 0.0, "the same foot again at once")
	assert_gt(sounds.step(1, 5.0), 0.0, "the other foot")
	sounds.advance(0.3)
	assert_gt(sounds.step(0, 5.0), 0.0)
	sounds.advance(0.3)
	assert_gt(sounds.land(1.0), sounds.land(0.0), "a harder landing is louder")
	assert_almost_eq(sounds.land(0.0), _tuning.landing_soft_volume, 0.0001)
	assert_eq(sounds.step(0, 5.0) + sounds.step(1, 5.0), 0.0, "the feet of a landing are the landing")
	sounds.reset()
	assert_gt(sounds.step(0, 5.0), 0.0)


func test_a_sidestep_sounds_once_even_if_the_foot_comes_down_after_it() -> void:
	var sounds: StepSounds = StepSounds.new(_tuning)
	sounds.sidestep(10.0)
	assert_eq(sounds.step(0, 0.0), 1.0, "as loud as the sidestep was fast")
	assert_eq(sounds.step(1, 0.0), 0.0, "the other foot, settling")
	sounds.sidestep(10.0)
	sounds.land(0.0)
	sounds.advance(1.0)
	assert_eq(sounds.step(0, 0.0), 0.0, "off an edge: the landing was its sound")
	sounds.sidestep(10.0)
	sounds.reset()
	assert_eq(sounds.step(0, 0.0), 0.0, "F5")


func test_a_soft_landing_is_a_footstep_and_the_feet_stay_silent_after_it() -> void:
	var sounds: StepSounds = StepSounds.new(_tuning)
	assert_eq(sounds.land_softly(5.5), 1.0)
	assert_eq(sounds.step(0, 5.5), 0.0)
	assert_eq(sounds.step(1, 5.5), 0.0)
	assert_eq(sounds.land_softly(0.0), _tuning.footstep_slow_volume, "never silent")


func test_never_the_same_footstep_twice_in_a_row_and_all_of_them_used() -> void:
	var sounds: StepSounds = StepSounds.new(_tuning, 7)
	var used: Dictionary = {}
	var last: int = -1
	for i: int in 200:
		var pick: int = sounds.pick(5)
		assert_ne(pick, last)
		last = pick
		used[pick] = true
		assert_between(sounds.pitch(), 1.0 - _tuning.sound_pitch_spread, 1.0 + _tuning.sound_pitch_spread)
		assert_between(sounds.volume(), 1.0 - _tuning.sound_volume_spread, 1.0)
	assert_eq(used.size(), 5)
	assert_eq(sounds.pick(1), 0, "with only one there is no choice")
