extends GutTest
## Tests for CameraMath. Expected values are worked out by hand.


func test_pitch_clamps_to_the_limits() -> void:
	# Negative looks down on the player from above.
	assert_eq(CameraMath.clamp_pitch(-80.0, -60.0, 35.0), -60.0)
	assert_eq(CameraMath.clamp_pitch(50.0, -60.0, 35.0), 35.0)
	assert_eq(CameraMath.clamp_pitch(-20.0, -60.0, 35.0), -20.0)
	assert_eq(CameraMath.clamp_pitch(-60.0, -60.0, 35.0), -60.0)
	assert_eq(CameraMath.clamp_pitch(35.0, -60.0, 35.0), 35.0)


func test_distance_clamps_to_the_limits() -> void:
	assert_eq(CameraMath.clamp_distance(10.0, 2.0, 8.0), 8.0)
	assert_eq(CameraMath.clamp_distance(1.0, 2.0, 8.0), 2.0)
	assert_eq(CameraMath.clamp_distance(4.5, 2.0, 8.0), 4.5)


func test_mouse_wheel_steps_stop_at_the_limits() -> void:
	# Ten wheel clicks of 0.5 m outward from 4.5 m would be 9.5 m; the limit is 8.
	var d: float = 4.5
	for i: int in 10:
		d = CameraMath.clamp_distance(d + 0.5, 2.0, 8.0)
	assert_eq(d, 8.0)


func test_smooth_float_one_second_matches_the_closed_form() -> void:
	# Rate 5 per second from 0 toward 1 for one second: 1 - e^-5 = 0.9932621.
	var expected: float = 0.9932621
	for rate: int in [30, 60, 144]:
		var v: float = 0.0
		for i: int in rate:
			v = CameraMath.smooth_float(v, 1.0, 5.0, 1.0 / float(rate))
		assert_almost_eq(v, expected, 0.00001, "%d ticks per second" % rate)


func test_smooth_single_step_value() -> void:
	# rate 2, delta 0.5: factor 1 - e^-1 = 0.6321206. From 0 toward 10 gives 6.321206.
	assert_almost_eq(CameraMath.smooth_float(0.0, 10.0, 2.0, 0.5), 6.321206, 0.0001)


func test_smooth_never_overshoots_even_with_a_huge_step() -> void:
	var v: float = CameraMath.smooth_float(0.0, 1.0, 50.0, 10.0)
	assert_between(v, 0.0, 1.0)
	assert_almost_eq(v, 1.0, 0.0001)


func test_smooth_with_zero_delta_changes_nothing() -> void:
	assert_eq(CameraMath.smooth_float(3.0, 9.0, 5.0, 0.0), 3.0)


# --- following a moving target ---

## Follows a target moving at 5.5 m/s along x and 2 m/s up, for the frames given, at rates 60 and 15.
func _follow(frames: Array[float]) -> Vector3:
	var speed: Vector3 = Vector3(5.5, 2.0, 0.0)
	var target: Vector3 = Vector3.ZERO
	var camera: Vector3 = Vector3.ZERO
	for delta: float in frames:
		var from: Vector3 = target
		target += speed * delta
		camera = CameraMath.follow_vector3(camera, from, target, 60.0, 15.0, delta)
	return target - camera


func _even_frames(seconds: float, fps: int) -> Array[float]:
	var frames: Array[float] = []
	for i: int in roundi(seconds * fps):
		frames.append(1.0 / fps)
	return frames


func test_the_trail_is_speed_over_rate_at_any_frame_rate() -> void:
	# After a second the trail has settled: 5.5 / 60 = 0.091667 m sideways, 2 / 15 = 0.133333 m in height.
	for fps: int in [30, 60, 144]:
		assert_almost_eq(_follow(_even_frames(1.0, fps)), Vector3(0.091667, 0.133333, 0.0), Vector3.ONE * 0.0001, "%d fps" % fps)


func test_the_trail_builds_up_the_same_at_any_frame_rate_and_with_uneven_frames() -> void:
	# 1/30 s after the start: 0.091667 * (1 - e^-2) = 0.079261, and 0.133333 * (1 - e^-0.5) = 0.052463.
	var expected: Vector3 = Vector3(0.079261, 0.052463, 0.0)
	assert_almost_eq(_follow([1.0 / 30.0]), expected, Vector3.ONE * 0.00001, "one frame")
	assert_almost_eq(_follow(_even_frames(1.0 / 30.0, 60)), expected, Vector3.ONE * 0.00001, "two frames")
	assert_almost_eq(_follow(_even_frames(1.0 / 30.0, 300)), expected, Vector3.ONE * 0.00001, "ten frames")
	assert_almost_eq(_follow([0.001, 0.02, 0.0, 0.004, 1.0 / 30.0 - 0.025]), expected, Vector3.ONE * 0.00001, "uneven frames")


func test_following_a_target_that_stands_still_is_plain_smoothing() -> void:
	assert_almost_eq(CameraMath.follow_float(0.0, 10.0, 10.0, 2.0, 0.5), 6.321206, 0.0001)
	assert_eq(CameraMath.follow_float(3.0, 9.0, 9.0, 5.0, 0.0), 3.0, "no time, no change")
