class_name WindStreaks
extends Node3D
## Wind you can see (#257), in the manner of The Wind Waker: thin soft-white
## streaks that appear in the air round the camera, drift along the wind, now
## and then curl once in a loop, and fade out. They come a few at a time,
## more often and faster as the shared wind ([member WindModel.shared])
## strengthens, and not at all in a dead calm.
##
## Each streak is a flat ribbon mesh built when it spawns (see
## [method build_ribbon]) and drawn by shaders/wind_streak.gdshader, which
## reveals it along its path and fades it at both ends. A fixed pool of them is
## reused, so a quiet day costs next to nothing.

const SHADER: Shader = preload("res://shaders/wind_streak.gdshader")
## Points along each ribbon: enough that the loop, which has a fifth of them, is
## round and not a bent wire.
const SEGMENTS: int = 96
## The most streaks alive at once.
const MAX_STREAKS: int = 16
## Under this push the air is taken to be dead calm and nothing spawns.
const CALM: float = 0.02

## Streaks a second at the usual breeze. Weather can raise it in a storm.
@export var density: float = 0.7
## How long a streak is, in metres.
@export var length: float = 7.0
## The chance a streak curls once on its way.
@export_range(0.0, 1.0) var curl_chance: float = 0.45
## How big the curl is, in metres across.
@export var curl_size: float = 1.1
## How solid the lines are, 0 to 1.
@export_range(0.0, 1.0) var opacity: float = 0.7
## The colour of the lines: soft white, warmed a little for dusk.
@export var tint: Color = Color(1.0, 0.96, 0.88, 1.0)
## How fast a streak drifts, in metres a second at the usual breeze.
@export var drift_speed: float = 3.5
## How long a streak lasts, in seconds, before the wind makes it faster.
@export var life_seconds: float = 2.8
## Half the size of the box round the camera that they spawn in, in metres.
@export var extent: Vector3 = Vector3(18.0, 6.0, 14.0)
## Spawn a share of the usual rate in a sheltered spot (under a roof).
@export_range(0.0, 1.0) var sheltered_share: float = 0.2
## Makes the same streaks every run when set (tests).
## How far in front of the camera the box is centred, in metres, so they
## gather where you look.
@export var ahead: float = 10.0
@export var seed_value: int = 0

## The streaks alive now.
var _streaks: Array[Streak] = []
var _free: Array[MeshInstance3D] = []
var _owed: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _material: ShaderMaterial = null


## One streak in flight.
class Streak:
	extends RefCounted
	var node: MeshInstance3D
	var age: float = 0.0
	var lifetime: float = 2.8
	var velocity: Vector3 = Vector3.ZERO


func _ready() -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		Seeding.apply(_rng, self, &"wind_streaks")
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"tint", tint)


func _process(delta: float) -> void:
	_move(delta)
	var around: Node3D = _around()
	if around == null:
		return
	_owed += spawn_rate(WindModel.shared) * delta
	while _owed >= 1.0:
		_owed -= 1.0
		# Upwind of the view, so they blow across it rather than away from it.
		spawn(around.global_position - around.global_basis.z * ahead
				- WindModel.shared.direction3() * ahead)


## How many streaks a second come in the wind [param wind] now: none in a
## calm, more as it strengthens and gusts.
func spawn_rate(wind: WindModel) -> float:
	var push: float = wind.push()
	if push < CALM:
		return 0.0
	var share: float = sheltered_share if _is_sheltered() else 1.0
	return density * push * push * share


## How many streaks are in the air.
func count() -> int:
	return _streaks.size()


## The streaks in the air, for tests.
func streaks() -> Array[Streak]:
	return _streaks


## Starts one streak somewhere in the box round [param centre], blowing the way
## the wind does. Does nothing if all of them are in use or the air is calm.
func spawn(centre: Vector3) -> void:
	var wind: WindModel = WindModel.shared
	if _streaks.size() >= MAX_STREAKS or wind.push() < CALM:
		return
	var flat: Vector3 = wind.direction3()
	var start: Vector3 = centre + Vector3(
			_rng.randf_range(-extent.x, extent.x),
			_rng.randf_range(-extent.y * 0.5, extent.y * 1.5),
			_rng.randf_range(-extent.z, extent.z))
	# None is let loose that would blow through a house.
	var reach: float = length * 1.2 + drift_speed * wind.push() * life_seconds * 1.2
	if is_inside_tree() and RoomFloor.is_crossed(get_tree(), start, start + flat * reach,
			curl_size):
		return
	var node: MeshInstance3D = _free.pop_back() if not _free.is_empty() else _new_node()
	var curls: bool = _rng.randf() < curl_chance
	node.mesh = build_ribbon(length * _rng.randf_range(0.7, 1.2),
			_rng.randf_range(0.2, 0.55) if curls else -1.0, curl_size,
			0.22, SEGMENTS)
	# x along the wind, y up, z across it.
	node.transform = Transform3D(
			Basis(flat, Vector3.UP, flat.cross(Vector3.UP)), start)
	node.set_instance_shader_parameter(&"life", 0.0)
	node.set_instance_shader_parameter(&"opacity", opacity * _rng.randf_range(0.7, 1.0))
	node.visible = true
	var streak: Streak = Streak.new()
	streak.node = node
	streak.lifetime = life_seconds * _rng.randf_range(0.8, 1.2)
	streak.velocity = flat * drift_speed * wind.push()
	_streaks.append(streak)


## A ribbon along +x [param path_length] metres long, as a strip of triangles:
## points at [param segments]+1 steps along it, two to each (one each side),
## with UV.x the way along it, UV.y the side (-1 or 1) and the normal the
## path's direction. If [param curl_at] is 0 to 1, the path loops once there
## (a loop over [param curl_span] of its length, [param curl_width] across),
## leaving the line's end where it would have been.
static func build_ribbon(path_length: float, curl_at: float, curl_width: float,
		curl_span: float, segments: int) -> ArrayMesh:
	var points: PackedVector3Array = path_points(path_length, curl_at, curl_width,
			curl_span, segments)
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in points.size():
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var behind: Vector3 = points[maxi(i - 1, 0)]
		var along: Vector3 = (next - behind).normalized()
		var u: float = float(i) / float(points.size() - 1)
		for side: int in [-1, 1]:
			vertices.append(points[i])
			normals.append(along)
			uvs.append(Vector2(u, float(side)))
		if i > 0:
			var a: int = (i - 1) * 2
			indices.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-curl_width * 2.0, -curl_width * 2.0, -curl_width * 2.0),
			Vector3(path_length + curl_width * 4.0, curl_width * 4.0, curl_width * 4.0))
	return mesh


## The points of a streak's path: along +x, with a loop in the x-y plane
## (upright) if [param curl_at] is 0 to 1.
static func path_points(path_length: float, curl_at: float, curl_width: float,
		curl_span: float, segments: int) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	for i: int in segments + 1:
		var t: float = float(i) / float(segments)
		var x: float = path_length * t
		var y: float = 0.0
		if curl_at >= 0.0 and curl_span > 0.0:
			var turn: float = TAU * clampf((t - curl_at) / curl_span, 0.0, 1.0)
			# A loop: a circle added to the straight line. It's swept
			# backwards (the minus on x) so the line doubles back on itself.
			x -= curl_width * sin(turn) * 0.5
			y = curl_width * 0.5 * (1.0 - cos(turn))
		points.append(Vector3(x, y, 0.0))
	return points


func _new_node() -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	return node


func _move(delta: float) -> void:
	var wind: WindModel = WindModel.shared
	for streak: Streak in _streaks.duplicate():
		streak.age += delta
		if streak.age >= streak.lifetime:
			streak.node.visible = false
			_free.append(streak.node)
			_streaks.erase(streak)
			continue
		# Carried on the wind as it blows now, so a gust speeds it up.
		var flat: Vector3 = wind.direction3()
		streak.node.position += flat * drift_speed * wind.push() * delta
		streak.node.set_instance_shader_parameter(&"life", streak.age / streak.lifetime)


# What the streaks gather round: the camera that's drawing, or failing that
# the streaks' own parent.
func _around() -> Node3D:
	var camera: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	return camera as Node3D if camera != null else self


func _is_sheltered() -> bool:
	if not is_inside_tree():
		return false
	var weather: Weather = get_tree().get_first_node_in_group(Weather.GROUP) as Weather
	return weather != null and weather.sheltered
