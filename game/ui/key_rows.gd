class_name KeyRows
extends VBoxContainer
## The Keys section of the F1 panel: a row each for jump and sidestep. Click the key, then press the
## new one. Esc, or a click anywhere, leaves it as it was.

const WAITING: String = "Press a key (Esc cancels)"
const LABEL_WIDTH: float = 175.0

## The action waiting for its new key, or "".
var waiting_for: StringName = &""

var default_button: Button = null

var _keys: KeyBindings = KeyBindings.new()
var _buttons: Dictionary[StringName, Button] = {}
var _message: Label = null


func _init() -> void:
	add_theme_constant_override("separation", 4)
	for action: StringName in KeyBindings.CHANGEABLE:
		var line: HBoxContainer = HBoxContainer.new()
		var label: Label = Label.new()
		label.text = String(action).capitalize()
		label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
		line.add_child(label)
		var button: Button = _new_button()
		button.pressed.connect(wait_for.bind(action))
		line.add_child(button)
		_buttons[action] = button
		add_child(line)
	default_button = _new_button()
	default_button.text = "Default keys"
	default_button.pressed.connect(func() -> void:
		stop_waiting()
		_say(_keys.use_defaults()))
	add_child(default_button)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(120.0, 0.0)
	_message.add_theme_color_override("font_color", DebugPanel.COLOR_BAD)
	add_child(_message)
	_say("")


## The next key pressed becomes the key for `action`.
func wait_for(action: StringName) -> void:
	waiting_for = action
	_say("")


func stop_waiting() -> void:
	waiting_for = &""
	_say("")


func button_for(action: StringName) -> Button:
	return _buttons[action]


func message() -> String:
	return _message.text


## Takes a key while a row is waiting for one. Returns whether it used the event, and then nothing
## else should.
func take(event: InputEvent) -> bool:
	if waiting_for == &"" or not event is InputEventKey:
		return false
	var key: InputEventKey = event as InputEventKey
	if key.pressed and not key.echo:
		if key.physical_keycode == KEY_ESCAPE:
			stop_waiting()
			return true
		var problem: String = _keys.bind(waiting_for, key)
		waiting_for = &""
		_say(problem)
	return key.pressed  # a key let go still belongs to the game


func _say(text: String) -> void:
	_message.text = text
	_message.visible = text != ""
	for action: StringName in _buttons:
		_buttons[action].text = WAITING if action == waiting_for else _keys.name_of(action)


func _new_button() -> Button:
	var button: Button = Button.new()
	button.focus_mode = Control.FOCUS_NONE  # so the keys still reach the game
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button
