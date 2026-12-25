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


func test_smooth_vector3_one_second_matches_the_closed_form() -> void:
	# Same decay on each axis: from (0, 10, -4) toward (2, 10, 4), the gap closes by 1 - e^-3 = 0.9502129
	# in one second at rate 3: x = 2 * 0.9502129, y stays 10, z = -4 + 8 * 0.9502129.
	var f: float = 0.9502129
	var expected: Vector3 = Vector3(2.0 * f, 10.0, -4.0 + 8.0 * f)
	for rate: int in [30, 144]:
		var v: Vector3 = Vector3(0, 10, -4)
		for i: int in rate:
			v = CameraMath.smooth_vector3(v, Vector3(2, 10, 4), 3.0, 1.0 / float(rate))
		assert_almost_eq(v, expected, Vector3(0.00001, 0.00001, 0.00001), "%d ticks per second" % rate)


func test_smooth_single_step_value() -> void:
	# rate 2, delta 0.5: factor 1 - e^-1 = 0.6321206. From 0 toward 10 gives 6.321206.
	assert_almost_eq(CameraMath.smooth_float(0.0, 10.0, 2.0, 0.5), 6.321206, 0.0001)


func test_smooth_never_overshoots_even_with_a_huge_step() -> void:
	var v: float = CameraMath.smooth_float(0.0, 1.0, 50.0, 10.0)
	assert_between(v, 0.0, 1.0)
	assert_almost_eq(v, 1.0, 0.0001)


func test_smooth_with_zero_delta_changes_nothing() -> void:
	assert_eq(CameraMath.smooth_float(3.0, 9.0, 5.0, 0.0), 3.0)
	assert_eq(CameraMath.smooth_vector3(Vector3(1, 2, 3), Vector3(9, 9, 9), 5.0, 0.0), Vector3(1, 2, 3))
