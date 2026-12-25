extends GutTest
## The grey-box arena: it loads, every solid has collision that matches what you see,
## the player start is somewhere sensible, and the ramp is smooth from floor to ledge.

const ARENA_PATH: String = "res://arena/arena.tscn"
const WORLD_LAYER: int = 1 << 0
const SIZE_TOLERANCE: float = 0.001
## The most a surface may jump, beyond the slope itself, between neighbouring samples.
const STEP_TOLERANCE: float = 0.02
const RAMP_ANGLE_DEGREES: float = 20.0
const LEDGE_TOP: float = 2.0

var _arena: Node3D = null


func before_each() -> void:
	var scene: PackedScene = load(ARENA_PATH) as PackedScene
	assert_not_null(scene, "arena scene loads")
	_arena = scene.instantiate() as Node3D
	add_child_autofree(_arena)
	# Static bodies only show up in physics queries once the physics server has stepped.
	await get_tree().physics_frame
	await get_tree().physics_frame


## Height of the first thing a ray finds on its way down at (x, z), or NAN if nothing.
func _ground_height(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = _arena.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(x, 10.0, z), Vector3(x, -5.0, z), WORLD_LAYER)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return NAN
	return (hit["position"] as Vector3).y


func _solids() -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	for node: Node in get_tree().get_nodes_in_group("solid"):
		if _arena.is_ancestor_of(node):
			out.append(node as StaticBody3D)
	return out


func test_scene_has_light_and_environment() -> void:
	var lights: Array[Node] = _arena.find_children("*", "DirectionalLight3D", true, false)
	assert_eq(lights.size(), 1, "exactly one directional light")
	if lights.size() == 1:
		assert_true((lights[0] as DirectionalLight3D).shadow_enabled, "the sun casts shadows")
	var environments: Array[Node] = _arena.find_children("*", "WorldEnvironment", true, false)
	assert_eq(environments.size(), 1, "one WorldEnvironment")
	if environments.size() == 1:
		assert_not_null((environments[0] as WorldEnvironment).environment, "it has an Environment")


func test_the_expected_pieces_are_there() -> void:
	var solids: Array[StaticBody3D] = _solids()
	var names: Array[String] = []
	for body: StaticBody3D in solids:
		names.append(String(body.name))
	for expected: String in ["Floor", "WallNorth", "WallSouth", "WallEast", "WallWest",
			"InnerWall", "Ramp", "Ledge", "StepLow", "StepMiddle", "PlatformNear", "PlatformFar", "LowWall"]:
		assert_true(names.has(expected), "solid exists: %s" % expected)
	var pillars: int = 0
	for solid_name: String in names:
		if solid_name.begins_with("Pillar"):
			pillars += 1
	assert_between(pillars, 4, 6, "four to six pillars")


func test_every_solid_has_a_collision_box_matching_its_mesh() -> void:
	var solids: Array[StaticBody3D] = _solids()
	assert_gt(solids.size(), 0, "there are solids")
	for body: StaticBody3D in solids:
		if body is Rock:
			continue
		var label: String = String(body.name)
		assert_eq(body.collision_layer, WORLD_LAYER, "%s is on the world layer" % label)
		var meshes: Array[Node] = body.find_children("*", "MeshInstance3D", false, false)
		var shapes: Array[Node] = body.find_children("*", "CollisionShape3D", false, false)
		assert_eq(meshes.size(), 1, "%s has one mesh" % label)
		assert_eq(shapes.size(), 1, "%s has one collision shape" % label)
		if meshes.size() != 1 or shapes.size() != 1:
			continue
		var mesh_node: MeshInstance3D = meshes[0] as MeshInstance3D
		var shape_node: CollisionShape3D = shapes[0] as CollisionShape3D
		var box_mesh: BoxMesh = mesh_node.mesh as BoxMesh
		var box_shape: BoxShape3D = shape_node.shape as BoxShape3D
		assert_not_null(box_mesh, "%s mesh is a box" % label)
		assert_not_null(box_shape, "%s shape is a box" % label)
		if box_mesh == null or box_shape == null:
			continue
		assert_almost_eq(box_mesh.size, box_shape.size, Vector3.ONE * SIZE_TOLERANCE,
				"%s: collision box size matches the mesh" % label)
		assert_true(mesh_node.transform.is_equal_approx(shape_node.transform),
				"%s: collision box sits where the mesh does" % label)
		assert_not_null(box_mesh.material, "%s mesh has a shared material" % label)


func test_the_rocks_are_drawn_as_they_collide_and_some_need_a_jump() -> void:
	var low: int = 0
	var high: int = 0
	for body: StaticBody3D in _solids():
		if not body is Rock:
			continue
		assert_eq(body.collision_layer, WORLD_LAYER, "%s is on the world layer" % body.name)
		var points: PackedVector3Array = ((body.get_node("Shape") as CollisionShape3D).shape as ConvexPolygonShape3D).points
		var drawn: AABB = (body.get_node("Mesh") as MeshInstance3D).mesh.get_aabb()
		var solid: AABB = AABB(points[0], Vector3.ZERO)
		for point: Vector3 in points:
			solid = solid.expand(point)
		assert_true(drawn.is_equal_approx(solid), "%s: mesh and collision cover the same space" % body.name)
		assert_almost_eq(body.position.y + solid.position.y, 0.0, SIZE_TOLERANCE, "%s stands on the floor" % body.name)
		low += int(solid.size.y < 0.4)
		high += int(solid.size.y > 0.45 and solid.size.y < 1.0)
	assert_eq(low, 3, "rocks to run over")
	assert_eq(high, 2, "rocks to jump over")


func test_a_rocks_mesh_is_closed_and_faces_outwards() -> void:
	var corners: PackedVector3Array = PackedVector3Array([Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1),
			Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(0, -1, 0)])
	var arrays: Array = Rock.hull_mesh(corners).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	assert_eq(vertices.size(), 24, "an octahedron has eight triangles")
	for i: int in range(0, vertices.size(), 3):
		var middle: Vector3 = (vertices[i] + vertices[i + 1] + vertices[i + 2]) / 3.0
		assert_gt(normals[i].dot(middle), 0.0, "the normal points out")
		assert_gt(Plane(vertices[i], vertices[i + 1], vertices[i + 2]).normal.dot(middle), 0.0, "and so does the front")


func test_the_steps_rise_by_what_can_be_stepped_up() -> void:
	var heights: Array[float] = [0.0]
	for x: float in [7.4, 8.2, 10.1]:
		heights.append(_ground_height(x, 0.0))
	for i: int in range(3):
		assert_between(heights[i + 1] - heights[i], 0.19, 0.401, "rise %d" % (i + 1))
	assert_almost_eq(_ground_height(15.8, 0.0), heights[3], SIZE_TOLERANCE, "the far platform is as high")
	for x: float in [11.65, 14.25]:
		assert_almost_eq(_ground_height(x, 0.0), 0.0, SIZE_TOLERANCE, "with a gap of 2.7 m between, at %s" % x)
	for x: float in [11.55, 14.35]:
		assert_almost_eq(_ground_height(x, 0.0), heights[3], SIZE_TOLERANCE, "and no wider, at %s" % x)
	assert_almost_eq(_ground_height(-15.0, -9.0), 1.0, SIZE_TOLERANCE, "the low wall")


func test_player_start_is_inside_the_walls_on_the_floor_and_faces_the_middle() -> void:
	var start: Marker3D = _arena.get_node_or_null("PlayerStart") as Marker3D
	assert_not_null(start, "PlayerStart exists")
	if start == null:
		return
	var origin: Vector3 = start.global_position
	assert_gt(origin.z, 5.0, "in the south half (+Z)")
	assert_lt(origin.z, 19.0, "not touching the south wall")
	assert_almost_eq(_ground_height(origin.x, origin.z), origin.y, STEP_TOLERANCE,
			"the floor is right under the marker")

	# Boxed in: a horizontal ray in each compass direction hits a wall before 40 m.
	var space: PhysicsDirectSpaceState3D = _arena.get_world_3d().direct_space_state
	var chest: Vector3 = origin + Vector3.UP
	for direction: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				chest, chest + direction * 40.0, WORLD_LAYER)
		assert_false(space.intersect_ray(query).is_empty(), "a wall in direction %s" % direction)

	var facing: Vector3 = -start.global_transform.basis.z
	var to_middle: Vector3 = (Vector3(0.0, origin.y, 0.0) - origin).normalized()
	assert_gt(facing.dot(to_middle), 0.99, "faces the middle of the arena (-Z)")


func test_ramp_runs_smoothly_from_the_floor_to_the_ledge() -> void:
	var ramp: Node3D = _arena.get_node("Ramp") as Node3D
	var ledge: Node3D = _arena.get_node("Ledge") as Node3D
	var z: float = ramp.global_position.z
	assert_almost_eq(_ground_height(ledge.global_position.x, ledge.global_position.z),
			LEDGE_TOP, STEP_TOLERANCE, "ledge top is at 2 m")
	assert_almost_eq(_ground_height(0.0, z), 0.0, STEP_TOLERANCE, "floor is at 0")

	# Walk a ray along the ramp's centre line, from the floor to the middle of the ledge.
	var dx: float = 0.05
	var max_rise: float = tan(deg_to_rad(RAMP_ANGLE_DEGREES)) * dx + STEP_TOLERANCE
	var x: float = 0.0
	var previous: float = _ground_height(x, z)
	var climbed_at: Array[float] = []   # the x where we first pass 0.5 m and 1.5 m
	while x < ledge.global_position.x:
		x += dx
		var height: float = _ground_height(x, z)
		assert_false(is_nan(height), "something to stand on at x=%.2f" % x)
		assert_lt(absf(height - previous), max_rise,
				"no step at x=%.2f (from %.3f to %.3f)" % [x, previous, height])
		if climbed_at.size() == 0 and height >= 0.5:
			climbed_at.append(x)
		elif climbed_at.size() == 1 and height >= 1.5:
			climbed_at.append(x)
		previous = height
	assert_almost_eq(previous, LEDGE_TOP, STEP_TOLERANCE, "arrives at the ledge top")
	assert_eq(climbed_at.size(), 2, "the ramp passes 0.5 m and 1.5 m")
	if climbed_at.size() == 2:
		var angle: float = rad_to_deg(atan2(1.0, climbed_at[1] - climbed_at[0]))
		assert_almost_eq(angle, RAMP_ANGLE_DEGREES, 0.5, "about 20 degrees")


func test_ledge_can_be_walked_off_on_its_open_sides() -> void:
	var ledge: Node3D = _arena.get_node("Ledge") as Node3D
	var shape: BoxShape3D = (ledge.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape as BoxShape3D
	var half: Vector3 = shape.size / 2.0
	var centre: Vector3 = ledge.global_position
	for side: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0)]:
		var x: float = centre.x + side.x * (half.x + 0.5)
		var z: float = centre.z + side.y * (half.z + 0.5)
		assert_almost_eq(_ground_height(x, z), 0.0, STEP_TOLERANCE,
				"open floor half a metre beyond the ledge towards %s" % side)


func test_there_are_tight_spots_for_the_camera() -> void:
	var pillars: Array[Node3D] = []
	for body: StaticBody3D in _solids():
		if String(body.name).begins_with("Pillar"):
			pillars.append(body)
	var closest_pair: float = INF
	for i: int in pillars.size():
		for j: int in range(i + 1, pillars.size()):
			closest_pair = minf(closest_pair, pillars[i].global_position.distance_to(pillars[j].global_position))
	assert_lt(closest_pair, 3.0, "two pillars stand close together")
	var closest_wall: float = INF
	for pillar: Node3D in pillars:
		closest_wall = minf(closest_wall, 20.0 - maxf(absf(pillar.global_position.x), absf(pillar.global_position.z)))
	assert_lt(closest_wall, 1.5, "one pillar stands near a wall")
