class_name SceneTest
extends GutTest
## Base for tests that run the real main scene. It sets its own tuning values, so the tests don't
## depend on what is saved in feel.tres, and runs physics 8 times faster than real time with the
## game's normal tick length.

const FAST: int = 8
const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]
## Open floor, with several metres clear on every side.
const OPEN_FLOOR: Vector3 = Vector3(-6.0, 0.0, 5.0)

var main: Main = null
var player: Player = null
var rig: CameraRig = null
var camera: Camera3D = null
var mouse: MouseCapture = null
var tuning: FeelTuning = null

var _normal_ticks: int = Engine.physics_ticks_per_second


func before_each() -> void:
	tuning = FeelTuning.load_shared()
	tuning.copy_values_from(FeelTuning.new())
	tuning.move_speed = 5.0
	tuning.acceleration = 25.0
	tuning.deceleration = 25.0
	tuning.sidestep_distance = 2.0
	tuning.sidestep_duration = 0.21
	tuning.sidestep_recovery = 0.3
	tuning.sidestep_recovery_speed = 0.4
	Engine.physics_ticks_per_second = _normal_ticks * FAST
	Engine.time_scale = FAST
	KeyBindings.file_path = "user://test_keys.cfg"  # never the player's own keys
	main = (load("res://main.tscn") as PackedScene).instantiate() as Main
	add_child_autofree(main)
	player = main.get_node("Player") as Player
	rig = main.get_node("CameraRig") as CameraRig
	camera = main.get_node("CameraRig/PitchPivot/Arm/Camera") as Camera3D
	mouse = main.get_node("MouseCapture") as MouseCapture
	await ticks(3)


func after_each() -> void:
	release_all()
	Engine.physics_ticks_per_second = _normal_ticks
	Engine.time_scale = 1.0
	FeelTuning.restore_shared_from_disk()
	KeyBindings.new().use_defaults(false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(KeyBindings.file_path))
	KeyBindings.file_path = KeyBindings.PLAYERS_FILE


## Waits for `count` physics ticks to finish.
func ticks(count: int) -> void:
	for i: int in range(count):
		await get_tree().physics_frame


func hold(action: StringName) -> void:
	Input.action_press(action)


func release_all() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)


## Stands the player at `position` facing `yaw_deg`, with the camera behind it. Call it with await:
## moving the player only takes effect at once inside a physics tick (see Main._physics_process).
func stand(position: Vector3, yaw_deg: float = 0.0) -> void:
	if not Engine.is_in_physics_frame():
		await get_tree().physics_frame
	player.reset_to(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), position))
	rig.reset_behind_target()


func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
