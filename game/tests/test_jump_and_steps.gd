extends SceneTest
## Jumping and stepping up with the real player: in the arena, and on slabs built far away from it.
## Whole runs are played inside one physics frame, by calling the player's tick directly.

const TICK: float = 1.0 / 60.0
## Where the test's own slabs are, clear of the arena.
const FAR: Vector3 = Vector3(200.0, 0.0, 0.0)
const MODIFIERS: Array[float] = [0.5, 1.0, 1.5]

var _took_off: Array[bool] = []
var _landed: Array[float] = []


func before_each() -> void:
	await super.before_each()
	tuning.copy_values_from(FeelTuning.new())
	player.set_physics_process(false)
	_took_off.clear()
	_landed.clear()
	player.took_off.connect(func(by_jump: bool) -> void: _took_off.append(by_jump))
	player.landed.connect(func(fall_speed: float) -> void: _landed.append(fall_speed))


## Puts the player at `at`, with forward pointing `yaw_deg`, and lets it settle.
func _put(at: Vector3, yaw_deg: float = 0.0, modifier: float = 1.0) -> void:
	release_all()
	player.reset_to(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at))
	player.view_yaw = deg_to_rad(yaw_deg)
	player.speed_modifier = modifier
	_play(1)
	_took_off.clear()
	_landed.clear()


## Plays `count` ticks. `each` runs before every one of them and may stop it by returning true.
func _play(count: int, each: Callable = Callable()) -> void:
	for i: int in range(count):
		if each.is_valid() and each.call(i) == true:
			return
		player._physics_process(TICK)


func _height() -> float:
	return player.global_position.y


## Adds a solid shape, and waits until the physics world has it.
func _solid(shape: Shape3D, at: Transform3D) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.transform = at
	main.add_child(body)
	return body


## A box with the middle of its top at `top`.
func _box(top: Vector3, size: Vector3) -> StaticBody3D:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	return _solid(shape, Transform3D(Basis.IDENTITY, top + Vector3.DOWN * size.y * 0.5))


## A slope rising towards -Z at `degrees`, `length` long, its low end's top edge at `low`.
func _slope(low: Vector3, degrees: float, length: float) -> StaticBody3D:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(8.0, 1.0, length)
	var turn: Basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
	return _solid(shape, Transform3D(turn, low + turn * Vector3(0.0, -0.5, -length * 0.5)))


# --- jumping ---

func test_a_jump_is_as_high_and_long_as_tuned_and_says_so() -> void:
	await get_tree().physics_frame
	_put(OPEN_FLOOR)
	assert_true(player.is_grounded(), "on the ground at once")
	player.request_jump()
	var highest: Array[float] = [0.0]
	_play(60, func(_i: int) -> bool:
		highest[0] = maxf(highest[0], _height())
		return false)
	assert_almost_eq(highest[0], 1.2, 0.005)
	assert_eq(_took_off, [true] as Array[bool])
	assert_eq(_landed.size(), 1)
	assert_almost_eq(_landed[0], 2.0 * 1.2 / 0.24, 0.6, "the speed it came down at")
	assert_eq(player.vertical_speed(), 0.0)


func test_the_time_in_the_air_and_rising_then_falling() -> void:
	await get_tree().physics_frame
	_put(OPEN_FLOOR)
	player.request_jump()
	var in_air: Array[int] = [0]
	var rising: Array[int] = [0]
	_play(60, func(_i: int) -> bool:
		in_air[0] += int(not player.is_grounded())
		rising[0] += int(player.vertical_speed() > 0.0)
		return false)
	assert_almost_eq(in_air[0] * TICK, 0.52, TICK)
	assert_almost_eq(rising[0] * TICK, 0.28, TICK)


func test_any_fall_uses_the_tuned_fall() -> void:
	await get_tree().physics_frame
	for time: float in [0.24, 0.48]:
		tuning.jump_fall_time = time
		_put(OPEN_FLOOR + Vector3.UP * 6.0)
		_play(17)  # 18 with the one in _put: 0.3 s
		assert_almost_eq(6.0 - _height(), 0.5 * 2.4 / (time * time) * 0.09, 0.01, "%s s" % time)


func test_presses_just_before_landing_and_just_after_an_edge() -> void:
	await get_tree().physics_frame
	for early: int in [1, 5, 9]:
		_put(OPEN_FLOOR + Vector3.UP * 0.5)
		var floor_at: Array[int] = [0]
		_play(60, func(i: int) -> bool:
			floor_at[0] = i
			return player.is_grounded())
		_put(OPEN_FLOOR + Vector3.UP * 0.5)
		_took_off.clear()
		_play(40, func(i: int) -> bool:
			if i == floor_at[0] - early:
				player.request_jump()
			return false)
		assert_eq(_took_off.has(true), early < 7, "pressed %d ticks before landing" % early)
	for late: int in [1, 5, 9]:
		_put(Vector3(17.0, 2.0, -10.0), -90.0)
		hold(&"move_forward")
		var off: Array[int] = [-1]
		_play(60, func(i: int) -> bool:
			if off[0] < 0 and not player.is_grounded():
				off[0] = i
			if off[0] >= 0 and i == off[0] + late - 1:
				player.request_jump()
			return off[0] >= 0 and i > off[0] + late)
		assert_eq(_took_off.has(true), late < 7, "pressed %d ticks after the edge" % late)


func test_a_sidestep_in_the_air_does_nothing_and_is_not_saved_up() -> void:
	await get_tree().physics_frame
	_put(OPEN_FLOOR)
	player.request_jump()
	_play(90, func(i: int) -> bool:
		if i > 0 and not player.is_grounded():
			player.request_sidestep()
		assert_false(player.is_sidestepping())
		return false)
	assert_almost_eq(player.global_position, OPEN_FLOOR, Vector3.ONE * 0.01)


func test_a_jump_pressed_late_in_a_sidestep_comes_out_when_it_ends() -> void:
	await get_tree().physics_frame
	for press: int in [2, 10]:  # the step is 13.2 ticks long
		_put(OPEN_FLOOR)
		player.request_sidestep()
		_play(40, func(i: int) -> bool:
			if i == press:
				player.request_jump()
			if player.is_sidestepping():
				assert_true(player.is_grounded(), "not during the step")
			return false)
		assert_eq(_took_off.has(true), press == 10, "pressed on tick %d" % press)


func test_f5_clears_a_jump_and_a_press() -> void:
	await get_tree().physics_frame
	_put(OPEN_FLOOR)
	player.request_jump()
	_play(5)
	player.request_jump()
	player.reset_to(Transform3D(Basis.IDENTITY, OPEN_FLOOR))
	assert_eq(player.vertical_speed(), 0.0)
	_took_off.clear()
	_play(20)
	assert_eq(_took_off.size(), 0)
	assert_almost_eq(player.global_position, OPEN_FLOOR, Vector3.ONE * 0.01)


func test_the_speed_in_the_air_is_the_running_speed_and_can_be_steered() -> void:
	await get_tree().physics_frame
	for modifier: float in MODIFIERS:
		_put(OPEN_FLOOR, 0.0, modifier)
		player.request_jump()
		hold(&"move_forward")
		_play(12)
		assert_almost_eq(player.ground_speed(), 5.5 * modifier, 0.02, "full speed in 0.2 s at %sx" % modifier)
		release_all()
		hold(&"move_back")
		_play(18)
		assert_false(player.is_grounded())
		assert_almost_eq(player.velocity.z, 5.5 * modifier, 0.02, "and right round within the jump at %sx" % modifier)


## Average speed over the ground of doing `each` again and again while holding forward. With
## sidesteps it is taken from the start of one to the start of a later one.
func _average(each: Callable) -> float:
	hold(&"move_forward")
	var started_at: Array[int] = []
	var places: Array[Vector3] = []
	var was: Array[bool] = [false]
	var from: Vector3 = player.global_position
	for i: int in range(200):
		each.call()
		var before: Vector3 = player.global_position
		_play(1)
		if player.is_sidestepping() and not was[0]:
			started_at.append(i)
			places.append(before)
		was[0] = player.is_sidestepping()
	if started_at.size() > 1:
		return flat_distance(places[-1], places[0]) / ((started_at[-1] - started_at[0]) * TICK)
	return flat_distance(player.global_position, from) / (200.0 * TICK)


func test_nothing_is_faster_than_running() -> void:
	_box(FAR, Vector3(8, 1, 80))
	_slope(FAR + Vector3(20, 0, 20), 20.0, 60.0)
	for i: int in range(40):  # stairs of 0.35 m, 1 m deep
		_box(FAR + Vector3(40, i * 0.35, 20.0 - i), Vector3(8, 1, 1))
	await ticks(2)
	var starts: Dictionary[String, Vector4] = {
		"on the flat": Vector4(0, 0, 38, 0), "up the ramp": Vector4(20, 0.4, 19, 0),
		"down the ramp": Vector4(20, 17.0, -26, 180), "up the stairs": Vector4(40, 0, 20, 0),
		"down the stairs": Vector4(40, 11.9, -14, 180)}
	var ways: Dictionary[String, Callable] = {
		"hopping": func() -> void: player.request_jump(),
		"sidestep, jump, sidestep": func() -> void:
			player.request_sidestep()
			player.request_jump(),
		"jump, then sidestep": func() -> void:
			player.request_jump()
			if player.is_grounded() and _landed.size() % 2 == 1:
				player.request_sidestep(),
	}
	for start: String in starts:
		var at: Vector4 = starts[start]
		for modifier: float in MODIFIERS:
			for way: String in ways:
				_put(FAR + Vector3(at.x, at.y, at.z), at.w, modifier)
				var average: float = _average(ways[way])
				assert_gt(average, 1.0, "%s %s at %sx got going" % [way, start, modifier])
				assert_lt(average, 5.5 * modifier + 0.001, "%s %s at %sx" % [way, start, modifier])
				release_all()


func test_the_ledge_cannot_be_reached_by_jumping() -> void:
	await get_tree().physics_frame
	# Beside its three open sides, close and with a run-up, straight at it and slantwise.
	for side: Vector3 in [Vector3(14, 0, -7), Vector3(18, 0, -10), Vector3(14, 0, -13), Vector3(17.8, 0, -7)]:
		var out: Vector3 = (side - Vector3(14, 0, -10)).normalized()
		for back: float in [0.36, 0.9, 1.6]:
			for slant: float in [-35.0, 0.0, 35.0]:
				_put(side + out * back, rad_to_deg(atan2(out.x, out.z)) + slant)
				hold(&"move_forward")
				var highest: Array[float] = [0.0]
				_play(130, func(_i: int) -> bool:
					player.request_jump()
					highest[0] = maxf(highest[0], _height())
					return false)
				assert_lt(highest[0], 1.36, "from %s, %s m back, slant %s" % [side, back, slant])


func test_the_one_metre_wall_can_be_cleared_from_a_run_and_from_beside_it() -> void:
	await get_tree().physics_frame
	var near: float = -8.8  # its south face; the far one is at -9.2
	for modifier: float in [1.0, 1.5]:
		var on_top: int = 0
		var over: int = 0
		for step: int in range(12):
			var gap: float = 0.4 + step * 0.1  # from the player's middle to the face at the jump
			_put(Vector3(-15.0, 0.0, near + 3.0), 0.0, modifier)
			hold(&"move_forward")
			var landed_on_top: Array[bool] = [false]
			_play(90, func(_i: int) -> bool:
				if player.global_position.z - near <= gap and _took_off.is_empty():
					player.request_jump()
				landed_on_top[0] = landed_on_top[0] or (player.is_grounded() and _height() > 0.95)
				return player.global_position.z < near - 1.2)
			if player.global_position.z < near - 1.1:
				over += 1
				on_top += int(landed_on_top[0])
		assert_eq(over, 12, "over it from 0.4 to 1.5 m away at %sx" % modifier)
		gut.p("1 m wall at %sx: %d of 12 touched the top on the way" % [modifier, on_top])
	# Standing against it.
	_put(Vector3(-15.0, 0.0, near + 0.36))
	hold(&"move_forward")
	_play(10)
	assert_gt(player.global_position.z, near + 0.3, "it blocks a run")
	player.request_jump()
	_play(60)
	assert_lt(player.global_position.z, near - 1.0, "over it from standing beside it")
	# And stopping on top.
	_put(Vector3(-15.0, 0.0, near + 0.36))
	hold(&"move_forward")
	player.request_jump()
	_play(60, func(_i: int) -> bool:
		if player.global_position.z < near - 0.1:
			release_all()
		return false)
	assert_almost_eq(_height(), 1.0, 0.03, "standing on top")


func test_a_running_jump_clears_the_gap_and_a_standing_one_does_not() -> void:
	await get_tree().physics_frame
	var edge: float = 11.6  # of the near platform; the far one starts at 14.7
	var cleared: Array[float] = []
	for step: int in range(-8, 17):
		var at: float = edge + step * 0.05
		_put(Vector3(9.0, 0.9, 0.0), -90.0)
		hold(&"move_forward")
		_play(70, func(_i: int) -> bool:
			if player.global_position.x >= at - 0.0001 and _took_off.count(true) == 0:
				player.request_jump()
			return player.global_position.x > 15.2)
		if player.is_grounded() and _height() > 0.85:
			cleared.append(step * 0.05)
	gut.p("gap cleared when jumping at these distances past the edge: %s" % [cleared])
	assert_gt(cleared.size(), 11, "a jump over at least 0.6 m of the run-up clears it")
	assert_true(cleared.has(0.0), "from the edge itself")
	for from: float in [-0.3, 0.0, 0.1, 0.2, 0.24]:  # 0.24 is as far out as anyone can stand
		_put(Vector3(edge + from, 0.9, 0.0), -90.0)
		_play(5)
		player.request_jump()
		hold(&"move_forward")
		_play(60)
		assert_almost_eq(_height(), 0.0, 0.02, "standing jump from %s m past the edge" % from)


# --- stepping up and down ---

## Runs or sidesteps at a long step of `height`, `angle` degrees off straight. Returns the height reached.
func _try_step(row: float, height: float, angle: float, modifier: float, sidestep: bool) -> float:
	_put(FAR + Vector3(row, 0.0, 1.0), angle, modifier)
	hold(&"move_forward")
	_play(150, func(_i: int) -> bool:
		if sidestep:
			player.request_sidestep()
		return player.global_position.z < -0.4)
	return _height()


func test_steps_up_to_the_tuned_height_from_any_angle_and_nothing_higher() -> void:
	_box(FAR, Vector3(400, 1, 10))
	var heights: Array[float] = [0.05, 0.2, 0.3, 0.4, 0.45, 0.5, 0.6, 0.75]
	for i: int in range(heights.size()):
		_box(FAR + Vector3(i * 40.0 - 150.0, heights[i], -2.0), Vector3(36, heights[i], 4))
	await ticks(2)
	for i: int in range(heights.size()):
		for angle: float in [0.0, 20.0, -45.0, 70.0, 80.0]:
			for modifier: float in MODIFIERS:
				for sidestep: bool in [false, true]:
					var label: String = "%s m at %s degrees, %sx%s" % [heights[i], angle, modifier, ", sidestepping" if sidestep else ""]
					var reached: float = _try_step(i * 40.0 - 150.0 + signf(angle) * 12.0, heights[i], angle, modifier, sidestep)
					if heights[i] <= 0.4:
						assert_almost_eq(reached, heights[i], 0.03, label)
						assert_eq(_took_off.size(), 0, "never in the air: " + label)
					else:
						assert_almost_eq(reached, 0.0, 0.03, label)


func test_a_run_of_steps_costs_no_speed_and_never_leaves_the_ground() -> void:
	_box(FAR + Vector3(0, 0, 6), Vector3(8, 1, 12))
	var top: float = 0.0
	for i: int in range(12):
		top += [0.2, 0.3, 0.4][i % 3] as float
		_box(FAR + Vector3(0, top, -0.4 - i * 0.8), Vector3(8, top, 0.8))
	_box(FAR + Vector3(0, top, -12.6), Vector3(8, top, 6))
	await ticks(2)
	for modifier: float in MODIFIERS:
		for down: bool in [false, true]:
			_put(FAR + (Vector3(0, top, -12.0) if down else Vector3(0, 0, 3.0)), 180.0 if down else 0.0, modifier)
			hold(&"move_forward")
			_play(10)
			var slowest: Array[float] = [INF]
			var fastest: Array[float] = [0.0]
			_play(400, func(_i: int) -> bool:
				slowest[0] = minf(slowest[0], player.ground_speed())
				fastest[0] = maxf(fastest[0], player.ground_speed())
				return player.global_position.z > FAR.z + 1.0 if down else player.global_position.z < FAR.z - 11.0)
			var label: String = "%s at %sx" % ["down" if down else "up", modifier]
			assert_almost_eq(_height(), 0.0 if down else top, 0.03, "got there: " + label)
			assert_eq(_took_off.size(), 0, "on the ground all the way: " + label)
			assert_between(slowest[0], 5.5 * modifier * 0.97, 5.5 * modifier + 0.01, "slowest tick " + label)
			assert_lt(fastest[0], 5.5 * modifier * 1.01, "fastest tick " + label)


func test_the_arenas_steps_cost_no_speed_wherever_the_run_began() -> void:
	await get_tree().physics_frame
	for modifier: float in MODIFIERS:
		for down: bool in [false, true]:
			var slow: Array[String] = []
			for i: int in range(100):  # each start a little further on, so ticks end everywhere near the edges
				_put(Vector3(10.6 - i * 0.0037, 0.9, 0) if down else Vector3(5.8 + i * 0.0037, 0, 0), 90.0 if down else -90.0, modifier)
				hold(&"move_forward")
				_play(8)
				var slowest: Array[float] = [INF]
				_play(120, func(_tick: int) -> bool:
					slowest[0] = minf(slowest[0], player.ground_speed())
					return player.global_position.x < 6.3 if down else player.global_position.x > 9.2)
				if slowest[0] < 5.5 * modifier * 0.95:
					slow.append("start %d: %.2f m/s" % [i, slowest[0]])
			assert_eq(slow.size(), 0, "%s at %sx: %s" % ["down" if down else "up", modifier, slow.slice(0, 5)])


func test_stairs_with_narrow_treads_do_not_stall_the_player() -> void:
	_box(FAR, Vector3(60, 1, 20))
	var stairs: Array[Vector2] = [Vector2(0.3, 0.3), Vector2(0.25, 0.25), Vector2(0.35, 0.35), Vector2(0.4, 0.4), Vector2(0.2, 0.3)]
	for s: int in range(stairs.size()):  # x: rise, y: tread
		for i: int in range(10):
			_box(FAR + Vector3(s * 10.0 - 20.0, stairs[s].x * (i + 1), -stairs[s].y * (i + 0.5)), Vector3(6, stairs[s].x * (i + 1), stairs[s].y))
		_box(FAR + Vector3(s * 10.0 - 20.0, stairs[s].x * 10.0, -stairs[s].y * 10.0 - 2.0), Vector3(6, stairs[s].x * 10.0, 4))
	await ticks(2)
	for s: int in range(stairs.size()):
		for modifier: float in MODIFIERS:
			for i: int in range(6):
				_put(FAR + Vector3(s * 10.0 - 20.0, 0, 1.5 + i * 0.013), 0.0, modifier)
				hold(&"move_forward")
				_play(8)
				var slowest: Array[float] = [INF]
				_play(200, func(_tick: int) -> bool:
					slowest[0] = minf(slowest[0], player.ground_speed())
					return player.global_position.z < -stairs[s].y * 10.0 - 1.0)
				var label: String = "%s m rises, %s m treads, %sx, start %d" % [stairs[s].x, stairs[s].y, modifier, i]
				assert_almost_eq(_height(), stairs[s].x * 10.0, 0.03, "got up: " + label)
				assert_gt(slowest[0], 5.5 * modifier * 0.9, "slowest tick: " + label)


func test_down_a_low_step_stays_on_the_ground_and_off_a_higher_one_falls() -> void:
	_box(FAR, Vector3(200, 1, 20))
	var heights: Array[float] = [0.2, 0.4, 0.45, 0.6]
	for i: int in range(heights.size()):
		_box(FAR + Vector3(i * 20.0, heights[i], 3.0), Vector3(10, heights[i], 6))  # its edge at z 0
	await ticks(2)
	for i: int in range(heights.size()):
		for modifier: float in MODIFIERS:
			for angle: float in [0.0, 60.0]:
				_put(FAR + Vector3(i * 20.0, heights[i], 1.0), angle, modifier)
				hold(&"move_forward")
				_play(120, func(_i: int) -> bool: return player.global_position.z < -0.8)
				release_all()
				_play(20)
				var label: String = "%s m at %sx, %s degrees" % [heights[i], modifier, angle]
				assert_eq(_took_off.size(), 0 if heights[i] <= 0.4 else 1, label)
				assert_almost_eq(_height(), 0.0, 0.03, label)


func test_stopping_anywhere_on_a_step_ends_standing_still_on_the_ground() -> void:
	_box(FAR, Vector3(20, 1, 20))
	_box(FAR + Vector3(0, 0.4, -5), Vector3(20, 0.4, 10))
	await ticks(2)
	for down: bool in [false, true]:
		for wait: int in range(6, 30):
			_put(FAR + (Vector3(0, 0.4, -1.0) if down else Vector3(0, 0, 1.0)), 180.0 if down else 0.0, 0.5)
			hold(&"move_forward")
			_play(wait)
			release_all()
			_play(30)
			var there: Vector3 = player.global_position
			assert_true(player.is_grounded(), "after %d ticks" % wait)
			assert_eq(_took_off.size(), 0, "never fell, after %d ticks" % wait)
			assert_true(there.y < 0.02 or there.y > 0.29, "not left hanging: %s" % there)
			_play(10)
			assert_almost_eq(player.global_position, there, Vector3.ONE * 0.001, "at rest after %d ticks" % wait)


func test_stairs_too_steep_to_stand_on_are_a_wall() -> void:
	_box(FAR, Vector3(60, 1, 20))
	for i: int in range(10):
		_box(FAR + Vector3(0, 0.3 * (i + 1), -0.12 * (i + 0.5)), Vector3(6, 0.3 * (i + 1), 0.12))
	await ticks(2)
	for modifier: float in MODIFIERS:
		_put(FAR + Vector3(0, 0, 1.5), 0.0, modifier)
		hold(&"move_forward")
		_play(200)
		assert_lt(_height(), 0.35, "at %sx" % modifier)


func test_just_touching_something_in_mid_air_costs_no_speed() -> void:
	_box(FAR + Vector3(0, 5, -5), Vector3(20, 10, 10))  # a wall with its face at z 0
	await ticks(2)
	var mover: BodyMover = player._mover
	var flat: Vector3 = Vector3(0, 0, -5.5)
	var touched: int = 0
	for i: int in range(40):  # ending from 2 mm short of the wall to 2 mm into it
		_put(FAR + Vector3(0, 3, player._mover._radius + 5.5 * TICK + 0.002 - i * 0.0001))
		var from: Vector3 = player.global_position
		mover.fly(flat, 0.0, TICK, 5.5)  # level, as at the top of a jump
		var missed: float = 5.5 * TICK - (from.z - player.global_position.z)
		if missed > 0.0001 and missed < 0.0009:
			touched += 1
			assert_false(mover.blocked, "%.4f m short is no wall yet" % missed)
			assert_almost_eq(mover.flat_velocity.z, -5.5, 0.001, "%.4f m short" % missed)
	assert_gt(touched, 3, "ticks that ended just touching the wall")


func test_the_way_off_an_edge_is_slower_for_a_slowed_player() -> void:
	_box(FAR, Vector3(20, 1, 20))
	_box(FAR + Vector3(0, 0.4, -5), Vector3(20, 0.4, 10))
	await ticks(2)
	var mover: BodyMover = player._mover
	for speed: float in [1.0, 2.0]:
		_put(FAR + Vector3(0, 0, 0.6))
		mover.walk(Vector3(0, 0, -18.0), TICK, 5.5)  # onto the edge in one go
		assert_gt(mover._edge.length(), 0.5, "resting on the edge")
		var from: Vector3 = player.global_position
		mover.walk(Vector3.ZERO, TICK, speed)
		assert_almost_eq(player.global_position.z - from.z, speed * tuning.edge_slide_speed * TICK, 0.0005, "at %s m/s" % speed)


func test_a_low_ceiling_a_steep_face_and_the_air_give_no_step() -> void:
	_box(FAR, Vector3(80, 1, 30))
	_box(FAR + Vector3(0, 0.3, -5), Vector3(6, 0.3, 10))
	_box(FAR + Vector3(0, 3.0, -5), Vector3(6, 1.0, 10))  # 1.7 m over the step: too low
	_box(FAR + Vector3(10, 0.3, -5), Vector3(6, 0.3, 10))
	_box(FAR + Vector3(10, 3.2, -5), Vector3(6, 1.0, 10))  # 1.9 m over the step
	_slope(FAR + Vector3(20, 0, 0), 50.0, 8.0)
	_slope(FAR + Vector3(30, 0, 0), 65.0, 8.0)
	_box(FAR + Vector3(-20, 1.5, -5), Vector3(6, 1.5, 10))
	await ticks(2)
	for modifier: float in MODIFIERS:
		for case: Vector2 in [Vector2(0, 0), Vector2(20, 0), Vector2(30, 0)]:
			_put(FAR + Vector3(case.x, 0, 1.5), 0.0, modifier)
			hold(&"move_forward")
			var highest: Array[float] = [0.0]
			_play(120, func(_i: int) -> bool:
				highest[0] = maxf(highest[0], _height())
				return false)
			assert_lt(highest[0], 0.05, "stays down at x %s, %sx" % [case.x, modifier])
		_put(FAR + Vector3(10, 0, 1.5), 0.0, modifier)
		hold(&"move_forward")
		_play(60)
		assert_almost_eq(_height(), 0.3, 0.02, "room enough to step up under a ceiling at %sx" % modifier)
	# Falling past the edge of a platform while holding toward it.
	for below: float in [0.2, 0.3, 0.38]:
		_put(FAR + Vector3(-20, 1.5 - below, 0.36))
		hold(&"move_forward")
		var last: Array[float] = [_height()]
		_play(40, func(_i: int) -> bool:
			assert_lt(_height(), last[0] + 0.0001, "%s m below the edge never goes up" % below)
			last[0] = _height()
			return false)
		assert_lt(_height(), 0.02)


func test_a_jump_that_just_misses_an_edge_slides_over_it() -> void:
	_box(FAR, Vector3(20, 1, 20))
	_box(FAR + Vector3(0, 1.33, -5), Vector3(20, 1.33, 10))
	await ticks(2)
	for help: float in [0.15, 0.0]:
		tuning.jump_edge_help = help
		_put(FAR + Vector3(0, 0, 0.36))
		hold(&"move_forward")
		_play(5)
		player.request_jump()
		_play(60)
		assert_almost_eq(_height(), 1.33 if help > 0.0 else 0.0, 0.02, "help %s" % help)


# --- snags ---

func test_random_runs_never_get_stuck_or_lose_speed_where_the_way_is_free() -> void:
	await get_tree().physics_frame
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 20261225
	# Middles and sizes (x, z, width, depth) of the areas to run about in.
	var areas: Dictionary[String, Rect2] = {
		"rocks and low wall": Rect2(-19, -10.5, 8, 11), "course": Rect2(6, -2.5, 13, 5),
		"ramp and ledge": Rect2(3, -14, 16, 8), "inner wall": Rect2(-9.5, -4.5, 13, 3),
		"pillars": Rect2(-15, 8, 6, 4)}
	var problems: Array[String] = []
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var probe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var tall: CylinderShape3D = CylinderShape3D.new()  # what a player and one step's room take up
	tall.radius = 0.36
	tall.height = 1.35
	probe.shape = tall
	probe.collision_mask = 1
	var whole: CapsuleShape3D = CapsuleShape3D.new()
	whole.radius = 0.4
	var beside: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	beside.shape = whole
	beside.collision_mask = 1
	var checked: int = 0
	for area: String in areas:
		var rect: Rect2 = areas[area]
		for run: int in range(60):
			var at: Vector2 = rect.position + Vector2(random.randf(), random.randf()) * rect.size
			var modifier: float = MODIFIERS[run % 3]
			_put(Vector3(at.x, 2.6, at.y), random.randf_range(0.0, 360.0), modifier)
			_play(40)
			if not player.is_grounded():
				problems.append("%s: hung in the air at %s" % [area, player.global_position])
				continue
			hold(&"move_forward")
			_play(10)
			var short: int = 0
			var was_free: bool = false
			var expected: float = 0.0
			for i: int in range(80):
				var from: Vector3 = player.global_position
				var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, player.view_yaw)
				var length: float = 5.5 * modifier * TICK
				# Free: nothing higher than a step anywhere the body goes in this tick and the next.
				probe.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * (0.42 + 0.675))
				probe.motion = way * length * 2.0
				var free: bool = player.is_grounded() and space.intersect_shape(probe, 1).is_empty() \
						and space.cast_motion(probe)[0] >= 1.0
				# The low flanks of the two high rocks are in the way too.
				beside.transform = Transform3D(Basis.IDENTITY, from + way * length + Vector3.UP)
				for near: Dictionary in space.intersect_shape(beside):
					free = free and not (near["collider"] as Node).name in [&"RockD", &"RockE"]
				# The running speed, or on the way back to it after something really was in the way. A
				# slowdown while the way was free is no excuse for the next tick.
				var before: float = expected if was_free else player._walk_velocity.dot(way) * TICK
				expected = minf(length, before + tuning.acceleration * modifier * TICK * TICK)
				was_free = free
				_play(1)
				var got: float = (player.global_position - from).dot(way)
				if free:
					checked += 1
					# One tick may lose a little, squeezing past the corner of something higher.
					short = short + 1 if got < expected * 0.9 else 0
					if short > 1 or got < expected * 0.5:
						problems.append("%s run %d tick %d: %s of %s m at %s towards %s, %sx" % [
								area, run, i, snappedf(got, 0.001), snappedf(expected, 0.001), from, way, modifier])
						break
			release_all()
	assert_gt(checked, 5000, "ticks with the way free")
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 12)))


func test_running_onto_the_low_side_of_the_ramp_never_stops_halfway_up() -> void:
	await get_tree().physics_frame
	# Its edge rises along the way, so a step that begins low enough can end higher than a step.
	for modifier: float in MODIFIERS:
		for yaw: float in [180.0, -163.6, -140.0, -120.0]:
			for x: float in [5.0, 5.1, 5.2, 5.25, 5.3, 5.35, 5.4, 5.45]:
				_put(Vector3(x, 0.0, -12.36), yaw, modifier)
				hold(&"move_forward")
				_play(6)
				var stuck: Array[int] = [0]
				_play(30, func(_i: int) -> bool:
					stuck[0] += int(_height() > 0.05 and player.ground_speed() < 5.5 * modifier * 0.5)
					return player.global_position.z > -11.0)
				assert_eq(stuck[0], 0, "from x %s towards %s at %sx" % [x, yaw, modifier])


func test_sliding_along_things_keeps_the_speed_along_them() -> void:
	await get_tree().physics_frame
	# Along the faces of the inner wall, a platform, the ledge and the ramp's high side, pushing into them.
	var faces: Dictionary[String, Array] = {
		"inner wall": [Vector3(-7.5, 0, -2.39), -90.0], "platform": [Vector3(8.8, 0, 1.86), -90.0],
		"steps and platform": [Vector3(11.4, 0, 1.86), 90.0],
		"ledge": [Vector3(10.4, 0, -6.64), -90.0], "arena wall": [Vector3(-15, 0, 19.64), 90.0]}
	for face: String in faces:
		var into: float = -1.0 if face == "arena wall" else 1.0
		for degrees: float in [5.0, 20.0, 45.0]:
			_put(faces[face][0] as Vector3, (faces[face][1] as float), 1.0)
			var toward: float = signf(faces[face][1] as float) * -degrees * into
			player.view_yaw += deg_to_rad(toward)
			hold(&"move_forward")
			_play(10)
			var from: Vector3 = player.global_position
			_play(20)
			var expected: float = 5.5 * cos(deg_to_rad(degrees)) * 20.0 * TICK
			assert_gt(flat_distance(player.global_position, from), expected * 0.93, "%s at %s degrees" % [face, degrees])
			release_all()


# --- the drawn character ---

func test_the_drawn_height_eases_over_a_step_and_the_body_does_not() -> void:
	_box(FAR, Vector3(20, 1, 20))
	_box(FAR + Vector3(0, 0.4, -5), Vector3(20, 0.4, 10))
	await ticks(2)
	var model: Node3D = player.get_node("Model") as Node3D
	_put(FAR + Vector3(0, 0, 1.5))
	hold(&"move_forward")
	var last: Array[float] = [0.0]
	var biggest: Array[float] = [0.0, 0.0]
	var body_last: Array[float] = [0.0]
	_play(60, func(_i: int) -> bool:
		biggest[0] = maxf(biggest[0], model.global_position.y - last[0])
		biggest[1] = maxf(biggest[1], _height() - body_last[0])
		last[0] = model.global_position.y
		body_last[0] = _height()
		return false)
	assert_gt(biggest[1], 0.2, "the body goes up at once")
	assert_lt(biggest[0], 0.11, "the drawn character doesn't")
	assert_almost_eq(model.global_position.y, 0.4, 0.01, "and gets there")
	assert_almost_eq(_height(), 0.4, 0.01)


func test_the_camera_follows_the_drawn_character_from_a_point_clear_of_everything() -> void:
	_box(FAR, Vector3(20, 1, 20))
	_box(FAR + Vector3(0, 0.4, -5), Vector3(20, 0.4, 10))
	await ticks(2)
	_put(FAR + Vector3(0, 0, 1.0))
	hold(&"move_forward")
	_play(60, func(_i: int) -> bool: return _height() > 0.3)
	player.reset_physics_interpolation()
	assert_gt(_height() - player.drawn_position().y, 0.1, "drawn below the body")
	assert_almost_eq(rig._follow_point().y, player.drawn_position().y + tuning.camera_height, 0.001)
	assert_almost_eq(rig._clear_point().y, _height() + tuning.camera_height, 0.001)


func test_running_up_the_arena_s_steps_never_slows_down_wherever_it_starts() -> void:
	# A tick that only just touched the side of a step used to stop the player dead.
	for modifier: float in MODIFIERS:
		var speed: float = tuning.move_speed * modifier
		for i: int in range(30):
			_put(Vector3(5.5 + i * speed * TICK / 30.0, 0.0, 0.0), -90.0, modifier)  # 30 places within one tick's move
			hold(&"move_forward")
			_play(10)
			var speeds: Array[float] = []
			_play(int(45 / modifier), func(tick: int) -> void: speeds.append(player.ground_speed()))
			assert_gt(speeds.min() as float, speed * 0.9, "slowest at %sx, start %d" % [modifier, i])
		assert_almost_eq(player.global_position.y, 0.9, 0.02, "got to the top at %sx" % modifier)
