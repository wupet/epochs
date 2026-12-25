class_name CharacterModel
extends Node3D
## What the player looks like: facing, lean, legs and animation. It only draws what the player's
## body does; nothing here changes the movement.

## Foot 0 or 1 has just come down on the ground in front of the body, as a step does.
signal foot_landed(foot: int)

@onready var _tree: AnimationTree = $AnimationTree
@onready var _skeleton: Skeleton3D = $Body/Armature/Skeleton3D

var _tuning: FeelTuning = FeelTuning.load_shared()
var _leg_twist: LegTwist = null
var _feet: FootPlant = null
var _air: AirPose = AirPose.new(_tuning)
var _planted: Array[bool] = [true, true]  # which feet were on the ground in the last frame
var _meshes: Array[MeshInstance3D] = []
var _move_weight: float = 0.0
var _run_weight: float = 0.0
var _wanted_move: float = 0.0  # what the last tick asked for
var _wanted_run: float = 0.0
var _speed: float = 0.0
var _vertical_speed: float = 0.0
var _flying: bool = false  # in the air, and not in a sidestep that has run off an edge
var _stepping: bool = false
var _was_stepping: bool = false
var _step_legs: Vector2 = Vector2(0.0, 1.0)  # Locomotion.step_legs, fixed when the step starts


func _ready() -> void:
	_leg_twist = LegTwist.new()
	_leg_twist.name = "LegTwist"
	_skeleton.add_child(_leg_twist)
	_feet = FootPlant.new()
	_feet.name = "FootPlant"
	_feet.body = self
	_skeleton.add_child(_feet)  # after the twist, so it has the last word on the feet
	_feet.modification_processed.connect(_watch_feet)
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		_meshes.append(node as MeshInstance3D)


## Follows the player for one physics tick. `ground_speed` is the speed it really moved at, and
## `grounded` whether it stands on something. It is drawn `height` metres above the body.
## `vertical_speed` is positive while it rises.
func update_motion(ground_speed: float, facing_yaw: float, sidestep: Sidestep, grounded: bool, height: float = 0.0,
		vertical_speed: float = 0.0) -> void:
	position.y = height
	var lean: Vector3 = sidestep.lean_vector()
	basis = Locomotion.lean_basis(lean, _tuning.sidestep_lean_deg) * Basis(Vector3.UP, facing_yaw)

	var stepping: bool = sidestep.is_stepping()
	if stepping and not _was_stepping:
		_step_legs = Locomotion.step_legs(sidestep.step_direction, facing_yaw)
	_was_stepping = stepping
	_leg_twist.angle = Locomotion.leg_turn(_step_legs, sidestep.step_direction, facing_yaw,
			_tuning.sidestep_leg_turn * minf(lean.length(), 1.0))

	var blend: float = _tuning.walk_run_blend_speed
	_speed = ground_speed
	_stepping = stepping
	_vertical_speed = vertical_speed
	_flying = not grounded and not stepping
	# The stride goes on under the air pose at the speed over the ground, so a landing comes straight
	# back to the right one: a run or standing still.
	_wanted_move = 1.0 if stepping else Locomotion.move_weight(ground_speed, blend)
	_wanted_run = 1.0 if stepping else Locomotion.run_weight(ground_speed, blend)
	# A start begins with the feet as the idle has them. So does a landing: the air pose ends that way.
	var landing: bool = grounded and not _feet.grounded and _air.weight > 0.5
	if _wanted_move > 0.0 and not stepping and (_move_weight == 0.0 or landing):
		_tree.set(&"parameters/phase/seek_request", Locomotion.START_PHASE)

	_feet.grounded = grounded
	_feet.velocity = ground_speed * (sidestep.step_direction if stepping else Vector3.FORWARD.rotated(Vector3.UP, facing_yaw))
	_feet.still = ground_speed < MovementRules.EPSILON and not stepping


func _process(delta: float) -> void:
	ease_pose(delta)


## Moves the pose toward what the last tick asked for. It runs every drawn frame, so the legs don't
## go in jerks of a tick each when the frame rate is higher.
func ease_pose(delta: float) -> void:
	var change: float = delta / maxf(_tuning.anim_blend_time, 0.001)
	var move: float = move_toward(_move_weight, _wanted_move, change)
	var run: float = move_toward(_run_weight, _wanted_run, change)
	# The playback follows the pose as it is now, not as it will be when the blend is done.
	var cycles: float = Locomotion.cycles_per_second(_speed, _tuning.walk_run_blend_speed, run)
	if _stepping:
		cycles = Locomotion.run_cycles_per_second(_speed) * _step_legs.y
	elif _feet.grounded:
		cycles *= Locomotion.air_rate(cycle_phase(), run, _tuning.run_air_speedup)
	else:
		cycles = 0.0
	_air.advance(delta, _flying, _vertical_speed)
	_apply_pose(move, run, cycles)
	_feet.moving = move


## Where the walk and run are in their cycle, 0 to 1.
func cycle_phase() -> float:
	return fposmod(_tree.get(&"parameters/run/current_position") as float, 1.0)


## Stands still, upright, facing `facing_yaw`, with no blending from the pose before.
func reset_pose(facing_yaw: float) -> void:
	basis = Basis(Vector3.UP, facing_yaw)
	position.y = 0.0
	_leg_twist.angle = 0.0
	_was_stepping = false
	_stepping = false
	_speed = 0.0
	_wanted_move = 0.0
	_wanted_run = 0.0
	_vertical_speed = 0.0
	_flying = false
	_air.reset()
	_feet.reset()
	_apply_pose(0.0, 0.0, 0.0)


## Fades the character out: 0 is solid, 1 is hidden. It keeps its shadow either way.
## It fades by leaving out more and more pixels. Ordinary see-through blending would show the
## eyes and face through the back of the head. The fade is a per-mesh value that the body's shader and
## its outline both read (look/dither_fade.gdshaderinc), so characters can share their materials.
func set_fade(amount: float) -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(&"fade", clampf(amount, 0.0, 1.0))
		mesh.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if amount >= 1.0
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


## Says which feet have come down in this frame, once the feet are where they are drawn. A foot that
## is left far behind in a slow run is picked up and touches down again for a moment before it leaves.
## That is no step, and nobody would hear it.
func _watch_feet() -> void:
	for foot: int in _planted.size():
		var planted: bool = _feet.is_planted(foot)
		if planted and not _planted[foot] and _feet.is_in_front(foot):
			foot_landed.emit(foot)
		_planted[foot] = planted


func _apply_pose(move: float, run: float, cycles: float) -> void:
	_move_weight = move
	_run_weight = run
	_tree.set(&"parameters/move/blend_amount", move)
	_tree.set(&"parameters/gait/blend_amount", run)
	# Both moving clips are stretched to a 1-second cycle, so the time scale is cycles per second.
	_tree.set(&"parameters/cadence/scale", cycles)
	# The two air clips are held at one moment each, so they are put there again every frame.
	_tree.set(&"parameters/rise_at/seek_request", _air.rise_at)
	_tree.set(&"parameters/fall_at/seek_request", 0.0)
	_tree.set(&"parameters/reach/blend_amount", _air.reach)
	_tree.set(&"parameters/air/blend_amount", _air.weight)
