extends GutTest
## Checks the project settings the feel test depends on.

const ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"jump", "sidestep", "swing", "guard", "lock_on",
	"ability_1", "ability_2",
	"debug_panel", "reset_arena", "release_mouse",
	"camera_zoom_in", "camera_zoom_out",
]


func test_every_input_action_exists_with_an_event() -> void:
	for action: String in ACTIONS:
		assert_true(InputMap.has_action(action), "action exists: %s" % action)
		if InputMap.has_action(action):
			assert_gt(InputMap.action_get_events(action).size(), 0, "action has an event: %s" % action)


func _key(physical: Key, location: KeyLocation = KEY_LOCATION_UNSPECIFIED, shift: bool = false) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = physical
	event.location = location
	event.shift_pressed = shift
	event.pressed = true
	return event


func test_space_jumps_and_only_the_left_shift_sidesteps() -> void:
	assert_true(_key(KEY_SPACE).is_action(&"jump"))
	assert_false(_key(KEY_SPACE).is_action(&"sidestep"))
	assert_true(_key(KEY_SHIFT, KEY_LOCATION_LEFT, true).is_action(&"sidestep"))
	assert_false(_key(KEY_SHIFT, KEY_LOCATION_RIGHT, true).is_action(&"sidestep"))


func test_every_key_still_works_while_shift_is_held() -> void:
	for action: String in ACTIONS:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				var bound: InputEventKey = event as InputEventKey
				assert_true(_key(bound.physical_keycode, bound.location, true).is_action_pressed(action), action)


func test_renderer_is_forward_plus() -> void:
	var method: String = ProjectSettings.get_setting("rendering/renderer/rendering_method")
	assert_eq(method, "forward_plus")


func test_physics_engine_is_jolt() -> void:
	var engine: String = ProjectSettings.get_setting("physics/3d/physics_engine")
	assert_eq(engine, "Jolt Physics")
