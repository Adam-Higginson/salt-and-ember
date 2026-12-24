extends MultiMeshInstance3D
## A pale front of fog that comes rolling in low over the ground. [method lay]
## says where it starts and which way it goes; then move [member come] on, in
## metres, and [member thick] from 0 to 1. It follows the lie of the land, needs
## no art, and does nothing by itself, so a tween can own it.

const SHADER: Shader = preload("res://shaders/fog_front.gdshader")
## Ground heights read along it and across it.
const GRID: Vector2i = Vector2i(40, 16)

## How far its lip has come from where it started, in metres.
var come: float = 0.0:
	set(value):
		come = value
		_ink.set_shader_parameter(&"come", come)
## How much of it there is, 0 to 1.
var thick: float = 0.0:
	set(value):
		thick = value
		visible = thick > 0.001
		_ink.set_shader_parameter(&"thick", thick)

var _ink: ShaderMaterial = ShaderMaterial.new()


func _init() -> void:
	_ink.shader = SHADER
	# Over the sea and the night's haze, and under the ring at the stone.
	_ink.render_priority = 5
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false


## Lays it out from the middle of its starting line, [param origin], to go
## [param heading]. It's [param width] metres across, [param tail] deep behind
## the lip, about [param high] tall, and has ground under it for [param run]
## metres. More [param puffs] fill a bigger one.
func lay(origin: Vector3, heading: Vector3, width: float, run: float, ground: Terrain3D,
		tail: float = 6.0, high: float = 1.0, puffs: int = 130) -> void:
	var way: Vector3 = Vector3(heading.x, 0.0, heading.z).normalized()
	var side: Vector3 = Vector3(-way.z, 0.0, way.x)
	var land: Image = Image.create_empty(GRID.x, GRID.y, false, Image.FORMAT_RF)
	for x: int in GRID.x:
		for y: int in GRID.y:
			var spot: Vector3 = origin + way * lerpf(-tail, run, (x + 0.5) / GRID.x) \
					+ side * ((y + 0.5) / GRID.y - 0.5) * width
			land.set_pixel(x, y, Color(GroundSnap.height_or_sea(ground, spot.x, spot.z), 0, 0))
	var said: Dictionary[StringName, Variant] = {
		&"origin": origin, &"heading": way, &"width": width, &"run": run, &"tail": tail,
		&"high": high, &"heights": ImageTexture.create_from_image(land),
	}
	for dial: StringName in said:
		_ink.set_shader_parameter(dial, said[dial])
	material_override = _ink
	var far: float = maxf(width, run + tail) + 2.0
	custom_aabb = AABB(origin - Vector3(far, 6.0, far), Vector3(far * 2.0, 12.0, far * 2.0))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = PlaneMesh.new()
	multimesh.instance_count = puffs
	var luck: RandomNumberGenerator = RandomNumberGenerator.new()
	luck.seed = 771
	for i: int in puffs:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		# Most of it is up at the lip.
		multimesh.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0),
				pow(luck.randf(), 1.7), luck.randf(), luck.randf_range(0.55, 1.15)))


## Lights it from [param lamp], as strongly as [param glow].
func watch(lamp: Vector3, glow: float) -> void:
	_ink.set_shader_parameter(&"lamp", lamp)
	_ink.set_shader_parameter(&"glow", glow)
