class_name CharacterModel
extends Node3D
## What the player looks like: facing, lean, legs and animation. It only draws what the player's
## body does; nothing here changes the movement.

@onready var _tree: AnimationTree = $AnimationTree
@onready var _skeleton: Skeleton3D = $Body/Armature/Skeleton3D

var _tuning: FeelTuning = FeelTuning.load_shared()
var _leg_twist: LegTwist = null
var _meshes: Array[MeshInstance3D] = []
var _materials: Array[BaseMaterial3D] = []  # this character's own copies, so fading is its alone
var _move_weight: float = 0.0
var _run_weight: float = 0.0
var _was_stepping: bool = false
var _step_legs: Vector2 = Vector2(0.0, 1.0)  # Locomotion.step_legs, fixed when the step starts


func _ready() -> void:
	_leg_twist = LegTwist.new()
	_leg_twist.name = "LegTwist"
	_skeleton.add_child(_leg_twist)
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var material: BaseMaterial3D = mesh.get_active_material(0).duplicate() as BaseMaterial3D
		mesh.set_surface_override_material(0, material)
		_meshes.append(mesh)
		_materials.append(material)


## Follows the player for one physics tick. `ground_speed` is the speed it really moved at.
func update_motion(ground_speed: float, facing_yaw: float, sidestep: Sidestep, delta: float) -> void:
	var lean: Vector3 = sidestep.lean_vector()
	basis = Locomotion.lean_basis(lean, _tuning.sidestep_lean_deg) * Basis(Vector3.UP, facing_yaw)

	var stepping: bool = sidestep.is_stepping()
	if stepping and not _was_stepping:
		_step_legs = Locomotion.step_legs(sidestep.step_direction, facing_yaw)
	_was_stepping = stepping
	_leg_twist.angle = Locomotion.leg_turn(_step_legs, sidestep.step_direction, facing_yaw,
			_tuning.sidestep_leg_turn * minf(lean.length(), 1.0))

	var blend: float = _tuning.walk_run_blend_speed
	var move: float = 1.0 if stepping else Locomotion.move_weight(ground_speed, blend)
	var run: float = 1.0 if stepping else Locomotion.run_weight(ground_speed, blend)
	var cycles: float = Locomotion.cycles_per_second(ground_speed, blend)
	if stepping:
		cycles = Locomotion.run_cycles_per_second(ground_speed) * _step_legs.y
	var change: float = delta / maxf(_tuning.anim_blend_time, 0.001)
	_apply_pose(move_toward(_move_weight, move, change), move_toward(_run_weight, run, change), cycles)


## Stands still, upright, facing `facing_yaw`, with no blending from the pose before.
func reset_pose(facing_yaw: float) -> void:
	basis = Basis(Vector3.UP, facing_yaw)
	_leg_twist.angle = 0.0
	_was_stepping = false
	_apply_pose(0.0, 0.0, 0.0)


## Fades the character out: 0 is solid, 1 is hidden. It keeps its shadow either way.
## It fades by leaving out more and more pixels. Ordinary see-through blending would show the
## eyes and face through the back of the head.
func set_fade(amount: float) -> void:
	for material: BaseMaterial3D in _materials:
		material.transparency = (BaseMaterial3D.TRANSPARENCY_ALPHA_HASH if amount > 0.0
				else BaseMaterial3D.TRANSPARENCY_DISABLED)
		material.albedo_color.a = 1.0 - clampf(amount, 0.0, 1.0)
	for mesh: MeshInstance3D in _meshes:
		mesh.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if amount >= 1.0
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func _apply_pose(move: float, run: float, cycles: float) -> void:
	_move_weight = move
	_run_weight = run
	_tree.set(&"parameters/move/blend_amount", move)
	_tree.set(&"parameters/gait/blend_amount", run)
	# Both moving clips are stretched to a 1-second cycle, so the time scale is cycles per second.
	_tree.set(&"parameters/cadence/scale", cycles)
