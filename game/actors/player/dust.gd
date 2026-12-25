class_name Dust
extends MultiMeshInstance3D
## Draws the dust (DustCloud): one small ball mesh, repeated. It does nothing while there is none.

var cloud: DustCloud = DustCloud.new(FeelTuning.load_shared())


func _ready() -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 6
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ball
	multimesh.instance_count = DustCloud.ROOM
	_draw_cloud()


func _process(delta: float) -> void:
	if cloud.showing > 0:
		cloud.advance(delta)
		_draw_cloud()


## Takes all dust away at once.
func clear() -> void:
	cloud.clear()
	_draw_cloud()


func _draw_cloud() -> void:
	visible = cloud.showing > 0
	if visible:
		for i: int in DustCloud.ROOM:
			multimesh.set_instance_transform(i, cloud.blob(i))
