extends GutTest
## Changing the jump and sidestep keys: which keys are allowed, and saving and loading them.
## It uses its own file, never the player's.

const TEST_FILE: String = "user://test_key_bindings.cfg"

var _keys: KeyBindings


func before_each() -> void:
	_keys = KeyBindings.new(TEST_FILE)
	_keys.use_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))


func after_each() -> void:
	_keys.use_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))


func _key(physical: Key, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = physical
	event.location = location
	event.pressed = true
	return event


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(TEST_FILE, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_the_defaults_are_space_and_left_shift() -> void:
	assert_eq(_keys.name_of(&"jump"), "Space")
	assert_eq(_keys.name_of(&"sidestep"), "Left Shift")


func test_a_new_key_works_at_once_and_the_old_one_stops() -> void:
	assert_eq(_keys.bind(&"jump", _key(KEY_F)), "")
	assert_true(_key(KEY_F).is_action(&"jump"))
	assert_false(_key(KEY_SPACE).is_action(&"jump"))
	assert_eq(_keys.name_of(&"jump"), "F")
	assert_true(_key(KEY_SHIFT, KEY_LOCATION_LEFT).is_action(&"sidestep"), "the other key is untouched")


func test_a_key_pressed_with_others_held_binds_as_the_key_alone() -> void:
	var event: InputEventKey = _key(KEY_F)
	event.shift_pressed = true
	assert_eq(_keys.bind(&"jump", event), "")
	assert_true(_key(KEY_F).is_action_pressed(&"jump"), "without Shift")


func test_the_left_and_right_of_a_pair_are_different_keys() -> void:
	assert_eq(_keys.bind(&"jump", _key(KEY_SHIFT, KEY_LOCATION_RIGHT)), "")
	assert_eq(_keys.name_of(&"jump"), "Right Shift")
	assert_false(_key(KEY_SHIFT, KEY_LOCATION_LEFT).is_action(&"jump"))
	assert_true(_key(KEY_SHIFT, KEY_LOCATION_LEFT).is_action(&"sidestep"))


func test_a_key_the_game_uses_is_refused_with_a_reason() -> void:
	for used: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_1, KEY_2, KEY_TAB, KEY_F1, KEY_F5, KEY_ESCAPE]:
		var why: String = _keys.bind(&"jump", _key(used))
		assert_string_contains(why, "already used", "key %s" % OS.get_keycode_string(used))
		assert_eq(_keys.name_of(&"jump"), "Space", "nothing changed")
	assert_eq(_keys.bind(&"jump", _key(KEY_W)), "W is already used: move forward.")
	assert_eq(_keys.bind(&"jump", _key(KEY_SHIFT, KEY_LOCATION_LEFT)), "Left Shift is already used: sidestep.")
	assert_ne(_keys.bind(&"jump", _key(KEY_NONE)), "", "an unknown key")
	assert_eq(_keys.bind(&"jump", _key(KEY_SPACE)), "", "its own key is fine")


func test_the_keys_come_back_from_the_file() -> void:
	assert_eq(_keys.bind(&"jump", _key(KEY_SHIFT, KEY_LOCATION_LEFT)), "Left Shift is already used: sidestep.")
	_keys.bind(&"sidestep", _key(KEY_E))
	_keys.bind(&"jump", _key(KEY_SHIFT, KEY_LOCATION_LEFT))
	_keys.bind(&"sidestep", _key(KEY_SPACE))  # the two have changed places
	KeyBindings.new("user://test_no_such_keys.cfg").use_defaults(false)
	assert_eq(_keys.name_of(&"jump"), "Space")
	KeyBindings.new(TEST_FILE).load_keys()
	assert_eq(_keys.name_of(&"jump"), "Left Shift")
	assert_eq(_keys.name_of(&"sidestep"), "Space")


func test_default_keys_puts_both_back_and_saves_it() -> void:
	_keys.bind(&"jump", _key(KEY_F))
	_keys.bind(&"sidestep", _key(KEY_E))
	_keys.use_defaults()
	_keys.load_keys()
	assert_eq(_keys.name_of(&"jump"), "Space")
	assert_eq(_keys.name_of(&"sidestep"), "Left Shift")


func test_a_missing_or_bad_file_leaves_the_defaults() -> void:
	_keys.load_keys()
	assert_eq(_keys.name_of(&"jump"), "Space", "no file")
	for bad: String in ["[keys]\njump=\"what\"\n", "[keys]\njump=[87, 0]\n", "[keys]\njump=[70]\n", "[keys]\njump=[0, 0]\n",
			"[keys]\njump=[32, 7]\n", "[keys]\njump=[32, -1]\n", "[keys]\njump=[999999, 0]\n", "[keys]\njump=[-5, 0]\n",
			"[keys]\njump=[70, 1]\n", "[keys]\njump=[\"a\", \"b\"]\n"]:
		_write(bad)
		_keys.load_keys()
		assert_eq(_keys.name_of(&"jump"), "Space", bad)
		assert_eq(_keys.name_of(&"sidestep"), "Left Shift", bad)
	_write("[keys]\njump=[69, 0]\nsidestep=[69, 0]\n")
	_keys.load_keys()
	assert_eq(_keys.name_of(&"jump"), "E", "the first of two the same")
	assert_eq(_keys.name_of(&"sidestep"), "Left Shift", "and the default for the second")
	_write("[keys]\njump=[%d, 1]\nsidestep=[87, 0]\n" % KEY_SHIFT)
	_keys.load_keys()
	assert_eq(_keys.name_of(&"jump"), "Space", "never both on one key: the defaults for both")
	assert_eq(_keys.name_of(&"sidestep"), "Left Shift")


func test_a_file_that_cannot_be_written_is_reported() -> void:
	var keys: KeyBindings = KeyBindings.new("user://no_such_folder_for_keys/keys.cfg")
	assert_string_contains(keys.bind(&"jump", _key(KEY_F)), "not saved")
	assert_eq(keys.name_of(&"jump"), "F", "it still works until the game closes")
