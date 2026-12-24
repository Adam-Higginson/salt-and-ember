extends Node3D
## The fog itself, come for the twins at the old stone (#771). It isn't a
## creature: a wall of it closes round them, and the lantern's light forces it
## out to a ring it won't cross. It is never beaten, only kept off, so when the
## twins get up the clear air goes with them ([method go_with]).

const SHADER: Shader = preload("res://shaders/shrine_fog.gdshader")
## How much wider each layer of the wall stands than the one inside it.
const LAYERS: Array[float] = [1.0, 1.24, 1.6]
## Drawn after everything else you can see through that's further off: the sea,
## the wood's haze and the storm's folds would paint over it otherwise, in holes
## cut out by the tree trunks. What's inside the ring (his glass) goes after it.
const ORDER: int = 6
const INSIDE: int = ORDER + 8
## The low bank lies on the ground over this many metres each way, in squares.
const BANK_SIZE: float = 34.0
const BANK_SQUARE: float = 0.6
## Out in the wood: how far off the light keeps it, and how long you see that.
const KEPT_OFF: float = 4.0
const LINGERS: float = 11.0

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
## How much of that stands up as a wall over the low bank, 0 to 1.
var wall: float = 1.0:
	set(value):
		wall = value
		for i: int in LAYERS.size():
			if i < _sheets.size():
				_sheets[i].set_shader_parameter(&"wall", wall)
## How strongly the lantern lights it.
var glow: float = 0.0:
	set(value):
		glow = value
		_tell(&"glow", glow)
## How brightly its edge burns as the light drives it back.
var lip: float = 0.0:
	set(value):
		lip = value
		_tell(&"lip", lip)
## How far back the bank lies behind its edge, in metres.
var depth: float = 9.0:
	set(value):
		depth = value
		_tell(&"depth", depth)

var _sheets: Array[ShaderMaterial] = []
var _spread: Array[float] = []
var _lantern: Node3D
var _player: Node3D
var _age: float = 0.0


func _ready() -> void:
	set_process(false)


## Lays it round [param centre], its bank along [param ground].
func gather(centre: Vector3, ground: Terrain3D) -> void:
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = 1.0
	ring.bottom_radius = 1.0
	ring.height = 5.0
	ring.radial_segments = 96
	ring.rings = 10
	ring.cap_top = false
	ring.cap_bottom = false
	for i: int in LAYERS.size():
		var face: MeshInstance3D = _sheet(ring, LAYERS[i], i * 13.7, 2 + LAYERS.size() - i)
		face.position.y = 1.9
	# The bank first: most of it lies beyond the wall, and would paint over it.
	var floor_mesh: ArrayMesh = _drape(centre, ground)
	for i: int in 2:
		var bank: MeshInstance3D = _sheet(floor_mesh, 1.0 + i * 0.05, 40.0 + i * 7.0, 1 + i)
		_sheets[-1].set_shader_parameter(&"flat_bank", true)
		# It stays where the ground is; only the ring in it moves.
		bank.top_level = true
		bank.global_position = Vector3(centre.x, 0.12 + i * 0.13, centre.z)
	stand(centre)
	radius = radius
	thick = 0.0
	glow = 0.0
	lip = 0.0
	depth = depth


## Puts the middle of the ring at [param centre].
func stand(centre: Vector3) -> void:
	global_position = centre
	for sheet: ShaderMaterial in _sheets:
		sheet.set_shader_parameter(&"centre", centre)


## Where the light is that it shrinks from.
func watch(lamp: Vector3) -> void:
	for sheet: ShaderMaterial in _sheets:
		sheet.set_shader_parameter(&"lamp", lamp)


## The clear air goes with [param lantern] and [param player] when they set off.
## The wall sinks into the night's own fog, and then the bank does.
func go_with(lantern: Node3D, player: Node3D) -> void:
	_lantern = lantern
	_player = player
	_age = 0.0
	set_process(true)


func _process(delta: float) -> void:
	if not is_instance_valid(_lantern) or not is_instance_valid(_player):
		queue_free()
		return
	_age += delta
	var middle: Vector3 = _lantern.global_position.lerp(_player.global_position, 0.5)
	middle.y = _player.global_position.y
	stand(global_position.lerp(middle, 1.0 - exp(-2.6 * delta)))
	watch(_lantern.global_position)
	radius = lerpf(radius, KEPT_OFF, 1.0 - exp(-1.5 * delta))
	wall = move_toward(wall, 0.0, delta / 3.0)
	glow = move_toward(glow, 0.7, delta)
	thick = 1.0 - smoothstep(LINGERS * 0.55, LINGERS, _age)
	if _age >= LINGERS:
		queue_free()


func _sheet(shape: Mesh, wider: float, seed_at: float, order: int) -> MeshInstance3D:
	var made: MeshInstance3D = MeshInstance3D.new()
	made.mesh = shape
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if shape is CylinderMesh:
		made.custom_aabb = AABB(Vector3(-16, -4, -16), Vector3(32, 10, 32))
	var ink: ShaderMaterial = ShaderMaterial.new()
	ink.shader = SHADER
	ink.render_priority = ORDER + order
	ink.set_shader_parameter(&"seed", seed_at)
	made.material_override = ink
	_sheets.append(ink)
	_spread.append(wider)
	add_child(made)
	return made


# A sheet that lies along the ground round [param centre].
func _drape(centre: Vector3, ground: Terrain3D) -> ArrayMesh:
	var across: int = ceili(BANK_SIZE / BANK_SQUARE) + 1
	var points: PackedVector3Array = PackedVector3Array()
	var corners: PackedInt32Array = PackedInt32Array()
	for row: int in across:
		for column: int in across:
			var spot: Vector3 = Vector3(column, 0, row) * BANK_SQUARE - Vector3(1, 0, 1) * BANK_SIZE * 0.5
			spot.y = GroundSnap.height_or_sea(ground, centre.x + spot.x, centre.z + spot.z)
			points.append(spot)
			if row > 0 and column > 0:
				var here: int = row * across + column
				# Wound to be seen from above, though only insides are drawn.
				corners.append_array([here, here - across, here - 1,
						here - 1, here - across, here - across - 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = corners
	var made: ArrayMesh = ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


func _tell(dial: StringName, value: float) -> void:
	for i: int in _sheets.size():
		_sheets[i].set_shader_parameter(dial, value * _spread[i] if dial == &"radius" else value)
