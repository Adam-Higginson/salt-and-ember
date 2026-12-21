@tool
extends Node3D
## One small clearing mask shared by all the pools, including their overlapping edges.
## Each twin leaves a short history. Repaint from the oldest sample to the newest
## so stopping or crossing paths never cancels the other twin's trail.

const SIZE: int = 192
const SPAN: float = 32.0
const STEP: float = 0.08
const LIFE: float = 2.4
const RADIUS: int = 6

@export var billows: Texture2D

var _mask: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var _texture: ImageTexture
var _centre: Vector3
var _origin: Vector2
var _stamps: Array[Image] = []
var _tracks: Array[Vector3] = []
var _actors: Array[Node3D] = []
var _elapsed: float = 0.0
var _now: float = 0.0


func _ready() -> void:
	_centre = (get_node(^"../Sound/Wood") as Node3D).global_position
	_origin = Vector2(_centre.x, _centre.z) - Vector2.ONE * SPAN * 0.5
	_texture = ImageTexture.create_from_image(_mask)
	for child: Node in get_children():
		var haze: WarmHaze = child as WarmHaze
		if haze == null or not haze.wisps:
			continue
		var material: ShaderMaterial = haze.material_override as ShaderMaterial
		material.set_shader_parameter(&"billows", billows)
		material.set_shader_parameter(&"footsteps", _texture)
		material.set_shader_parameter(&"trail_uv", Vector3(_origin.x, _origin.y, 1.0 / SPAN))
	if Engine.is_editor_hint():
		set_process(false)
		return
	for index: int in 24:
		_stamps.append(_stamp(1.0 - smoothstep(0.05, 1.0, index / 23.0)))
	for path: NodePath in [^"../../Player", ^"../../Islanders/Twin"]:
		var actor: Node3D = get_node_or_null(path) as Node3D
		if actor != null:
			_actors.append(actor)


func _stamp(strength: float) -> Image:
	var stamp: Image = Image.create_empty(2 * RADIUS, 2 * RADIUS, false, Image.FORMAT_RGBA8)
	for y: int in 2 * RADIUS:
		for x: int in 2 * RADIUS:
			var distance: float = Vector2(x - RADIUS, y - RADIUS).length() / RADIUS
			var alpha: float = 1.0 - smoothstep(0.25, 1.0, distance)
			stamp.set_pixel(x, y, Color(strength, strength, strength, alpha))
	return stamp


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < STEP:
		return
	_now += _elapsed
	_elapsed = 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(_centre) > SPAN:
		if not _tracks.is_empty():
			_tracks.clear()
			_mask.fill(Color.BLACK)
			_texture.update(_mask)
		return
	var dirty: bool = not _tracks.is_empty()
	while not _tracks.is_empty() and _tracks[0].z < _now - LIFE:
		_tracks.pop_front()
	for actor: Node3D in _actors:
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():
			continue
		var pos: Vector3 = actor.global_position
		var pixel: Vector2 = (Vector2(pos.x, pos.z) - _origin) * (SIZE / SPAN)
		if Rect2(0, 0, SIZE, SIZE).has_point(pixel):
			_tracks.append(Vector3(pixel.x, pixel.y, _now))
	if not dirty and _tracks.is_empty():
		return
	_mask.fill(Color.BLACK)
	for sample: Vector3 in _tracks:
		var age: float = (_now - sample.z) / LIFE
		var stamp: Image = _stamps[roundi(age * (_stamps.size() - 1))]
		var offset: Vector2i = Vector2i(roundi(sample.x), roundi(sample.y)) - Vector2i.ONE * RADIUS
		_mask.blend_rect(stamp, Rect2i(Vector2i.ZERO, stamp.get_size()), offset)
	_texture.update(_mask)
