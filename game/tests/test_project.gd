extends GutTest
## Checks the project settings the feel test depends on.

const ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"sidestep", "swing", "guard", "lock_on",
	"ability_1", "ability_2",
	"debug_panel", "reset_arena", "release_mouse",
	"camera_zoom_in", "camera_zoom_out",
]


func test_every_input_action_exists_with_an_event() -> void:
	for action: String in ACTIONS:
		assert_true(InputMap.has_action(action), "action exists: %s" % action)
		if InputMap.has_action(action):
			assert_gt(InputMap.action_get_events(action).size(), 0, "action has an event: %s" % action)


func test_renderer_is_forward_plus() -> void:
	var method: String = ProjectSettings.get_setting("rendering/renderer/rendering_method")
	assert_eq(method, "forward_plus")


func test_physics_engine_is_jolt() -> void:
	var engine: String = ProjectSettings.get_setting("physics/3d/physics_engine")
	assert_eq(engine, "Jolt Physics")
