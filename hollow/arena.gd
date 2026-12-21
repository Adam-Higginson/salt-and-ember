extends DuelArena
## A separate practice ground. F6 runs the encounter without loading a voyage.

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	super()
	_random.seed = 353
	var stone: ShaderMaterial = ShaderMaterial.new()
	stone.shader = preload("res://hollow/wet_stone.gdshader")
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.029
	var paving: Image = noise.get_seamless_image(512, 512)
	paving.generate_mipmaps()
	stone.set_shader_parameter("stone", ImageTexture.create_from_image(paving))
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color("382f3c")
	var flame: StandardMaterial3D = StandardMaterial3D.new()
	flame.emission_enabled = true
	flame.emission = Color("ffaa45")
	flame.emission_energy_multiplier = 4.0
	for row: int in range(-17, 24):
		for col: int in range(-6, 7):
			var x: float = (col + 0.5 * (row % 2)) * 0.93
			var p: Vector3 = Vector3(x, -0.068, row * 0.64)
			var slab: MeshInstance3D = _block(p, Vector3(0.91, 0.14, 0.62), stone)
			slab.rotation.y = _random.randf_range(-0.025, 0.025)
			slab.rotation.x = _random.randf_range(-0.009, 0.009)
	for side: float in [-1.0, 1.0]:
		# Stop at the ends of the causeway, before the paving runs out.
		var end: Vector3 = Vector3(0, 0.7, -10.4 if side < 0 else 14.6)
		_block(end, Vector3(11.0, 0.17, 0.19), wood)
		_barrier(end, Vector3(11.2, 1.5, 0.2))
		_barrier(Vector3(side * 5.5, 0.65, 2.1), Vector3(0.22, 1.3, 25.4))
		for i: int in range(-5, 7):
			var base: Vector3 = Vector3(side * 5.5, 0, i * 2.4)
			_block(base + Vector3.UP * 0.69, Vector3(0.19, 1.4, 0.19), wood)
			for h: float in [0.44, 0.98]:
				_block(base + Vector3(0, h, 1.2), Vector3(0.11, 0.13, 2.4), wood)
			if i % 3 == 0:
				_block(base + Vector3.UP * 1.53, Vector3(0.18, 0.31, 0.18), flame)
				_block(base + Vector3.UP * 1.71, Vector3(0.3, 0.07, 0.3), wood)
				var lamp: OmniLight3D = OmniLight3D.new()
				add_child(lamp)
				lamp.position = base + Vector3.UP * 1.58
				lamp.light_color = Color("ff963e")
				lamp.light_energy = 5.0
				lamp.omni_range = 6.5


func _barrier(at: Vector3, size: Vector3) -> void:
	var rail: StaticBody3D = StaticBody3D.new()
	add_child(rail)
	rail.position = at
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	collision.shape = box
	rail.add_child(collision)


func _block(at: Vector3, size: Vector3, surface: Material) -> MeshInstance3D:
	var block: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = surface
	block.mesh = box
	block.position = at
	add_child(block)
	return block
