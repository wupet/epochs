extends GutTest
## The rules that keep the feet on the floor: bending a leg to reach a point (LegIk) and holding a
## foot where it was put down (FootLock).

const TICK: float = 0.01

var _tuning: FeelTuning


func before_each() -> void:
	_tuning = FeelTuning.new()
	_tuning.foot_step_time = 0.1
	_tuning.foot_step_height = 0.06
	_tuning.foot_reach = 0.3
	_tuning.foot_settle_distance = 0.05


func _near(got: Vector3, expected: Vector3, label: String = "") -> void:
	assert_almost_eq(got, expected, Vector3.ONE * 0.0001, label)


# --- LegIk ---

func test_the_ankle_gets_to_the_target_and_the_bones_keep_their_length() -> void:
	var hip: Vector3 = Vector3(0.1, 1.0, 0.0)
	var knee: Vector3 = Vector3(0.1, 0.6, 0.3)  # 0.5 long
	var ankle: Vector3 = Vector3(0.1, 0.2, 0.0)  # 0.5 long
	for target: Vector3 in [ankle, Vector3(0.1, 0.3, 0.0), Vector3(0.3, 0.2, 0.4), Vector3(-0.1, 0.25, -0.4)]:
		var leg: Array[Vector3] = LegIk.reach(hip, knee, ankle, target)
		_near(leg[1], target, "ankle at %s" % target)
		assert_almost_eq(hip.distance_to(leg[0]), 0.5, 0.0001)
		assert_almost_eq(leg[0].distance_to(leg[1]), 0.5, 0.0001)
		assert_gt((leg[0] - (hip + leg[1]) * 0.5).z, 0.0, "the knee still points forward")
	_near(LegIk.reach(hip, knee, ankle, ankle)[0], knee, "nothing to do: the same knee")


func test_a_target_out_of_reach_gives_a_straight_leg_toward_it() -> void:
	var leg: Array[Vector3] = LegIk.reach(Vector3(0, 1, 0), Vector3(0, 0.6, 0.3), Vector3(0, 0.2, 0), Vector3(0, -1, 0))
	assert_almost_eq(leg[1], Vector3(0, 0, 0), Vector3.ONE * 0.001)


func test_the_hip_comes_down_just_far_enough_to_reach() -> void:
	# A 1 m leg and a foot 0.6 m to the side: it reaches 0.8 m down (3-4-5). From 0.9 m up it must drop 0.1.
	assert_almost_eq(LegIk.drop_to_reach(Vector3(0, 0.9, 0), Vector3(0.6, 0, 0), 1.0), 0.1, 0.001)
	assert_eq(LegIk.drop_to_reach(Vector3(0, 0.7, 0), Vector3(0.6, 0, 0), 1.0), 0.0, "in reach already")
	assert_eq(LegIk.drop_to_reach(Vector3(0, 0.9, 0), Vector3(2, 0, 0), 1.0), 0.0, "no drop would help")


# --- FootLock ---

func test_a_foot_on_the_ground_stays_where_it_was_put_down() -> void:
	var foot: FootLock = FootLock.new(_tuning)
	_near(foot.update(Vector3(1, 0, 0), 0.0, true, false, true, TICK), Vector3.ZERO, "put down")
	for i: int in 20:
		var animated: Vector3 = Vector3(1.0 + i * 0.01, 0, 0)
		_near(animated + foot.update(animated, 0.01, true, false, true, TICK), Vector3(1, 0, 0), "tick %d" % i)


func test_a_lifted_foot_goes_back_to_the_animation_without_a_jump() -> void:
	var foot: FootLock = FootLock.new(_tuning)
	foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	foot.update(Vector3(0.2, 0, 0), 0.0, true, false, true, TICK)
	var last: float = -0.2
	for i: int in 12:
		var x: float = foot.update(Vector3(0.2, 0, 0), 0.2, true, false, true, TICK).x
		assert_between(x - last, 0.0, 0.035, "eases back, tick %d" % i)  # at most 1.5 / 0.1 s x 0.2 m x 0.01 s
		last = x
	assert_eq(last, 0.0)


func test_a_foot_left_too_far_behind_steps() -> void:
	var foot: FootLock = FootLock.new(_tuning)
	foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	foot.update(Vector3(0.31, 0, 0), 0.0, true, false, true, TICK)
	assert_eq(foot.state, FootLock.State.STEPPING)
	var highest: float = 0.0
	var correction: Vector3 = Vector3.ZERO
	for i: int in 11:
		correction = foot.update(Vector3(0.31, 0, 0), 0.0, true, false, true, TICK)
		highest = maxf(highest, correction.y)
	assert_almost_eq(highest, 0.06, 0.001, "lifted over the floor")
	_near(correction, Vector3.ZERO, "back in place")
	assert_eq(foot.state, FootLock.State.PLANTED)


func test_a_held_foot_can_be_told_to_step_and_starts_from_where_it_is() -> void:
	var foot: FootLock = FootLock.new(_tuning)
	foot.step(Vector3(0.2, 0, 0))
	assert_eq(foot.state, FootLock.State.FREE, "not held: nothing to do")
	foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	foot.step(Vector3(-0.2, 0.05, 0))
	assert_eq(foot.state, FootLock.State.STEPPING)
	_near(foot.update(Vector3(0.2, 0, 0), 0.0, true, false, true, 0.0), Vector3(-0.2, 0, 0), "no jump")


func test_after_stopping_a_foot_steps_into_place_only_when_it_may() -> void:
	var foot: FootLock = FootLock.new(_tuning)
	foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	foot.update(Vector3(0.1, 0, 0), 0.0, true, true, false, TICK)
	assert_eq(foot.state, FootLock.State.PLANTED, "the other foot is stepping")
	foot.update(Vector3(0.1, 0, 0), 0.0, true, true, true, TICK)
	assert_eq(foot.state, FootLock.State.STEPPING)
	var near: FootLock = FootLock.new(_tuning)
	near.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	near.update(Vector3(0.04, 0, 0), 0.0, true, true, true, TICK)
	assert_eq(near.state, FootLock.State.PLANTED, "close enough: it stays")


func test_only_coming_down_after_a_swing_is_a_step() -> void:
	var foot: FootLock = FootLock.new(_tuning)
	foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	assert_eq(foot.steps, 0, "put down for the first time")
	for swing: int in [1, 2]:
		for height: float in [0.02, 0.06, 0.15, 0.2, 0.08, 0.01, 0.0]:
			foot.update(Vector3.ZERO, height, true, false, true, TICK)
		assert_eq(foot.steps, swing)
	for height: float in [0.02, 0.045, 0.04, 0.0]:
		foot.update(Vector3.ZERO, height, true, false, true, TICK)
	assert_eq(foot.steps, 2, "hardly off the ground")
	foot.step(Vector3(0.2, 0, 0))
	for i: int in 15:
		foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	assert_eq(foot.state, FootLock.State.PLANTED)
	assert_eq(foot.steps, 2, "put back in place")
	foot.update(Vector3.ZERO, 0.2, true, false, true, TICK)
	foot.reset()
	foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	assert_eq(foot.steps, 2, "moved elsewhere")


func test_nothing_is_held_in_the_air_or_after_a_reset() -> void:
	var foot: FootLock = FootLock.new(_tuning)
	foot.update(Vector3.ZERO, 0.0, true, false, true, TICK)
	foot.update(Vector3(0.1, 0, 0), 0.0, false, false, true, TICK)
	assert_eq(foot.state, FootLock.State.FREE, "in the air")
	foot.update(Vector3.ZERO, 0.0, true, false, true, 1.0)
	foot.reset()
	_near(foot.update(Vector3(9, 0, 9), 0.0, true, false, true, TICK), Vector3.ZERO, "moved elsewhere")


# --- FootGround ---

const HERE: Vector3 = Vector3.ZERO  # the player's feet
const FLAT: Vector3 = Vector3.UP


func test_the_ground_is_the_face_the_ray_hits() -> void:
	var ground: FootGround = FootGround.new(_tuning)
	ground.look(Vector3(0.2, 0, 0), HERE, Vector3(0.2, 0.3, 0), FLAT, true, TICK)
	assert_true(ground.found, "a step 0.3 m up")
	assert_almost_eq(ground.height_at(Vector3(0.25, 0, 0)), 0.3, 0.0001, "at once, the first time")
	# A slope rising 1 in 2 toward +X.
	ground.reset()
	ground.look(Vector3(0.2, 0, 0), HERE, Vector3(0.2, 0.1, 0), Vector3(-1, 2, 0).normalized(), true, TICK)
	assert_almost_eq(ground.height_at(Vector3(0.4, 0, 0)), 0.2, 0.0001, "the plane goes on past the ray")


func test_nothing_within_reach_a_steep_face_or_the_air_is_no_ground() -> void:
	# In each case the foot hangs as if on a floor level with the player's own.
	var ground: FootGround = FootGround.new(_tuning)
	for c: Array in [[Vector3.INF, FLAT, true], [Vector3(0, -0.6, 0), FLAT, true], [Vector3(0, 0.6, 0), FLAT, true],
			[Vector3(0, 0.1, 0), Vector3(1, 0.5, 0).normalized(), true], [Vector3(0, 0.1, 0), FLAT, false]]:
		ground.reset()
		ground.look(HERE, HERE, c[0] as Vector3, c[1] as Vector3, c[2] as bool, TICK)
		assert_false(ground.found, "%s" % [c])
		assert_almost_eq(ground.height_at(HERE), 0.0, 0.0001)


func test_a_new_surface_is_eased_to_without_a_pop() -> void:
	var ground: FootGround = FootGround.new(_tuning)
	ground.look(HERE, HERE, HERE, FLAT, true, TICK)
	var last: float = 0.0
	for i: int in 11:
		ground.look(HERE, HERE, Vector3(0, 0.3, 0), FLAT, true, TICK)
		var now: float = ground.height_at(HERE)
		assert_between(now - last, 0.0, 0.3 * 0.16, "tick %d" % i)  # 1.5 x TICK / 0.1 s, and rounding
		last = now
	assert_almost_eq(last, 0.3, 0.0001)
	# The edge of the step: nothing below now.
	ground.look(HERE, HERE, Vector3.INF, FLAT, true, TICK)
	assert_gt(ground.height_at(HERE), 0.25, "and off it again")


func test_falling_does_not_drag_the_feet_and_a_slope_does_not_lag() -> void:
	var ground: FootGround = FootGround.new(_tuning)
	for i: int in 10:
		var body: Vector3 = Vector3(0, -0.4 * i, 0)
		ground.look(body, body, Vector3.INF, FLAT, false, TICK)
		assert_almost_eq(ground.height_at(body), body.y, 0.0001, "falls with the player")
	ground.reset()
	for i: int in 10:
		var at: Vector3 = Vector3(i * 0.1, 0, 0)
		ground.look(at, at + Vector3.UP * i * 0.05, at + Vector3.UP * i * 0.05, Vector3(-1, 2, 0).normalized(), true, TICK)
		assert_almost_eq(ground.height_at(at), i * 0.05, 0.0001, "on the slope at once")


func test_only_a_higher_level_floor_ahead_is_a_step_up() -> void:
	var slope: Vector3 = Vector3(0.0, cos(deg_to_rad(20.0)), sin(deg_to_rad(20.0)))
	assert_true(FootGround.is_step_up(Vector3.ZERO, Vector3.UP, Vector3(0.5, 0.2, 0), Vector3.UP))
	assert_false(FootGround.is_step_up(Vector3.ZERO, Vector3.UP, Vector3(0.5, 0, 0), Vector3.UP), "level")
	assert_false(FootGround.is_step_up(Vector3.ZERO, Vector3.UP, Vector3(0.5, -0.2, 0), Vector3.UP), "down")
	assert_false(FootGround.is_step_up(Vector3.ZERO, slope, Vector3(0, 0.2, -0.5), slope), "further up a ramp")
	assert_false(FootGround.is_step_up(Vector3.ZERO, Vector3.UP, Vector3(0, 0.2, -0.5), slope), "onto a ramp")


func test_the_ground_keeps_up_on_a_flight_of_steps() -> void:
	# A new step every 4 ticks. Easing that starts from rest at each one would fall further and further behind.
	var ground: FootGround = FootGround.new(_tuning)
	var last: float = 0.0
	for i: int in range(60):
		var step: Vector3 = Vector3(0, 0.2 * floorf(i / 4.0), 0)
		ground.look(step, step, step, FLAT, true, TICK)
		assert_lt(step.y - ground.height_at(step), 0.36, "tick %d: not two steps behind" % i)
		assert_gt(ground.height_at(step), last - 0.0001, "tick %d: always rising" % i)
		last = ground.height_at(step)


func test_ground_is_within_reach_of_where_the_body_is_not_only_of_where_it_is_drawn() -> void:
	var ground: FootGround = FootGround.new(_tuning)
	var step: Vector3 = Vector3(0, _tuning.foot_ground_reach + 0.1, 0)
	ground.look(HERE, HERE, step, FLAT, true, TICK)
	assert_false(ground.found, "out of reach")
	ground.reset()
	ground.look(HERE, HERE, step, FLAT, true, TICK, 0.2)
	assert_true(ground.found, "the body is 0.2 m up already")
