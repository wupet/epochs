class_name LegTwist
extends SkeletonModifier3D
## Turns the hips and legs under the character and untwists the spine by the same amount, so the
## legs can run sideways while the chest and head keep facing the way they were. It runs after the
## animation each frame.

## How far the legs are turned, in radians. Positive is to the character's left.
var angle: float = 0.0

const SPINE: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]

var _hips: int = -1
var _spine: Array[int] = []


func _ready() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	_hips = skeleton.find_bone(&"pelvis")
	for bone: StringName in SPINE:
		_spine.append(skeleton.find_bone(bone))


func _process_modification_with_delta(_delta: float) -> void:
	if absf(angle) < 0.001:
		return
	var skeleton: Skeleton3D = get_skeleton()
	_turn(skeleton, _hips, angle)
	for bone: int in _spine:
		_turn(skeleton, bone, -angle / _spine.size())


## Turns a bone, and everything below it, about the skeleton's up axis.
func _turn(skeleton: Skeleton3D, bone: int, by: float) -> void:
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.UP, by) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
