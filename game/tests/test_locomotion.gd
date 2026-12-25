extends GutTest
## The pose maths for the character: which clips to blend, how fast to play them, how to lean and
## which way to point the legs.

const BLEND_SPEEDS: Array[float] = [0.5, 1.0, 2.5, 5.0, 8.0]


## Ground covered per second by the blended clips when played at `cps` cycles per second.
func _foot_speed(speed: float, blend_speed: float, cps: float) -> float:
	var g: float = Locomotion.run_weight(speed, blend_speed)
	return Locomotion.move_weight(speed, blend_speed) * Locomotion.stride_at(g) * cps


func test_standing_still_is_all_idle() -> void:
	assert_eq(Locomotion.move_weight(0.0, 2.5), 0.0)
	assert_eq(Locomotion.run_weight(0.0, 2.5), 0.0)


func test_walk_becomes_run_exactly_at_the_blend_speed() -> void:
	for blend: float in BLEND_SPEEDS:
		assert_almost_eq(Locomotion.run_weight(blend, blend), 1.0, 0.0001)
		assert_lt(Locomotion.run_weight(blend * 0.9, blend), 1.0)
		assert_eq(Locomotion.run_weight(blend * 2.0, blend), 1.0)
		assert_eq(Locomotion.move_weight(blend, blend), 1.0)


func test_weights_never_step_as_speed_rises() -> void:
	for blend: float in BLEND_SPEEDS:
		var last_move: float = 0.0
		var last_run: float = 0.0
		for i: int in range(1, 1201):
			var speed: float = i * 0.01
			var move: float = Locomotion.move_weight(speed, blend)
			var run: float = Locomotion.run_weight(speed, blend)
			assert_true(move >= last_move and move - last_move < 0.05, "move weight smooth at %s" % speed)
			assert_true(run >= last_run and run - last_run < 0.05, "run weight smooth at %s" % speed)
			last_move = move
			last_run = run


func test_playback_rate_makes_the_feet_cover_the_ground_speed() -> void:
	for blend: float in BLEND_SPEEDS:
		for speed: float in [0.2, 0.8, 1.5, 2.75, 5.5, 8.25, 10.0]:
			var cps: float = Locomotion.cycles_per_second(speed, blend, Locomotion.run_weight(speed, blend))
			assert_almost_eq(_foot_speed(speed, blend, cps), speed, 0.001, "%s m/s, blend %s" % [speed, blend])


func test_the_measured_strides_start_at_the_walk_and_end_at_the_run() -> void:
	assert_almost_eq(Locomotion.stride_at(0.0), Locomotion.WALK_STRIDE, 0.01)
	assert_almost_eq(Locomotion.stride_at(1.0), Locomotion.RUN_STRIDE, 0.01)
	var last: float = 0.0
	for i: int in range(101):
		var stride: float = Locomotion.stride_at(i * 0.01)
		assert_between(stride - last, 0.0001, 0.08 if i > 0 else 2.0, "no step at %d%%" % i)
		last = stride


func test_standing_still_has_a_finite_playback_rate() -> void:
	assert_true(is_finite(Locomotion.cycles_per_second(0.0, 2.5, 0.0)))


func test_run_rate_covers_the_ground_with_the_run_clip_alone() -> void:
	assert_almost_eq(Locomotion.run_cycles_per_second(10.0) * Locomotion.RUN_STRIDE, 10.0, 0.001)


func test_lean_tips_the_head_toward_the_lean_whichever_way_the_model_faces() -> void:
	for lean_angle: float in [0.0, 45.0, 90.0, 200.0]:
		var toward: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(lean_angle))
		for facing_deg: float in [0.0, 90.0, 180.0, 270.0]:
			var b: Basis = Locomotion.lean_basis(toward, 16.0) * Basis(Vector3.UP, deg_to_rad(facing_deg))
			var head: Vector3 = b * Vector3.UP
			assert_almost_eq(head.dot(toward), sin(deg_to_rad(16.0)), 0.0001)
			assert_almost_eq(head.y, cos(deg_to_rad(16.0)), 0.0001)


func test_lean_scales_with_the_vector_and_is_upright_at_zero() -> void:
	assert_eq(Locomotion.lean_basis(Vector3.ZERO, 16.0), Basis.IDENTITY)
	var half: Vector3 = Locomotion.lean_basis(Vector3(0.5, 0, 0), 16.0) * Vector3.UP
	assert_almost_eq(half.x, sin(deg_to_rad(8.0)), 0.0001)


func test_legs_turn_to_the_step_and_run_backwards_for_a_backward_step() -> void:
	# Yaw 0 faces -Z. x: how far the legs turn (radians, positive = left), y: +1 forwards, -1 backwards.
	var cases: Array[Array] = [
		[Vector3.FORWARD, 0.0, 1.0],
		[Vector3.LEFT, 90.0, 1.0],
		[Vector3.RIGHT, -90.0, 1.0],
		[Vector3.BACK, 0.0, -1.0],
		[Vector3(-1, 0, 1), -45.0, -1.0],
		[Vector3(1, 0, 1), 45.0, -1.0],
	]
	for facing: float in [0.0, 1.0, PI, -2.5]:
		for c: Array in cases:
			var dir: Vector3 = (c[0] as Vector3).normalized().rotated(Vector3.UP, facing)
			var legs: Vector2 = Locomotion.step_legs(dir, facing)
			assert_almost_eq(rad_to_deg(legs.x), c[1] as float, 0.01, "%s turn" % c[0])
			assert_eq(legs.y, c[2] as float, "%s play direction" % c[0])


func test_legs_never_turn_past_the_step_as_the_facing_catches_up() -> void:
	for angle_deg: float in [90.0, -90.0, 45.0, -60.0]:
		var step: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle_deg))
		var legs: Vector2 = Locomotion.step_legs(step, 0.0)
		assert_almost_eq(rad_to_deg(Locomotion.leg_turn(legs, step, 0.0, 1.0)), angle_deg, 0.01, "all the way at first")
		assert_almost_eq(rad_to_deg(Locomotion.leg_turn(legs, step, 0.0, 0.5)), angle_deg * 0.5, 0.01, "scaled")
		for i: int in range(11):
			var facing: float = deg_to_rad(angle_deg) * i * 0.1
			var hips: float = facing + Locomotion.leg_turn(legs, step, facing, 0.8)
			assert_true(absf(hips) <= absf(deg_to_rad(angle_deg)) + 0.0001, "%s: facing %s, hips %s" % [angle_deg, facing, hips])
		var past: float = deg_to_rad(angle_deg) * 1.2
		assert_eq(Locomotion.leg_turn(legs, step, past, 1.0), 0.0, "facing already past the step")


func test_legs_running_backwards_never_turn_past_the_line_of_the_step() -> void:
	var step: Vector3 = Vector3(-1, 0, 1).normalized()  # back-left: the hips turn 45 degrees right
	var legs: Vector2 = Locomotion.step_legs(step, 0.0)
	assert_almost_eq(rad_to_deg(Locomotion.leg_turn(legs, step, 0.0, 1.0)), -45.0, 0.01)
	assert_almost_eq(rad_to_deg(Locomotion.leg_turn(legs, step, deg_to_rad(-30.0), 1.0)), -15.0, 0.01)


func test_exit_velocity_carries_on_only_the_way_that_is_held() -> void:
	var step: Vector3 = Vector3.RIGHT
	assert_eq(Locomotion.step_exit_velocity(step, Vector3.ZERO, 5.5), Vector3.ZERO, "nothing held: stop")
	assert_eq(Locomotion.step_exit_velocity(step, Vector3.RIGHT, 5.5), Vector3.RIGHT * 5.5, "same way: run on")
	assert_eq(Locomotion.step_exit_velocity(step, Vector3.LEFT, 5.5), Vector3.ZERO, "opposite: start from rest")
	assert_almost_eq(Locomotion.step_exit_velocity(step, Vector3.BACK, 5.5).length(), 0.0, 0.0001)
	var diagonal: Vector3 = Vector3(1, 0, 1).normalized()
	assert_almost_eq(Locomotion.step_exit_velocity(step, diagonal, 5.5).length(), 5.5 * sqrt(0.5), 0.0001)


func test_only_the_time_in_the_air_is_sped_up() -> void:
	# A foot is down from 0.03 to 0.18 and from 0.53 to 0.68 of the cycle.
	for phase: float in [0.03, 0.1, 0.18, 0.53, 0.6, 0.68]:
		assert_almost_eq(Locomotion.air_rate(phase, 1.0, 1.8), 1.0, 0.0001, "foot down at %s" % phase)
	for phase: float in [0.35, 0.85]:
		assert_almost_eq(Locomotion.air_rate(phase, 1.0, 1.8), 1.8, 0.0001, "in the air at %s" % phase)
		assert_almost_eq(Locomotion.air_rate(phase, 0.5, 1.8), 1.4, 0.0001, "half as much for half a run")
		assert_eq(Locomotion.air_rate(phase, 0.0, 1.8), 1.0, "a walk has no time in the air")
		assert_eq(Locomotion.air_rate(phase, 1.0, 1.0), 1.0, "1 turns it off")
	var last: float = Locomotion.air_rate(0.0, 1.0, 1.8)
	for i: int in range(1, 1001):
		var now: float = Locomotion.air_rate(i * 0.001, 1.0, 1.8)
		assert_lt(absf(now - last), 0.05, "no step at %s" % (i * 0.001))
		last = now


func test_flattening_keeps_a_share_of_the_height_and_holds_low_feet_down() -> void:
	# The clip lifts both feet up to 0.25 m. At 0.4 the first (1 - 0.4) * 0.125 = 0.075 m stay on the
	# floor, and the rest shrinks so that 0.25 m becomes 0.1. Half way, at 0.1625, it is 0.05.
	assert_almost_eq(Locomotion.flattened_height(0.25, 0.4), 0.1, 0.0001)
	assert_almost_eq(Locomotion.flattened_height(0.1625, 0.4), 0.05, 0.0001)
	assert_eq(Locomotion.flattened_height(0.075, 0.4), 0.0)
	assert_eq(Locomotion.flattened_height(0.02, 0.4), 0.0)


func test_flattening_leaves_the_clip_alone_at_1_and_never_goes_below_the_floor() -> void:
	for height: float in [-0.03, 0.0, 0.02, 0.1, 0.25, 0.3]:
		assert_almost_eq(Locomotion.flattened_height(height, 1.0), height, 0.0001, "as animated")
	assert_eq(Locomotion.flattened_height(-0.03, 0.4), -0.03, "a sunken foot is FootPlant's to lift")
	assert_eq(Locomotion.flattened_height(0.25, 0.0), 0.0, "no bounce at all")
	var last: float = 0.0
	for i: int in range(301):
		var now: float = Locomotion.flattened_height(i * 0.001, 0.4)
		assert_between(now - last, 0.0, 0.0011, "no jump at %d mm" % i)
		last = now
