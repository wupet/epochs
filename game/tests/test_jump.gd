extends GutTest
## The jump rule: how high and how long, falling, and which presses count.

const TICK: float = 1.0 / 60.0

var _tuning: FeelTuning
var _jump: Jump


func before_each() -> void:
	_tuning = FeelTuning.new()
	_tuning.jump_height = 1.2
	_tuning.jump_rise_time = 0.28
	_tuning.jump_fall_time = 0.24
	_tuning.max_fall_speed = 25.0
	_tuning.jump_buffer_time = 0.1
	_tuning.jump_coyote_time = 0.1
	_jump = Jump.new(_tuning)


## Ticks in the air or on the ground, with nothing pressed. Returns whether any of them jumped.
func _wait(count: int, grounded: bool, free: bool = true) -> bool:
	var jumped: bool = false
	for i: int in range(count):
		_jump.advance(TICK, grounded, free)
		jumped = jumped or _jump.started
	return jumped


func _tick(grounded: bool, free: bool = true) -> bool:
	return _wait(1, grounded, free)


# --- the shape of the jump ---

func test_the_height_and_times_are_the_tuned_ones_at_any_tick_length() -> void:
	for rate: float in [30.0, 60.0, 61.7, 144.0]:
		_jump.reset()
		var delta: float = 1.0 / rate
		_jump.press()
		var height: float = 0.0
		var highest: float = 0.0
		var top_at: float = 0.0
		var time: float = 0.0
		var down_at: float = -1.0
		while down_at < 0.0 and time < 2.0:
			var before: float = height
			height += _jump.advance(delta, time == 0.0, true) * delta
			time += delta
			if height > highest:
				highest = height
				top_at = time
			if height <= 0.0:
				down_at = time - delta * (0.0 - height) / (before - height)
		assert_lt(highest, 1.2 + 0.0001, "never above the tuned height at %s/s" % rate)
		# The top falls between two ticks: at worst half a tick from the nearest one.
		assert_gt(highest, 1.2 - 1.2 / (0.24 * 0.24) * delta * delta * 0.25 - 0.0001, "height at %s/s" % rate)
		assert_almost_eq(top_at, 0.28, delta * 0.51, "rise time at %s/s" % rate)
		assert_almost_eq(down_at, 0.52, 0.002, "back down at %s/s" % rate)


func test_the_height_is_exact_whatever_the_ticks() -> void:
	# The same moment reached in one tick, in many, and in uneven ones is the same height.
	for parts: Array in [[0.4], [0.1, 0.3], [0.2, 0.01, 0.19], [0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05]]:
		_jump.reset()
		_jump.press()
		var height: float = 0.0
		var first: bool = true
		for part: float in parts:
			height += _jump.advance(part, first, true) * part
			first = false
		assert_almost_eq(height, 1.2 * (1.0 - pow(0.12 / 0.24, 2.0)), 0.0001, "0.12 s after the top, in %d ticks" % parts.size())


func test_a_fall_off_an_edge_uses_the_fall_gravity() -> void:
	_tick(true)
	assert_eq(_jump.speed, 0.0, "nothing on the ground")
	var height: float = 0.0
	for i: int in range(12):
		height += _jump.advance(TICK, false, true) * TICK
	var gravity: float = 2.0 * 1.2 / (0.24 * 0.24)
	assert_almost_eq(height, -0.5 * gravity * 0.2 * 0.2, 0.0001)
	assert_almost_eq(_jump.speed, -gravity * 0.2, 0.0001)


func test_a_fall_stops_speeding_up_at_the_maximum() -> void:
	_tuning.max_fall_speed = 10.0
	var last: float = 0.0
	for i: int in range(60):
		last = _jump.advance(TICK, false, true)
		assert_gt(last, -10.0001)
	assert_almost_eq(last, -10.0, 0.0001)
	assert_almost_eq(_jump.speed, -10.0, 0.0001)


func test_landing_gives_the_fall_speed_once() -> void:
	_wait(12, false)
	assert_almost_eq(_jump.land(), 2.0 * 1.2 / (0.24 * 0.24) * 0.2, 0.0001)
	assert_eq(_jump.land(), 0.0)
	assert_eq(_jump.speed, 0.0)


func test_a_ceiling_ends_the_rise() -> void:
	_jump.press()
	_tick(true)
	assert_gt(_jump.speed, 0.0)
	_jump.stop_rising()
	assert_eq(_jump.speed, 0.0)
	_tick(false)
	assert_lt(_jump.speed, 0.0, "and it falls")


# --- which presses count ---

func test_one_press_is_one_jump() -> void:
	assert_false(_wait(5, true), "none without a press")
	_jump.press()
	assert_true(_tick(true))
	assert_false(_wait(31, false))
	assert_false(_wait(30, true), "not again on landing, nor by holding on")


func test_a_press_just_before_landing_counts_up_to_the_buffer_time() -> void:
	for early: int in range(1, 10):
		_jump.reset()
		_wait(30, false)
		_jump.press()
		assert_false(_wait(early, false), "not in the air")
		assert_eq(_tick(true), early <= 6, "pressed %d ticks before (0.1 s is 6)" % early)
		assert_false(_wait(20, true), "and nothing is left over")


func test_a_press_just_after_an_edge_counts_up_to_the_coyote_time() -> void:
	for late: int in range(1, 10):
		_jump.reset()
		_tick(true)
		_wait(late - 1, false)
		_jump.press()
		assert_eq(_tick(false), late <= 6, "on tick %d in the air (0.1 s is 6)" % late)


func test_a_coyote_jump_rises_as_high_as_any_other() -> void:
	_tick(true)
	_wait(4, false)
	assert_lt(_jump.speed, 0.0)
	_jump.press()
	_tick(false)
	assert_almost_eq(_jump.speed, 2.0 * 1.2 / 0.28 - 2.0 * 1.2 / (0.28 * 0.28) * TICK, 0.0001)


func test_the_coyote_time_never_gives_a_second_jump() -> void:
	_jump.press()
	assert_true(_tick(true))
	for i: int in range(8):
		_jump.press()
		assert_false(_tick(false), "pressed again on tick %d" % i)
	# Nor after a jump that was itself just after an edge.
	_jump.reset()
	_tick(true)
	_jump.press()
	assert_true(_tick(false))
	_jump.press()
	assert_false(_tick(false))


func test_nothing_to_jump_from_at_the_start_or_after_a_reset() -> void:
	_jump.press()
	assert_false(_tick(false), "a new player in the air")
	_wait(10, false)
	_tick(true)
	_jump.reset()
	_jump.press()
	assert_false(_tick(false), "no coyote time is left over")
	_jump.press()
	_jump.reset()
	assert_false(_wait(5, true), "no press is left over")
	assert_eq(_jump.speed, 0.0)


func test_a_press_during_a_sidestep_waits_for_its_end() -> void:
	for early: int in range(1, 30):
		_jump.reset()
		_wait(3, true, false)
		_jump.press()
		assert_false(_wait(early, true, false), "not during the step")
		assert_true(_tick(true, true), "pressed %d ticks before the end" % early)
		assert_false(_wait(20, true), "once")


func test_a_press_during_a_sidestep_off_an_edge_runs_out_in_the_air() -> void:
	for falling: int in range(1, 10):
		_jump.reset()
		_tick(true)
		_jump.press()
		_wait(12, false, false)  # too long past the edge for a late jump
		assert_false(_wait(falling, false), "not in the air")
		assert_eq(_tick(true), falling <= 6, "landing %d ticks after the step" % falling)


func test_times_of_zero_still_allow_an_ordinary_jump() -> void:
	_tuning.jump_buffer_time = 0.0
	_tuning.jump_coyote_time = 0.0
	_jump.press()
	assert_true(_tick(true))
	_jump.reset()
	_tick(true)
	_jump.press()
	assert_false(_tick(false), "no coyote time")
	assert_false(_tick(true), "no buffer")
