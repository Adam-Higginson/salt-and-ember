extends Node3D
## The amber hung where the low sun comes in. It throws a honey patch across the floor with the
## bee's shadow in the middle, as big as a cat, and it creeps as the sun goes down.

const HutShelf = preload("res://scripts/first_voyage/home_shelf/hut_shelf.gd")
const ShadowArt = preload("res://scripts/first_voyage/home_shelf/shadow_art.gd")
const MODEL: PackedScene = preload("res://scenes/prototype/first_voyage/finds/amber_bee.tscn")
const CORD: Material = preload("res://assets/placeholder/materials/rope.tres")
const SHAFT: Shader = preload("res://scenes/prototype/first_voyage/finds/light_shaft.gdshader")
const WOOD: Material = preload("res://assets/placeholder/materials/weathered_wood.tres")
## How bright the pool is, and how wide.
const GLOW: float = 1.5
const POOL: Vector3 = Vector3(1.5, 0.5, 1.9)

var _hut: HutShelf
var _pool: Decal = Decal.new()
var _shaft: MeshInstance3D = MeshInstance3D.new()
var _haze: ShaderMaterial = ShaderMaterial.new()
var _warmth: OmniLight3D = OmniLight3D.new()
var _stone: Node3D
var _time: float = 0.0


func setup(hut: HutShelf, _place: StringName) -> void:
	_hut = hut
	_stone = MODEL.instantiate() as Node3D
	add_child(_stone)
	_stone.rotation.x = -PI / 2.0
	_stone.position.y = -0.05
	_bar(Vector3(0, 0.34, 0), Vector3(0.012, 0.5, 0.012), CORD)
	_bar(Vector3(0, 0.6, 0), Vector3(1.3, 0.06, 0.07), WOOD)
	_bar(Vector3(0, -0.5, 0), Vector3(1.3, 0.06, 0.12), WOOD)
	add_child(_pool)
	_pool.size = POOL
	_pool.texture_albedo = ShadowArt.amber_pool(false)
	_pool.texture_emission = ShadowArt.amber_pool(true)
	_pool.normal_fade = 0.6
	_make_shaft()
	add_child(_warmth)
	_warmth.light_color = Color("ff9a35")
	_warmth.omni_range = 1.7
	_shine()


## How brightly the sun comes through now, from 0 to 1.
func sunlight() -> float:
	if _hut.days.is_raining() or _hut.days.part() == _hut.Days.NIGHT:
		return 0.0
	var height: float = _hut.sun.global_basis.z.y
	return smoothstep(0.02, 0.12, height) * (1.0 - smoothstep(0.55, 0.85, height))


## Where the bee's shadow is on the floor.
func patch() -> Vector3:
	return _hut.sunlit_floor(global_position)


func _process(delta: float) -> void:
	_time += delta
	# It turns a little on its string, so the bee seems to walk.
	_stone.rotation.y = sin(_time * 0.55) * 0.16
	_shine()


func _shine() -> void:
	var sun: float = sunlight()
	_pool.visible = sun > 0.01
	_pool.albedo_mix = sun
	_pool.emission_energy = GLOW * sun
	_shaft.visible = _pool.visible
	_haze.set_shader_parameter(&"strength", 0.3 * sun * (0.9 + 0.1 * sin(_time * 0.8)))
	_warmth.visible = _pool.visible
	_warmth.light_energy = 0.7 * sun
	var goal: Vector3 = patch()
	goal += _hut.points.global_basis * Vector3(sin(_time * 0.55), 0, cos(_time * 0.4)) * 0.05
	# The bee faces away from the window, and turns with the stone.
	var away: Vector3 = goal - global_position
	_pool.global_position = goal
	_pool.global_rotation = Vector3(0, atan2(-away.x, -away.z) + sin(_time * 0.55) * 0.14, 0)
	_warmth.global_position = goal + Vector3.UP * 0.35
	var length: float = away.length()
	_shaft.global_position = global_position + away * 0.5
	_shaft.global_basis = Basis(Quaternion(Vector3.DOWN, away / length)).scaled_local(
			Vector3(1, length, 1))


## A faint slant of gold in the air between the stone and the floor.
func _make_shaft() -> void:
	_haze.shader = SHAFT
	var cone: CylinderMesh = CylinderMesh.new()
	cone.height = 1.0
	cone.top_radius = 0.07
	cone.bottom_radius = 0.55
	cone.cap_top = false
	cone.cap_bottom = false
	cone.material = _haze
	_shaft.mesh = cone
	_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shaft)


func _bar(at: Vector3, size: Vector3, paint: Material) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = paint
	var bar: MeshInstance3D = MeshInstance3D.new()
	bar.mesh = box
	bar.position = at
	add_child(bar)
