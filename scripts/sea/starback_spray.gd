extends MultiMeshInstance3D
## Mist, splashes and runoff in one draw. Each column of the floating-point
## texture is a point along the flukes, each row one frame of the baked dive.

const Edge := preload("res://scripts/sea/starback_edge.gd")
const BAKE: String = "res://assets/third_party/tripo/starback/flukes.tres"
const SPRAY: Shader = preload("res://shaders/starback_spray.gdshader")
const MIST: int = 500
const SPLASH: int = 910
const TRAIL: int = 27

var _sea: Sea
var _material: ShaderMaterial = ShaderMaterial.new()
var _has_edge: bool = false


func prepare(surface: Sea) -> void:
	_sea = surface
	_material.shader = SPRAY
	_material.render_priority = 4
	_material.set_shader_parameter(&"mist_count", MIST)
	_material.set_shader_parameter(&"splash_count", SPLASH)
	_material.set_shader_parameter(&"first_frame", Edge.FIRST)
	if ResourceLoader.exists(BAKE):
		var edge: Edge = load(BAKE) as Edge
		var rows: int = floori(float(edge.points.size()) / Edge.WIDTH)
		var image: Image = Image.create_from_data(Edge.WIDTH, rows, false, Image.FORMAT_RGBF,
				edge.points.to_byte_array())
		_material.set_shader_parameter(&"flukes", ImageTexture.create_from_image(image))
		_has_edge = true
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-10, -4, -24), Vector3(20, 18, 48))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	# One stream and one loose droplet per sample.
	multimesh.instance_count = MIST + SPLASH + 2 * Edge.WIDTH * TRAIL
	multimesh.visible_instance_count = 0
	for i: int in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)


func draw_at(seconds: float) -> void:
	if seconds < 3.9 or seconds > 17.7 or (seconds > 12.1 and seconds < 12.4):
		visible = false
		return
	visible = true
	_sea.apply_waves_to(_material)
	_material.set_shader_parameter(&"sea_level", _sea.global_position.y)
	_material.set_shader_parameter(&"seconds", seconds)
	var draining: bool = _has_edge and seconds >= 12.4
	multimesh.visible_instance_count = multimesh.instance_count if draining else MIST + SPLASH
