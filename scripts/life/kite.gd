class_name Kite
extends Node3D
## Jo's kite in the air (#908): it climbs on the shared wind ([WindModel]) from wherever
## its string is held, [member anchor], leans with every gust, and trails a tail of bows.
## [Toys] flies it from your hand and a [KitePost] holds it for you.

const LOOK: PackedScene = preload("res://scenes/prototype/props/goods/kite.tscn")
const BOW: PackedScene = preload("res://scenes/prototype/props/goods/kite_bow.tscn")
const BOWS: int = 7
## How far apart the bows are, in metres, before [member size].
const GAP: float = 0.36
## Where the string is tied on the model, and where the tail is, in the model's metres.
const BRIDLE: Vector3 = Vector3(0.0, 0.8, 0.06)
const STRING_STEPS: int = 14
## How wide the string is drawn, in metres, so it can be made out against the sky.
const STRING_WIDTH: float = 0.022
const STRING_COLOUR: Color = Color("f3e3bd")
## How hard it's pulled to where the wind would have it, and how soon that settles.
const PULL: float = 2.2
const DRAG: float = 2.6

## Where its string is held, in the world.
var anchor: Vector3 = Vector3.ZERO
## How high it flies over that, and how far downwind, in metres.
@export var high: float = 4.5
@export var along: float = 10.0
## How big it is: bigger on a post, where it's seen from across the island.
@export var size: float = 1.25

var _going: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _model: Node3D = null
var _tail: PackedVector3Array = []
var _bows: Array[Node3D] = []
var _string: MeshInstance3D = null
var _string_mesh: ImmediateMesh = null


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	_model = LOOK.instantiate() as Node3D
	_model.position = -BRIDLE
	add_child(_model)
	for i: int in BOWS:
		var bow: Node3D = BOW.instantiate() as Node3D
		bow.top_level = true
		add_child(bow)
		_bows.append(bow)
		_tail.append(anchor)
	_string = MeshInstance3D.new()
	_string.top_level = true
	_string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_string_mesh = ImmediateMesh.new()
	_string.mesh = _string_mesh
	var twine: StandardMaterial3D = StandardMaterial3D.new()
	twine.albedo_color = STRING_COLOUR
	twine.roughness = 1.0
	twine.cull_mode = BaseMaterial3D.CULL_DISABLED
	_string.material_override = twine
	add_child(_string)
	global_position = anchor


## Whether there's nothing in the way between somebody holding the string at [param hand]
## and where the kite would fly, nor over their head.
static func has_room(world: World3D, hand: Vector3, up: float, out: float,
		ignore: Array[RID] = []) -> bool:
	var wind: Vector2 = WindModel.shared.direction()
	for to: Vector3 in [Vector3(wind.x * out, up, wind.y * out), Vector3.UP * up]:
		var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				hand, hand + to, ClockworkCrab.MASK, ignore)
		if not world.direct_space_state.intersect_ray(look).is_empty():
			return false
	return true


## Puts it straight up where it belongs, as if it had been flying all along.
func settle() -> void:
	global_position = _aloft()
	_going = Vector3.ZERO
	for i: int in BOWS:
		_tail[i] = global_position + Vector3.DOWN * GAP * size * (i + 2)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time += delta
	_going += ((_aloft() - global_position) * PULL - _going * DRAG) * delta
	global_position += _going * delta
	_lean()
	_trail(delta)
	_draw_string()


# Where the wind would have it: never quite still.
func _aloft() -> Vector3:
	var wind: Vector2 = WindModel.shared.direction()
	var down: Vector3 = Vector3(wind.x, 0.0, wind.y).normalized()
	var across: Vector3 = down.cross(Vector3.UP)
	var blow: float = clampf(WindModel.shared.gust(), 0.4, 1.6)
	return anchor + down * along * (0.8 + 0.2 * blow) \
			+ Vector3.UP * (high * (0.85 + 0.15 * blow) + sin(_time * 0.9) * 0.45) \
			+ across * (sin(_time * 0.55) * 1.5 + sin(_time * 1.3) * 0.4)


# Its face to whoever has the string, its nose up, rolling into the way it's going.
func _lean() -> void:
	var to: Vector3 = anchor - global_position
	if to.length() < 0.2:
		return
	var face: Vector3 = (to.normalized() + Vector3.UP * 0.25).normalized()
	var up: Vector3 = Vector3.UP if absf(face.y) < 0.97 else Vector3.RIGHT
	var turned: Basis = Basis.looking_at(face, up, true)
	var roll: float = clampf(_going.dot(turned.x) * -0.3, -0.7, 0.7) + sin(_time * 2.1) * 0.05
	basis = (turned * Basis(Vector3.BACK, roll)).scaled(Vector3.ONE * size)


# Each bow follows the one before it, hanging and blown.
func _trail(delta: float) -> void:
	var wind: Vector2 = WindModel.shared.direction()
	var from: Vector3 = to_global(Vector3(0.0, 0.02, 0.0) - BRIDLE)
	var gap: float = GAP * size
	for i: int in BOWS:
		var wave: Vector3 = global_basis.x.normalized() * sin(_time * 4.2 - i * 0.9) * 0.5
		var blown: Vector3 = Vector3(wind.x, -1.5, wind.y) + wave
		var next: Vector3 = _tail[i] + blown * delta * 1.6
		var away: Vector3 = next - from
		next = from + (away.normalized() if away.length() > 0.01 else Vector3.DOWN) * gap
		_tail[i] = next
		var way: Vector3 = (from - next).normalized()
		var side: Vector3 = way.cross(global_basis.z.normalized())
		if side.length() > 0.05:
			side = side.normalized()
			_bows[i].global_transform = Transform3D(
					Basis(side, way, side.cross(way)).scaled(Vector3.ONE * size * 1.1), next)
		from = next


# One ribbon for the string, which sags, and one for the tail's, both edge on to nobody.
func _draw_string() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	_string_mesh.clear_surfaces()
	if camera == null or anchor.distance_to(global_position) < 0.3:
		return
	var line: PackedVector3Array = []
	var sag: float = anchor.distance_to(global_position) * 0.07
	for i: int in STRING_STEPS + 1:
		var u: float = i / float(STRING_STEPS)
		line.append(anchor.lerp(global_position, u) + Vector3.DOWN * sag * sin(u * PI))
	_ribbon(line, camera.global_position)
	var tail: PackedVector3Array = [to_global(Vector3(0.0, 0.02, 0.0) - BRIDLE)]
	tail.append_array(_tail)
	_ribbon(tail, camera.global_position)


func _ribbon(line: PackedVector3Array, eye: Vector3) -> void:
	_string_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in line.size():
		var way: Vector3 = line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var side: Vector3 = way.cross(eye - line[i]).normalized() * STRING_WIDTH * 0.5
		_string_mesh.surface_set_normal(Vector3.UP)
		_string_mesh.surface_add_vertex(line[i] - side)
		_string_mesh.surface_set_normal(Vector3.UP)
		_string_mesh.surface_add_vertex(line[i] + side)
	_string_mesh.surface_end()
