extends GutTest
## Tests for MovementRules. Expected values are worked out by hand (see the comments), not
## copied from the formulas in the rules.

const SQRT_HALF: float = 0.70710678

# World directions of "forward" (W) and "right" (D) for a camera at each yaw, worked out from
# the Godot convention: yaw 0 looks along -Z, a positive yaw turns the camera to the left (+90 deg
# looks along -X).
const YAW_CASES: Array[Dictionary] = [
	{"yaw_deg": 0.0, "forward": Vector3(0, 0, -1), "right": Vector3(1, 0, 0)},
	{"yaw_deg": 90.0, "forward": Vector3(-1, 0, 0), "right": Vector3(0, 0, -1)},
	{"yaw_deg": 180.0, "forward": Vector3(0, 0, 1), "right": Vector3(-1, 0, 0)},
	{"yaw_deg": -90.0, "forward": Vector3(1, 0, 0), "right": Vector3(0, 0, 1)},
]


func _tuning(speed: float, accel: float, decel: float) -> FeelTuning:
	var t: FeelTuning = FeelTuning.new()
	t.move_speed = speed
	t.acceleration = accel
	t.deceleration = decel
	return t


# --- effective_speed ---

func test_effective_speed_is_base_times_modifier() -> void:
	assert_almost_eq(MovementRules.effective_speed(5.5, 1.0), 5.5, 0.0001)
	assert_almost_eq(MovementRules.effective_speed(5.5, 0.5), 2.75, 0.0001)
	assert_almost_eq(MovementRules.effective_speed(5.5, 1.5), 8.25, 0.0001)


func test_effective_speed_never_negative() -> void:
	assert_eq(MovementRules.effective_speed(5.5, 0.0), 0.0)
	assert_eq(MovementRules.effective_speed(5.5, -1.0), 0.0)


# --- camera_relative_direction ---

func test_direction_zero_for_no_input() -> void:
	for c: Dictionary in YAW_CASES:
		var d: Vector3 = MovementRules.camera_relative_direction(Vector2.ZERO, deg_to_rad(c["yaw_deg"] as float))
		assert_eq(d, Vector3.ZERO)


func test_direction_each_wasd_combination_at_four_yaws() -> void:
	# Input as Input.get_vector gives it: x right, y back. W = (0,-1), S = (0,1), A = (-1,0), D = (1,0).
	# Diagonals come out of get_vector already normalised, so (+-0.7071, +-0.7071).
	for c: Dictionary in YAW_CASES:
		var fwd: Vector3 = c["forward"]
		var right: Vector3 = c["right"]
		var yaw: float = deg_to_rad(c["yaw_deg"] as float)
		var label: String = "yaw %s" % c["yaw_deg"]
		var cases: Array[Array] = [
			[Vector2(0, -1), fwd, "W"],
			[Vector2(0, 1), -fwd, "S"],
			[Vector2(-1, 0), -right, "A"],
			[Vector2(1, 0), right, "D"],
			[Vector2(-SQRT_HALF, -SQRT_HALF), (fwd - right) * SQRT_HALF, "W+A"],
			[Vector2(SQRT_HALF, -SQRT_HALF), (fwd + right) * SQRT_HALF, "W+D"],
			[Vector2(-SQRT_HALF, SQRT_HALF), (-fwd - right) * SQRT_HALF, "S+A"],
			[Vector2(SQRT_HALF, SQRT_HALF), (-fwd + right) * SQRT_HALF, "S+D"],
		]
		for k: Array in cases:
			var got: Vector3 = MovementRules.camera_relative_direction(k[0] as Vector2, yaw)
			assert_almost_eq(got, k[1] as Vector3, Vector3(0.0001, 0.0001, 0.0001), "%s, %s" % [label, k[2]])


func test_direction_at_a_diagonal_yaw() -> void:
	# Camera yaw 45 deg looks along (-sin45, 0, -cos45) = (-0.7071, 0, -0.7071). W goes that way.
	var d: Vector3 = MovementRules.camera_relative_direction(Vector2(0, -1), deg_to_rad(45.0))
	assert_almost_eq(d, Vector3(-SQRT_HALF, 0, -SQRT_HALF), Vector3(0.0001, 0.0001, 0.0001))


func test_direction_is_unit_length_and_flat() -> void:
	# Even a long input vector gives a unit direction on the ground plane.
	var d: Vector3 = MovementRules.camera_relative_direction(Vector2(1, -1), 0.3)
	assert_almost_eq(d.length(), 1.0, 0.0001)
	assert_eq(d.y, 0.0)


# --- next_velocity ---

func test_velocity_one_tick_accelerates_by_acceleration_times_delta() -> void:
	# accel 20 m/s2 for 1/16 s = 1.25 m/s (exact in binary), straight along +X.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = MovementRules.next_velocity(Vector3.ZERO, Vector3(1, 0, 0), t, 1.0, 0.0625)
	assert_almost_eq(v, Vector3(1.25, 0, 0), Vector3(0.0001, 0.0001, 0.0001))


func test_velocity_reaches_target_in_same_time_at_every_modifier() -> void:
	# speed 5, accel 20: 0.25 s to full speed at modifier 1. With delta 1/16 s that is exactly 4 ticks.
	# At 0.5x: target 2.5, accel 10 -> 0.625 per tick -> 4 ticks. At 1.5x: target 7.5, accel 30 -> 1.875 -> 4 ticks.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	for m: float in [0.5, 1.0, 1.5]:
		var target: float = 5.0 * m
		var v: Vector3 = Vector3.ZERO
		for i: int in 3:
			v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, m, 0.0625)
		assert_lt(v.x, target - 0.1, "after 3 ticks still below the target at %sx" % m)
		v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, m, 0.0625)
		assert_almost_eq(v.x, target, 0.0001, "after 4 ticks at full speed at %sx" % m)


func test_velocity_time_to_full_speed_at_60_ticks_per_second() -> void:
	# 0.25 s = 15 ticks at 60/s. After 14 ticks (0.2333 s) still short; after 15 it is there.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	for m: float in [0.5, 1.0, 1.5]:
		var v: Vector3 = Vector3.ZERO
		for i: int in 14:
			v = MovementRules.next_velocity(v, Vector3(0, 0, -1), t, m, 1.0 / 60.0)
		assert_lt(v.length(), 5.0 * m - 0.01, "short of full speed after 14 ticks at %sx" % m)
		v = MovementRules.next_velocity(v, Vector3(0, 0, -1), t, m, 1.0 / 60.0)
		assert_almost_eq(v, Vector3(0, 0, -5.0 * m), Vector3(0.001, 0.001, 0.001), "full speed after 15 ticks at %sx" % m)


func test_velocity_holds_speed_with_input_held() -> void:
	# Direction (0.6, 0, 0.8) at speed 5 is velocity (3, 0, 4), and it stays there.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = Vector3(3, 0, 4)
	for i: int in 30:
		v = MovementRules.next_velocity(v, Vector3(0.6, 0, 0.8), t, 1.0, 1.0 / 60.0)
	assert_almost_eq(v, Vector3(3, 0, 4), Vector3(0.0001, 0.0001, 0.0001))


func test_velocity_stops_in_same_time_at_every_modifier() -> void:
	# decel 40: from 5 m/s that is 0.125 s = exactly 2 ticks of 1/16 s (2.5 per tick).
	# 0.5x: from 2.5, decel 20, 1.25 per tick -> 2 ticks. 1.5x: from 7.5, decel 60, 3.75 per tick -> 2 ticks.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	for m: float in [0.5, 1.0, 1.5]:
		var v: Vector3 = Vector3(5.0 * m, 0, 0)
		v = MovementRules.next_velocity(v, Vector3.ZERO, t, m, 0.0625)
		assert_almost_eq(v.x, 2.5 * m, 0.0001, "halfway after one tick at %sx" % m)
		v = MovementRules.next_velocity(v, Vector3.ZERO, t, m, 0.0625)
		assert_almost_eq(v, Vector3.ZERO, Vector3(0.0001, 0.0001, 0.0001), "stopped after two ticks at %sx" % m)


func test_velocity_stopping_does_not_overshoot_or_reverse() -> void:
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = MovementRules.next_velocity(Vector3(0.1, 0, 0), Vector3.ZERO, t, 1.0, 0.5)
	assert_eq(v, Vector3.ZERO)


func test_velocity_changing_direction_moves_straight_toward_new_target() -> void:
	# From (5,0,0) toward (0,0,5): the gap is (-5,0,5), length 7.0711. One tick of 1.25 m/s covers
	# 1.25/7.0711 = 0.17678 of it, so x = 5 - 0.88388 and z = 0.88388.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = MovementRules.next_velocity(Vector3(5, 0, 0), Vector3(0, 0, 1), t, 1.0, 0.0625)
	assert_almost_eq(v, Vector3(4.11612, 0, 0.88388), Vector3(0.0001, 0.0001, 0.0001))


func test_velocity_slowing_to_a_lower_target_decelerates_at_the_speed_it_has() -> void:
	# Running at 7.5 (1.5x, speed/base = 1.5) and the modifier drops to 0.5x (target 2.5): the
	# deceleration is scaled by max(0.5, 1, 1.5) = 1.5, so 40 * 1.5 = 60 m/s2, 3.75 per 1/16 s tick.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = MovementRules.next_velocity(Vector3(7.5, 0, 0), Vector3(1, 0, 0), t, 0.5, 0.0625)
	assert_almost_eq(v.x, 3.75, 0.0001)


func test_velocity_modifier_dropping_to_zero_stops_as_fast_as_a_normal_stop() -> void:
	# Full speed 5 m/s, modifier drops to 0: deceleration scale max(0, 1, 1) = 1 -> 2.5 per tick,
	# stopped in 2 ticks, the same as the normal stop at 1x (not frozen, not drifting).
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = Vector3(5, 0, 0)
	v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, 0.0, 0.0625)
	assert_almost_eq(v.x, 2.5, 0.0001)
	v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, 0.0, 0.0625)
	assert_eq(v, Vector3.ZERO)


func test_velocity_modifier_dropping_to_point_one_brakes_hard_then_holds_the_slow_speed() -> void:
	# Target is 0.5 m/s. Overspeed brakes at scale 1 (2.5 per tick): 5 -> 2.5 -> 0.5 (arrives, no
	# undershoot), then holds 0.5.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = Vector3(5, 0, 0)
	v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, 0.1, 0.0625)
	assert_almost_eq(v.x, 2.5, 0.0001)
	v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, 0.1, 0.0625)
	assert_almost_eq(v.x, 0.5, 0.0001)
	v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, 0.1, 0.0625)
	assert_almost_eq(v.x, 0.5, 0.0001)


func test_velocity_modifier_dropping_to_point_one_with_no_input_also_stops_promptly() -> void:
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = Vector3(5, 0, 0)
	v = MovementRules.next_velocity(v, Vector3.ZERO, t, 0.1, 0.0625)
	assert_almost_eq(v.x, 2.5, 0.0001)
	v = MovementRules.next_velocity(v, Vector3.ZERO, t, 0.1, 0.0625)
	assert_eq(v, Vector3.ZERO, "2.5 m/s is still above the 0.5 top speed, so it brakes at scale 1 and stops")


func test_velocity_dropping_from_fast_to_zero_modifier_stops_in_finite_time() -> void:
	# From 7.5 m/s (1.5x) to modifier 0: 7.5 -> 3.75 (scale 1.5: 60 m/s2) -> 1.25 (scale 1: 2.5 per
	# tick) -> 0. Three ticks, and no exponential tail.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = Vector3(7.5, 0, 0)
	var expected: Array[float] = [3.75, 1.25, 0.0]
	for e: float in expected:
		v = MovementRules.next_velocity(v, Vector3.ZERO, t, 0.0, 0.0625)
		assert_almost_eq(v.x, e, 0.0001)


func test_velocity_always_stops_in_finite_time_at_any_modifier_drop() -> void:
	# Whatever the speed and the new modifier, with no input the speed reaches exactly 0 within
	# 1 s (60 ticks): a rate that fell with the speed would leave an endless tail.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	for start_ratio: float in [0.1, 0.5, 1.0, 1.5]:
		for m: float in [0.0, 0.05, 0.1, 0.5, 1.0, 1.5]:
			var v: Vector3 = Vector3(5.0 * start_ratio, 0, 0)
			var ticks: int = 0
			while v.length() > 0.0 and ticks < 60:
				v = MovementRules.next_velocity(v, Vector3.ZERO, t, m, 1.0 / 60.0)
				ticks += 1
			assert_eq(v, Vector3.ZERO, "stopped from %sx speed with modifier %s" % [start_ratio, m])


func test_velocity_a_slow_modifier_still_accelerates_to_its_slow_speed() -> void:
	# Modifier 0.1 from rest: target 0.5 m/s, acceleration 20 * 0.1 = 2 m/s2 -> 0.125 per tick,
	# arriving after 4 ticks. Not frozen.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = Vector3.ZERO
	for i: int in 4:
		v = MovementRules.next_velocity(v, Vector3(1, 0, 0), t, 0.1, 0.0625)
	assert_almost_eq(v.x, 0.5, 0.0001)


func test_velocity_ignores_vertical_component() -> void:
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = MovementRules.next_velocity(Vector3(0, -9, 0), Vector3(1, 0, 0), t, 1.0, 0.0625)
	assert_eq(v.y, 0.0, "horizontal velocity only")


func test_velocity_zero_modifier_stands_still() -> void:
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	var v: Vector3 = MovementRules.next_velocity(Vector3.ZERO, Vector3(1, 0, 0), t, 0.0, 0.0625)
	assert_eq(v, Vector3.ZERO)


# --- turn_toward ---
# Facing convention: yaw 0 faces -Z; positive yaw turns left. yaw 90 deg faces -X, 180 faces +Z, -90 faces +X.

func test_turn_moves_at_the_turn_rate() -> void:
	# 720 deg/s for 0.05 s = 36 deg, toward -X (yaw 90 deg).
	var y: float = MovementRules.turn_toward(0.0, Vector3(-1, 0, 0), 720.0, 0.05)
	assert_almost_eq(y, deg_to_rad(36.0), 0.0001)


func test_turn_at_60_ticks_per_second_after_a_tenth_of_a_second() -> void:
	# 6 ticks of 12 deg = 72 deg of the 180 deg turn to +Z.
	var y: float = 0.0
	for i: int in 6:
		y = MovementRules.turn_toward(y, Vector3(0, 0, 1), 720.0, 1.0 / 60.0)
	assert_almost_eq(y, deg_to_rad(72.0), 0.0001)


func test_turn_takes_the_short_way_round_across_the_wrap() -> void:
	# From 170 deg to -170 deg (direction (sin10, 0, cos10) = (0.173648, 0, 0.984808)): the short way
	# is +20 deg through 180, not -340. A 10 deg step goes to 180 deg.
	var dir: Vector3 = Vector3(0.173648, 0, 0.984808)
	var y: float = MovementRules.turn_toward(deg_to_rad(170.0), dir, 720.0, 1.0 / 72.0)
	assert_almost_eq(angle_difference(deg_to_rad(170.0), y), deg_to_rad(10.0), 0.0001, "moved +10 deg")
	# And the other way round.
	var dir2: Vector3 = Vector3(-0.173648, 0, 0.984808)
	var y2: float = MovementRules.turn_toward(deg_to_rad(-170.0), dir2, 720.0, 1.0 / 72.0)
	assert_almost_eq(angle_difference(deg_to_rad(-170.0), y2), deg_to_rad(-10.0), 0.0001, "moved -10 deg")


func test_turn_never_overshoots() -> void:
	# 20 deg to go, 36 deg available: lands on the target (yaw -90 deg faces +X).
	var y: float = MovementRules.turn_toward(deg_to_rad(-70.0), Vector3(1, 0, 0), 720.0, 0.05)
	assert_almost_eq(angle_difference(y, deg_to_rad(-90.0)), 0.0, 0.0001)
	# Once there it stays there.
	var y2: float = MovementRules.turn_toward(y, Vector3(1, 0, 0), 720.0, 0.05)
	assert_almost_eq(angle_difference(y2, deg_to_rad(-90.0)), 0.0, 0.0001)


func test_turn_with_no_direction_keeps_the_yaw() -> void:
	assert_eq(MovementRules.turn_toward(1.25, Vector3.ZERO, 720.0, 0.05), 1.25)
	# A purely vertical vector has no horizontal direction either.
	assert_eq(MovementRules.turn_toward(1.25, Vector3(0, 1, 0), 720.0, 0.05), 1.25)


func test_turn_ignores_vertical_component_of_direction() -> void:
	var a: float = MovementRules.turn_toward(0.0, Vector3(-1, 0, 0), 720.0, 0.05)
	var b: float = MovementRules.turn_toward(0.0, Vector3(-1, 5, 0), 720.0, 0.05)
	assert_almost_eq(a, b, 0.0001)


# --- turning ---

func test_turn_share_grows_with_the_angle_between_the_held_direction_and_the_velocity() -> void:
	# (1 - cos angle) / 2: straight on 0, a right angle 0.5, right round 1. 10 degrees is 0.0076.
	var v: Vector3 = Vector3(0, 0, -3)
	assert_eq(MovementRules.turn_share(v, Vector3(0, 0, -1), 5.0, 0.0), 0.0)
	assert_almost_eq(MovementRules.turn_share(v, Vector3(1, 0, 0), 5.0, 0.0), 0.5, 0.0001)
	assert_almost_eq(MovementRules.turn_share(v, Vector3(0, 0, 1), 5.0, 0.0), 1.0, 0.0001)
	assert_almost_eq(MovementRules.turn_share(v, Vector3(0.173648, 0, -0.984808), 5.0, 0.0), 0.0076, 0.0001)


func test_turn_share_is_held_through_a_standstill_until_the_turn_is_done() -> void:
	var back: Vector3 = Vector3(0, 0, 1)
	assert_eq(MovementRules.turn_share(Vector3.ZERO, back, 5.0, 1.0), 1.0, "standing still half way through")
	assert_eq(MovementRules.turn_share(back * 2.0, back, 5.0, 1.0), 1.0, "now moving the held way, not there yet")
	assert_eq(MovementRules.turn_share(back * 5.0, back, 5.0, 1.0), 0.0, "done")
	assert_eq(MovementRules.turn_share(back * 2.0, Vector3.ZERO, 5.0, 1.0), 0.0, "let go")
	assert_eq(MovementRules.turn_share(Vector3.ZERO, back, 5.0, 0.0), 0.0, "a start from rest is not a turn")


## Ticks at 60 per second until the velocity is `direction` at full speed. Checks the top speed on the way.
func _ticks_to(from: Vector3, direction: Vector3, t: FeelTuning, m: float) -> int:
	var top: float = maxf(from.length(), t.move_speed * m)
	var v: Vector3 = from
	var turning: float = 0.0
	for i: int in 120:
		if v.is_equal_approx(direction * t.move_speed * m):
			return i
		turning = MovementRules.turn_share(v, direction, t.move_speed * m, turning)
		v = MovementRules.next_velocity(v, direction, t, m, 1.0 / 60.0, turning)
		assert_true(v.length() <= top + 0.0001, "never above the top speed")
	return -1


func test_turning_right_round_uses_the_turn_acceleration_all_the_way_at_every_modifier() -> void:
	# From 5 to -5 at 120 m/s2 is 10 / 120 = 0.0833 s: 5 ticks. At 20 m/s2 it would be 30.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	t.turn_acceleration = 120.0
	for m: float in [0.5, 1.0, 1.5]:
		assert_between(_ticks_to(Vector3(0, 0, -5.0 * m), Vector3(0, 0, 1), t, m), 5, 6, "%sx" % m)


func test_turning_never_passes_the_top_speed_at_any_angle_and_starts_are_unchanged() -> void:
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	t.turn_acceleration = 120.0
	for angle: int in range(0, 360, 15):
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle))
		assert_between(_ticks_to(Vector3(0, 0, -5), way, t, 1.0), 0, 12, "%d degrees" % angle)
	assert_eq(_ticks_to(Vector3.ZERO, Vector3.FORWARD, t, 1.0), 15, "0.25 s from rest, as before")


func test_turning_while_slowed_still_arrives_in_finite_time() -> void:
	# The modifier drops while the player turns: from 7.5 m/s one way to a slow speed the other way.
	var t: FeelTuning = _tuning(5.0, 20.0, 40.0)
	t.turn_acceleration = 120.0
	for m: float in [0.05, 0.1, 0.5]:
		for angle: float in [0.0, 45.0, 90.0, 180.0]:
			var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle))
			assert_between(_ticks_to(Vector3(0, 0, -7.5), way, t, m), 1, 25, "%sx, %s degrees" % [m, angle])


# --- slope_velocity ---

func test_slope_velocity_changes_nothing_on_the_flat() -> void:
	assert_almost_eq(MovementRules.slope_velocity(Vector3(3, 0, 4), Vector3.UP), Vector3(3, 0, 4), Vector3.ONE * 0.0001)
	assert_eq(MovementRules.slope_velocity(Vector3.ZERO, Vector3(0.5, 0.8, 0).normalized()), Vector3.ZERO)


func test_slope_velocity_covers_the_same_ground_every_way_on_a_slope() -> void:
	# A 20 degree slope rising toward +X. Going straight up or down, the way along the slope is
	# 1 / cos 20 = 1.0642 times the ground covered. Straight across it is the same.
	var normal: Vector3 = Vector3(-sin(deg_to_rad(20.0)), cos(deg_to_rad(20.0)), 0.0)
	assert_almost_eq(MovementRules.slope_velocity(Vector3(5, 0, 0), normal), Vector3(5.32089, 0, 0), Vector3.ONE * 0.0001)
	assert_almost_eq(MovementRules.slope_velocity(Vector3(-5, 0, 0), normal), Vector3(-5.32089, 0, 0), Vector3.ONE * 0.0001)
	assert_almost_eq(MovementRules.slope_velocity(Vector3(0, 0, 5), normal), Vector3(0, 0, 5), Vector3.ONE * 0.0001)
	for angle: int in range(0, 360, 30):
		var flat: Vector3 = Vector3(5, 0, 0).rotated(Vector3.UP, deg_to_rad(angle))
		var push: Vector3 = MovementRules.slope_velocity(flat, normal)
		# What Godot does with it: flatten it onto the slope and keep its length.
		var moved: Vector3 = push.slide(normal).normalized() * push.length()
		assert_almost_eq(Vector3(moved.x, 0, moved.z), flat, Vector3.ONE * 0.0001, "%d degrees" % angle)


# --- slope_normal ---

func test_only_a_walkable_face_that_goes_on_through_the_tick_is_a_slope() -> void:
	var slope: Vector3 = Vector3(-sin(deg_to_rad(20.0)), cos(deg_to_rad(20.0)), 0.0)
	assert_eq(MovementRules.slope_normal(slope, slope, slope), slope, "on a ramp")
	assert_eq(MovementRules.slope_normal(slope, Vector3.ZERO, Vector3.ZERO), Vector3.UP, "tilted by an edge, nothing below")
	assert_eq(MovementRules.slope_normal(slope, Vector3.UP, Vector3.UP), Vector3.UP, "tilted by the edge of a flat floor")
	assert_eq(MovementRules.slope_normal(slope, slope, Vector3.UP), Vector3.UP, "the ramp ends during the tick")
	assert_eq(MovementRules.slope_normal(slope, slope, Vector3.ZERO), Vector3.UP, "or falls away")
