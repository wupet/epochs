class_name DebugPanel
extends CanvasLayer
## The F1 panel: a row for every tuning value, the speed modifier, FPS and the speed the player really
## moves at, buttons to put the values back from feel.tres or save them to it, and the keys for jump
## and sidestep (KeyRows).
##
## The rows are made from FeelTuning's property list (names, ranges, steps, units, group headings and
## doc comments), so a new tuning value appears here with no panel code. Every change goes straight
## into the shared FeelTuning, which the game reads each frame.
##
## Keys: F1 opens and closes it. Esc closes it (or, in a number box, gives the keys back first).
## Opening releases the mouse; closing captures it again if it was captured before. While it is open
## the character can still be walked: sliders and buttons take no keyboard focus, so WASD, Space
## and Shift still reach the game. Only a number box that is being typed in takes keys; Enter or a click
## anywhere else ends that. A click in the game view while the panel is open does nothing: only F1
## or Esc closes the panel, and only then does the mouse come back.

const MODIFIER_MIN: float = 0.5
const MODIFIER_MAX: float = 1.5
const MODIFIER_STEP: float = 0.05
const MAX_WIDTH: float = 560.0
const MIN_WIDTH: float = 360.0
const WIDTH_SHARE: float = 0.42  # of the window
const LABEL_WIDTH: float = 175.0
const EDGE_GAP: float = 8.0
const FPS_INTERVAL: float = 0.25
const SPEED_INTERVAL: float = 0.1
const ACRONYMS: Dictionary = {"fov": "FOV"}

## How wide the SpinBox's up and down arrows are, at its right edge.
const ARROWS_WIDTH: float = 22.0
const NOWHERE: Vector2 = Vector2(-1.0e6, -1.0e6)
const COLOR_CHANGED: Color = Color(1.0, 0.72, 0.25)
const COLOR_OK: Color = Color(0.55, 0.85, 0.55)
const COLOR_BAD: Color = Color(1.0, 0.45, 0.4)
const COLOR_QUIET: Color = Color(0.7, 0.74, 0.8)
const COLOR_HEADING: Color = Color(0.6, 0.8, 1.0)


## One tuning value: its slider and number box, and the label that says what it is.
class Row extends RefCounted:
	var prop: String = ""
	var is_int: bool = false
	var label: Label = null
	var slider: HSlider = null
	var spin: SpinBox = null
	var base_text: String = ""


## Where "Reset to file" reads and "Save" writes, and what "differs from the file" compares with.
## Tests point it at a user:// file.
var file_path: String = FeelTuning.TUNING_PATH:
	set(value):
		file_path = value
		if is_node_ready():
			_baseline = FeelTuning.load_file(file_path)
			_refresh()

## How much bigger than normal the panel is drawn: the display's scale (DPI / 96), from 1 to 2.
var ui_scale: float = 1.0

@export var player: Player
@export var mouse: MouseCapture

var modifier_slider: HSlider = null
var modifier_spin: SpinBox = null
var key_rows: KeyRows = null

@onready var panel: PanelContainer = $Panel
@onready var reset_button: Button = $Panel/Margin/Body/Buttons/ResetButton
@onready var save_button: Button = $Panel/Margin/Body/Buttons/SaveButton
@onready var _fps: Label = $Panel/Margin/Body/Fps
@onready var _speed: Label = $Panel/Margin/Body/Speed
@onready var _modifier_box: VBoxContainer = $Panel/Margin/Body/Modifier
@onready var _dirty: Label = $Panel/Margin/Body/Dirty
@onready var _message: Label = $Panel/Margin/Body/Message
@onready var _rows_box: VBoxContainer = $Panel/Margin/Body/Scroll/Rows

var _tuning: FeelTuning = FeelTuning.load_shared()
var _baseline: FeelTuning = null  # what the file says
var _rows: Array[Row] = []
var _was_captured: bool = false
var _fps_clock: float = 0.0
var _speed_clock: float = 0.0
var _pressed_at: Vector2 = NOWHERE  # where the left mouse button went down, while it is still down


func _ready() -> void:
	_baseline = FeelTuning.load_file(file_path)
	_build_modifier_row()
	_add_heading("Keys")
	key_rows = KeyRows.new()
	_rows_box.add_child(key_rows)
	_build_rows()
	reset_button.pressed.connect(reset_to_file)
	save_button.pressed.connect(save_to_file)
	get_viewport().size_changed.connect(_fit_to_window)
	ui_scale = scale_for_dpi(DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen()))
	_fit_to_window()
	set_process(false)
	_refresh()


func _exit_tree() -> void:
	if mouse != null:
		mouse.click_recaptures = true


func _input(event: InputEvent) -> void:
	if key_rows.take(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"debug_panel"):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed(&"release_mouse"):
		# Esc backs out one step: out of a number box first, then out of the panel.
		var typing: LineEdit = _focused_line_edit()
		if typing != null:
			typing.release_focus()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event as InputEventMouseButton
		var typing: LineEdit = _focused_line_edit()
		if is_open() and _is_wheel(click.button_index) and _screen_rect(panel).has_point(click.position):
			# Over the panel the wheel only scrolls the list. A number box would otherwise take it as a
			# step while it has the cursor, and a slider as a change.
			if click.pressed:
				_scroll_list(click)
			get_viewport().set_input_as_handled()
		elif click.pressed:
			if click.button_index == MOUSE_BUTTON_LEFT:
				_pressed_at = click.position
			key_rows.stop_waiting()  # (before the click reaches a button, which may start it again)
			# A click anywhere but the number box being typed in ends the typing. (Not the wheel.)
			if typing != null and click.button_index <= MOUSE_BUTTON_MIDDLE \
					and not _screen_rect(typing).has_point(click.position):
				typing.release_focus()
		elif click.button_index == MOUSE_BUTTON_LEFT:
			# The little arrows of a number box also put the cursor in it. That click was not typing.
			if typing != null and typing.get_parent() is SpinBox and _was_on_arrows(typing.get_parent() as SpinBox):
				_let_go.call_deferred(typing.get_parent() as SpinBox)
			_pressed_at = NOWHERE


## A number box that is being typed in has had its pick of the keys. What it had no use for, like
## Shift, stops here: the panel comes after the player in the tree, so it sees the key first.
func _unhandled_input(event: InputEvent) -> void:
	if _focused_line_edit() != null and (event.is_action(&"jump") or event.is_action(&"sidestep")):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_fps_clock += delta
	_speed_clock += delta
	if _fps_clock >= FPS_INTERVAL:
		_fps_clock = 0.0
		_update_fps()
	if _speed_clock >= SPEED_INTERVAL:
		_speed_clock = 0.0
		_update_speed()


func is_open() -> bool:
	return panel.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	if is_open():
		return
	panel.show()
	_fit_to_window()
	_was_captured = mouse != null and mouse.captured
	if mouse != null:
		mouse.click_recaptures = false
		mouse.release()
	_refresh()
	_fps_clock = 0.0
	_speed_clock = 0.0
	_update_fps()
	_update_speed()
	set_process(true)


func close() -> void:
	if not is_open():
		return
	var typing: LineEdit = _focused_line_edit()
	if typing != null:
		typing.release_focus()
	key_rows.stop_waiting()
	panel.hide()
	set_process(false)
	if mouse != null:
		mouse.click_recaptures = true
		if _was_captured:
			mouse.capture()


## Puts every tuning value back to what the file says, and refreshes the rows. The speed modifier is
## not a tuning value and stays as it is.
func reset_to_file() -> void:
	_baseline = FeelTuning.load_file(file_path)
	_tuning.copy_values_from(_baseline)
	_refresh()
	_show_message("Values put back from %s." % file_path.get_file(), COLOR_OK)


## Writes the shared tuning to the file and says whether that worked.
func save_to_file() -> void:
	var result: Error = FeelTuning.save_shared(file_path)
	if result == OK:
		_baseline = FeelTuning.load_file(file_path)
		_refresh()
		_show_message("Saved to %s at %s." % [file_path.get_file(), Time.get_time_string_from_system()], COLOR_OK)
	else:
		_show_message("Could not save to %s: %s" % [file_path.get_file(), error_string(result)], COLOR_BAD)


## The row for the tuning value called `prop`, or null.
func row_for(prop: String) -> Row:
	for row: Row in _rows:
		if row.prop == prop:
			return row
	return null


func row_count() -> int:
	return _rows.size()


## How many values differ from the file.
func changed_count() -> int:
	var count: int = 0
	for row: Row in _rows:
		if _differs(row):
			count += 1
	return count


## "turn_speed_deg" with the unit "°/s" is "Turn speed (°/s)". The unit stands in for a "deg" suffix.
static func pretty_name(prop: String, unit: String) -> String:
	var words: PackedStringArray = PackedStringArray()
	for word: String in prop.split("_", false):
		if word == "deg" and unit != "":
			continue
		words.append(ACRONYMS.get(word, word) as String)
	var text: String = " ".join(words)
	text = text.substr(0, 1).to_upper() + text.substr(1)
	return text if unit == "" else "%s (%s)" % [text, unit]


## What an @export_range hint says: {min, max, step, unit}. Anything it leaves out gets a guess from
## the current value, so a plain @export var still gets a usable slider.
static func range_spec(hint_type: int, hint_string: String, value: float, is_int: bool) -> Dictionary:
	var lo: float = minf(0.0, value)
	var hi: float = maxf(1.0, value * 3.0)
	var step: float = 1.0 if is_int else 0.01
	var unit: String = ""
	if hint_type == PROPERTY_HINT_RANGE:
		var numbers: Array[float] = []
		for part: String in hint_string.split(","):
			if part.begins_with("suffix:"):
				unit = part.trim_prefix("suffix:")
			elif part.is_valid_float():
				numbers.append(part.to_float())
		if numbers.size() >= 2:
			lo = numbers[0]
			hi = numbers[1]
			step = numbers[2] if numbers.size() >= 3 and numbers[2] > 0.0 else step
	return {"min": lo, "max": hi, "step": maxf(step, 1.0) if is_int else step, "unit": unit}


## The "##" doc comment above each @export var in a script, by property name.
static func doc_comments(script: Script) -> Dictionary:
	var out: Dictionary = {}
	var pending: PackedStringArray = PackedStringArray()
	for raw: String in script.source_code.split("\n"):
		var line: String = raw.strip_edges()
		if line.begins_with("##"):
			var text: String = line.trim_prefix("##").strip_edges()
			if text != "":
				pending.append(text)
			continue
		if line.begins_with("@export") and " var " in line and not pending.is_empty():
			var prop_name: String = line.get_slice(" var ", 1).get_slice(":", 0).get_slice("=", 0).strip_edges()
			out[prop_name] = " ".join(pending)
		pending.clear()
	return out


func _build_modifier_row() -> void:
	var title: Label = Label.new()
	title.text = "Speed modifier (a test control: not saved, F5 keeps it)"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long line must not make the panel wider
	title.custom_minimum_size = Vector2(120.0, 0.0)  # (a wrapped label with no width reports a huge height)
	title.add_theme_color_override("font_color", COLOR_HEADING)
	_modifier_box.add_child(title)
	var line: HBoxContainer = HBoxContainer.new()
	_modifier_box.add_child(line)
	modifier_slider = _new_slider(MODIFIER_MIN, MODIFIER_MAX, MODIFIER_STEP)
	modifier_spin = _new_spin(MODIFIER_MIN, MODIFIER_MAX, MODIFIER_STEP)
	modifier_spin.suffix = "x"
	line.add_child(modifier_slider)
	line.add_child(modifier_spin)
	modifier_slider.value_changed.connect(func(value: float) -> void:
		modifier_spin.set_value_no_signal(value)
		_set_modifier(value))
	modifier_spin.value_changed.connect(func(value: float) -> void:
		modifier_slider.set_value_no_signal(value)
		_set_modifier(value))
	modifier_slider.editable = player != null
	modifier_spin.editable = player != null


func _build_rows() -> void:
	var docs: Dictionary = doc_comments(_tuning.get_script() as Script)
	var heading: String = ""  # shown once the group has a row (Godot's own "Resource" group never does)
	for p: Dictionary in _tuning.get_property_list():
		var usage: int = p["usage"] as int
		var prop: String = p["name"] as String
		if (usage & PROPERTY_USAGE_GROUP) != 0:
			heading = prop
			continue
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var type: int = p["type"] as int
		if type != TYPE_FLOAT and type != TYPE_INT:
			push_warning("DebugPanel: no slider for %s (type %d)" % [prop, type])
			continue
		if heading != "":
			_add_heading(heading)
			heading = ""
		_add_row(prop, type == TYPE_INT, p, docs.get(prop, "") as String)


func _add_heading(text: String) -> void:
	var title: Label = Label.new()
	title.text = text
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", COLOR_HEADING)
	if _rows_box.get_child_count() > 0:
		_rows_box.add_child(HSeparator.new())
	_rows_box.add_child(title)


func _add_row(prop: String, is_int: bool, p: Dictionary, doc: String) -> void:
	var spec: Dictionary = range_spec(p["hint"] as int, p["hint_string"] as String,
			float(_tuning.get(prop)), is_int)
	var row: Row = Row.new()
	row.prop = prop
	row.is_int = is_int
	row.base_text = pretty_name(prop, spec["unit"] as String)
	var line: HBoxContainer = HBoxContainer.new()
	row.label = Label.new()
	row.label.text = row.base_text
	row.label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
	row.label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long name takes two lines
	row.label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.label.tooltip_text = doc
	line.add_child(row.label)
	row.slider = _new_slider(spec["min"] as float, spec["max"] as float, spec["step"] as float)
	row.slider.tooltip_text = doc
	row.spin = _new_spin(spec["min"] as float, spec["max"] as float, spec["step"] as float)
	line.add_child(row.slider)
	line.add_child(row.spin)
	row.slider.value_changed.connect(func(value: float) -> void:
		row.spin.set_value_no_signal(value)
		_apply(row, value))
	row.spin.value_changed.connect(func(value: float) -> void:
		row.slider.set_value_no_signal(value)
		_apply(row, value))
	_rows_box.add_child(line)
	_rows.append(row)


func _new_slider(lo: float, hi: float, step: float) -> HSlider:
	var slider: HSlider = HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(50.0, 24.0)
	var track: StyleBoxFlat = _track_style(Color(0.27, 0.3, 0.37))
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", _track_style(Color(0.4, 0.58, 0.88)))
	slider.add_theme_stylebox_override("grabber_area_highlight", _track_style(Color(0.5, 0.68, 0.95)))
	slider.focus_mode = Control.FOCUS_NONE  # so Space and the arrow keys still reach the game
	slider.scrollable = false  # the wheel over the list scrolls the list, never a value
	return slider


## A thin rounded bar, so the empty part of a slider shows against the dark panel.
func _track_style(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	return style


func _new_spin(lo: float, hi: float, step: float) -> SpinBox:
	var spin: SpinBox = SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.step = step
	spin.custom_minimum_size = Vector2(104.0, 0.0)
	spin.select_all_on_focus = true
	# Enter ends the typing and gives the keys back; leaving the box any other way also takes the
	# typed value. (SpinBox does this itself in a normal window; asking again does no harm.)
	var edit: LineEdit = spin.get_line_edit()
	edit.text_submitted.connect(func(_text: String) -> void:
		spin.apply()
		edit.release_focus())
	edit.focus_exited.connect(spin.apply)
	return spin


static func _is_wheel(button: MouseButton) -> bool:
	return button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN


func _scroll_list(click: InputEventMouseButton) -> void:
	var scroll: ScrollContainer = $Panel/Margin/Body/Scroll
	var direction: float = 1.0 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0
	# The same step ScrollContainer takes itself: an eighth of a page.
	var step: float = scroll.get_v_scroll_bar().page / 8.0 * maxf(click.factor, 1.0)
	scroll.scroll_vertical += roundi(direction * step)


func _was_on_arrows(spin: SpinBox) -> bool:
	var box: Rect2 = _screen_rect(spin)
	return box.has_point(_pressed_at) and _pressed_at.x > box.end.x - ARROWS_WIDTH * ui_scale


## Takes the cursor out of a number box that an arrow click put it in. The box's text can still be the
## old value then, and leaving would apply that: so show the real value first.
func _let_go(spin: SpinBox) -> void:
	spin.set_value_no_signal(spin.value)
	spin.get_line_edit().release_focus()


func _apply(row: Row, value: float) -> void:
	_tuning.set(row.prop, roundi(value) if row.is_int else value)
	_refresh_marks()


func _set_modifier(value: float) -> void:
	if player != null:
		player.speed_modifier = value
	_update_speed()


## Every row and the modifier slider take their values from the game again.
func _refresh() -> void:
	for row: Row in _rows:
		var value: float = float(_tuning.get(row.prop))
		row.slider.set_value_no_signal(value)
		row.spin.set_value_no_signal(value)
	if player != null:
		modifier_slider.set_value_no_signal(player.speed_modifier)
		modifier_spin.set_value_no_signal(player.speed_modifier)
	_refresh_marks()


func _differs(row: Row) -> bool:
	var now: float = float(_tuning.get(row.prop))
	var saved: float = float(_baseline.get(row.prop))
	return not is_equal_approx(now, saved)


## Marks the values that differ from the file, and says whether there is anything to save.
func _refresh_marks() -> void:
	var count: int = 0
	for row: Row in _rows:
		var changed: bool = _differs(row)
		count += 1 if changed else 0
		row.label.text = ("● " + row.base_text) if changed else row.base_text
		row.label.add_theme_color_override("font_color", COLOR_CHANGED if changed else Color.WHITE)
	if count == 0:
		_dirty.text = "Same as %s." % file_path.get_file()
		_dirty.add_theme_color_override("font_color", COLOR_QUIET)
		save_button.self_modulate = Color.WHITE
	else:
		_dirty.text = "● %d unsaved %s (marked orange below)" % [count, "change" if count == 1 else "changes"]
		_dirty.add_theme_color_override("font_color", COLOR_CHANGED)
		save_button.self_modulate = COLOR_CHANGED


func _show_message(text: String, color: Color) -> void:
	_message.visible = text != ""
	_message.text = text
	_message.add_theme_color_override("font_color", color)


func _update_fps() -> void:
	_fps.text = "FPS  %d" % roundi(Engine.get_frames_per_second())


func _update_speed() -> void:
	if player == null:
		_speed.text = "No player to measure"
		return
	var top: float = MovementRules.effective_speed(_tuning.move_speed, player.speed_modifier)
	_speed.text = "Speed  %.2f m/s    (top speed %.2f = %.2f x %.2f)" % [
			player.ground_speed(), top, _tuning.move_speed, player.speed_modifier]


func _focused_line_edit() -> LineEdit:
	return get_viewport().gui_get_focus_owner() as LineEdit


## The panel's scale for a display of `dpi` dots per inch: 1 at 96 (100%), 1.5 at 144 (150%), at most 2.
static func scale_for_dpi(dpi: int) -> float:
	return clampf(float(dpi) / 96.0 if dpi > 0 else 1.0, 1.0, 2.0)


## Makes the panel bigger (or back to normal) and fits it to the window. The window itself doesn't
## scale with the display, so on a 150% screen the panel would be small without this.
func set_ui_scale(value: float) -> void:
	ui_scale = value
	_fit_to_window()


## The panel on the right edge, `ui_scale` times the size, as tall as the window.
func _fit_to_window() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var wanted: float = clampf(view.x * WIDTH_SHARE, MIN_WIDTH * ui_scale, MAX_WIDTH * ui_scale)
	# Local units (before the scale). The panel never goes narrower than what its rows need.
	var width: float = maxf(wanted / ui_scale, panel.get_combined_minimum_size().x)
	# (Not the minimum height: wrapped labels report a huge one until they have been laid out.)
	var height: float = (view.y - 2.0 * EDGE_GAP) / ui_scale
	panel.pivot_offset = Vector2.ZERO
	panel.scale = Vector2.ONE * ui_scale
	panel.size = Vector2(width, height)
	panel.position = Vector2(view.x - EDGE_GAP - width * ui_scale, EDGE_GAP)


## A control's rectangle on the screen, with the panel's scale taken into account.
func _screen_rect(control: Control) -> Rect2:
	return control.get_global_transform() * Rect2(Vector2.ZERO, control.size)
