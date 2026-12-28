@tool
extends Node3D
## The paving of the quay in front of the Needle & Net: the same worn setts as the bakehouse's
## quay, so that the two read as one. A level deck underneath carries everybody's feet.

const ROCK: Material = preload("res://assets/placeholder/materials/path_stone.tres")
const SETT: Dictionary = {"wobble": 0.115, "square": 4.4, "bevel_down": 0.18,
		"bevel_in": 0.06, "dome": 0.02, "flare": 0.03, "chips": 0.46}
const SHAPES: int = 4

## The quay it paves, whose polygon runs X and -Z.
@export var deck: CSGPolygon3D


func _ready() -> void:
	var outline: PackedVector2Array = deck.polygon
	_bed(outline)
	var bounds: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		bounds = bounds.expand(point)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1154
	var flags: Array[Transform3D] = []
	var tints: Array[Color] = []
	var z: float = -bounds.end.y
	while z < -bounds.position.y:
		var depth: float = rng.randf_range(0.245, 0.445)
		var x: float = bounds.position.x - rng.randf_range(0.0, 0.42)
		while x < bounds.end.x:
			var width: float = rng.randf_range(0.285, 0.61)
			var at: Vector3 = Vector3(x + width * 0.5, rng.randf_range(-0.004, 0.006),
					z + depth * 0.5)
			x += width
			if not Geometry2D.is_point_in_polygon(Vector2(at.x, -at.z), outline):
				continue
			var turn: Basis = Basis(Vector3.UP, rng.randf_range(-0.06, 0.06))
			flags.append(Transform3D(turn * Basis.from_scale(Vector3(width, 0.075, depth)), at))
			var value: float = rng.randf_range(0.81, 1.1)
			var rust: float = rng.randf_range(-0.08, 0.13)
			tints.append(Color(value + rust, value, value - rust))
		z += depth
	var material: ShaderMaterial = ROCK.duplicate() as ShaderMaterial
	material.set_shader_parameter("quay_paving", true)
	material.set_shader_parameter("normal_strength", 1.15)
	material.set_shader_parameter("tile", 0.84)
	material.set_shader_parameter("top_color", Color("9e968e"))
	material.set_shader_parameter("moss_amount", 0.85)
	for shape: int in SHAPES:
		_lay(shape, flags, tints, material)


# The earth the setts are bedded in, or the sea shows between them. It runs on a little under
# the sea wall and the first of the bakehouse's stones.
func _bed(outline: PackedVector2Array) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for wider: PackedVector2Array in Geometry2D.offset_polygon(outline, 0.2):
		var corners: PackedInt32Array = Geometry2D.triangulate_polygon(wider)
		corners.reverse()
		for corner: int in corners:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(wider[corner].x, -0.012, -wider[corner].y))
	var earth: StandardMaterial3D = StandardMaterial3D.new()
	earth.albedo_color = Color("4d4437")
	earth.roughness = 1.0
	var bed: MeshInstance3D = MeshInstance3D.new()
	bed.mesh = tool.commit()
	bed.material_override = earth
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)


func _lay(shape: int, flags: Array[Transform3D], tints: Array[Color],
		material: ShaderMaterial) -> void:
	var stones: MultiMesh = MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.use_custom_data = true
	stones.mesh = StoneMesh.build(448 + shape, SETT)
	var indices: Array[int] = []
	indices.assign(range(shape, flags.size(), SHAPES))
	stones.instance_count = indices.size()
	for i: int in indices.size():
		stones.set_instance_transform(i, flags[indices[i]])
		stones.set_instance_custom_data(i, tints[indices[i]])
	var batch: MultiMeshInstance3D = MultiMeshInstance3D.new()
	batch.multimesh = stones
	batch.material_override = material
	add_child(batch)
