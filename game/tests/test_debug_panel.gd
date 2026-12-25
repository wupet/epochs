extends SceneTest
## The F1 panel in the real main scene: a row for every tuning value, live changes, the speed
## modifier, reset and save (to a user:// file, never to the real feel.tres), the keys, and the mouse.
## Nothing here depends on the values saved in feel.tres.

const TEST_FILE: String = "user://test_debug_panel.tres"
const REAL_FILE: String = "res://tuning/feel.tres"
const FAIL_FILE: String = "user://test_debug_panel_fail.tres"
## A click in the game view. The headless window is only 64 px across, with GUT's own controls in the
## corner, so this is beyond them, where nothing but the game is.
const GAME_VIEW: Vector2 = Vector2(900.0, 700.0)

var panel: DebugPanel = null
var _real_file_before: String = ""


func before_each() -> void:
	_real_file_before = FileAccess.get_file_as_string(REAL_FILE)
	await super.before_each()
	panel = main.get_node("DebugPanel") as DebugPanel
	# The file the panel compares with, resets from and saves to: this test's own copy.
	assert_eq(FeelTuning.save_shared(TEST_FILE), OK)
	panel.file_path = TEST_FILE


func after_each() -> void:
	super.after_each()
	for path: String in [TEST_FILE, FAIL_FILE, FAIL_FILE + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_eq(FileAccess.get_file_as_string(REAL_FILE), _real_file_before, "feel.tres is never touched")


func _key(keycode: Key, unicode: int = 0, location: KeyLocation = KEY_LOCATION_UNSPECIFIED) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = keycode
		event.keycode = keycode
		event.unicode = unicode
		event.location = location
		event.pressed = pressed
		get_viewport().push_input(event)


func _action(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event)


func _click_at(position: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = position
		event.global_position = position
		get_viewport().push_input(event)


## Opens the panel and puts it where GUT's own controls are not, so a click can land on it.
func _open_in_clear_space() -> void:
	panel.open()
	panel.panel.scale = Vector2.ONE
	panel.panel.position = Vector2(400.0, 100.0)
	panel.panel.size = Vector2(420.0, 400.0)


## Turns the wheel `clicks` times at `position` (positive scrolls down).
func _wheel_at(position: Vector2, clicks: int) -> void:
	for i: int in range(absi(clicks)):
		for pressed: bool in [true, false]:
			var event: InputEventMouseButton = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN if clicks > 0 else MOUSE_BUTTON_WHEEL_UP
			event.pressed = pressed
			event.factor = 1.0
			event.position = position
			event.global_position = position
			get_viewport().push_input(event)


func _tuning_properties() -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in FeelTuning.new().get_property_list():
		var usage: int = p["usage"] as int
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0:
			out.append(p["name"] as String)
	return out


## The export groups that have at least one tuning value (Godot adds a "Resource" group of its own).
func _group_names() -> Array[String]:
	var out: Array[String] = []
	var group: String = ""
	for p: Dictionary in FeelTuning.new().get_property_list():
		var usage: int = p["usage"] as int
		if (usage & PROPERTY_USAGE_GROUP) != 0:
			group = p["name"] as String
		elif (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0:
			if group != "" and not out.has(group):
				out.append(group)
	return out


## A value inside the row's range that is not `current`.
func _other_value(row: DebugPanel.Row, current: float) -> float:
	var lo: float = row.slider.min_value
	var hi: float = row.slider.max_value
	var far: float = lo if absf(current - lo) > absf(current - hi) else hi
	return snappedf(lerpf(current, far, 0.5), row.slider.step)


func _labels_under(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_labels_under(child, out)


func _controls_under(node: Node, out: Array[Control]) -> void:
	if node is Control:
		out.append(node as Control)
	for child: Node in node.get_children():
		_controls_under(child, out)


func _snapshot() -> Dictionary:
	var out: Dictionary = {}
	for prop: String in _tuning_properties():
		out[prop] = tuning.get(prop)
	return out


# --- the rows ---

func test_the_panel_is_closed_at_the_start() -> void:
	assert_false(panel.is_open())
	assert_true(mouse.captured)


func test_one_row_for_every_exported_property() -> void:
	var props: Array[String] = _tuning_properties()
	assert_gt(props.size(), 0)
	assert_eq(panel.row_count(), props.size())
	for prop: String in props:
		var row: DebugPanel.Row = panel.row_for(prop)
		assert_not_null(row, prop)
		if row != null:
			assert_almost_eq(row.slider.value, float(tuning.get(prop)), 0.0001, "%s shows the tuned value" % prop)
			assert_almost_eq(row.spin.value, float(tuning.get(prop)), 0.0001)


func test_rows_take_their_range_step_and_name_from_the_property() -> void:
	for p: Dictionary in FeelTuning.new().get_property_list():
		var usage: int = p["usage"] as int
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var parts: PackedStringArray = (p["hint_string"] as String).split(",")
		var row: DebugPanel.Row = panel.row_for(p["name"] as String)
		assert_almost_eq(row.slider.min_value, parts[0].to_float(), 0.0001, row.prop)
		assert_almost_eq(row.slider.max_value, parts[1].to_float(), 0.0001, row.prop)
		assert_almost_eq(row.slider.step, parts[2].to_float(), 0.0001, row.prop)
		assert_almost_eq(row.spin.step, parts[2].to_float(), 0.0001, row.prop)
		assert_false(row.label.text.contains("_"), "%s has a plain-English name" % row.prop)


func test_every_group_has_a_heading() -> void:
	var labels: Array[String] = []
	_labels_under(panel.panel, labels)
	var groups: Array[String] = _group_names()
	assert_gt(groups.size(), 0)
	for group: String in groups:
		assert_true(labels.has(group), "heading %s" % group)
	assert_false(labels.has("Resource"), "no heading for a group with nothing in it")


func test_names_units_and_doc_comments() -> void:
	assert_eq(DebugPanel.pretty_name("move_speed", "m/s"), "Move speed (m/s)")
	assert_eq(DebugPanel.pretty_name("turn_speed_deg", "°/s"), "Turn speed (°/s)")
	assert_eq(DebugPanel.pretty_name("camera_fov", "°"), "Camera FOV (°)")
	assert_eq(DebugPanel.pretty_name("sidestep_leg_turn", ""), "Sidestep leg turn")
	var spec: Dictionary = DebugPanel.range_spec(PROPERTY_HINT_RANGE, "1.0,12.0,0.1,suffix:m/s", 5.0, false)
	assert_eq(spec, {"min": 1.0, "max": 12.0, "step": 0.1, "unit": "m/s"})
	var plain: Dictionary = DebugPanel.range_spec(PROPERTY_HINT_NONE, "", 4.0, false)
	assert_lt(plain["min"] as float, plain["max"] as float, "a plain @export still gets a usable range")
	var docs: Dictionary = DebugPanel.doc_comments(tuning.get_script() as Script)
	assert_true((docs.get("move_speed", "") as String).begins_with("Base running speed"))
	assert_true(panel.row_for("move_speed").label.tooltip_text.begins_with("Base running speed"), "tooltip")


func test_changing_a_slider_changes_the_shared_tuning_and_the_number_box() -> void:
	for prop: String in _tuning_properties():
		var row: DebugPanel.Row = panel.row_for(prop)
		var target: float = _other_value(row, float(tuning.get(prop)))
		row.slider.value = target
		assert_almost_eq(float(tuning.get(prop)), target, 0.0001, "%s from the slider" % prop)
		assert_almost_eq(row.spin.value, target, 0.0001, "%s number box follows" % prop)


func test_changing_a_number_box_changes_the_shared_tuning_and_the_slider() -> void:
	for prop: String in _tuning_properties():
		var row: DebugPanel.Row = panel.row_for(prop)
		var target: float = _other_value(row, float(tuning.get(prop)))
		row.spin.value = target
		assert_almost_eq(float(tuning.get(prop)), target, 0.0001, "%s from the number box" % prop)
		assert_almost_eq(row.slider.value, target, 0.0001, "%s slider follows" % prop)


func test_a_change_is_marked_until_it_matches_the_file_again() -> void:
	var row: DebugPanel.Row = panel.row_for("move_speed")
	var before: float = tuning.move_speed
	assert_eq(panel.changed_count(), 0)
	assert_false(row.label.text.begins_with("●"))
	row.slider.value = _other_value(row, before)
	assert_eq(panel.changed_count(), 1)
	assert_true(row.label.text.begins_with("●"), "the changed row is marked")
	row.slider.value = before
	assert_eq(panel.changed_count(), 0)
	assert_false(row.label.text.begins_with("●"))


func test_a_value_tuned_elsewhere_shows_when_the_panel_opens() -> void:
	tuning.move_speed = 7.0
	panel.open()
	assert_almost_eq(panel.row_for("move_speed").slider.value, 7.0, 0.0001)
	assert_eq(panel.changed_count(), 1)


# --- the speed modifier ---

func test_the_modifier_slider_changes_only_the_players_modifier() -> void:
	assert_eq(panel.modifier_slider.min_value, 0.5)
	assert_eq(panel.modifier_slider.max_value, 1.5)
	assert_eq(panel.modifier_slider.value, 1.0)
	assert_eq(player.speed_modifier, 1.0)
	var before: Dictionary = _snapshot()
	panel.modifier_slider.value = 1.4
	assert_eq(player.speed_modifier, 1.4)
	assert_eq(panel.modifier_spin.value, 1.4, "the number box follows")
	panel.modifier_spin.value = 0.6
	assert_eq(player.speed_modifier, 0.6)
	assert_eq(panel.modifier_slider.value, 0.6)
	assert_eq(_snapshot(), before, "no tuning value moved")
	assert_eq(panel.changed_count(), 0, "and the modifier is not something to save")


func test_the_modifier_is_not_in_the_saved_file_and_survives_reset_and_f5() -> void:
	panel.modifier_slider.value = 1.25
	panel.save_to_file()
	assert_false(FileAccess.get_file_as_string(TEST_FILE).contains("modifier"))
	panel.reset_to_file()
	assert_eq(player.speed_modifier, 1.25, "reset to file leaves the modifier")
	_action(&"reset_arena")
	await ticks(2)
	assert_eq(player.speed_modifier, 1.25)
	assert_eq(panel.modifier_slider.value, 1.25)


# --- reset and save ---

func test_reset_puts_the_files_values_back_and_refreshes_the_rows() -> void:
	var before: Dictionary = _snapshot()
	for prop: String in ["move_speed", "sidestep_distance", "camera_distance"]:
		var row: DebugPanel.Row = panel.row_for(prop)
		row.slider.value = _other_value(row, float(tuning.get(prop)))
	assert_eq(panel.changed_count(), 3)
	panel.reset_button.pressed.emit()
	assert_eq(_snapshot(), before)
	assert_eq(panel.changed_count(), 0)
	for prop: String in _tuning_properties():
		assert_almost_eq(panel.row_for(prop).slider.value, float(before[prop]), 0.0001, "%s row" % prop)
		assert_almost_eq(panel.row_for(prop).spin.value, float(before[prop]), 0.0001, "%s box" % prop)


func test_reset_reads_the_file_not_a_remembered_copy() -> void:
	tuning.move_speed = 9.0
	assert_eq(FeelTuning.save_shared(TEST_FILE), OK)  # the file now says 9.0
	panel.file_path = TEST_FILE
	tuning.move_speed = 3.0
	panel.reset_to_file()
	assert_almost_eq(tuning.move_speed, 9.0, 0.0001)
	assert_almost_eq(panel.row_for("move_speed").slider.value, 9.0, 0.0001)


func test_save_writes_the_test_file_and_not_the_real_one() -> void:
	var row: DebugPanel.Row = panel.row_for("move_speed")
	row.slider.value = _other_value(row, tuning.move_speed)
	var changed_to: float = tuning.move_speed
	assert_eq(panel.changed_count(), 1)
	panel.save_button.pressed.emit()
	assert_almost_eq(FeelTuning.load_file(TEST_FILE).move_speed, changed_to, 0.0001)
	assert_eq(panel.changed_count(), 0, "saved, so nothing differs from the file now")
	var message: Label = panel.get_node("Panel/Margin/Body/Message") as Label
	assert_true(message.text.begins_with("Saved to"), message.text)
	# after_each checks that feel.tres itself is untouched.


func test_a_failed_save_shows_the_error_and_keeps_the_changes() -> void:
	# A folder where the temporary file must go makes the write fail.
	assert_eq(FeelTuning.save_shared(FAIL_FILE), OK)
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(FAIL_FILE + ".tmp")), OK)
	panel.file_path = FAIL_FILE
	var row: DebugPanel.Row = panel.row_for("move_speed")
	row.slider.value = _other_value(row, tuning.move_speed)
	panel.save_to_file()
	var message: Label = panel.get_node("Panel/Margin/Body/Message") as Label
	assert_true(message.text.begins_with("Could not save"), message.text)
	assert_true(FileAccess.get_file_as_string(FAIL_FILE) != "", "the old file is still there")
	assert_gt(panel.changed_count(), 0, "still marked as changed")


# --- the Keys section ---

func test_a_row_takes_the_next_key_and_it_works_at_once() -> void:
	await stand(OPEN_FLOOR)
	panel.open()
	panel.key_rows.button_for(&"jump").pressed.emit()
	assert_eq(panel.key_rows.button_for(&"jump").text, KeyRows.WAITING)
	_key(KEY_F, 102)
	assert_eq(panel.key_rows.button_for(&"jump").text, "F")
	await ticks(3)
	assert_true(player.is_grounded(), "choosing the key is not a jump")
	_key(KEY_SPACE, 32)
	await ticks(3)
	assert_true(player.is_grounded(), "the old key does nothing")
	_key(KEY_F, 102)
	await ticks(3)
	assert_gt(player.vertical_speed(), 0.0, "the new one jumps")
	KeyBindings.new().use_defaults(false)
	KeyBindings.new().load_keys()
	assert_eq(KeyBindings.new().name_of(&"jump"), "F", "and it was saved")
	panel.key_rows.default_button.pressed.emit()
	assert_eq(panel.key_rows.button_for(&"jump").text, "Space")


func test_a_used_key_is_refused_and_escape_or_a_click_cancels() -> void:
	_open_in_clear_space()
	await get_tree().process_frame
	panel.key_rows.button_for(&"sidestep").pressed.emit()
	_key(KEY_F1)
	assert_true(panel.is_open(), "F1 is only refused, it doesn't close the panel")
	assert_string_contains(panel.key_rows.message(), "F1 is already used")
	assert_eq(panel.key_rows.button_for(&"sidestep").text, "Left Shift")
	panel.key_rows.button_for(&"sidestep").pressed.emit()
	_key(KEY_ESCAPE)
	assert_true(panel.is_open(), "Esc only cancels the row")
	assert_eq(panel.key_rows.waiting_for, &"")
	panel.key_rows.button_for(&"sidestep").pressed.emit()
	_click_at(GAME_VIEW)
	assert_eq(panel.key_rows.waiting_for, &"", "a click elsewhere cancels")
	panel.key_rows.button_for(&"sidestep").pressed.emit()
	panel.close()
	assert_eq(panel.key_rows.waiting_for, &"", "so does closing the panel")
	assert_eq(KeyBindings.new().name_of(&"sidestep"), "Left Shift")


# --- keys ---

func test_no_slider_or_button_takes_keyboard_focus() -> void:
	var controls: Array[Control] = []
	_controls_under(panel.panel, controls)
	var checked: int = 0
	for control: Control in controls:
		if control is BaseButton or control is Slider or control is ScrollContainer:
			assert_eq(control.focus_mode, Control.FOCUS_NONE, str(control.get_path()))
			checked += 1
	assert_gt(checked, panel.row_count() + 3, "every slider, the modifier slider, both buttons, the list")


func test_space_and_shift_with_the_panel_open_press_no_button_and_still_reach_the_game() -> void:
	var presses: Array[int] = [0]
	panel.reset_button.pressed.connect(func() -> void: presses[0] += 1)
	panel.save_button.pressed.connect(func() -> void: presses[0] += 1)
	await stand(OPEN_FLOOR)
	panel.open()
	var row: DebugPanel.Row = panel.row_for("move_speed")
	row.slider.value = _other_value(row, tuning.move_speed)  # clicking a slider must not leave focus on it
	assert_null(get_viewport().gui_get_focus_owner())
	_key(KEY_SPACE, 32)
	await ticks(3)
	assert_eq(presses[0], 0, "no button pressed")
	assert_gt(player.vertical_speed(), 0.0, "Space reached the game")
	await ticks(40)
	_key(KEY_SHIFT, 0, KEY_LOCATION_LEFT)
	await ticks(3)
	assert_true(player.is_sidestepping(), "and so did Shift")
	assert_eq(panel.changed_count(), 1, "and nothing was reset or saved")


func test_a_number_box_being_typed_in_takes_the_keys_until_enter() -> void:
	await stand(OPEN_FLOOR)
	panel.open()
	var edit: LineEdit = panel.row_for("move_speed").spin.get_line_edit()
	edit.grab_focus()
	assert_eq(get_viewport().gui_get_focus_owner(), edit)
	_key(KEY_SPACE, 32)
	await ticks(3)
	assert_true(player.is_grounded(), "Space went into the number box, not to the game")
	_key(KEY_SHIFT, 0, KEY_LOCATION_LEFT)
	await ticks(3)
	assert_false(player.is_sidestepping(), "nor did Shift, which a number box has no use for")
	assert_eq(get_viewport().gui_get_focus_owner(), edit, "still typing")
	_key(KEY_ENTER)
	assert_null(get_viewport().gui_get_focus_owner(), "Enter gives the keys back")
	await ticks(30)
	_key(KEY_SPACE, 32)
	await ticks(3)
	assert_gt(player.vertical_speed(), 0.0)


func test_a_click_away_gives_the_keys_back() -> void:
	_open_in_clear_space()
	await get_tree().process_frame  # the layout
	var edit: LineEdit = panel.row_for("move_speed").spin.get_line_edit()
	edit.grab_focus()
	_click_at(GAME_VIEW)
	assert_null(get_viewport().gui_get_focus_owner())
	edit.grab_focus()
	_click_at(Vector2(420.0, 112.0))  # the panel's title
	assert_null(get_viewport().gui_get_focus_owner())


func test_clicking_a_number_boxs_arrows_steps_the_value_and_does_not_keep_the_keys() -> void:
	_open_in_clear_space()
	await get_tree().process_frame  # the layout
	var row: DebugPanel.Row = panel.row_for("move_speed")
	var before: float = tuning.move_speed
	var box: Rect2 = row.spin.get_global_rect()
	_click_at(Vector2(box.end.x - 6.0, box.position.y + 6.0))  # the up arrow
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(tuning.move_speed, before + row.spin.step, 0.0001, "stepped up")
	assert_null(get_viewport().gui_get_focus_owner(), "the cursor is not left in the box")
	assert_almost_eq(row.slider.value, tuning.move_speed, 0.0001)
	_click_at(Vector2(box.position.x + 20.0, box.position.y + 15.0))  # the number itself
	assert_eq(get_viewport().gui_get_focus_owner(), row.spin.get_line_edit(), "a click on the number is typing")


func test_the_wheel_over_the_list_only_scrolls_it() -> void:
	_open_in_clear_space()
	await get_tree().process_frame
	var scroll: ScrollContainer = panel.get_node("Panel/Margin/Body/Scroll") as ScrollContainer
	var before: Dictionary = _snapshot()
	var modifier_before: float = panel.modifier_slider.value
	for control: Control in [panel.row_for("move_speed").slider, panel.row_for("move_speed").spin,
			panel.row_for("acceleration").slider, panel.row_for("acceleration").spin]:
		assert_gt(control.get_global_rect().size.x, 0.0)
		_wheel_at(control.get_global_rect().get_center(), 5)
	assert_eq(_snapshot(), before, "no value moved")
	assert_gt(scroll.scroll_vertical, 0, "the list scrolled")
	var down: int = scroll.scroll_vertical
	_wheel_at(scroll.get_global_rect().get_center(), -2)
	assert_lt(scroll.scroll_vertical, down, "and scrolls back up")
	# the modifier slider is above the list, not in it
	_wheel_at(panel.modifier_slider.get_global_rect().get_center(), 5)
	_wheel_at(panel.modifier_spin.get_global_rect().get_center(), 5)
	assert_eq(panel.modifier_slider.value, modifier_before, "the modifier slider ignores the wheel")
	assert_eq(player.speed_modifier, modifier_before)
	assert_eq(_snapshot(), before)


func test_the_wheel_does_not_change_a_number_box_being_typed_in_nor_end_the_typing() -> void:
	_open_in_clear_space()
	await get_tree().process_frame
	var row: DebugPanel.Row = panel.row_for("move_speed")
	var edit: LineEdit = row.spin.get_line_edit()
	edit.grab_focus()
	var before: float = tuning.move_speed
	_wheel_at(row.spin.get_global_rect().get_center(), 3)
	_wheel_at(row.slider.get_global_rect().get_center(), 3)
	_wheel_at(panel.row_for("acceleration").slider.get_global_rect().get_center(), -3)
	assert_eq(tuning.move_speed, before, "the value did not move")
	assert_eq(get_viewport().gui_get_focus_owner(), edit, "and the typing goes on")


func test_typing_a_value_in_the_number_box_sets_it() -> void:
	panel.open()
	var row: DebugPanel.Row = panel.row_for("move_speed")
	var edit: LineEdit = row.spin.get_line_edit()
	edit.grab_focus()
	edit.text = "7.5"
	_key(KEY_ENTER)
	assert_almost_eq(tuning.move_speed, 7.5, 0.0001)
	assert_almost_eq(row.slider.value, 7.5, 0.0001)


# --- F1 and the mouse ---

func test_f1_opens_and_closes_and_handles_the_mouse() -> void:
	assert_true(mouse.captured)
	_action(&"debug_panel")
	assert_true(panel.is_open())
	assert_false(mouse.captured, "opening releases the mouse")
	assert_false(rig.mouse_enabled)
	_action(&"debug_panel")
	assert_false(panel.is_open())
	assert_true(mouse.captured, "closing captures it again")
	assert_true(rig.mouse_enabled)


func test_if_the_mouse_was_free_before_it_stays_free_after() -> void:
	mouse.release()
	_action(&"debug_panel")
	assert_true(panel.is_open())
	_action(&"debug_panel")
	assert_false(panel.is_open())
	assert_false(mouse.captured)
	_click_at(GAME_VIEW)
	assert_true(mouse.captured, "and an ordinary click takes it back, as before")


func test_clicks_never_recapture_the_mouse_while_the_panel_is_open() -> void:
	_open_in_clear_space()
	_click_at(Vector2(420.0, 112.0))  # in the panel
	assert_false(mouse.captured, "a click in the panel")
	_click_at(GAME_VIEW)  # in the game view
	assert_false(mouse.captured, "a click in the game view")
	assert_true(panel.is_open())
	_click_at(GAME_VIEW)
	panel.close()
	assert_true(mouse.captured)
	_click_at(GAME_VIEW)
	assert_true(mouse.captured)
	mouse.release()
	_click_at(GAME_VIEW)
	assert_true(mouse.captured, "after closing, clicks take the mouse back again")


func test_escape_closes_the_panel_or_first_leaves_a_number_box() -> void:
	panel.open()
	var edit: LineEdit = panel.row_for("move_speed").spin.get_line_edit()
	edit.grab_focus()
	_action(&"release_mouse")
	assert_true(panel.is_open(), "the first Esc only ends the typing")
	assert_null(get_viewport().gui_get_focus_owner())
	_action(&"release_mouse")
	assert_false(panel.is_open())
	assert_true(mouse.captured, "closing by Esc takes the mouse back, as F1 does")


func test_f1_works_while_typing_in_a_number_box() -> void:
	panel.open()
	panel.row_for("move_speed").spin.get_line_edit().grab_focus()
	_action(&"debug_panel")
	assert_false(panel.is_open())
	assert_null(get_viewport().gui_get_focus_owner())


func test_the_scale_follows_the_display_and_the_panel_stays_on_the_right_edge() -> void:
	assert_eq(DebugPanel.scale_for_dpi(96), 1.0)
	assert_eq(DebugPanel.scale_for_dpi(144), 1.5, "150% scaling")
	assert_eq(DebugPanel.scale_for_dpi(60), 1.0, "never smaller than normal")
	assert_eq(DebugPanel.scale_for_dpi(400), 2.0, "or bigger than twice")
	assert_eq(DebugPanel.scale_for_dpi(0), 1.0, "no dpi known")
	var view: Vector2 = get_viewport().get_visible_rect().size
	for scale_value: float in [1.0, 1.5, 2.0]:
		panel.set_ui_scale(scale_value)
		panel.open()
		var rect: Rect2 = panel.panel.get_global_transform() * Rect2(Vector2.ZERO, panel.panel.size)
		assert_eq(panel.panel.scale, Vector2.ONE * scale_value)
		assert_almost_eq(rect.end.x, view.x - 8.0, 0.01, "right edge at scale %s" % scale_value)
		assert_almost_eq(rect.position.y, 8.0, 0.01, "top at scale %s" % scale_value)
		assert_gte(rect.size.y, view.y - 16.0 - 0.01, "as tall as the window at scale %s" % scale_value)
		panel.close()
	panel.set_ui_scale(1.0)


func test_the_wheel_is_swallowed_over_a_scaled_panel_too() -> void:
	panel.set_ui_scale(1.5)
	panel.open()
	await get_tree().process_frame
	var before: Dictionary = _snapshot()
	var spot: Vector2 = panel.panel.get_global_transform() * (panel.row_for("move_speed").slider.get_global_rect().get_center() - panel.panel.global_position)
	_wheel_at(spot, 5)
	assert_eq(_snapshot(), before)
	panel.set_ui_scale(1.0)


func test_the_character_can_be_walked_with_the_panel_open() -> void:
	await stand(OPEN_FLOOR)
	panel.open()
	var start: Vector3 = player.global_position
	hold(&"move_forward")
	await ticks(30)
	assert_gt(flat_distance(player.global_position, start), 2.0)
	assert_gt(player.ground_speed(), 3.0)


# --- the game follows the panel ---

func test_the_panel_shows_the_real_ground_speed_and_the_top_speed() -> void:
	await stand(OPEN_FLOOR)
	panel.open()
	panel.modifier_slider.value = 1.5
	hold(&"move_forward")
	await ticks(40)
	panel._process(1.0)
	var speed: Label = panel.get_node("Panel/Margin/Body/Speed") as Label
	assert_true(speed.text.contains("%.2f m/s" % player.ground_speed()), speed.text)
	assert_true(speed.text.contains("top speed %.2f" % (tuning.move_speed * 1.5)), speed.text)


func test_the_fps_label_updates_a_few_times_a_second_not_every_frame() -> void:
	panel.open()
	var fps: Label = panel.get_node("Panel/Margin/Body/Fps") as Label
	fps.text = "stale"
	panel._process(0.01)
	panel._process(0.01)
	assert_eq(fps.text, "stale", "not on every frame")
	panel._process(0.3)
	assert_true(fps.text.begins_with("FPS"), "but a few times a second")


func test_tuning_the_camera_distance_replaces_what_the_wheel_added() -> void:
	panel.open()
	rig.zoom(1.5)
	await get_tree().process_frame
	assert_almost_eq(rig.wanted_distance(), tuning.camera_distance + 1.5, 0.0001, "the wheel zoomed")
	var row: DebugPanel.Row = panel.row_for("camera_distance")
	row.slider.value = 6.0
	await get_tree().process_frame
	assert_almost_eq(rig.wanted_distance(), 6.0, 0.0001, "the slider's distance is what you get")
	rig.zoom(-1.0)
	assert_almost_eq(rig.wanted_distance(), 5.0, 0.0001, "and the wheel works from there")


func test_a_tuned_sidestep_distance_applies_to_the_next_step() -> void:
	await stand(OPEN_FLOOR)
	panel.open()
	panel.row_for("sidestep_distance").slider.value = 3.0
	var start: Vector3 = player.global_position
	player.request_sidestep()
	await ticks(60)
	assert_almost_eq(flat_distance(player.global_position, start), 3.0, 0.15)
