class_name KeyBindings
extends RefCounted
## Which keys jump and sidestep. The player can change those two; they are kept in a small file and
## put into the InputMap, so the rest of the game only knows the actions. The defaults are the keys
## in project.godot.
##
## Keys are physical: the place on the keyboard, whatever the layout prints on it.

const CHANGEABLE: Array[StringName] = [&"jump", &"sidestep"]
const PLAYERS_FILE: String = "user://keys.cfg"
const SECTION: String = "keys"

## The file the game loads at the start. Tests set their own.
static var file_path: String = PLAYERS_FILE

var _path: String


func _init(path: String = file_path) -> void:
	_path = path


## Takes the keys from the file. Anything missing, unreadable or already used stays the default.
func load_keys() -> void:
	use_defaults(false)
	var file: ConfigFile = ConfigFile.new()
	if not FileAccess.file_exists(_path) or file.load(_path) != OK:
		return
	var wanted: Dictionary[StringName, InputEventKey] = {}
	for action: StringName in CHANGEABLE:
		var saved: Variant = file.get_value(SECTION, action, [])
		if _is_a_key(saved):
			wanted[action] = _event((saved as Array)[0] as Key, (saved as Array)[1] as KeyLocation)
			InputMap.action_erase_events(action)  # the two may have changed places
	for action: StringName in wanted:
		if refusal(action, wanted[action]) == "":
			_put(action, wanted[action])
	for action: StringName in wanted:
		if InputMap.action_get_events(action).is_empty():
			if refusal(action, _default_key(action)) != "":
				use_defaults(false)
				return
			_put(action, _default_key(action))


## Makes `pressed` the key for `action` and saves it. Returns "" if that worked, or what to tell
## the player.
func bind(action: StringName, pressed: InputEventKey) -> String:
	var why: String = refusal(action, pressed)
	if why != "":
		return why
	_put(action, _event(pressed.physical_keycode, pressed.location))
	return _save()


## Why `pressed` can't be the key for `action`, or "".
func refusal(action: StringName, pressed: InputEventKey) -> String:
	if pressed.physical_keycode == KEY_NONE:
		return "That key can't be used."
	for other: StringName in InputMap.get_actions():
		if other == action or other.begins_with("ui_"):
			continue
		for event: InputEvent in InputMap.action_get_events(other):
			if event is InputEventKey and _same_key(event as InputEventKey, pressed):
				return "%s is already used: %s." % [_name(pressed), other.replace("_", " ")]
	return ""


## Both keys back to the defaults.
func use_defaults(save: bool = true) -> String:
	for action: StringName in CHANGEABLE:
		_put(action, _default_key(action))
	return _save() if save else ""


## What the key for `action` is called, like "Left Shift".
func name_of(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return _name(event as InputEventKey)
	return "none"


func _save() -> String:
	var file: ConfigFile = ConfigFile.new()
	for action: StringName in CHANGEABLE:
		var key: InputEventKey = InputMap.action_get_events(action)[0] as InputEventKey
		file.set_value(SECTION, action, [key.physical_keycode as int, key.location as int])
	var result: Error = file.save(_path)
	return "" if result == OK else "The keys work now, but were not saved: %s." % error_string(result)


## Whether `saved` is [key, location] as _save() writes it, with a key that exists. A damaged file
## could otherwise leave an action with a key nobody can press.
static func _is_a_key(saved: Variant) -> bool:
	if not (saved is Array and (saved as Array).size() == 2 and (saved as Array)[0] is int and (saved as Array)[1] is int):
		return false
	var key: int = (saved as Array)[0] as int
	var location: int = (saved as Array)[1] as int
	if key <= KEY_NONE or (key & ~KEY_CODE_MASK) != 0 or OS.find_keycode_from_string(OS.get_keycode_string(key as Key)) != key:
		return false
	if location == KEY_LOCATION_UNSPECIFIED:
		return true
	return location in [KEY_LOCATION_LEFT, KEY_LOCATION_RIGHT] and key in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]


static func _default_key(action: StringName) -> InputEventKey:
	return (ProjectSettings.get_setting("input/" + action) as Dictionary)["events"][0] as InputEventKey


static func _event(physical: Key, location: KeyLocation) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = physical
	event.location = location
	return event


static func _put(action: StringName, key: InputEventKey) -> void:
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, key)


static func _same_key(a: InputEventKey, b: InputEventKey) -> bool:
	var either_side: bool = a.location == KEY_LOCATION_UNSPECIFIED or b.location == KEY_LOCATION_UNSPECIFIED
	return a.physical_keycode == b.physical_keycode and (either_side or a.location == b.location)


static func _name(key: InputEventKey) -> String:
	# The letter the player's own layout has in that place. (Headless there is no layout to ask.)
	var label: Key = DisplayServer.keyboard_get_label_from_physical(key.physical_keycode) if DisplayServer.get_name() != "headless" else KEY_NONE
	var text: String = OS.get_keycode_string(label if label != KEY_NONE else key.physical_keycode)
	match key.location:
		KEY_LOCATION_LEFT:
			return "Left " + text
		KEY_LOCATION_RIGHT:
			return "Right " + text
	return text
