extends GutTest
## Tests for FeelTuning and feel.tres.

const TUNING_PATH: String = "res://tuning/feel.tres"
const EXPECTED_NAMES: Array[String] = [
	"move_speed", "acceleration", "deceleration", "turn_speed_deg", "walk_run_blend_speed",
	"sidestep_distance", "sidestep_duration", "sidestep_recovery",
	"sidestep_lean_deg", "sidestep_lean_in_time", "sidestep_lean_out_time",
	"mouse_sensitivity", "pitch_min_deg", "pitch_max_deg", "camera_follow_speed",
	"camera_distance", "camera_distance_min", "camera_distance_max", "camera_zoom_step",
	"camera_collision_margin", "camera_return_speed",
]


## The tuning values: script variables that are stored (the @export ones).
func _tuning_properties() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in FeelTuning.new().get_property_list():
		var usage: int = p["usage"] as int
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0:
			out.append(p)
	return out


func test_the_expected_values_exist() -> void:
	var names: Array[String] = []
	for p: Dictionary in _tuning_properties():
		names.append(p["name"] as String)
	for n: String in EXPECTED_NAMES:
		assert_has(names, n, "FeelTuning has " + n)
	assert_eq(names.size(), EXPECTED_NAMES.size(), "no unexpected values (update EXPECTED_NAMES when adding one)")


func test_every_value_is_a_float_with_a_range() -> void:
	for p: Dictionary in _tuning_properties():
		assert_eq(p["type"] as int, TYPE_FLOAT, "%s is a float" % p["name"])
		assert_eq(p["hint"] as int, PROPERTY_HINT_RANGE, "%s has @export_range" % p["name"])


func test_feel_tres_stores_every_value_explicitly() -> void:
	# Godot leaves out values equal to the script default when it saves, so a file written by hand
	# (and checked here) lists all of them, and a later change to a script default can't change the feel.
	var text: String = FileAccess.get_file_as_string(TUNING_PATH)
	assert_ne(text, "", "feel.tres is readable")
	var regex: RegEx = RegEx.new()
	for n: String in EXPECTED_NAMES:
		regex.compile("(?m)^%s = [-0-9.]+$" % n)
		assert_not_null(regex.search(text), "feel.tres has a line for %s" % n)


func test_feel_tres_loads_with_the_starting_values() -> void:
	var t: FeelTuning = ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as FeelTuning
	assert_not_null(t, "feel.tres loads as a FeelTuning")
	assert_eq(t.move_speed, 5.5)
	assert_eq(t.acceleration, 27.5)
	assert_eq(t.deceleration, 36.0)
	assert_eq(t.turn_speed_deg, 720.0)
	assert_eq(t.walk_run_blend_speed, 2.5)
	assert_eq(t.sidestep_distance, 2.2)
	assert_eq(t.sidestep_duration, 0.22)
	assert_eq(t.sidestep_recovery, 0.35)
	assert_eq(t.sidestep_lean_deg, 16.0)
	assert_eq(t.sidestep_lean_in_time, 0.07)
	assert_eq(t.sidestep_lean_out_time, 0.18)
	assert_eq(t.mouse_sensitivity, 0.12)
	assert_eq(t.pitch_min_deg, -60.0)
	assert_eq(t.pitch_max_deg, 35.0)
	assert_eq(t.camera_distance, 4.5)
	assert_eq(t.camera_distance_min, 2.0)
	assert_eq(t.camera_distance_max, 8.0)
	assert_eq(t.camera_zoom_step, 0.5)


func test_feel_tres_matches_the_script_defaults() -> void:
	var from_file: FeelTuning = ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as FeelTuning
	var defaults: FeelTuning = FeelTuning.new()
	for p: Dictionary in _tuning_properties():
		var n: String = p["name"] as String
		assert_eq(from_file.get(n), defaults.get(n), "%s: file and script default agree" % n)


func test_every_value_in_feel_tres_is_inside_its_range() -> void:
	var t: FeelTuning = ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as FeelTuning
	for p: Dictionary in _tuning_properties():
		var parts: PackedStringArray = (p["hint_string"] as String).split(",")
		var lo: float = parts[0].to_float()
		var hi: float = parts[1].to_float()
		var v: float = t.get(p["name"] as String) as float
		assert_between(v, lo, hi, "%s = %s is in [%s, %s]" % [p["name"], v, lo, hi])


func test_the_values_make_sense_together() -> void:
	var t: FeelTuning = ResourceLoader.load(TUNING_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as FeelTuning
	assert_lt(t.pitch_min_deg, t.pitch_max_deg)
	assert_true(t.camera_distance_min <= t.camera_distance)
	assert_true(t.camera_distance <= t.camera_distance_max)
	assert_gt(t.deceleration, t.acceleration, "stopping is slightly faster than starting")
	assert_lt(t.walk_run_blend_speed, t.move_speed, "the run is reached before top speed")


func test_load_shared_returns_the_same_instance() -> void:
	var a: FeelTuning = FeelTuning.load_shared()
	var b: FeelTuning = FeelTuning.load_shared()
	assert_not_null(a)
	assert_same(a, b)


func test_restore_puts_the_file_values_back_into_the_same_instance() -> void:
	var shared: FeelTuning = FeelTuning.load_shared()
	var original_speed: float = shared.move_speed
	shared.move_speed = 9.0
	shared.camera_distance = 7.0
	FeelTuning.restore_shared_from_disk()
	assert_same(FeelTuning.load_shared(), shared, "same object, not a replacement")
	assert_eq(shared.move_speed, original_speed)
	assert_eq(shared.camera_distance, 4.5)
	assert_eq(shared.move_speed, 5.5)


func test_shared_instance_is_not_the_cached_resource() -> void:
	# Editing the shared instance must not edit what a plain load() hands to anyone else.
	var shared: FeelTuning = FeelTuning.load_shared()
	shared.move_speed = 9.0
	var plain: FeelTuning = load(TUNING_PATH) as FeelTuning
	assert_eq(plain.move_speed, 5.5)
	FeelTuning.restore_shared_from_disk()
