@tool
extends Node3D
## A level collision deck carries the player and hoop. Only the visible stone
## rises out of the grass and soil, so the wheels and feet never catch.

const ROCK: Material = preload("res://assets/placeholder/materials/path_stone.tres")
const SETT: Dictionary = {"wobble": 0.115, "square": 4.4, "bevel_down": 0.18,
		"bevel_in": 0.06, "dome": 0.02, "flare": 0.03, "chips": 0.46}

@onready var _quay: CSGPolygon3D = $"../Quay"


func _ready() -> void:
	var outline: PackedVector2Array = _quay.polygon
	var bounds: Rect2 = Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		bounds = bounds.expand(point)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 448
	var flags: Array[Transform3D] = []
	var tints: Array[Color] = []
	var blades: SurfaceTool = SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z: float = -bounds.end.y
	while z < -bounds.position.y:
		var depth: float = rng.randf_range(0.27, 0.47)
		var x: float = bounds.position.x - rng.randf_range(0.0, 0.42)
		while x < bounds.end.x:
			var width: float = rng.randf_range(0.34, 0.7)
			var at: Vector3 = Vector3(x + width * 0.5, 0, z + depth * 0.5)
			x += width
			if not Geometry2D.is_point_in_polygon(Vector2(at.x, -at.z), outline):
				continue
			# A worn band follows the bend from the jetty to the nets.
			var centre: float = 9.2 + 0.039 * pow(at.x - 23.0, 2)
			var edge: float = smoothstep(0.7, 2.65, absf(at.z - centre))
			var gap: float = rng.randf_range(0.0, 0.045) * edge
			at.y = rng.randf_range(-0.009, 0.009) + 0.012 * edge
			var size: Vector3 = Vector3(width - gap, 0.1, depth - gap)
			var turn: Basis = Basis(Vector3.UP, rng.randf_range(-0.075, 0.075))
			flags.append(Transform3D(turn * Basis.from_scale(size), at))
			var value: float = rng.randf_range(0.7, 1.28) * (1.0 - edge * 0.25)
			var rust: float = rng.randf_range(-0.14, 0.2)
			tints.append(Color(value + rust, value, value - rust))
			if rng.randf() < 0.04 + edge * 0.58:
				_tuft(blades, rng, Vector3(x, -0.04, z + depth), edge)
		z += depth
	var material: ShaderMaterial = ROCK.duplicate() as ShaderMaterial
	material.set_shader_parameter("quay_paving", true)
	material.set_shader_parameter("normal_strength", 1.45)
	material.set_shader_parameter("tile", 0.84)
	material.set_shader_parameter("top_color", Color("b8aa94"))
	material.set_shader_parameter("moss_amount", 0.85)
	for variant_index: int in 4:
		var stones: MultiMesh = MultiMesh.new()
		stones.transform_format = MultiMesh.TRANSFORM_3D
		stones.use_custom_data = true
		stones.mesh = StoneMesh.build(448 + variant_index, SETT)
		var indices: Array[int] = []
		indices.assign(range(variant_index, flags.size(), 4))
		stones.instance_count = indices.size()
		for i: int in indices.size():
			var index: int = indices[i]
			stones.set_instance_transform(i, flags[index])
			stones.set_instance_custom_data(i, tints[index])
		var batch: MultiMeshInstance3D = MultiMeshInstance3D.new()
		batch.multimesh = stones
		batch.material_override = material
		add_child(batch)
	var grass: MeshInstance3D = MeshInstance3D.new()
	var leaf: StandardMaterial3D = StandardMaterial3D.new()
	leaf.vertex_color_use_as_albedo = true
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass.mesh = blades.commit()
	grass.material_override = leaf
	add_child(grass)


func _tuft(blades: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, edge: float) -> void:
	for i: int in 14:
		var along: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var root: Vector3 = at + along * rng.randf_range(0.0, 0.085)
		var tip: Vector3 = root + along * 0.04 + Vector3.LEFT * 0.032
		tip.y += rng.randf_range(0.06, 0.11) + 0.08 * edge
		blades.set_normal(Vector3.UP)
		blades.set_color(Color("34401a"))
		blades.add_vertex(root - along * 0.012)
		blades.add_vertex(root + along * 0.012)
		blades.set_color(Color("719123").lerp(Color("afb141"), rng.randf()))
		blades.add_vertex(tip)
