@tool
extends StaticBody3D
## A smooth collision face behind two skins of stone. The chipped end of
## each slab faces out, leaving a narrow mortar joint around it.

const ROCK: Material = preload("res://assets/placeholder/materials/path_stone.tres")
const SHAPES: int = 5
const BAND_HEIGHT: float = 0.59
const BANDS: int = 5
const PROFILE: Dictionary = {"wobble": 0.115, "square": 5.3, "bevel_down": 0.32,
		"bevel_in": 0.066, "dome": 0.03, "flare": 0.02, "chips": 0.58}

@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	var box: BoxShape3D = _shape.shape as BoxShape3D
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = name.hash()
	var blocks: Array[Transform3D] = []
	var top: float = box.size.y * 0.5
	var width: float = box.size.x
	var start: float = -width * 0.5
	while start < width * 0.5:
		var end: float = start + rng.randf_range(0.38, 0.78)
		if end > width * 0.5 - 0.32:
			end = width * 0.5
		var size: Vector3 = Vector3(end - start, rng.randf_range(0.11, 0.15), 0.51)
		var at: Vector3 = Vector3((start + end) * 0.5, top + rng.randf_range(-0.012, 0.012), 0)
		blocks.append(Transform3D(Basis.from_scale(size), at))
		start = end
	top -= 0.115
	var bottom: float = top - BAND_HEIGHT * BANDS
	_mortar(width, top + 0.025, bottom)
	# Some broad stones span two courses. In between, run separate rows
	# with independent joint positions so the vertical seams never line up.
	for band: int in BANDS:
		var height: float = BAND_HEIGHT
		var split: float = rng.randf_range(0.22, 0.35)
		start = -width * 0.5
		while start < width * 0.5:
			var stop: float = start + rng.randf_range(1.05, 2.25)
			if stop > width * 0.5 - 1.1:
				stop = width * 0.5
			_row(blocks, rng, start, stop, top, split)
			_row(blocks, rng, start, stop, top - split, height - split)
			start = stop
			if start < width * 0.5:
				stop += rng.randf_range(0.54, 0.78)
				_row(blocks, rng, start, stop, top, height)
				start = stop
		top -= height
	var worn: ShaderMaterial = ROCK.duplicate() as ShaderMaterial
	worn.set_shader_parameter("tile", 0.92)
	worn.set_shader_parameter("sea_spray", true)
	worn.set_shader_parameter("side_color", Color("9e98a2"))
	worn.set_shader_parameter("top_color", Color("bdb5a7"))
	worn.set_shader_parameter("normal_strength", 1.25)
	for shape_index: int in SHAPES:
		var stones: MultiMesh = MultiMesh.new()
		stones.transform_format = MultiMesh.TRANSFORM_3D
		stones.use_custom_data = true
		stones.mesh = StoneMesh.build(37 + shape_index, PROFILE)
		var indices: Array[int] = []
		indices.assign(range(shape_index, blocks.size(), SHAPES))
		stones.instance_count = indices.size()
		for i: int in indices.size():
			stones.set_instance_transform(i, blocks[indices[i]])
			var tone: float = rng.randf_range(0.75, 1.17)
			var warmth: float = rng.randf_range(-0.14, 0.13)
			stones.set_instance_custom_data(i, Color(tone + warmth, tone, tone - warmth))
		var face: MultiMeshInstance3D = MultiMeshInstance3D.new()
		face.multimesh = stones
		face.material_override = worn
		add_child(face)


func _row(blocks: Array[Transform3D], rng: RandomNumberGenerator, start: float,
		end: float, top: float, height: float) -> void:
	while start < end:
		var stop: float = start + rng.randf_range(0.28, 0.63)
		if height > 0.4 or stop > end - 0.26:
			stop = end
		var size: Vector3 = Vector3(stop - start + 0.005, 0.105, height + 0.003)
		var tilt: Basis = Basis(Vector3.BACK, rng.randf_range(-0.06, 0.06))
		for side: int in [-1, 1]:
			var turn: Basis = tilt * Basis(Vector3.RIGHT, side * PI * 0.5)
			var at: Vector3 = Vector3((start + stop) * 0.5, top - height * 0.5,
					side * rng.randf_range(0.214, 0.239))
			blocks.append(Transform3D(turn * Basis.from_scale(size), at))
		start = stop


func _mortar(width: float, top: float, bottom: float) -> void:
	var core: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(width, top - bottom, 0.397)
	core.mesh = mesh
	core.position.y = (top + bottom) * 0.5
	var lime: ShaderMaterial = ROCK.duplicate() as ShaderMaterial
	lime.set_shader_parameter("side_color", Color("756e6c"))
	lime.set_shader_parameter("sea_spray", true)
	lime.set_shader_parameter("tile", 0.92)
	core.material_override = lime
	add_child(core)
