class_name WashingLine
extends Node3D
## A washing line between two poles by a cottage (#258), with a few pieces of
## cloth that hang from it and sway with the shared wind ([WindModel.shared]):
## they lean downwind, further as it strengthens, and flutter a little more in
## a gust.
##
## The poles are dropped onto the terrain with [GroundSnap] when the scene
## starts (the line and the cloth are then hung from the poles' tops). With no
## terrain, as in a test, they stand at the heights given.

## The pieces' colours: faded dyes and sun-bleached linen. None is near white:
## in the opening film one pale piece hung square to the camera read as a blank
## sign waiting for its art (#438).
const CLOTH_COLOURS: Array[Color] = [
	Color(0.84, 0.7, 0.52), Color(0.5, 0.6, 0.68), Color(0.8, 0.65, 0.35),
	Color(0.74, 0.5, 0.44), Color(0.5, 0.6, 0.68),
]
## The hem of each piece is this much darker than its body, and this share of
## its height: a band of weave, so no piece is one flat colour.
const HEM_SHADE: float = 0.78
const HEM_SHARE: float = 0.14
## How many pixels tall the hem texture is (it is one pixel wide).
const HEM_PIXELS: int = 24
const POLE_HEIGHT: float = 2.4
## How far the line sags in the middle, in metres.
const SAG: float = 0.14
const LINE_SEGMENTS: int = 8

## Where the two poles' feet are, in the world.
@export var foot_a: Vector3 = Vector3.ZERO
@export var foot_b: Vector3 = Vector3(4.0, 0.0, 0.0)
## How many pieces of cloth hang from it.
@export var pieces: int = 5
## The same seed hangs the same pieces.
@export var seed_value: int = 258

var pole_a: Node3D = null
var pole_b: Node3D = null

var _cloths: Array[Node3D] = []
var _sizes: Array[Vector2] = []
var _phases: Array[float] = []
var _along: Array[float] = []
var _line_nodes: Array[MeshInstance3D] = []
var _time: float = 0.0


func _ready() -> void:
	# World positions, whatever the node above it does.
	top_level = true
	global_transform = Transform3D.IDENTITY
	build()
	_snap.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	sway(WindModel.shared)


## Builds the poles, the line and the cloth.
func build() -> void:
	for child: Node in get_children():
		child.queue_free()
	_cloths.clear()
	_line_nodes.clear()
	pole_a = _pole(foot_a)
	pole_b = _pole(foot_b)
	rig()


## Hangs the line and the cloth from the poles' tops, wherever they are now.
func rig() -> void:
	for node: Node3D in _cloths:
		node.queue_free()
	_cloths.clear()
	for node: MeshInstance3D in _line_nodes:
		node.queue_free()
	_line_nodes.clear()
	_hang_line()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	_sizes.clear()
	_phases.clear()
	_along.clear()
	for i: int in pieces:
		var along: float = (float(i) + 0.8) / (float(pieces) + 0.6)
		var size: Vector2 = Vector2(rng.randf_range(0.5, 0.9), rng.randf_range(0.6, 1.0))
		_sizes.append(size)
		_phases.append(rng.randf() * TAU)
		_along.append(along)
		_cloths.append(_cloth(size, line_point(along), CLOTH_COLOURS[i % CLOTH_COLOURS.size()]))
	sway(WindModel.shared)


## The top of the first pole, where the line is tied.
func hook_a() -> Vector3:
	return pole_a.global_position + Vector3(0.0, POLE_HEIGHT - 0.2, 0.0)


func hook_b() -> Vector3:
	return pole_b.global_position + Vector3(0.0, POLE_HEIGHT - 0.2, 0.0)


## The point a fraction [param along] (0 to 1) of the way along the sagging
## line.
func line_point(along: float) -> Vector3:
	var at: Vector3 = hook_a().lerp(hook_b(), along)
	at.y -= SAG * 4.0 * along * (1.0 - along)
	return at


## The direction of the line, level.
func line_direction() -> Vector3:
	var flat: Vector3 = hook_b() - hook_a()
	flat.y = 0.0
	return flat.normalized()


## Which side of the line the wind pushes the cloth to: the line's level
## normal, turned to face downwind.
func lean_vector(wind: WindModel) -> Vector3:
	var normal: Vector3 = line_direction().cross(Vector3.UP).normalized()
	return normal if normal.dot(wind.direction3()) >= 0.0 else -normal


## How far piece [param index] is swung out of the vertical at [param time]
## seconds, in radians: the breeze leans it (more when the wind blows across
## the line than along it), and it flutters, more in a gust.
func sway_angle(index: int, wind: WindModel, time: float) -> float:
	var across: float = absf(line_direction().cross(Vector3.UP).dot(wind.direction3()))
	var lean: float = 0.06 + 0.3 * wind.push() * maxf(across, 0.25)
	var flutter: float = 0.07 * sin(time * (2.2 + 0.4 * float(index)) + _phases[index]) \
			* (0.3 + wind.gust()) * minf(wind.strength, 1.5)
	return clampf(lean + flutter, 0.0, 1.2)


## Leans every piece with [param wind].
func sway(wind: WindModel) -> void:
	for i: int in _cloths.size():
		_cloths[i].basis = _basis_for(i, wind)


## Where the bottom edge of piece [param index] is from where it's tied, as the
## wind has it now.
func hang_offset(index: int, wind: WindModel) -> Vector3:
	return _basis_for(index, wind) * Vector3(0.0, -_sizes[index].y, 0.0)


func _basis_for(index: int, wind: WindModel) -> Basis:
	var direction: Vector3 = line_direction()
	var rest: Basis = Basis(direction, Vector3.UP, direction.cross(Vector3.UP))
	var lean: Vector3 = lean_vector(wind)
	var axis: Vector3 = Vector3.DOWN.cross(lean).normalized()
	return Basis(axis, sway_angle(index, wind, _time)) * rest


func _snap() -> void:
	# Put off to the end of the first frame: the scene may be gone by then.
	if not is_inside_tree():
		return
	var terrain: Terrain3D = get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) \
			as Terrain3D
	if terrain == null:
		return
	GroundSnap.drop(pole_a, terrain, 0.1)
	GroundSnap.drop(pole_b, terrain, 0.1)
	rig()


func _pole(foot: Vector3) -> Node3D:
	var pole: Node3D = Node3D.new()
	pole.position = foot
	add_child(pole)
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.06
	mesh.bottom_radius = 0.08
	mesh.height = POLE_HEIGHT
	mesh.radial_segments = 6
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.mesh = mesh
	shaft.position = Vector3(0.0, POLE_HEIGHT * 0.5, 0.0)
	shaft.material_override = _material(Color(0.36, 0.26, 0.18), false)
	pole.add_child(shaft)
	return pole


func _hang_line() -> void:
	var rope: Material = _material(Color(0.62, 0.54, 0.42), false)
	for i: int in LINE_SEGMENTS:
		var a: Vector3 = line_point(float(i) / float(LINE_SEGMENTS))
		var b: Vector3 = line_point(float(i + 1) / float(LINE_SEGMENTS))
		var piece: MeshInstance3D = MeshInstance3D.new()
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(0.02, 0.02, a.distance_to(b))
		piece.mesh = mesh
		piece.material_override = rope
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		piece.global_transform = Transform3D(
				Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5)
		_line_nodes.append(piece)


func _cloth(size: Vector2, hung_at: Vector3, colour: Color) -> Node3D:
	var pivot: Node3D = Node3D.new()
	add_child(pivot)
	pivot.global_position = hung_at
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = quad
	mesh.position = Vector3(0.0, -size.y * 0.5, 0.0)
	mesh.material_override = _material(colour, true)
	pivot.add_child(mesh)
	return pivot


func _material(colour: Color, two_sided: bool) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 1.0
	if two_sided:
		material.albedo_texture = _hem_texture()
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## A one-pixel-wide strip, white with a darker band at the bottom: it tints to
## the cloth's colour and gives each piece a hem.
static func _hem_texture() -> ImageTexture:
	var image: Image = Image.create(1, HEM_PIXELS, false, Image.FORMAT_RGB8)
	var hem_rows: int = int(float(HEM_PIXELS) * HEM_SHARE)
	for row: int in HEM_PIXELS:
		var shade: float = HEM_SHADE if row >= HEM_PIXELS - hem_rows else 1.0
		image.set_pixel(0, row, Color(shade, shade, shade))
	return ImageTexture.create_from_image(image)
