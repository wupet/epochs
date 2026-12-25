extends GutTest
## Tests for FeelTuning and feel.tres.
## Peter tunes and saves feel.tres while playing, so nothing here pins a tuned value: the tests
## check that the file loads, that every value is inside its declared range, that every exported
## property is stored explicitly, and that the shared instance, the restore and the writer agree
## with what is read fresh from the file.

const TUNING_PATH: String = "res://tuning/feel.tres"
const SAVE_PATH: String = "user://test_feel_tuning_save.tres"


func after_each() -> void:
	# Put the shared instance back to the file's values and remove the test file.
	FeelTuning.restore_shared_from_disk()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## The tuning values: script variables that are stored (the @export ones).
func _tuning_properties() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in FeelTuning.new().get_property_list():
		var usage: int = p["usage"] as int
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0:
			out.append(p)
	return out


func _fresh(path: String) -> FeelTuning:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as FeelTuning


## A value inside the property's range and different from `current`.
func _other_value(p: Dictionary, current: float) -> float:
	var parts: PackedStringArray = (p["hint_string"] as String).split(",")
	var lo: float = parts[0].to_float()
	var hi: float = parts[1].to_float()
	return lo if absf(current - lo) > absf(current - hi) else hi


func _assert_explicit(text: String, label: String) -> void:
	var regex: RegEx = RegEx.new()
	for p: Dictionary in _tuning_properties():
		var n: String = p["name"] as String
		regex.compile("(?m)^%s = [-+0-9.eE]+\\r?$" % n)
		assert_not_null(regex.search(text), "%s has a line for %s" % [label, n])


func test_there_are_tuning_values() -> void:
	assert_gt(_tuning_properties().size(), 0)


func test_every_value_is_a_float_with_a_range() -> void:
	for p: Dictionary in _tuning_properties():
		assert_eq(p["type"] as int, TYPE_FLOAT, "%s is a float" % p["name"])
		assert_eq(p["hint"] as int, PROPERTY_HINT_RANGE, "%s has @export_range" % p["name"])


func test_feel_tres_loads() -> void:
	assert_not_null(_fresh(TUNING_PATH), "feel.tres loads as a FeelTuning")


func test_every_value_in_feel_tres_is_inside_its_range() -> void:
	var t: FeelTuning = _fresh(TUNING_PATH)
	for p: Dictionary in _tuning_properties():
		var parts: PackedStringArray = (p["hint_string"] as String).split(",")
		var lo: float = parts[0].to_float()
		var hi: float = parts[1].to_float()
		var v: float = t.get(p["name"] as String) as float
		assert_between(v, lo, hi, "%s = %s is in [%s, %s]" % [p["name"], v, lo, hi])


func test_the_script_defaults_are_the_agreed_starting_values() -> void:
	var defaults: FeelTuning = FeelTuning.new()
	assert_eq(defaults.move_speed, 5.5)
	assert_eq(defaults.acceleration, 55.0, "0.1 s to full speed at 5.5 m/s")
	assert_eq(defaults.deceleration, 70.0)
	assert_eq(defaults.turn_acceleration, 140.0)
	assert_eq(defaults.turn_speed_deg, 1800.0)
	assert_eq(defaults.sidestep_recovery_speed, 0.45)
	assert_eq(defaults.camera_follow_speed, 60.0)
	assert_eq(defaults.camera_fov, 60.0)


func test_load_shared_returns_the_same_instance_with_the_files_values() -> void:
	var a: FeelTuning = FeelTuning.load_shared()
	var b: FeelTuning = FeelTuning.load_shared()
	assert_not_null(a)
	assert_same(a, b)
	var file: FeelTuning = _fresh(TUNING_PATH)
	for p: Dictionary in _tuning_properties():
		var n: String = p["name"] as String
		assert_eq(a.get(n), file.get(n), "%s matches the file" % n)


func test_restore_puts_the_file_values_back_into_the_same_instance() -> void:
	var shared: FeelTuning = FeelTuning.load_shared()
	var file: FeelTuning = _fresh(TUNING_PATH)
	for p: Dictionary in _tuning_properties():
		var n: String = p["name"] as String
		shared.set(n, _other_value(p, shared.get(n) as float))
		assert_ne(shared.get(n), file.get(n), "%s was changed" % n)
	FeelTuning.restore_shared_from_disk()
	assert_same(FeelTuning.load_shared(), shared, "same object, not a replacement")
	for p: Dictionary in _tuning_properties():
		var n: String = p["name"] as String
		assert_eq(shared.get(n), file.get(n), "%s restored" % n)


func test_editing_the_shared_instance_does_not_edit_the_cached_resource() -> void:
	var shared: FeelTuning = FeelTuning.load_shared()
	var file: FeelTuning = _fresh(TUNING_PATH)
	var props: Array[Dictionary] = _tuning_properties()
	shared.set(props[0]["name"] as String, _other_value(props[0], shared.get(props[0]["name"] as String) as float))
	var plain: FeelTuning = load(TUNING_PATH) as FeelTuning
	assert_eq(plain.get(props[0]["name"] as String), file.get(props[0]["name"] as String))


# --- save_shared ---

func test_save_shared_writes_every_value_explicitly_and_reads_back_the_same() -> void:
	var shared: FeelTuning = FeelTuning.load_shared()
	var expected: Dictionary = {}
	for p: Dictionary in _tuning_properties():
		var n: String = p["name"] as String
		var v: float = _other_value(p, shared.get(n) as float)
		shared.set(n, v)
		expected[n] = v
	assert_eq(FeelTuning.save_shared(SAVE_PATH), OK)
	var loaded: FeelTuning = _fresh(SAVE_PATH)
	assert_not_null(loaded, "the saved file loads")
	for n: String in expected:
		assert_eq(loaded.get(n), expected[n], "%s survived the save" % n)
	_assert_explicit(FileAccess.get_file_as_string(SAVE_PATH), "saved file")


func test_save_shared_writes_values_equal_to_the_script_default() -> void:
	# Godot's own saver would leave these out. Ours must not.
	var shared: FeelTuning = FeelTuning.load_shared()
	var defaults: FeelTuning = FeelTuning.new()
	shared.copy_values_from(defaults)
	assert_eq(FeelTuning.save_shared(SAVE_PATH), OK)
	_assert_explicit(FileAccess.get_file_as_string(SAVE_PATH), "saved file")


func test_save_shared_keeps_the_header_and_script_reference() -> void:
	assert_eq(FeelTuning.save_shared(SAVE_PATH), OK)
	var original: PackedStringArray = FileAccess.get_file_as_string(TUNING_PATH).split("\n")
	var saved: PackedStringArray = FileAccess.get_file_as_string(SAVE_PATH).split("\n")
	# Godot's own saver may drop the uid, so it is only checked when the source has one.
	if original[0].contains("uid=\"uid://"):
		assert_string_contains(saved[0], "uid=\"uid://", "the uid is kept")
	assert_eq(saved[0], original[0], "header line (type, script class, uid) kept")
	assert_eq(saved[2], original[2], "script ext_resource line kept")
	assert_true(saved.has("[resource]"))


func test_save_shared_can_overwrite_an_existing_file() -> void:
	var shared: FeelTuning = FeelTuning.load_shared()
	var props: Array[Dictionary] = _tuning_properties()
	var n: String = props[0]["name"] as String
	assert_eq(FeelTuning.save_shared(SAVE_PATH), OK)
	var second: float = _other_value(props[0], shared.get(n) as float)
	shared.set(n, second)
	assert_eq(FeelTuning.save_shared(SAVE_PATH), OK)
	assert_eq(_fresh(SAVE_PATH).get(n), second)


func test_save_shared_reports_an_error_for_a_bad_path() -> void:
	assert_ne(FeelTuning.save_shared("user://no_such_folder_for_feel/feel.tres"), OK)
