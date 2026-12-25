class_name Main
extends Node3D
## Puts the arena, the player and the camera together, and handles F5.

@onready var _start: Marker3D = $Arena/PlayerStart
@onready var _player: Player = $Player
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _mouse: MouseCapture = $MouseCapture


func _ready() -> void:
	_mouse.captured_changed.connect(_on_mouse_captured_changed)
	_on_mouse_captured_changed(_mouse.captured)
	reset_arena()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"reset_arena"):
		reset_arena()


## The player back at the start and the camera behind it. The speed modifier stays as it is.
func reset_arena() -> void:
	_player.reset_to(_start.global_transform)
	_camera_rig.reset_behind_target()


func _on_mouse_captured_changed(captured: bool) -> void:
	_camera_rig.mouse_enabled = captured
