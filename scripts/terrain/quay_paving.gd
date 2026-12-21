@tool
extends Node3D
## A level collision deck carries the player and hoop. Only the visible stone
## rises out of the grass and soil, so the wheels and feet never catch.

const ROCK: Material = preload("res://assets/placeholder/materials/path_stone.tres")
const FERN: PackedScene = preload("res://scenes/prototype/islands/props/fern.tscn")
const BUSH: PackedScene = preload("res://scenes/prototype/islands/props/bush.tscn")
const SETT: Dictionary = {"wobble": 0.115, "square": 4.4, "bevel_down": 0.18,
		"bevel_in": 0.06, "dome": 0.02, "flare": 0.03, "chips": 0.46}

@onready var _lamps: Array[Node3D] = [$"../Lamp1", $"../Lamp2", $"../Lamp3"]
@onready var _walls: Array[Node3D] = [$"../Wall1", $"../Wall2", $"../Wall3", $"../Wall4",
		$"../Wall5", $"../Wall6", $"../Wall7"]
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
		var depth: float = rng.randf_range(0.245, 0.445)
		var x: float = bounds.position.x - rng.randf_range(0.0, 0.42)
		while x < bounds.end.x:
			var width: float = rng.randf_range(0.285, 0.61)
			var at: Vector3 = Vector3(x + width * 0.5, 0, z + depth * 0.5)
			x += width
			if not Geometry2D.is_point_in_polygon(Vector2(at.x, -at.z), outline):
				continue
			# A worn band follows the bend from the jetty to the nets.
			var centre: float = 9.2 + 0.039 * pow(at.x - 23.0, 2)
			var edge: float = smoothstep(0.7, 2.65, absf(at.z - centre))
			var shelter: float = 0.0
			for lamp: Node3D in _lamps:
				var distance: float = at.distance_to(lamp.position)
				shelter = maxf(shelter, 1.0 - smoothstep(0.38, 1.03, distance))
			var gap: float = rng.randf_range(0.002, 0.024) * edge
			at.y = rng.randf_range(-0.004, 0.004) + 0.014 * edge
			var fill: float = 0.012 * (1.0 - edge) - gap
			var size: Vector3 = Vector3(width + fill, 0.075, depth + fill)
			var turn: Basis = Basis(Vector3.UP, rng.randf_range(-0.075, 0.075))
			var value: float = rng.randf_range(0.81, 1.12) * (1.0 - edge * 0.13)
			var rust: float = rng.randf_range(-0.1, 0.13)
			var tint: Color = Color(value + rust, value, value - rust)
			tint = tint.lerp(Color(0.39, 0.61, 0.22), shelter * rng.randf())
			# Short stones fill the occasional break in a run of larger flags.
			if width > 0.43 and rng.randf() < 0.22:
				var half: Vector3 = Vector3(size.x * 0.5, size.y, size.z)
				for side: int in [-1, 1]:
					var offset: Vector3 = turn.x * side * half.x * 0.5
					flags.append(Transform3D(turn * Basis.from_scale(half), at + offset))
					tints.append(tint * rng.randf_range(0.89, 1.09))
			else:
				flags.append(Transform3D(turn * Basis.from_scale(size), at))
				tints.append(tint)
			if rng.randf() < edge * 0.085:
				_tuft(blades, rng, Vector3(x, -0.018, z + depth), 0.34)
		z += depth
	for lamp: Node3D in _lamps:
		_plant(lamp.position, blades, rng)
	# Leave breaks in the verge where feet wear the stones clean.
	_verge(_walls[0], 1.12, 0.85, blades, rng)
	_verge(_walls[0], -1.75, 1.12, blades, rng)
	_verge(_walls[1], -1.13, 0.94, blades, rng)
	_verge(_walls[2], 0.47, 1.36, blades, rng)
	_verge(_walls[3], -0.84, 0.92, blades, rng)
	_verge(_walls[4], 0.35, 1.45, blades, rng)
	_verge(_walls[5], -0.12, 0.68, blades, rng)
	_verge(_walls[6], -0.76, 1.1, blades, rng)
	var material: ShaderMaterial = ROCK.duplicate() as ShaderMaterial
	material.set_shader_parameter("quay_paving", true)
	material.set_shader_parameter("normal_strength", 1.15)
	material.set_shader_parameter("tile", 0.84)
	material.set_shader_parameter("top_color", Color("9e968e"))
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


func _verge(wall: Node3D, centre: float, spread: float, blades: SurfaceTool,
		rng: RandomNumberGenerator) -> void:
	var along: Vector3 = wall.basis.x
	var inward: Vector3 = wall.basis.z
	var base: Vector3 = wall.position.slide(Vector3.UP) + along * centre + inward * 0.41
	for i: int in 64:
		var t: float = rng.randf_range(-1.0, 1.0)
		var root: Vector3 = base + along * t * spread
		root += inward * rng.randf_range(-0.14, 0.21 - 0.16 * absf(t))
		_tuft(blades, rng, root, (1.0 - absf(t)) * rng.randf_range(0.5, 1.8))
	for i: int in 3:
		if rng.randf() < 0.4:
			continue
		var t: float = rng.randf_range(-0.22, 0.22) + (i - 1) * 0.53
		var bloom: FlowerCluster = FlowerCluster.new()
		bloom.follow_ground = false
		bloom.position = base + along * t * spread + inward * 0.13
		bloom.kind = FlowerCluster.Kind.DAISY if rng.randf() < 0.28 else FlowerCluster.Kind.HEATHER
		bloom.height = rng.randf_range(0.18, 0.33)
		bloom.count = rng.randi_range(9, 18)
		bloom.radius = rng.randf_range(0.15, 0.26)
		bloom.seed_value = rng.randi()
		add_child(bloom)
	for i: int in 3:
		if i != 1 and rng.randf() < 0.32:
			continue
		var plant: PackedScene = BUSH if i == 1 and spread > 0.8 else FERN
		var foliage: Node3D = plant.instantiate() as Node3D
		foliage.position = base + along * (i - 1 + rng.randf_range(-0.5, 0.5)) * spread * 0.49
		foliage.rotation.y = rng.randf() * TAU
		foliage.scale = Vector3.ONE * rng.randf_range(0.22, 0.48)
		add_child(foliage)


func _plant(base: Vector3, blades: SurfaceTool, rng: RandomNumberGenerator) -> void:
	# The wall shelters the side facing the path. Keep clear of the lamp foot.
	for side: int in [-1, 1]:
		var spread: float = rng.randf_range(0.35, 0.52)
		var patch: Vector3 = base + Vector3(side * spread, 0.0, rng.randf_range(0.21, 0.32))
		for i: int in rng.randi_range(18, 35):
			var root: Vector3 = patch + Vector3(rng.randf_range(-0.21, 0.21), -0.018,
					rng.randf_range(-0.12, 0.13))
			_tuft(blades, rng, root, rng.randf_range(0.22, 1.0))
		if rng.randf() < 0.34:
			continue
		var bloom: FlowerCluster = FlowerCluster.new()
		bloom.follow_ground = false
		bloom.position = patch
		bloom.kind = FlowerCluster.Kind.DAISY if rng.randf() < 0.38 else FlowerCluster.Kind.HEATHER
		bloom.height = rng.randf_range(0.16, 0.24)
		bloom.count = rng.randi_range(10, 18)
		bloom.radius = rng.randf_range(0.13, 0.23)
		bloom.seed_value = rng.randi()
		add_child(bloom)


func _tuft(blades: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, edge: float) -> void:
	for i: int in 14:
		var along: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var root: Vector3 = at + along * rng.randf_range(0.0, 0.072)
		var tip: Vector3 = root + along * 0.04 + Vector3.LEFT * 0.032
		tip.y += rng.randf_range(0.045, 0.115) + 0.08 * edge
		blades.set_normal(Vector3.UP)
		blades.set_color(Color("34401a"))
		blades.add_vertex(root - along * 0.012)
		blades.add_vertex(root + along * 0.012)
		blades.set_color(Color("719123").lerp(Color("afb141"), rng.randf()))
		blades.add_vertex(tip)
