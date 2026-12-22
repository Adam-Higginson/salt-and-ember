extends Node3D
## Open the blue enamel pot at its rolled edge, keeping the handles and
## original paint below the lid. The imported mesh is shared with other scenes.

## Scratched, rubbed enamel, evened out to mid grey to go over any colour.
const ENAMEL: Texture2D = preload("res://assets/placeholder/night/paint/enamel.webp")
const LIQUID_SHADER: Shader = preload("res://shaders/liquid_surface.gdshader")


func _ready() -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.visible and part.mesh is ArrayMesh:
			_open(part)
	var rim: TorusMesh = TorusMesh.new()
	rim.inner_radius = 0.118
	rim.outer_radius = 0.135
	_add(rim, 0.155, Color("254982"))
	var lining: CylinderMesh = CylinderMesh.new()
	lining.top_radius = 0.128
	# All the way down, for when it is tipped and the drink runs off the bottom.
	lining.bottom_radius = 0.118
	lining.height = 0.14
	lining.cap_top = false
	lining.flip_faces = true
	_add(lining, 0.085, Color("152747"))
	var stock: CylinderMesh = CylinderMesh.new()
	stock.top_radius = 0.128
	stock.bottom_radius = 0.124
	stock.height = 0.012
	_add_liquid(stock, 0.126, Color("a84c17"))


func _open(part: MeshInstance3D) -> void:
	var original: ArrayMesh = part.mesh as ArrayMesh
	var opened: ArrayMesh = ArrayMesh.new()
	var local: Transform3D = global_transform.affine_inverse() * part.global_transform
	for surface: int in original.get_surface_count():
		var data: Array = original.surface_get_arrays(surface)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var keep: PackedInt32Array = []
		for i: int in range(0, ids.size(), 3):
			var a: int = ids[i]
			var b: int = ids[i + 1]
			var c: int = ids[i + 2]
			if (local * ((points[a] + points[b] + points[c]) / 3.0)).y < 0.155:
				keep.append(a)
				keep.append(b)
				keep.append(c)
		if not keep.is_empty():
			data[Mesh.ARRAY_INDEX] = keep
			opened.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
			opened.surface_set_material(opened.get_surface_count() - 1, part.get_active_material(surface))
	if opened.get_surface_count() > 0:
		part.mesh = opened


func _add(shape: PrimitiveMesh, height: float, colour: Color) -> void:
	var surface: StandardMaterial3D = StandardMaterial3D.new()
	surface.albedo_color = colour * 1.35
	surface.albedo_texture = ENAMEL
	surface.uv1_triplanar = true
	surface.uv1_scale = Vector3.ONE * 5.0
	surface.roughness = 0.45
	shape.material = surface
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = shape
	part.position.y = height
	add_child(part)


# The stock is a liquid, not a painted disc: the shader the galley's pots use
# (#207, #772), glossy with small ripples running across it.
func _add_liquid(shape: PrimitiveMesh, height: float, colour: Color) -> void:
	var surface: ShaderMaterial = ShaderMaterial.new()
	surface.shader = LIQUID_SHADER
	surface.set_shader_parameter(&"colour", colour)
	surface.set_shader_parameter(&"ripple_scale", 12.0)
	surface.set_shader_parameter(&"ripple_strength", 1.0)
	var part: MeshInstance3D = MeshInstance3D.new()
	part.name = "Stock"
	part.mesh = shape
	part.material_override = surface
	part.position.y = height
	add_child(part)
