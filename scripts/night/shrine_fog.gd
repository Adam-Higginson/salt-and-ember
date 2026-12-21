extends Node3D
## The fog itself, come for the twins at the old stone (#771). It isn't a
## creature: a wall of it closes round them, and the lantern's light forces it
## out to a ring it won't cross. It is never beaten, only kept off.

const SHADER: Shader = preload("res://shaders/shrine_fog.gdshader")
## How much wider each layer of the wall stands than the one inside it.
const LAYERS: Array[float] = [1.0, 1.24, 1.6]

## How far off it stands, in metres.
var radius: float = 6.0:
	set(value):
		radius = value
		_tell(&"radius", radius)
## How much of it there is, 0 to 1.
var thick: float = 0.0:
	set(value):
		thick = value
		_tell(&"thick", thick)
		visible = thick > 0.001
## How strongly the lantern lights it.
var glow: float = 0.0:
	set(value):
		glow = value
		_tell(&"glow", glow)

var _sheets: Array[ShaderMaterial] = []
var _spread: Array[float] = []


## Lays it round [param centre] on ground that slopes along [param floor_basis].
func gather(centre: Vector3, floor_basis: Basis) -> void:
	global_position = centre
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = 1.0
	ring.bottom_radius = 1.0
	ring.height = 5.0
	ring.radial_segments = 96
	ring.rings = 10
	ring.cap_top = false
	ring.cap_bottom = false
	for i: int in LAYERS.size():
		var wall: MeshInstance3D = _sheet(ring, LAYERS[i], i * 13.7, LAYERS.size() - i)
		wall.position.y = 1.9
	var ground: PlaneMesh = PlaneMesh.new()
	ground.size = Vector2.ONE * 18.0
	# Seen from above, unlike the wall, which only shows its inside.
	ground.flip_faces = true
	for i: int in 2:
		var bank: MeshInstance3D = _sheet(ground, 1.0 + i * 0.05, 40.0 + i * 7.0, 5 + i)
		_sheets[-1].set_shader_parameter(&"flat_bank", true)
		bank.basis = floor_basis
		bank.position.y = 0.12 + i * 0.13
	radius = radius
	thick = 0.0
	glow = 0.0


## Where the light is that it shrinks from.
func watch(lamp: Vector3) -> void:
	for sheet: ShaderMaterial in _sheets:
		sheet.set_shader_parameter(&"lamp", lamp)


func _sheet(shape: Mesh, wider: float, seed_at: float, order: int) -> MeshInstance3D:
	var made: MeshInstance3D = MeshInstance3D.new()
	made.mesh = shape
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	made.custom_aabb = AABB(Vector3(-10, -4, -10), Vector3(20, 10, 20))
	var ink: ShaderMaterial = ShaderMaterial.new()
	ink.shader = SHADER
	# Before anything else you can see through: his glass belongs in front of it.
	ink.render_priority = order - 10
	ink.set_shader_parameter(&"seed", seed_at)
	made.material_override = ink
	_sheets.append(ink)
	_spread.append(wider)
	add_child(made)
	return made


func _tell(dial: StringName, value: float) -> void:
	for i: int in _sheets.size():
		_sheets[i].set_shader_parameter(dial, value * _spread[i] if dial == &"radius" else value)
