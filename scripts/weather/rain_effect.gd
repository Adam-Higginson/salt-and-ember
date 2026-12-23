class_name RainEffect
extends Node3D
## The falling rain: thin streaks in a box around the camera that land on
## whatever is below them. Only the space around the camera rains, so it costs
## the same however big the sea is.
##
## A drop lands where a [GPUParticlesCollisionHeightField3D] says something is
## (the ship has one covering it, called RainCatcher). There the drop vanishes
## and a splash ring spreads where it hit: on the deck, the rail, a barrel or
## your head. Below deck the deck above catches the rain, so nothing falls
## there except through the open hatch. Over the open sea the drops fall
## through, and the water shader draws its own rings.
##
## Both particle systems are built here in code, so every setting is in one
## place. [Weather] sets [member intensity]. In a lightning flash the streaks
## are lit up cold white for a moment, like everything else ([Lightning]).

## How many streaks fall in a downpour (intensity 1).
const STREAK_COUNT: int = 6000
## The most splashes alive at once. Each drop that lands makes one.
const SPLASH_COUNT: int = 1500
## The streaks fall from this high above the camera.
const STREAK_HEIGHT: float = 9.0
## Half the size of the box streaks start in, across.
const STREAK_SPREAD: float = 14.0
## Moves each drop, and splashes it when it lands.
const DROPS_SHADER: Shader = preload("res://shaders/rain_drops.gdshader")
## The streaks' colour, and what they're lit to at the brightest moment of a
## lightning flash.
const STREAK_COLOR: Color = Color(0.62, 0.7, 0.78, 0.26)
const FLASH_COLOR: Color = Color(0.9, 0.95, 1.0, 0.72)

## The camera the rain surrounds.
@export var camera: Node3D
## The ship the rain lands on. Its splashes move along with it. Optional.
@export var carrier: Ship
## Wind pushing the rain sideways, in metres per second.
@export var wind: Vector3 = Vector3(1.5, 0.0, 0.8)
## Whether the rain follows the shared wind (#257) instead of [member wind]:
## it slants the way the wind blows, [member wind_speed] metres a second at
## the usual breeze.
@export var follow_wind: bool = true
@export var wind_speed: float = 1.7

## How hard it's raining: 0 none, 1 a downpour.
var intensity: float = 1.0:
	set(value):
		intensity = clampf(value, 0.0, 1.0)
		_update_emitting()

static var _streak_picture: ImageTexture = null

var _streaks: GPUParticles3D = null
var _splashes: GPUParticles3D = null
var _streak_material: StandardMaterial3D = null
## How long it has been dry, in seconds.
var _dry_for: float = INF


func _ready() -> void:
	add_to_group(Lightning.LIT_GROUP)
	_streaks = _make_streaks()
	_splashes = _make_splashes()
	add_child(_streaks)
	add_child(_splashes)
	# Every drop that lands starts one splash where it landed.
	_streaks.sub_emitter = _streaks.get_path_to(_splashes)
	_update_emitting()


# Every frame, so the rain moves with the camera as smoothly as it does. The
# particles live in world space, so moving the emitters doesn't drag drops
# already falling.
func _process(delta: float) -> void:
	_dry_for = 0.0 if intensity > 0.0 else _dry_for + delta
	_update_splashes()
	var carried: Vector3 = carrier.velocity if is_instance_valid(carrier) else Vector3.ZERO
	(_streaks.process_material as ShaderMaterial).set_shader_parameter(
			&"carrier_velocity", carried)
	if follow_wind:
		var along: Vector2 = WindModel.shared.velocity() * wind_speed
		wind = Vector3(along.x, 0.0, along.y)
		(_streaks.process_material as ShaderMaterial).set_shader_parameter(&"wind", wind)
	# Round whichever camera is drawing: a cutscene's shot out over the water
	# had no rain near it while the rain stayed round the player (#207).
	var around: Node3D = followed()
	if around != null:
		_streaks.global_position = around.global_position + Vector3.UP * STREAK_HEIGHT
		_splashes.global_position = around.global_position


## What the rain falls round: the camera that's drawing, or failing that the
## [member camera] it was given.
func followed() -> Node3D:
	var drawing: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if drawing != null:
		return drawing
	return camera if is_instance_valid(camera) else null


## Whether streaks are falling right now.
func is_raining() -> bool:
	return _streaks != null and _streaks.emitting


## The particles that make the splashes, for tests and tuning.
func splashes() -> GPUParticles3D:
	return _splashes


## The falling streaks, for tests and tuning.
func streaks() -> GPUParticles3D:
	return _streaks


## How bright the lightning is now, 0 dark to 1 its brightest: the streaks
## light up with it.
func set_lightning(brightness: float) -> void:
	if _streak_material != null:
		_streak_material.albedo_color = STREAK_COLOR.lerp(FLASH_COLOR,
				clampf(brightness, 0.0, 1.0))


## The colour the streaks are drawn in now.
func streak_color() -> Color:
	return _streak_material.albedo_color if _streak_material != null else STREAK_COLOR


func _update_emitting() -> void:
	if _streaks == null:
		return
	_streaks.emitting = intensity > 0.0
	_streaks.amount_ratio = intensity
	if intensity > 0.0:
		_dry_for = 0.0
	_update_splashes()


# The rings can only start while they're emitting, so they are for as long as
# drops are in the air: while it rains, and until the last drops have landed.
# Left on when it's dry, they gather in front of the lens as a pale disc, and
# cost a lot to draw whenever the camera jumps.
func _update_splashes() -> void:
	var landing: bool = _dry_for < _streaks.lifetime
	if _splashes.emitting != landing:
		_splashes.emitting = landing


func _make_streaks() -> GPUParticles3D:
	# Our own particles shader rather than a ParticleProcessMaterial: the
	# built-in "hide on contact" removes a drop before it can start its
	# splash, so the shader does both itself, in the right order.
	var process: ShaderMaterial = ShaderMaterial.new()
	process.shader = DROPS_SHADER
	process.set_shader_parameter("box_extents", Vector3(STREAK_SPREAD, 0.5, STREAK_SPREAD))
	process.set_shader_parameter("wind", wind)

	_streak_material = _rain_material(STREAK_COLOR)
	var mesh: ArrayMesh = streak_mesh(0.016, 0.62, _streak_material)

	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.name = "Streaks"
	particles.amount = STREAK_COUNT
	particles.lifetime = 1.1
	particles.preprocess = 1.1
	particles.local_coords = false
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.collision_base_size = 0.02
	# Drops fall about 0.3 m a step at 60 steps a second, less than the deck
	# is thick, so none is ever drawn poking through into the galley.
	particles.fixed_fps = 60
	particles.interpolate = false
	particles.visibility_aabb = AABB(Vector3(-20, -25, -20), Vector3(40, 30, 40))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


## One falling drop as the eye keeps it: a soft thread, thin where it came from
## and fullest at its foot, its Y the way it falls. Two sheets crossed, so it is
## there from any side. [param coat] is given the streak's own picture.
static func streak_mesh(width: float, length: float, coat: StandardMaterial3D) -> ArrayMesh:
	coat.albedo_texture = _streak_texture()
	coat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for across: Vector3 in [Vector3(width * 0.5, 0, 0), Vector3(0, 0, width * 0.5)]:
		var foot: Vector3 = Vector3(0, length * 0.5, 0)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
				Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(corner)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(across * (corner.x * 2.0 - 1.0) + foot * (corner.y * 2.0 - 1.0))
	tool.set_material(coat)
	return tool.commit()


static func _streak_texture() -> ImageTexture:
	if _streak_picture == null:
		var picture: Image = Image.create_empty(16, 64, true, Image.FORMAT_RGBA8)
		for y: int in 64:
			var along: float = (y + 0.5) / 64.0
			var body: float = smoothstep(0.0, 0.8, along) * (1.0 - smoothstep(0.93, 1.0, along))
			for x: int in 16:
				var side: float = ((x + 0.5) / 16.0 * 2.0 - 1.0) * 2.3
				picture.set_pixel(x, y, Color(1, 1, 1, exp(-side * side) * body))
		picture.generate_mipmaps()
		_streak_picture = ImageTexture.create_from_image(picture)
	return _streak_picture


func _make_splashes() -> GPUParticles3D:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	# No gravity or drag: a splash keeps the ship's velocity it was born with.
	process.gravity = Vector3.ZERO
	# Each splash starts as a small bright ring and spreads, fading.
	var grow: Curve = Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0), 0.0, 0.0)
	var grow_texture: CurveTexture = CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	process.scale_min = 0.7
	process.scale_max = 1.3
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.55))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var fade_texture: GradientTexture1D = GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture

	# A flat ring lying on whatever the drop hit.
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(0.16, 0.16)
	mesh.orientation = PlaneMesh.FACE_Y
	var material: StandardMaterial3D = _rain_material(Color(0.7, 0.76, 0.82, 1.0))
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _ring_texture()
	mesh.material = material

	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.name = "Splashes"
	particles.amount = SPLASH_COUNT
	particles.lifetime = 0.28
	particles.local_coords = false
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


# A soft ring: clear in the middle, bright near the edge, clear outside.
func _ring_texture() -> GradientTexture2D:
	var ring: Gradient = Gradient.new()
	ring.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
	ring.colors = PackedColorArray([
		Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.15), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0),
	])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = ring
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 32
	texture.height = 32
	return texture


func _rain_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.disable_receive_shadows = true
	# Fade out drops right in front of the lens, which would otherwise be
	# huge bright smears.
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 0.4
	material.distance_fade_max_distance = 1.6
	return material
