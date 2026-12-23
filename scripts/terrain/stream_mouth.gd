@tool
class_name StreamMouth
extends MeshInstance3D
## The white water where the home stream's last fall strikes the sea: a round
## of foam that spreads from the foot of the fall, breaks into lace and is
## gone, riding the swell ([code]stream_mouth.gdshader[/code]).

const SHADER: Shader = preload("res://shaders/stream_mouth.gdshader")
const RINGS: int = 14
const SPOKES: int = 40

var _look: ShaderMaterial = ShaderMaterial.new()
var _sea: Sea = null


## Lays the foam [param reach] metres round where this node stands. It rides
## [param swell] of the waves: less where the sea is sheltered.
func build(reach: float, swell: float = 1.0) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS + 1:
		var share: float = float(ring) / RINGS
		for spoke: int in SPOKES + 1:
			var turn: float = TAU * spoke / SPOKES
			tool.set_uv(Vector2(cos(turn), sin(turn)) * share)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(cos(turn), 0.0, sin(turn)) * reach * share)
			if ring > 0 and spoke > 0:
				var here: int = ring * (SPOKES + 1) + spoke
				var inner: int = here - SPOKES - 1
				for index: int in [inner - 1, inner, here - 1, inner, here, here - 1]:
					tool.add_index(index)
	mesh = tool.commit()
	_look.shader = SHADER
	_look.set_shader_parameter(&"foam", Waterfall.FOAM)
	_look.set_shader_parameter(&"swell", swell)
	# Over the sea, which is see-through too.
	_look.render_priority = 1
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The waves lift it out of its own flat box.
	extra_cull_margin = 2.0


func _process(_delta: float) -> void:
	if not is_instance_valid(_sea):
		_sea = get_tree().get_first_node_in_group(&"sea") as Sea
	if _sea != null:
		_sea.apply_waves_to(_look)
		_look.set_shader_parameter(&"sea_level", _sea.global_position.y)
