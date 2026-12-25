extends GutTest
## GUT skips a test script that fails to parse and still exits 0. This test closes that gap:
## every project script must load, and every test script must extend GutTest.

const SKIPPED_DIRS: Array[String] = ["res://addons"]
const GUT_TEST_SCRIPT: String = "res://addons/gut/test.gd"


func _collect(dir: String, out: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		var path: String = dir.path_join(sub)
		if sub.begins_with(".") or SKIPPED_DIRS.has(path):
			continue
		_collect(path, out)
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == "gd":
			out.append(dir.path_join(file))


func _extends_gut_test(script: Script) -> bool:
	var current: Script = script
	while current != null:
		if current.resource_path == GUT_TEST_SCRIPT:
			return true
		current = current.get_base_script()
	return false


func test_every_script_loads() -> void:
	var paths: Array[String] = []
	_collect("res://", paths)
	assert_gt(paths.size(), 0, "found some scripts to check")
	for path: String in paths:
		var script: GDScript = load(path) as GDScript
		if script == null:
			fail_test("script does not load (parse error?): %s" % path)
		elif not script.can_instantiate():
			fail_test("script cannot be instantiated (parse error?): %s" % path)


func test_every_test_script_extends_gut_test() -> void:
	var paths: Array[String] = []
	_collect("res://tests", paths)
	for path: String in paths:
		if not path.get_file().begins_with("test_"):
			continue
		var script: GDScript = load(path) as GDScript
		if script == null:
			fail_test("test script does not load (parse error?): %s" % path)
		else:
			assert_true(_extends_gut_test(script), "test script must extend GutTest: %s" % path)
