extends Node3D
## The water one of the Hollow's blows throws up: a torn wall of it round where the blow came
## down, and drops flying out. The shaders do the moving, from how long ago it was, so it costs
## nothing between blows and is the same every time.

const WALL: Shader = preload("res://hollow/splash_wall.gdshader")
const DROPS: Shader = preload("res://hollow/splash_drops.gdshader")
const ROUND: int = 96
const UP: int = 8
const DROP_COUNT: int = 190
## How old it is when first seen: a blow that freezes the game hangs with the water already up.
const BEGUN: float = 0.05
const LIFETIME: float = 1.1
## How many frames it is drawn for, unseen, before there is a blow. The first time a shader is
## drawn the game stops for a moment.
const REHEARSAL_FRAMES: int = 3

## The same meshes for every splash.
static var _wall_mesh: ArrayMesh = null
static var _drop_mesh: ArrayMesh = null

var _wall: ShaderMaterial = ShaderMaterial.new()
var _drops: ShaderMaterial = ShaderMaterial.new()
var _age: float = LIFETIME
var _rehearsing: int = 0
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func prepare(field: Texture2D) -> void:
	_wall.shader = WALL
	_wall.set_shader_parameter(&"field", field)
	_drops.shader = DROPS
	if _wall_mesh == null:
		_wall_mesh = _make_wall()
		_drop_mesh = _make_drops()
	_show(_wall_mesh, _wall)
	_show(_drop_mesh, _drops)
	add_child(_voice)
	_voice.unit_size = 14.0
	_voice.volume_db = -2.0
	_voice.max_db = 0.0
	if AudioServer.get_bus_index(&"SFX") >= 0:
		_voice.bus = &"SFX"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()


## Draws it with nothing to see, near enough to [param at] for a camera there to draw it.
func rehearse(at: Vector3) -> void:
	global_position = at
	_rehearsing = REHEARSAL_FRAMES
	_set_age(LIFETIME)
	show()


## Whether there is water in the air.
func is_up() -> bool:
	return _age < LIFETIME


## Throws up what [param blow] would at [param at], for one facing [param yaw].
func burst(blow: HollowMove, at: Vector3, yaw: float) -> void:
	_rehearsing = 0
	global_position = at
	rotation = Vector3(0.0, yaw, 0.0)
	for paint: ShaderMaterial in [_wall, _drops]:
		paint.set_shader_parameter(&"radius", blow.splash_radius)
		paint.set_shader_parameter(&"height", blow.splash_height)
		paint.set_shader_parameter(&"arc", deg_to_rad(blow.splash_arc))
		paint.set_shader_parameter(&"stretch", blow.splash_stretch)
		paint.set_shader_parameter(&"trail", blow.splash_trail)
	_drops.set_shader_parameter(&"share", lerpf(0.25, 1.0, blow.impact_weight))
	_set_age(BEGUN)
	show()
	if not blow.impact_sounds.is_empty():
		_voice.stream = blow.impact_sounds[randi() % blow.impact_sounds.size()]
		_voice.pitch_scale = randf_range(0.95, 1.05)
		_voice.play()


func _process(delta: float) -> void:
	if _rehearsing > 0:
		_rehearsing -= 1
		if _rehearsing == 0:
			hide()
	elif is_up():
		_set_age(_age + delta)
		if not is_up():
			hide()


func _set_age(to: float) -> void:
	_age = to
	_wall.set_shader_parameter(&"age", to)
	_drops.set_shader_parameter(&"age", to)


func _show(mesh: Mesh, paint: ShaderMaterial) -> void:
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves it far from where the mesh says it is.
	piece.extra_cull_margin = 60.0
	add_child(piece)


# A flat grid: how far round, and how far up.
static func _make_wall() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in ROUND + 1:
		for j: int in UP + 1:
			tool.set_uv(Vector2(float(i) / ROUND, float(j) / UP))
			tool.add_vertex(Vector3(float(i) / ROUND, float(j) / UP, 0.0))
	for i: int in ROUND:
		for j: int in UP:
			var at: int = i * (UP + 1) + j
			for corner: int in [at, at + 1, at + UP + 1, at + UP + 1, at + 1, at + UP + 2]:
				tool.add_index(corner)
	return tool.commit()


# Quads, each with four numbers of its own for the shader to throw it by.
static func _make_drops() -> ArrayMesh:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1012
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in DROP_COUNT:
		var own: Color = Color(random.randf(), random.randf(), random.randf(), random.randf())
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_color(own)
			tool.set_uv(corner)
			tool.add_vertex(Vector3(corner.x, corner.y, float(i) / DROP_COUNT))
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.add_index(i * 4 + corner)
	return tool.commit()
