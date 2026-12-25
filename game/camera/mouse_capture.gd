class_name MouseCapture
extends Node
## Owns the mouse. It is captured while playing: Esc or losing the window focus releases it,
## and a click in the window takes it back. The F1 panel can call release() and capture() too.
##
## The click that takes the mouse back is marked as handled, so nothing after this node sees it.
## Mouse actions such as "swing" must therefore be read in _unhandled_input. Polling them with
## Input.is_action_just_pressed would still see that click.

signal captured_changed(captured: bool)

## True while the mouse is steering the camera.
var captured: bool = false
## Whether a click takes the mouse back. The F1 panel turns it off while it is open, so a click
## in the game view then does nothing. The click is still swallowed either way.
var click_recaptures: bool = true


func _ready() -> void:
	capture()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	# Coming back to the window takes a click. Released, that click only takes the mouse back.
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and captured:
		release()


func _unhandled_input(event: InputEvent) -> void:
	if captured:
		if event.is_action_pressed(&"release_mouse"):
			release()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click_recaptures and click.pressed and click.button_index <= MOUSE_BUTTON_MIDDLE:
			capture()
		get_viewport().set_input_as_handled()


func capture() -> void:
	_set_captured(true)


func release() -> void:
	_set_captured(false)


func _set_captured(value: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE
	if captured != value:
		captured = value
		captured_changed.emit(value)
