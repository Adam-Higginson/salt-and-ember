@tool
extends StaticBody3D
## The quay has one smooth collision face. Irregular stones dress both sides
## above the walk and continue into the sea on the outer face.

const ROCK: Material = preload("res://assets/placeholder/materials/path_stone.tres")

@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	var box: BoxShape3D = _shape.shape as BoxShape3D
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = name.hash()
	var blocks: Array[Transform3D] = []
	var top: float = box.size.y * 0.5
	for row: int in 10:
		var coping: bool = row == 0
		var height: float = 0.12 if coping else (0.2 if row <= 3 else 0.36)
		var length: float = 0.73 if row % 2 == 0 else 0.46
		var count: int = maxi(2, roundi(box.size.x / length))
		var start: float = -box.size.x * 0.5
		for i: int in count:
			var end: float = box.size.x * (float(i + 1) / count - 0.5)
			if i < count - 1:
				end += rng.randf_range(-0.09, 0.09)
			var depth: float = rng.randf_range(0.54, 0.61) if coping else rng.randf_range(0.43, 0.53)
			var size: Vector3 = Vector3(end - start + 0.018, height + 0.015, depth)
			var at: Vector3 = Vector3((start + end) * 0.5, top + rng.randf_range(-0.01, 0.01), 0)
			var tilt: Basis = Basis(Vector3.BACK, rng.randf_range(-0.055, 0.055))
			blocks.append(Transform3D(tilt * Basis.from_scale(size), at))
			start = end
		top -= height
	var stones: MultiMesh = MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.use_custom_data = true
	var outline: Dictionary = StoneMesh.SLAB.duplicate()
	outline.merge({"chips": 0.6, "wobble": 0.13, "bevel_down": 0.18}, true)
	stones.mesh = StoneMesh.build(name.hash(), outline)
	stones.instance_count = blocks.size()
	for i: int in blocks.size():
		stones.set_instance_transform(i, blocks[i])
		var wet: float = smoothstep(-1.4, -0.4, blocks[i].origin.y)
		var tone: float = rng.randf_range(0.8, 1.13) * lerpf(0.58, 1.0, wet)
		var warmth: float = rng.randf_range(-0.17, 0.16)
		stones.set_instance_custom_data(i, Color(tone + warmth, tone, tone - warmth))
	var face: MultiMeshInstance3D = MultiMeshInstance3D.new()
	face.multimesh = stones
	var worn: ShaderMaterial = ROCK.duplicate() as ShaderMaterial
	worn.set_shader_parameter("tile", 0.74)
	worn.set_shader_parameter("sea_spray", true)
	worn.set_shader_parameter("side_color", Color("ada694"))
	worn.set_shader_parameter("normal_strength", 1.8)
	worn.set_shader_parameter("moss_amount", 0.7)
	face.material_override = worn
	add_child(face)
