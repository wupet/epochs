extends GutTest
## Tests for Sidestep. The test tuning is chosen so the numbers are easy to work out by hand:
##   distance 2.0 m in 0.25 s       -> a constant 8 m/s
##   recovery 0.5 s after the step
##   lean in 0.08 s, out 0.2 s      -> smoothstep easing (0.5 at half way)

const RATES: Array[int] = [30, 60, 144]
const FORWARD: Vector3 = Vector3(0, 0, -1)
const RIGHT: Vector3 = Vector3(1, 0, 0)

var _tuning: FeelTuning


func before_each() -> void:
	_tuning = FeelTuning.new()
	_tuning.sidestep_distance = 2.0
	_tuning.sidestep_duration = 0.25
	_tuning.sidestep_recovery = 0.5
	_tuning.sidestep_lean_deg = 16.0
	_tuning.sidestep_lean_in_time = 0.08
	_tuning.sidestep_lean_out_time = 0.2


## Advances by exactly `total` seconds at `rate` ticks per second (the last tick is shorter if
## `total` is not a whole number of ticks). Returns the horizontal distance travelled.
func _advance_total(s: Sidestep, total: float, rate: int) -> Vector3:
	var dt: float = 1.0 / float(rate)
	var n: int = int(floor(total * rate + 1e-9))
	var moved: Vector3 = Vector3.ZERO
	for i: int in n:
		moved += s.advance(dt) * dt
	var rest: float = total - float(n) * dt
	if rest > 1e-9:
		moved += s.advance(rest) * rest
	return moved


func _new() -> Sidestep:
	return Sidestep.new(_tuning)


# --- how much of a tick was step ---

func test_step_share_says_how_much_of_the_last_tick_was_step() -> void:
	var s: Sidestep = _new()
	s.advance(0.1)
	assert_eq(s.step_share, 0.0, "ready: none of it")
	s.try_start(RIGHT, FORWARD)
	s.advance(0.1)
	assert_eq(s.step_share, 1.0, "all of it")
	s.advance(0.1)
	assert_eq(s.step_share, 1.0)
	var velocity: Vector3 = s.advance(0.1)  # 0.05 s of the step is left
	assert_almost_eq(s.step_share, 0.5, 0.0001, "half of it")
	assert_almost_eq(velocity.length(), 8.0 * s.step_share, 0.0001, "matches the averaged velocity")
	s.advance(0.1)
	assert_eq(s.step_share, 0.0, "recovering: none of it")


# --- states ---

func test_starts_ready_and_not_stepping() -> void:
	var s: Sidestep = _new()
	assert_eq(s.state, Sidestep.State.READY)
	assert_false(s.is_stepping())
	assert_eq(s.advance(0.016), Vector3.ZERO, "no velocity while ready")


func test_try_start_begins_a_step() -> void:
	var s: Sidestep = _new()
	assert_true(s.try_start(RIGHT, FORWARD))
	assert_eq(s.state, Sidestep.State.STEPPING)
	assert_true(s.is_stepping())
	assert_eq(s.step_direction, RIGHT)


func test_state_sequence_and_durations_at_every_rate() -> void:
	for rate: int in RATES:
		var s: Sidestep = _new()
		s.try_start(RIGHT, FORWARD)
		_advance_total(s, 0.248, rate)
		assert_eq(s.state, Sidestep.State.STEPPING, "still stepping at 0.248 s, %d/s" % rate)
		_advance_total(s, 0.004, rate)  # now at 0.252 s
		assert_eq(s.state, Sidestep.State.RECOVERING, "recovering at 0.252 s, %d/s" % rate)
		_advance_total(s, 0.496, rate)  # now at 0.748 s
		assert_eq(s.state, Sidestep.State.RECOVERING, "still recovering at 0.748 s, %d/s" % rate)
		_advance_total(s, 0.004, rate)  # now at 0.752 s
		assert_eq(s.state, Sidestep.State.READY, "ready again at 0.752 s, %d/s" % rate)


# --- distance ---

func test_total_distance_equals_the_tuned_distance_at_any_frame_rate() -> void:
	for rate: int in [30, 60, 144, 37, 7]:
		var s: Sidestep = _new()
		s.try_start(RIGHT, FORWARD)
		var moved: Vector3 = _advance_total(s, 1.0, rate)
		assert_almost_eq(moved, Vector3(2.0, 0, 0), Vector3(0.0001, 0.0001, 0.0001), "%d ticks per second" % rate)


func test_distance_when_a_tick_straddles_the_end_of_the_step() -> void:
	# 0.25 s step at 30 ticks/s: ticks of 0.0333 s, so tick 8 ends at 0.2667 and straddles 0.25.
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	var dt: float = 1.0 / 30.0
	var moved: Vector3 = Vector3.ZERO
	for i: int in 7:
		moved += s.advance(dt) * dt
	# After 7 ticks (0.2333 s): 7 * 0.0333 * 8 = 1.8667 m so far, still stepping.
	assert_almost_eq(moved.x, 1.86667, 0.0001)
	assert_true(s.is_stepping())
	var v: Vector3 = s.advance(dt)  # the straddling tick: only 0.01667 s of it is step
	# Average velocity over the tick = 8 * (0.016667 / 0.033333) = 4 m/s, giving the last 0.1333 m.
	assert_almost_eq(v.x, 4.0, 0.001)
	moved += v * dt
	assert_almost_eq(moved.x, 2.0, 0.0001)
	assert_eq(s.state, Sidestep.State.RECOVERING)


func test_distance_with_a_single_huge_tick() -> void:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	# One 0.4 s tick holds the 0.25 s step and 0.15 s of recovery: average velocity 8 * 0.25 / 0.4 = 5 m/s.
	var v: Vector3 = s.advance(0.4)
	assert_almost_eq(v.x, 5.0, 0.0001)
	assert_almost_eq(v.x * 0.4, 2.0, 0.0001, "distance covered by the one tick")
	assert_eq(s.state, Sidestep.State.RECOVERING)
	s.advance(0.4)
	assert_eq(s.state, Sidestep.State.READY, "0.55 s of recovery is more than the 0.5 s needed")


func test_step_moves_in_the_given_direction_on_the_ground_plane() -> void:
	var s: Sidestep = _new()
	# A diagonal with a vertical part: only the horizontal part counts, normalised.
	assert_true(s.try_start(Vector3(1, 7, 1), FORWARD))
	assert_almost_eq(s.step_direction, Vector3(0.70710678, 0, 0.70710678), Vector3(0.0001, 0.0001, 0.0001))
	var moved: Vector3 = _advance_total(s, 0.25, 60)
	assert_almost_eq(moved, Vector3(1.41421, 0, 1.41421), Vector3(0.0001, 0.0001, 0.0001), "2 m along the diagonal")


func test_no_input_steps_backwards_from_the_facing_direction() -> void:
	var s: Sidestep = _new()
	assert_true(s.try_start(Vector3.ZERO, Vector3(0, 0, -1)))
	assert_almost_eq(s.step_direction, Vector3(0, 0, 1), Vector3(0.0001, 0.0001, 0.0001))
	var s2: Sidestep = _new()
	assert_true(s2.try_start(Vector3.ZERO, Vector3(-1, 0, 0)))
	assert_almost_eq(s2.step_direction, Vector3(1, 0, 0), Vector3(0.0001, 0.0001, 0.0001))


func test_cannot_start_with_no_direction_and_no_facing() -> void:
	var s: Sidestep = _new()
	assert_false(s.try_start(Vector3.ZERO, Vector3.ZERO))
	assert_eq(s.state, Sidestep.State.READY)


# --- presses ignored ---

func test_presses_are_ignored_during_the_step() -> void:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 0.1, 60)
	assert_false(s.try_start(Vector3(-1, 0, 0), FORWARD), "second press ignored")
	assert_eq(s.step_direction, RIGHT, "direction unchanged")
	var moved: Vector3 = _advance_total(s, 0.9, 60)
	# 0.1 s already done (0.8 m); the rest of the step is 1.2 m, still to the right.
	assert_almost_eq(moved, Vector3(1.2, 0, 0), Vector3(0.0001, 0.0001, 0.0001))


func test_presses_are_ignored_during_the_recovery_and_accepted_after() -> void:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 0.3, 60)
	assert_eq(s.state, Sidestep.State.RECOVERING)
	assert_false(s.try_start(RIGHT, FORWARD), "press during recovery ignored")
	assert_eq(s.state, Sidestep.State.RECOVERING, "state unchanged by the ignored press")
	_advance_total(s, 0.46, 60)  # 0.76 s: recovery over
	assert_eq(s.state, Sidestep.State.READY)
	assert_true(s.try_start(Vector3(-1, 0, 0), FORWARD), "accepted once recovered")
	assert_eq(s.step_direction, Vector3(-1, 0, 0))


func test_walking_is_not_blocked_during_recovery() -> void:
	# The step contributes no velocity while recovering, so the caller's normal movement applies.
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 0.3, 60)
	assert_eq(s.state, Sidestep.State.RECOVERING)
	assert_eq(s.advance(1.0 / 60.0), Vector3.ZERO)
	assert_false(s.is_stepping())


# --- no invulnerability ---

func test_there_is_no_invulnerable_state_or_flag() -> void:
	for state_name: String in Sidestep.State.keys():
		assert_false(state_name.to_lower().contains("invul") or state_name.to_lower().contains("invinc"), state_name)
	var s: Sidestep = _new()
	for m: Dictionary in s.get_method_list():
		var n: String = (m["name"] as String).to_lower()
		assert_false(n.contains("invul") or n.contains("invinc") or n.contains("immune"), "method " + n)
	for p: Dictionary in s.get_property_list():
		var n: String = (p["name"] as String).to_lower()
		assert_false(n.contains("invul") or n.contains("invinc") or n.contains("immune"), "property " + n)


# --- live tuning ---

func test_live_edits_apply_from_the_next_sidestep() -> void:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 0.1, 60)
	_tuning.sidestep_distance = 4.0
	_tuning.sidestep_duration = 0.5
	var rest: Vector3 = _advance_total(s, 0.9, 60)
	assert_almost_eq(rest.x, 1.2, 0.0001, "the running step keeps its distance and speed")
	assert_eq(s.state, Sidestep.State.READY)
	s.try_start(RIGHT, FORWARD)
	var moved: Vector3 = _advance_total(s, 1.0, 60)
	assert_almost_eq(moved.x, 4.0, 0.0001, "the next step uses the new distance")
	s.advance(1.0)
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 0.49, 60)
	assert_true(s.is_stepping(), "and the new duration (0.5 s)")
	_advance_total(s, 0.02, 60)
	assert_false(s.is_stepping())


# --- lean ---

func test_lean_is_zero_before_any_step() -> void:
	var s: Sidestep = _new()
	assert_eq(s.lean_amount(), 0.0)
	assert_eq(s.step_direction, Vector3.ZERO)
	s.advance(0.5)
	assert_eq(s.lean_amount(), 0.0)


func test_lean_is_zero_at_the_start_of_a_step() -> void:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	assert_eq(s.lean_amount(), 0.0)


func test_lean_eases_in_holds_and_eases_out_at_every_rate() -> void:
	# In 0.08 s: half way (0.04 s) is smoothstep(0.5) = 0.5, then 1 from 0.08 s on, and still 1 at
	# the end of the step (0.25 s). The out time starts there: 0.1 s later (half of 0.2 s) it is
	# 1 - smoothstep(0.5) = 0.5, and from 0.45 s on it is 0.
	for rate: int in RATES:
		var s: Sidestep = _new()
		s.try_start(RIGHT, FORWARD)
		var label: String = "%d ticks per second" % rate
		_advance_total(s, 0.04, rate)
		assert_almost_eq(s.lean_amount(), 0.5, 0.0001, "half way in, " + label)
		_advance_total(s, 0.04, rate)
		assert_almost_eq(s.lean_amount(), 1.0, 0.0001, "in time passed, " + label)
		_advance_total(s, 0.1, rate)
		assert_almost_eq(s.lean_amount(), 1.0, 0.0001, "held mid-step, " + label)
		_advance_total(s, 0.0775, rate)  # 0.2975 s: past the end of the step (0.25 s), 0.0475 s into the out time
		assert_true(s.lean_amount() < 1.0, "easing out has begun, " + label)
		var s2: Sidestep = _new()
		s2.try_start(RIGHT, FORWARD)
		_advance_total(s2, 0.25, rate)
		assert_almost_eq(s2.lean_amount(), 1.0, 0.0001, "still 1 at the end of the step, " + label)
		_advance_total(s2, 0.1, rate)
		assert_almost_eq(s2.lean_amount(), 0.5, 0.0001, "half way out, " + label)
		_advance_total(s2, 0.1, rate)
		assert_almost_eq(s2.lean_amount(), 0.0, 0.0001, "back upright, " + label)
		_advance_total(s2, 0.3, rate)
		assert_eq(s2.lean_amount(), 0.0, "stays upright, " + label)


func test_lean_out_overlaps_the_recovery() -> void:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 0.35, 60)  # 0.1 s after the step ended
	assert_eq(s.state, Sidestep.State.RECOVERING)
	assert_almost_eq(s.lean_amount(), 0.5, 0.0001)


func test_lean_when_the_step_is_shorter_than_the_in_time() -> void:
	# Step 0.05 s, in time 0.08 s: at the end the lean is smoothstep(0.05/0.08 = 0.625)
	# = 0.625^2 * (3 - 2 * 0.625) = 0.390625 * 1.75 = 0.68359375. It then eases out from there:
	# half way through the out time it is 0.68359375 * 0.5 = 0.341796875, and then it reaches 0.
	_tuning.sidestep_duration = 0.05
	for rate: int in RATES:
		var s: Sidestep = _new()
		s.try_start(RIGHT, FORWARD)
		_advance_total(s, 0.05, rate)
		assert_almost_eq(s.lean_amount(), 0.68359375, 0.0001, "peak at step end, %d/s" % rate)
		_advance_total(s, 0.1, rate)
		assert_almost_eq(s.lean_amount(), 0.341796875, 0.0001, "half way out, %d/s" % rate)
		_advance_total(s, 0.1, rate)
		assert_almost_eq(s.lean_amount(), 0.0, 0.0001, "upright, %d/s" % rate)


func test_lean_is_continuous_and_stays_between_0_and_1() -> void:
	# The steepest part of the easing is 1.5 / in_time = 18.75 per second, so one tick of dt seconds
	# moves the lean by at most 18.75 * dt (a 1% allowance for rounding). At 144 ticks per second
	# that is 0.13, at 240 it is 0.078: a jump of 0.2 would fail both.
	for duration: float in [0.25, 0.05]:
		_tuning.sidestep_duration = duration
		for rate: int in [144, 240]:
			var s: Sidestep = _new()
			s.try_start(RIGHT, FORWARD)
			var dt: float = 1.0 / float(rate)
			var prev: float = s.lean_amount()
			var max_step: float = 1.5 / 0.08 * dt * 1.01
			assert_lt(max_step, 0.14, "the bound is tight enough to catch a 0.2 jump")
			for i: int in rate * 2:
				s.advance(dt)
				var now: float = s.lean_amount()
				assert_between(now, 0.0, 1.0)
				assert_lt(absf(now - prev), max_step, "no jump, duration %s, %d/s, tick %d" % [duration, rate, i])
				prev = now
			assert_eq(prev, 0.0, "ends at 0")


func test_lean_times_of_zero_do_not_divide_by_zero() -> void:
	_tuning.sidestep_lean_in_time = 0.0
	_tuning.sidestep_lean_out_time = 0.0
	for rate: int in RATES:
		var s: Sidestep = _new()
		s.try_start(RIGHT, FORWARD)
		var dt: float = 1.0 / float(rate)
		for i: int in rate * 2:
			s.advance(dt)
			var lean: float = s.lean_amount()
			assert_between(lean, 0.0, 1.0)
			assert_false(is_nan(lean))
		assert_eq(s.lean_amount(), 0.0)
	var s2: Sidestep = _new()
	s2.try_start(RIGHT, FORWARD)
	s2.advance(0.1)
	assert_eq(s2.lean_amount(), 1.0, "no in time: full lean straight away")
	s2.advance(0.2)
	assert_eq(s2.lean_amount(), 0.0, "no out time: upright as soon as the step ends")


func test_lean_direction_follows_the_latest_step() -> void:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 1.0, 60)
	assert_eq(s.step_direction, RIGHT, "the last step's direction is kept after it ends")
	s.try_start(Vector3(-1, 0, 0), FORWARD)
	assert_eq(s.step_direction, Vector3(-1, 0, 0))


# --- lean on a restart (recovery shorter than the lean-out) ---

## A tuning where a new step can start while the last lean is still easing out.
func _overlapping_tuning() -> void:
	_tuning.sidestep_recovery = 0.1
	_tuning.sidestep_lean_out_time = 0.5


## Starts a step to the right, runs it to 0.4 s (0.15 s after the step ended, recovery over, the
## lean 0.15 / 0.5 = 0.3 of the way out: 1 - smoothstep(0.3) = 1 - 0.09 * 2.4 = 0.784).
func _ready_but_still_leaning(rate: int) -> Sidestep:
	var s: Sidestep = _new()
	s.try_start(RIGHT, FORWARD)
	_advance_total(s, 0.4, rate)
	return s


func test_restart_in_the_same_direction_eases_in_from_the_current_lean() -> void:
	_overlapping_tuning()
	for rate: int in RATES:
		var s: Sidestep = _ready_but_still_leaning(rate)
		assert_eq(s.state, Sidestep.State.READY)
		assert_almost_eq(s.lean_amount(), 0.784, 0.0001, "mid ease-out, %d/s" % rate)
		assert_true(s.try_start(RIGHT, FORWARD))
		assert_almost_eq(s.lean_amount(), 0.784, 0.0001, "no pop at the restart, %d/s" % rate)
		# Half way through the in time: 0.784 + (1 - 0.784) * 0.5 = 0.892. Then full.
		_advance_total(s, 0.04, rate)
		assert_almost_eq(s.lean_amount(), 0.892, 0.0001, "half way in, %d/s" % rate)
		_advance_total(s, 0.04, rate)
		assert_almost_eq(s.lean_amount(), 1.0, 0.0001, "full, %d/s" % rate)
		assert_almost_eq(s.lean_vector(), RIGHT, Vector3(0.0001, 0.0001, 0.0001))


func test_restart_in_the_opposite_direction_blends_through_upright() -> void:
	_overlapping_tuning()
	var left: Vector3 = Vector3(-1, 0, 0)
	for rate: int in RATES:
		var s: Sidestep = _ready_but_still_leaning(rate)
		assert_true(s.try_start(left, FORWARD))
		assert_almost_eq(s.lean_vector(), RIGHT * 0.784, Vector3(0.0001, 0.0001, 0.0001), "no pop at the restart, %d/s" % rate)
		# Half way in: lerp(0.784 right, 1 left, 0.5) = (0.392 - 0.5) = -0.108 in x: leaning slightly left.
		_advance_total(s, 0.04, rate)
		assert_almost_eq(s.lean_vector(), Vector3(-0.108, 0, 0), Vector3(0.0001, 0.0001, 0.0001), "half way, %d/s" % rate)
		assert_almost_eq(s.lean_amount(), 0.108, 0.0001)
		_advance_total(s, 0.04, rate)
		assert_almost_eq(s.lean_vector(), left, Vector3(0.0001, 0.0001, 0.0001), "full lean left, %d/s" % rate)


func test_restart_is_continuous_every_tick_in_the_same_and_the_opposite_direction() -> void:
	_overlapping_tuning()
	for new_direction: Vector3 in [RIGHT, Vector3(-1, 0, 0), Vector3(0, 0, 1)]:
		for rate: int in [144, 240]:
			var s: Sidestep = _ready_but_still_leaning(rate)
			var dt: float = 1.0 / float(rate)
			var before: Vector3 = s.lean_vector()
			s.try_start(new_direction, FORWARD)
			# Biggest move per tick: the gap to the new lean, eased at up to 1.5 / 0.08 per second.
			var gap: float = (new_direction - before).length()
			var max_step: float = gap * 1.5 / 0.08 * dt * 1.01 + 0.0005
			assert_lt(max_step, 0.14 if new_direction == RIGHT else 0.25, "bound is tight")
			var prev: Vector3 = s.lean_vector()
			assert_lt((prev - before).length(), 0.0005, "start of the step: no pop")
			for i: int in rate:
				s.advance(dt)
				var now: Vector3 = s.lean_vector()
				assert_lt((now - prev).length(), max_step, "no jump, direction %s, %d/s, tick %d" % [new_direction, rate, i])
				assert_lt(now.length(), 1.0001, "never more than 1")
				assert_almost_eq(s.lean_amount(), now.length(), 0.0001, "amount is the length of the vector")
				prev = now


func test_lean_vector_is_zero_before_a_step_and_points_along_the_step() -> void:
	var s: Sidestep = _new()
	assert_eq(s.lean_vector(), Vector3.ZERO)
	s.try_start(Vector3(0, 0, 1), FORWARD)
	_advance_total(s, 0.1, 60)
	assert_almost_eq(s.lean_vector(), Vector3(0, 0, 1), Vector3(0.0001, 0.0001, 0.0001))
	assert_eq(s.lean_vector().y, 0.0, "horizontal")


# --- slows, boosts and the recovery ---

func test_a_slow_shortens_the_step_but_not_its_time_and_a_boost_changes_nothing() -> void:
	# modifier: metres. The distance is 2 m x min(modifier, 1).
	var cases: Dictionary[float, float] = {0.0: 0.0, 0.25: 0.5, 0.5: 1.0, 1.0: 2.0, 1.5: 2.0}
	for modifier: float in cases:
		var s: Sidestep = _new()
		assert_true(s.try_start(RIGHT, FORWARD, modifier))
		var moved: Vector3 = _advance_total(s, 0.24, 60)
		assert_true(s.is_stepping(), "still stepping at 0.24 s, %sx" % modifier)
		moved += _advance_total(s, 0.02, 60)
		assert_false(s.is_stepping(), "over at 0.26 s, %sx" % modifier)
		assert_almost_eq(moved.x, cases[modifier], 0.0001, "%sx" % modifier)


func test_the_player_is_slowed_only_during_the_recovery() -> void:
	_tuning.sidestep_recovery_speed = 0.4
	var s: Sidestep = _new()
	assert_eq(s.walk_share(), 1.0, "ready")
	s.try_start(RIGHT, FORWARD)
	assert_eq(s.walk_share(), 1.0, "stepping: the step has its own speed")
	_advance_total(s, 0.3, 60)
	assert_eq(s.walk_share(), 0.4, "recovering")
	_advance_total(s, 0.5, 60)
	assert_eq(s.walk_share(), 1.0, "ready again")
