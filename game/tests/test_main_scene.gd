extends SceneTest
## The main scene as a whole: every scene loads, F5 resets, and the mouse is captured and released.


## Counts the mouse clicks that reach the rest of the game.
class ClickSpy extends Node:
	var clicks: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.is_pressed():
			clicks += 1


func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)


func _click() -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	get_viewport().push_input(event)


func test_every_scene_runs_on_its_own() -> void:
	for path: String in ["res://main.tscn", "res://arena/arena.tscn", "res://actors/player/player.tscn",
			"res://camera/camera_rig.tscn"]:
		var node: Node = (load(path) as PackedScene).instantiate()
		assert_not_null(node, path)
		add_child_autofree(node)
		await ticks(3)  # GUT fails the test if this logs an error


func test_the_player_starts_at_the_marker() -> void:
	var start: Marker3D = main.get_node("Arena/PlayerStart") as Marker3D
	assert_almost_eq(player.global_position, start.global_position, Vector3.ONE * 0.02)
	assert_true(camera.current)


func test_f5_puts_everything_back_but_the_speed_modifier() -> void:
	var start: Marker3D = main.get_node("Arena/PlayerStart") as Marker3D
	stand(OPEN_FLOOR, 130.0)
	player.speed_modifier = 1.3
	rig.look(2.0, 20.0)
	rig.zoom(2.0)
	hold(&"move_left")
	await ticks(10)
	player.request_sidestep()
	await ticks(4)
	assert_true(player.is_sidestepping())
	release_all()
	_press(&"reset_arena")
	assert_eq(player.global_position, start.global_position)
	assert_eq(player.velocity, Vector3.ZERO)
	assert_false(player.is_sidestepping())
	assert_almost_eq(player.facing_direction(), -start.global_basis.z, Vector3.ONE * 0.0001)
	assert_almost_eq(-rig.global_basis.z, -start.global_basis.z, Vector3.ONE * 0.0001, "camera behind the player")
	assert_almost_eq(rig.pitch_deg, tuning.camera_start_pitch_deg, 0.001)
	assert_almost_eq(rig.wanted_distance(), tuning.camera_distance, 0.001)
	assert_eq(player.speed_modifier, 1.3, "the modifier is a test control: F5 leaves it")
	await ticks(5)
	assert_almost_eq(player.global_position, start.global_position, Vector3.ONE * 0.02, "and it stays there")


func test_escape_releases_the_mouse_and_a_click_only_takes_it_back() -> void:
	var spy: ClickSpy = ClickSpy.new()
	main.add_child(spy)
	main.move_child(spy, 0)
	assert_true(mouse.captured, "captured on start")
	_press(&"release_mouse")
	assert_false(mouse.captured)
	assert_false(rig.mouse_enabled)
	_click()
	assert_true(mouse.captured)
	assert_true(rig.mouse_enabled)
	assert_eq(spy.clicks, 0, "the click that takes the mouse back does nothing else")
	_click()
	assert_eq(spy.clicks, 1, "the next click is an ordinary one")
