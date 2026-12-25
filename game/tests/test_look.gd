extends SceneTest
## The toon look is on everything it should be, and the fade reaches all of it. Shaders are not
## compiled headless, so whether they compile, and how they look, needs a windowed run.

const LIGHT_INCLUDE: String = "#include \"res://look/toon_light.gdshaderinc\""
const FADE_INCLUDE: String = "#include \"res://look/dither_fade.gdshaderinc\""
const OUTLINE_SHADER: String = "res://look/outline.gdshader"


func _character_meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node: Node in player.find_children("*", "MeshInstance3D", true, false):
		out.append(node as MeshInstance3D)
	return out


func _shader_code(material: Material) -> String:
	var shader_material: ShaderMaterial = material as ShaderMaterial
	if shader_material == null or shader_material.shader == null:
		return ""
	return shader_material.shader.code


func _outline_of(material: Material) -> ShaderMaterial:
	var pass_material: ShaderMaterial = (material.next_pass if material != null else null) as ShaderMaterial
	if pass_material == null or pass_material.shader == null:
		return null
	return pass_material if pass_material.shader.resource_path == OUTLINE_SHADER else null


func test_every_solid_is_toon_shaded_and_all_but_the_floor_are_outlined() -> void:
	var solids: Array[Node] = get_tree().get_nodes_in_group("solid")
	assert_gt(solids.size(), 0, "found the solids")
	for solid: Node in solids:
		var material: Material = (solid.get_node("Mesh") as MeshInstance3D).get_active_material(0)
		assert_string_contains(_shader_code(material), LIGHT_INCLUDE)
		var outline: ShaderMaterial = _outline_of(material)
		if solid.name == &"Floor":
			assert_null(outline, "the floor has no outline")
			continue
		assert_not_null(outline, "%s is outlined" % solid.name)
		if outline != null:
			assert_eq(outline.get_shader_parameter("box"), true,
					"%s uses the outline that closes at a box's corners" % solid.name)


func test_every_character_surface_is_toon_shaded_with_its_texture() -> void:
	var meshes: Array[MeshInstance3D] = _character_meshes()
	assert_eq(meshes.size(), 3, "body, eyes and brows")
	for mesh: MeshInstance3D in meshes:
		for surface: int in range(mesh.get_surface_override_material_count()):
			var material: Material = mesh.get_active_material(surface)
			assert_string_contains(_shader_code(material), LIGHT_INCLUDE)
			assert_not_null((material as ShaderMaterial).get_shader_parameter("albedo_texture"),
					"%s keeps its texture" % mesh.name)


func test_the_body_is_outlined_along_its_normals() -> void:
	var body: MeshInstance3D = player.get_node("Model/Body/Armature/Skeleton3D/SuperHero_Male") as MeshInstance3D
	var outline: ShaderMaterial = _outline_of(body.get_active_material(0))
	assert_not_null(outline, "the body is outlined")
	if outline != null:
		assert_ne(outline.get_shader_parameter("box"), true, "not the box outline")


## The fade is set per mesh, and every pass whose shader has the fade include reads it.
func test_the_fade_reaches_every_surface_and_outline() -> void:
	rig.set_process(false)  # it sets the fade every frame
	for amount: float in [0.4, 1.0, 0.0]:
		player.set_fade(amount)
		for mesh: MeshInstance3D in _character_meshes():
			assert_almost_eq(float(mesh.get_instance_shader_parameter(&"fade")), amount, 0.0001,
					"%s fades to %s" % [mesh.name, amount])
	for mesh: MeshInstance3D in _character_meshes():
		for surface: int in range(mesh.get_surface_override_material_count()):
			var material: Material = mesh.get_active_material(surface)
			while material != null:
				assert_string_contains(_shader_code(material), FADE_INCLUDE)
				assert_string_contains(_shader_code(material), "apply_fade(")
				material = material.next_pass
