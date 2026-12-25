@tool
class_name Rock
extends StaticBody3D
## A rock: an irregular convex lump. Its collision shape's points are the only description of it,
## and the mesh is made from them, so what you see is what you bump into.
##
## The mesh has flat faces. Its corners are around the node's own origin, as the box outline needs.

@export var material: Material

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	_mesh.mesh = hull_mesh((_shape.shape as ConvexPolygonShape3D).points)
	_mesh.material_override = material


## A flat-shaded mesh of the convex hull of `points`: a face for every three points that have all
## the others on one side.
static func hull_mesh(points: PackedVector3Array) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(points.size()):
		for j: int in range(i + 1, points.size()):
			for k: int in range(j + 1, points.size()):
				var face: Plane = Plane(points[i], points[j], points[k])
				var above: int = 0
				var below: int = 0
				for point: Vector3 in points:
					var side: float = face.distance_to(point)
					above += int(side > 0.0001)
					below += int(side < -0.0001)
				if above > 0 and below > 0:
					continue
				var corners: Array[Vector3] = [points[i], points[j], points[k]]
				if above > 0:  # Godot's front faces go clockwise, like Plane's
					corners.reverse()
				for corner: Vector3 in corners:
					surface.set_normal(-face.normal if above > 0 else face.normal)
					surface.set_uv(Vector2.ZERO)
					surface.add_vertex(corner)
	return surface.commit()
