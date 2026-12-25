extends GutTest
## The rules for stepping up and down (StepRules), easing the drawn height (HeightEase), and moving
## in the air (MovementRules.next_velocity).

const RADIUS: float = 0.35


func _tilted(degrees: float) -> Vector3:
	return Vector3(0.0, cos(deg_to_rad(degrees)), sin(deg_to_rad(degrees)))


# --- StepRules ---

func test_the_height_the_capsules_round_bottom_touches_at() -> void:
	assert_almost_eq(StepRules.touch_height(2.0, Vector3.UP, RADIUS), 2.0, 0.0001, "flat floor: at the feet")
	assert_almost_eq(StepRules.touch_height(2.0, _tilted(60.0), RADIUS), 2.0 + RADIUS * 0.5, 0.0001)
	assert_almost_eq(StepRules.touch_height(2.0, Vector3.BACK, RADIUS), 2.0 + RADIUS, 0.0001, "a wall: at the widest")


func test_what_can_be_stood_on() -> void:
	assert_true(StepRules.walkable(Vector3.UP))
	assert_true(StepRules.walkable(_tilted(44.0)))
	assert_false(StepRules.walkable(_tilted(46.0)))
	assert_false(StepRules.walkable(Vector3.BACK))
	assert_false(StepRules.walkable(Vector3.ZERO))


func test_a_step_is_low_enough_up_to_the_tuned_height() -> void:
	assert_true(StepRules.low_enough(1.4, 1.0, 0.4))
	assert_true(StepRules.low_enough(0.2, 1.0, 0.4), "anything lower")
	assert_false(StepRules.low_enough(1.45, 1.0, 0.4))


func test_the_way_off_an_edge_and_how_far() -> void:
	# Touching at 60 degrees, the edge is r sin 60 from the middle. The rest of the radius clears it.
	var off: Vector3 = StepRules.way_off(_tilted(60.0), RADIUS)
	assert_almost_eq(off.normalized(), Vector3.BACK, Vector3.ONE * 0.0001)
	assert_between(off.length(), RADIUS * (1.0 - sin(deg_to_rad(60.0))), RADIUS * (1.0 - sin(deg_to_rad(60.0))) + 0.05)
	assert_eq(StepRules.way_off(Vector3.UP, RADIUS), Vector3.ZERO, "no way off flat ground")


func test_the_rise_a_slope_explains() -> void:
	var up: Vector3 = Vector3(0.0, 0.0, -1.0)  # against the tilt: uphill
	assert_almost_eq(StepRules.slope_rise(up, _tilted(20.0)), tan(deg_to_rad(20.0)), 0.0001)
	assert_almost_eq(StepRules.slope_rise(-up, _tilted(20.0)), -tan(deg_to_rad(20.0)), 0.0001)
	assert_eq(StepRules.slope_rise(up, Vector3.UP), 0.0)


# --- HeightEase ---

func test_the_drawn_height_starts_where_it_was_and_catches_up_in_the_tuned_time() -> void:
	var tuning: FeelTuning = FeelTuning.new()
	for time: float in [0.1, 0.3]:
		tuning.step_smooth_time = time
		for rise: float in [0.4, -0.4]:
			var ease_height: HeightEase = HeightEase.new(tuning)
			ease_height.moved(rise)
			assert_almost_eq(ease_height.offset, -rise, 0.0001, "still drawn at the old height")
			var last: float = absf(rise)
			for i: int in range(20):
				ease_height.advance(time / 20.0)
				assert_lt(absf(ease_height.offset), last, "always nearer")
				assert_eq(signf(ease_height.offset), -signf(rise), "never past it")
				last = absf(ease_height.offset)
			assert_lt(last, 0.05 * absf(rise), "95%% there after %s s" % time)


func test_the_easing_is_the_same_at_any_tick_length() -> void:
	var one: HeightEase = HeightEase.new(FeelTuning.new())
	var many: HeightEase = HeightEase.new(FeelTuning.new())
	one.moved(0.3)
	many.moved(0.3)
	one.advance(0.05)
	for i: int in range(10):
		many.advance(0.005)
	assert_almost_eq(one.offset, many.offset, 0.0001)


func test_steps_add_up_but_never_beyond_one_whole_step() -> void:
	var tuning: FeelTuning = FeelTuning.new()
	tuning.step_height = 0.4
	var ease_height: HeightEase = HeightEase.new(tuning)
	ease_height.moved(0.2)
	ease_height.moved(0.1)
	assert_almost_eq(ease_height.offset, -0.3, 0.0001)
	ease_height.moved(0.3)
	assert_almost_eq(ease_height.offset, -0.4, 0.0001)


func test_no_easing_and_a_reset() -> void:
	var tuning: FeelTuning = FeelTuning.new()
	var ease_height: HeightEase = HeightEase.new(tuning)
	ease_height.moved(0.3)
	ease_height.advance(0.02)
	ease_height.reset()
	assert_eq(ease_height.offset, 0.0)
	ease_height.advance(0.02)
	assert_eq(ease_height.offset, 0.0, "nothing left of the speed either")
	tuning.step_smooth_time = 0.0
	ease_height.moved(0.3)
	assert_eq(ease_height.offset, 0.0, "a time of 0 doesn't ease")


# --- in the air ---

func test_the_air_acceleration_covers_starting_stopping_and_turning_in_the_air() -> void:
	var tuning: FeelTuning = FeelTuning.new()
	tuning.move_speed = 5.0
	tuning.air_acceleration = 40.0
	for modifier: float in [0.5, 1.0, 1.5]:
		var top: float = 5.0 * modifier
		var change: float = 40.0 * modifier * 0.01
		var start: Vector3 = MovementRules.next_velocity(Vector3.ZERO, Vector3.RIGHT, tuning, modifier, 0.01, 0.0, true)
		assert_almost_eq(start.x, change, 0.0001, "starting at %sx" % modifier)
		var stop: Vector3 = MovementRules.next_velocity(Vector3.RIGHT * top, Vector3.ZERO, tuning, modifier, 0.01, 0.0, true)
		assert_almost_eq(stop.x, top - change, 0.0001, "stopping at %sx" % modifier)
		var turn: Vector3 = MovementRules.next_velocity(Vector3.RIGHT * top, Vector3.LEFT, tuning, modifier, 0.01, 1.0, true)
		assert_almost_eq(turn.x, top - change, 0.0001, "turning at %sx" % modifier)
		assert_almost_eq(MovementRules.next_velocity(start, Vector3.RIGHT, tuning, modifier, 9.0, 0.0, true).x, top, 0.0001, "no faster than running")
