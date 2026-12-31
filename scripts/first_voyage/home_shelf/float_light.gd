extends Node3D
## The green float with a candle's worth of light in it. Under the hut roof the whole ceiling
## moves like the underside of a wave. Down at the mooring the fish come to it.

const HutShelf = preload("res://scripts/first_voyage/home_shelf/hut_shelf.gd")
const ShadowArt = preload("res://scripts/first_voyage/home_shelf/shadow_art.gd")
const MODEL: PackedScene = preload("res://scenes/prototype/first_voyage/finds/glass_float.tscn")
const CORD: Material = preload("res://assets/placeholder/materials/rope.tres")
const WOOD: Material = preload("res://assets/placeholder/materials/weathered_wood.tres")
const GREEN: Color = Color("5cf0b4")
const FISH: int = 14
const POST: float = 1.7

var _hut: HutShelf
var _outdoors: bool = false
var _lamp: OmniLight3D = OmniLight3D.new()
var _waves: Array[Decal] = []
var _ball: Node3D
var _fish: Array[Node3D] = []
var _time: float = 0.0


func setup(hut: HutShelf, place: StringName) -> void:
	_hut = hut
	_outdoors = place == &"Mooring"
	_ball = Node3D.new()
	add_child(_ball)
	if _outdoors:
		_bar(self, Vector3(0, POST * 0.5 - 0.5, 0), Vector3(0.12, POST + 1.0, 0.12), WOOD)
		_bar(self, Vector3(0, POST, -0.2), Vector3(0.08, 0.08, 0.62), WOOD)
		_ball.position = Vector3(0, POST, -0.42)
		for index: int in FISH:
			_fish.append(_make_fish(index))
	_bar(_ball, Vector3(0, -0.15, 0), Vector3(0.012, 0.3, 0.012), CORD)
	var glass: Node3D = MODEL.instantiate() as Node3D
	_ball.add_child(glass)
	glass.position.y = -0.62
	_ball.add_child(_lamp)
	_lamp.position.y = -0.45
	_lamp.light_color = GREEN
	_lamp.omni_range = 6.0 if _outdoors else 4.2
	# Two nets of light sliding over each other look like water. Down for the floor and
	# everyone under it, up for the roof, and back for the wall.
	for layer: int in 2:
		var net: ImageTexture = ShadowArt.ripples(GREEN, 11 + layer * 6)
		_waves.append(_net(net, Vector3(0, -1.0, 0), Vector3.ZERO))
		if not _outdoors:
			_waves.append(_net(net, Vector3(0, 0.9, 0), Vector3(PI, 0, 0)))
			_waves.append(_net(net, Vector3(0, -0.6, -1.5), Vector3(PI / 2.0, 0, 0)))
	_glow()


## How much it's doing: a hint of green by day, the whole room by night.
func strength() -> float:
	if _hut.days.part() == _hut.Days.NIGHT:
		return 1.0
	return 0.75 if _hut.days.is_raining() else 0.35


func fish_are_in() -> bool:
	return not _fish.is_empty() and _hut.days.part() == _hut.Days.NIGHT


func _process(delta: float) -> void:
	_time += delta
	_ball.rotation = Vector3(sin(_time * 0.9) * 0.05, 0, sin(_time * 1.15) * 0.06)
	for index: int in _waves.size():
		_waves[index].rotate_object_local(Vector3.UP, delta * (0.07 if index % 2 == 0 else -0.05))
	_glow()
	var gathered: bool = fish_are_in()
	for index: int in _fish.size():
		var fish: Node3D = _fish[index]
		fish.visible = gathered
		var ring: float = 0.55 + 0.32 * (index % 4)
		var angle: float = _time * (0.75 - 0.09 * (index % 4)) + index * 2.4
		fish.position = Vector3(cos(angle) * ring, 0.0, -2.48 + sin(angle) * ring * 0.8)
		fish.global_position.y = -0.1 + 0.03 * sin(_time * 1.7 + index)
		fish.rotation = Vector3(0, -angle + 0.12 * sin(_time * 9.0 + index), 0)


func _glow() -> void:
	var level: float = strength()
	_lamp.light_energy = 0.8 * level * (1.0 + 0.06 * sin(_time * 2.3))
	for wave: Decal in _waves:
		wave.emission_energy = (0.42 if _outdoors else 0.6) * level * (0.85 + 0.15 * sin(_time * 1.3))


func _net(picture: ImageTexture, at: Vector3, turned: Vector3) -> Decal:
	var decal: Decal = Decal.new()
	decal.texture_emission = picture
	decal.texture_albedo = picture
	decal.albedo_mix = 0.0
	decal.size = Vector3(5.0, 3.4 if turned.x < 1.0 or turned.x > 2.0 else 1.6, 5.0)
	decal.normal_fade = 0.35
	decal.upper_fade = 0.05
	decal.lower_fade = 0.05
	add_child(decal)
	decal.position = at
	decal.rotation = turned
	return decal


func _make_fish(index: int) -> Node3D:
	var fish: Node3D = Node3D.new()
	add_child(fish)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color("dff6e6")
	paint.metallic = 0.35
	paint.roughness = 0.3
	paint.emission_enabled = true
	paint.emission = Color("2c8f74")
	var body: SphereMesh = SphereMesh.new()
	body.radius = 0.05
	body.height = 0.1
	body.material = paint
	var tail: PrismMesh = PrismMesh.new()
	tail.size = Vector3(0.09, 0.08, 0.012)
	tail.material = paint
	var trunk: MeshInstance3D = MeshInstance3D.new()
	trunk.mesh = body
	trunk.scale = Vector3(0.6, 0.8, 2.4)
	fish.add_child(trunk)
	var fin: MeshInstance3D = MeshInstance3D.new()
	fin.mesh = tail
	fin.position.z = 0.13
	fin.rotation = Vector3(-PI / 2.0, 0.0, PI / 2.0)
	fish.add_child(fin)
	fish.scale = Vector3.ONE * (0.85 + 0.09 * (index % 5))
	return fish


func _bar(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = paint
	var bar: MeshInstance3D = MeshInstance3D.new()
	bar.mesh = box
	bar.position = at
	parent.add_child(bar)
