@tool
class_name PaintedPicture
extends RefCounted
## The two parts of [PaintedLook] that don't need a running scene: the filter
## over the screen and the richer grade. [code]@tool[/code], so the editor
## workspace can preview the look from the same sums the game uses.

const FILTER: Shader = preload("res://shaders/painted_filter.gdshader")
const LOOK: String = "res://scripts/art/painted_look.gd"
## When the filter draws among see-through things: early, so they draw over
## it, as it repaints the screen from a copy taken before any of them.
const FILTER_PRIORITY: int = -100
## The [PaintedLook] settings the picture is made from.
const SETTINGS: Array[StringName] = [
	&"saturation", &"keep_scene_grade", &"brush", &"line_width", &"line_strength", &"far_start",
	&"far_end", &"far_brush", &"haze_strength", &"haze_color", &"brush_flow",
	&"scenery_strokes", &"near_paint", &"paint_from", &"paint_mix", &"stroke_size",
	&"stroke_stretch", &"haze_far_start", &"haze_far_end", &"haze_far_strength",
	&"paint_far_start", &"paint_far_end", &"paint_far_strokes",
	&"paint_far_stroke_size", &"paint_far_brush", &"paint_far_tone",
	&"haze_far_color", &"haze_far_color_away", &"haze_far_color_up",
]


## The settings of the [PaintedLook] [param look], or the look's own defaults
## where there is none. Read by name, so it works on the editor's stand-ins.
static func settings_of(look: Node = null) -> Dictionary[StringName, Variant]:
	var found: Dictionary[StringName, Variant] = {}
	var script: Script = load(LOOK) as Script
	for setting: StringName in SETTINGS:
		found[setting] = look.get(setting) if look != null else script.get_property_default_value(
				setting)
	return found


## What both copies of the filter are told.
static func set_screen_params(material: ShaderMaterial,
		settings: Dictionary[StringName, Variant]) -> void:
	for setting: StringName in [&"line_width", &"line_strength", &"far_start", &"far_end",
			&"far_brush", &"haze_strength", &"haze_color", &"brush_flow", &"haze_far_start",
			&"haze_far_end", &"haze_far_strength", &"haze_far_color", &"haze_far_color_away",
			&"haze_far_color_up",
			&"paint_far_start", &"paint_far_end", &"paint_far_strokes",
			&"paint_far_stroke_size", &"paint_far_brush", &"paint_far_tone"]:
		material.set_shader_parameter(setting, settings[setting])


## What only the scenery's copy is told: brushed edges.
static func set_scenery_params(material: ShaderMaterial,
		settings: Dictionary[StringName, Variant]) -> void:
	material.set_shader_parameter(&"stroke_jitter", settings[&"scenery_strokes"])
	for setting: StringName in [&"near_paint", &"paint_from", &"paint_mix", &"stroke_size",
			&"stroke_stretch"]:
		material.set_shader_parameter(setting, settings[setting])


## A quad over the whole screen that paints the picture. [param compare] is
## the stencil test it's drawn under: "compare_equal" covers stylised
## characters only, "compare_not_equal" everything else.
static func make_filter(compare: String, brush_size: float) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var shader: Shader = Shader.new()
	shader.code = FILTER.code.replace("// STENCIL", "stencil_mode read, %s, 1;" % compare)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"brush_size", brush_size)
	# Before everything see-through (rain, glass, light shafts), which the
	# filter can't see and would otherwise paint over.
	material.render_priority = FILTER_PRIORITY
	quad.material = material
	var screen: MeshInstance3D = MeshInstance3D.new()
	screen.name = "PaintedFilter"
	screen.mesh = quad
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Never culled: the shader puts it over the whole screen.
	screen.extra_cull_margin = 16384.0
	return screen


## What the look overrides in [param env]'s grade (property to value): richer
## colours, light that bounces between nearby surfaces, and only lamps and
## flames blooming. [param keep_scene_grade] leaves a scene that grades itself
## alone, but for the bounced light.
static func grade_overrides(env: Environment, saturation: float,
		keep_scene_grade: bool) -> Dictionary[StringName, Variant]:
	var found: Dictionary[StringName, Variant] = {}
	if not keep_scene_grade:
		# Filmic keeps bright colours saturated; AgX fades them towards white.
		found[&"tonemap_mode"] = Environment.TONE_MAPPER_FILMIC
		found[&"tonemap_white"] = 5.0
		found[&"adjustment_enabled"] = true
		found[&"adjustment_saturation"] = env.adjustment_saturation * saturation
	# Light bounces between nearby surfaces: lantern light warms the wood
	# around it. (SDFGI would do more, but it can't follow a moving ship.)
	found[&"ssil_enabled"] = true
	found[&"ssil_radius"] = 2.5
	found[&"ssil_intensity"] = 1.2
	found[&"ssao_light_affect"] = 0.0
	if keep_scene_grade:
		return found
	# Only lamps and flames bloom, not every pale thing a lamp shines on.
	found[&"glow_bloom"] = 0.02
	found[&"glow_intensity"] = 0.7
	found[&"glow_hdr_threshold"] = 1.3
	return found
