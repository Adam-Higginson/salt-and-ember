class_name PaintedLook
extends Node
## PROTOTYPE (#168): the painted cartoon look from the look-dev cabin, put on
## a whole scene. Add one of these to a scene and it:
## - keeps colours rich where the light lands (Filmic tone mapping, more
##   saturation, light that bounces between nearby surfaces);
## - paints the picture: a painterly filter and ink lines over everything
##   (shaders/painted_filter.gdshader), on whichever camera is in use;
## - draws rigged Meshy characters with the stylised look, so they keep a
##   fine brush and crisp faces, and no one light burns them out;
## - gives the ship clean painted planks.
## F2 switches it on and off while the game runs (debug builds only), to
## compare (F7 and F8 are the debug tools' restart and replay). It leaves the
## scene's own time of day, weather and fog alone.

const STYLE: CharacterStyle = preload("res://data/art/styles/character.tres")
const TOGGLE_KEY: Key = KEY_F2
const WOOD_HUE: float = 0.06
## What a planked surface is given: no grain picture (null is plain white),
## no grain bumps, and more difference between one plank and the next.
const SURFACE: Dictionary[StringName, Variant] = {
	&"albedo_texture": null,
	&"grain_bump": 0.0,
	&"plank_tint": 0.24,
}

## Whether the look is on.
@export var enabled: bool = true:
	set(value):
		enabled = value
		if is_node_ready():
			_apply()
## The scene's environment. Left empty, the first WorldEnvironment in the
## scene is used.
@export var world: WorldEnvironment
## On: the scene's own Environment keeps its tone mapping, saturation and
## glow (it already grades itself, like home waters' dusk), so the look
## doesn't grade twice. [member saturation] then does nothing.
@export var keep_scene_grade: bool = false
@export_group("Picture")
## How much richer colours are than the scene's own grade.
@export_range(0.5, 2.0) var saturation: float = 1.12
## Brush widths in pixels at 1080p: the scenery's, and the characters'.
@export_range(0.0, 8.0) var brush: float = 1.5
@export_range(0.0, 8.0) var character_brush: float = 0.9
## Ink line width in pixels at 1080p, and how dark the line is: 0 draws
## none, the look we chose (#172), shapes told apart by light and colour.
@export_range(0.0, 4.0) var line_width: float = 1.0
@export_range(0.0, 1.0) var line_strength: float = 0.0
## Crisp in front, painted and airy behind: between [member far_start] and
## [member far_end] metres away the brush grows to [member far_brush] times
## its size, and colours ease [member haze_strength] of the way to a paler,
## warmer shade of themselves in [member haze_color].
@export var far_start: float = 4.0
@export var far_end: float = 30.0
@export_range(1.0, 4.0) var far_brush: float = 1.6
@export_range(0.0, 1.0) var haze_strength: float = 0.35
@export var haze_color: Color = Color(1.0, 0.86, 0.72)
## A second, long-range haze for scenes with things far out at sea (#542):
## between [member haze_far_start] and [member haze_far_end] metres colours
## melt [member haze_far_strength] of the way into the sky's horizon colour
## ([member haze_far_color] towards the sun, [member haze_far_color_away] away
## from it, and [member haze_far_color_up] for things up in the sky). The sky
## itself is left alone. 0 strength is none. Near things are as
## [member haze_strength] leaves them.
@export var haze_far_start: float = 0.0
@export var haze_far_end: float = 0.0
@export_range(0.0, 1.0) var haze_far_strength: float = 0.0
@export var haze_far_color: Color = Color(1.0, 0.56, 0.26)
@export var haze_far_color_away: Color = Color(0.6, 0.36, 0.52)
@export var haze_far_color_up: Color = Color(0.5, 0.3, 0.52)
## Things further off than this are painted boldly: see [code]paint_far_*[/code]
## in shaders/painted_filter.gdshader. 0 strokes, 1 brush and 0 tone are none.
@export var paint_far_start: float = 250.0
@export var paint_far_end: float = 420.0
@export_range(0.0, 12.0) var paint_far_strokes: float = 0.0
@export var paint_far_stroke_size: float = 0.008
@export_range(1.0, 4.0) var paint_far_brush: float = 1.0
@export_range(0.0, 0.3) var paint_far_tone: float = 0.0
## The sun the sky paints. Set, the far haze's colours follow the world's sky
## material as it is each frame, so it keeps up with the evening; the three
## colours above are then only what the editor previews.
@export var haze_sky_sun: DirectionalLight3D
## A thin bright rim along the characters' outer edge, on the side towards
## [member rim_toward] on screen (y is down): how strong (0 is none), how
## wide in pixels at 1080p, and its tint. Characters stand out with it,
## the way anime games do it, without an outline.
@export_range(0.0, 1.0) var character_rim: float = 0.7
@export_range(0.0, 8.0) var character_rim_width: float = 3.0
@export var rim_toward: Vector2 = Vector2(-0.6, -0.8)
@export var rim_tint: Color = Color(1.0, 0.85, 0.62)
## Every edge in the scenery brushed: how far the brush is moved, in
## pixels at 1080p (0 is none), by strokes about [member stroke_size]
## metres across and [member stroke_stretch] times longer than wide,
## pinned to the surfaces. Characters have their own (the style's brush).
@export_range(0.0, 8.0) var scenery_strokes: float = 2.0
@export var stroke_size: float = 0.15
@export_range(1.0, 8.0) var stroke_stretch: float = 4.0
## What the scenery's strokes are pinned to: the ship, so they ride with
## it as it sails and rocks. None pins them to the world.
@export var stroke_anchor: Node3D
## How far the brush follows the picture's edges: 0 paints square dabs,
## up to 1 lays each dab along the edge it's on, as an oval up to twice
## as long as it's wide, so strokes follow the forms.
@export_range(0.0, 1.0) var brush_flow: float = 0.6
## How much of the scenery's painting things right in front of you get:
## the brush, its strokes and its flow are this share of their size up
## close, growing to all of it by [member far_end]. Lower keeps near
## things cleaner; 1 paints everything the same.
@export_range(0.0, 1.0) var near_paint: float = 0.4
## Nearer than this many metres, things get only [member near_paint]; the
## painting grows from here to all of it by [member far_end], the way a
## painter keeps the foreground crisp and paints the distance loosely
## (#270: home waters keeps the first dozen metres almost clean).
@export var paint_from: float = 0.0
## How much of the painted colour is laid over the scenery: below 1 some
## of the crisp picture shows through, so the brush softens the textures
## instead of replacing them.
@export_range(0.0, 1.0) var paint_mix: float = 0.8
@export_group("Surfaces")
## How much richer and darker a planked surface's own colour is made, now
## that no grain picture colours it.
@export_range(0.5, 3.0) var surface_saturation: float = 1.55
@export_range(0.2, 1.5) var surface_value: float = 0.74
## How much sharper than usual every texture is drawn (0 is as usual): Godot
## picks a finer copy of each texture than the distance alone would.
@export_range(0.0, 2.0) var texture_sharpness: float = 0.8
@export_group("Characters")
## The brightest any one light may be on a stylised character.
@export_range(0.0, 4.0) var light_cap: float = 0.85

var _filter: MeshInstance3D
## The scenery copy's material, told where [member stroke_anchor] is.
var _scenery_material: ShaderMaterial
## Both copies' materials, told the sky's colours for the far haze.
var _screen_materials: Array[ShaderMaterial] = []
var _style: CharacterStyle
# The look for shelled creatures: two steps of shade, a wet shine, a firmer line.
var _shell_style: CharacterStyle
var _viewport_was: Dictionary[StringName, Variant] = {}
var _was: Dictionary[StringName, Variant] = {}
var _styled: Array[ThirdPartyModel] = []
# Each planked material's own settings, to put back.
var _surfaces_were: Dictionary[ShaderMaterial, Dictionary] = {}


func _ready() -> void:
	_style = STYLE.duplicate() as CharacterStyle
	_style.specular_strength = 0.0
	_shell_style = STYLE.duplicate() as CharacterStyle
	_shell_style.bands = 2
	_shell_style.shadow_softness = 0.03
	_shell_style.specular_strength = 0.3
	_shell_style.specular_size = 0.025
	_shell_style.rim_strength = 0.45
	_shell_style.outline_thickness = 2.6
	_shell_style.outline_max_width = 0.02
	_shell_style.outline_color = Color(0.3, 0.06, 0.07)
	# No outlines in the painted look (#172), shells included.
	_shell_style.outline = false
	if world == null:
		var found: Array[Node] = get_tree().root.find_children("*", "WorldEnvironment", true, false)
		if not found.is_empty():
			world = found[0] as WorldEnvironment
	get_tree().node_added.connect(_on_node_added)
	_apply()


func _process(_delta: float) -> void:
	_follow_the_sky()
	if _scenery_material != null and is_instance_valid(stroke_anchor):
		_scenery_material.set_shader_parameter(&"stroke_space",
				Projection(stroke_anchor.get_global_transform_interpolated().affine_inverse()))


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if OS.is_debug_build() and key != null and key.pressed and not key.echo \
			and key.keycode == TOGGLE_KEY:
		enabled = not enabled


## The far haze's colours and sun, read from the sky as it is now.
func _follow_the_sky() -> void:
	if haze_far_strength <= 0.0 or haze_sky_sun == null or world == null \
			or world.environment == null or world.environment.sky == null:
		return
	var sky: ShaderMaterial = world.environment.sky.sky_material as ShaderMaterial
	if sky == null:
		return
	for material: ShaderMaterial in _screen_materials:
		material.set_shader_parameter(&"haze_far_color", sky.get_shader_parameter(&"horizon_color"))
		material.set_shader_parameter(&"haze_far_color_away",
				sky.get_shader_parameter(&"horizon_away_color"))
		material.set_shader_parameter(&"haze_far_color_up",
				sky.get_shader_parameter(&"mid_color"))
		material.set_shader_parameter(&"haze_far_sun", haze_sky_sun.global_basis.z.normalized())


## How big the scenery's brush is at [param distance] metres, as a share of
## [member brush]: the same sums as the filter shader (how much painting
## it gets, times how much the brush has grown with distance).
func brush_share(distance: float) -> float:
	var paint: float = lerpf(near_paint, 1.0, smoothstep(paint_from, far_end, distance))
	return paint * lerpf(1.0, far_brush, smoothstep(far_start, far_end, distance))


## Draws the light line round people at [param share] of its strength. It is laid
## over the finished picture, so it shows straight through a bank of fog.
func rim_people(share: float) -> void:
	if _screen_materials.size() > 1:
		_screen_materials[1].set_shader_parameter(&"silhouette_rim", character_rim * share)


func _apply() -> void:
	_apply_sharpness()
	_apply_environment()
	if enabled and _filter == null:
		_filter = PaintedPicture.make_filter("compare_not_equal", brush)
		# The shader draws in screen space. Keep the quad with this scene:
		# a temporary camera can be freed before the next process tick.
		add_child(_filter)
		_filter.add_child(PaintedPicture.make_filter("compare_equal", character_brush))
		var screens: Array[MeshInstance3D] = [_filter, _filter.get_child(0) as MeshInstance3D]
		var settings: Dictionary[StringName, Variant] = PaintedPicture.settings_of(self)
		for screen: MeshInstance3D in screens:
			var material: ShaderMaterial = screen.mesh.surface_get_material(0) as ShaderMaterial
			PaintedPicture.set_screen_params(material, settings)
			_screen_materials.append(material)
		# Brushed edges only on the scenery's copy.
		var scenery: ShaderMaterial = screens[0].mesh.surface_get_material(0) as ShaderMaterial
		_scenery_material = scenery
		PaintedPicture.set_scenery_params(scenery, settings)
		# The rim is only on the characters' copy.
		var people: ShaderMaterial = screens[1].mesh.surface_get_material(0) as ShaderMaterial
		people.set_shader_parameter(&"silhouette_rim", character_rim)
		people.set_shader_parameter(&"rim_width", character_rim_width)
		people.set_shader_parameter(&"rim_toward", rim_toward)
		people.set_shader_parameter(&"rim_tint", rim_tint)
	if _filter != null:
		_filter.visible = enabled
	_apply_surfaces()
	if enabled:
		for found: Node in get_tree().root.find_children("*", "ThirdPartyModel", true, false):
			_on_node_added(found)
	else:
		for model: ThirdPartyModel in _styled:
			if is_instance_valid(model):
				model.style = null
		_styled.clear()


# Every texture in the picture is drawn from a finer copy, with the sharpest
# filtering at glancing angles.
func _apply_sharpness() -> void:
	var viewport: Viewport = get_viewport()
	if not enabled:
		for property: StringName in _viewport_was:
			viewport.set(property, _viewport_was[property])
		_viewport_was.clear()
		return
	var sharper: Dictionary[StringName, Variant] = {
		&"texture_mipmap_bias": -texture_sharpness,
		&"anisotropic_filtering_level": Viewport.ANISOTROPY_16X,
	}
	for property: StringName in sharper:
		if not _viewport_was.has(property):
			_viewport_was[property] = viewport.get(property)
		viewport.set(property, sharper[property])


# Planked surfaces (the wet_surface shader) lose their blurred grain picture
# and its bumps, and each plank gets more of its own shade.
func _apply_surfaces() -> void:
	if not enabled:
		for material: ShaderMaterial in _surfaces_were:
			var was: Dictionary = _surfaces_were[material]
			for parameter: StringName in was:
				material.set_shader_parameter(parameter, was[parameter])
		_surfaces_were.clear()
		return
	var materials: Array[ShaderMaterial] = []
	for found: Node in get_tree().root.find_children("*", "SurfaceSpace", true, false):
		materials.append_array((found as SurfaceSpace).materials)
	for found: Node in get_tree().root.find_children("*", "ThirdPartyTexture", true, false):
		# Only shader materials: a plain material (a painting's paper) has no planks.
		var shaded: ShaderMaterial = (found as ThirdPartyTexture).material as ShaderMaterial
		if shaded != null:
			materials.append(shaded)
	for material: ShaderMaterial in materials:
		if material == null or _surfaces_were.has(material):
			continue
		var was: Dictionary = {}
		for parameter: StringName in SURFACE:
			was[parameter] = material.get_shader_parameter(parameter)
			material.set_shader_parameter(parameter, SURFACE[parameter])
		# The grain picture also made the surface darker and browner: give
		# its own colour that richness.
		var colour: Variant = material.get_shader_parameter(&"albedo")
		if colour is Color:
			var own: Color = colour
			was[&"albedo"] = own
			# Yellowish browns lean towards a warmer, redder wood.
			var hue: float = own.h
			if hue > 0.03 and hue < 0.16:
				hue = lerpf(hue, WOOD_HUE, 0.6)
			material.set_shader_parameter(&"albedo", Color.from_hsv(hue,
					minf(own.s * surface_saturation, 1.0), own.v * surface_value, own.a))
		_surfaces_were[material] = was


func _apply_environment() -> void:
	if world == null or world.environment == null:
		return
	var env: Environment = world.environment
	if not enabled:
		for property: StringName in _was:
			env.set(property, _was[property])
		_was.clear()
		return
	var overrides: Dictionary[StringName, Variant] = PaintedPicture.grade_overrides(
			env, saturation, keep_scene_grade)
	for property: StringName in overrides:
		_override(env, property, overrides[property])


func _override(env: Environment, property: StringName, value: Variant) -> void:
	if not _was.has(property):
		_was[property] = env.get(property)
	env.set(property, value)


# Rigged Meshy models are characters: draw them stylised.
func _on_node_added(node: Node) -> void:
	var model: ThirdPartyModel = node as ThirdPartyModel
	if model == null or not enabled or _styled.has(model):
		return
	_styled.append(model)
	if not model.dressed.is_connected(_on_dressed):
		model.dressed.connect(_on_dressed.bind(model))
	# It can be gone again before the end of the frame, so ask by its id.
	_dress_later.call_deferred(model.get_instance_id())


func _dress_later(id: int) -> void:
	var model: ThirdPartyModel = instance_from_id(id) as ThirdPartyModel
	if model != null:
		_on_dressed(model.model != null, model)


# Whether [param model] is a creature with a shell: a [Crab]'s model.
func _is_shelled(model: ThirdPartyModel) -> bool:
	var node: Node = model.get_parent()
	while node != null:
		if node is Crab:
			return true
		node = node.get_parent()
	return false


func _on_dressed(shown: bool, model: ThirdPartyModel) -> void:
	if not shown or not enabled or model.model == null:
		return
	if model.model.find_children("*", "Skeleton3D", true, false).is_empty():
		return
	var shelled: bool = _is_shelled(model)
	if model.style == null:
		model.style = _shell_style if shelled else _style
		return
	for found: Node in model.model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = found as MeshInstance3D
		mesh_node.set_instance_shader_parameter(&"light_cap", light_cap)
		if shelled:
			var box: AABB = mesh_node.get_aabb()
			mesh_node.set_instance_shader_parameter(&"ball_form", 0.85)
			mesh_node.set_instance_shader_parameter(&"ball_centre", box.get_center())
			mesh_node.set_instance_shader_parameter(&"ball_radius", box.get_longest_axis_size() * 0.5)
			mesh_node.set_instance_shader_parameter(&"shell", 1.0)
		if model.outfit != null:
			mesh_node.set_instance_shader_parameter(&"round_form", 0.75)
