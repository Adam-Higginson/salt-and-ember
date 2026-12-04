@tool
class_name WorldPreview
extends RefCounted
## Shows a look in the editor's 3D views without changing the scene: nothing
## here sets a property on a node or a saved resource, so there is nothing to
## save by accident and nothing to undo.
##
## The environment is a copy put on the editor's cameras; the lights, the sea
## and the wet surfaces are told through the RenderingServer; the painted
## filter hangs off one of the cameras. [method clear] puts every one back.

const FILTER_NAME: String = "SaltEmberPaintedPreview"
const LIGHTS: PackedStringArray = ["sun", "fill", "sky_sun", "moon"]
const SUN_PARAMETERS: PackedStringArray = ["sky_sun_direction", "sun_direction"]
const WETNESS: StringName = &"wetness"

var _cameras: Dictionary[Camera3D, Environment] = {}
var _filters: Array[Node] = []
var _lights: Array[DirectionalLight3D] = []
var _water: Material = null
var _water_set: PackedStringArray = PackedStringArray()
var _wet: bool = false


func is_showing() -> bool:
	return not _cameras.is_empty() or not _lights.is_empty() or _water != null or _wet


## Shows [param look] (may be null) and the painted look [param painted]
## ([method PaintedPicture.settings_of]; empty for none) on [param cameras],
## replacing whatever was shown. [param parts] is [method WorldLooks.parts].
func present(cameras: Array[Camera3D], parts: Dictionary[String, Object], look: WorldLook,
		painted: Dictionary[StringName, Variant]) -> void:
	clear()
	if look == null and painted.is_empty():
		return
	var values: Dictionary[String, Variant] = {}
	if look != null:
		values = look.values
	var found: Object = parts.get("env")
	var base: Environment = found as Environment
	if look != null and look.environment != null:
		base = look.environment
	var environment: Environment = null
	if base != null:
		environment = environment_for(base, values)
		if not painted.is_empty():
			var keep: bool = painted[&"keep_scene_grade"]
			var saturation: float = painted[&"saturation"]
			var overrides: Dictionary[StringName, Variant] = PaintedPicture.grade_overrides(
					environment, saturation, keep)
			for property: StringName in overrides:
				environment.set(property, overrides[property])
	var first: Camera3D = null
	for camera: Camera3D in cameras:
		if camera == null:
			continue
		if first == null:
			first = camera
		_cameras[camera] = camera.environment
		if environment != null:
			camera.environment = environment
	# One filter does every view: it covers the screen of whichever camera
	# draws it, so one on each camera would paint each view several times over.
	if not painted.is_empty() and first != null:
		_hang_filter(first, painted)
	_show_lights(parts, values)
	_show_water(parts, values)
	if values.has("weather:intensity"):
		_wet = true
		var rain: float = values["weather:intensity"]
		RenderingServer.global_shader_parameter_set(WETNESS, rain)


## Puts the views, lights, sea and surfaces back as they were.
func clear() -> void:
	for camera: Camera3D in _cameras:
		if is_instance_valid(camera):
			camera.environment = _cameras[camera]
	_cameras.clear()
	for filter: Node in _filters:
		if is_instance_valid(filter):
			if filter.get_parent() != null:
				filter.get_parent().remove_child(filter)
			filter.free()
	_filters.clear()
	for light: DirectionalLight3D in _lights:
		if is_instance_valid(light):
			RenderingServer.light_set_color(light.get_base(), light.light_color)
			RenderingServer.light_set_param(light.get_base(),
					RenderingServer.LIGHT_PARAM_ENERGY, light.light_energy)
			if light.is_inside_tree():
				RenderingServer.instance_set_transform(light.get_instance(), light.global_transform)
	_lights.clear()
	if _water != null:
		for parameter: String in _water_set:
			RenderingServer.material_set_param(_water.get_rid(), parameter,
					shader_value(_water as ShaderMaterial, parameter))
	_water = null
	_water_set = PackedStringArray()
	if _wet:
		_wet = false
		var setting: Variant = ProjectSettings.get_setting("shader_globals/%s" % WETNESS)
		if setting is Dictionary:
			var global: Dictionary = setting
			RenderingServer.global_shader_parameter_set(WETNESS, global.get("value", 0.0))


## A copy of [param base] with [param values]' [code]env[/code],
## [code]sky[/code] and [code]grade[/code] parts set. The sky and the grade
## are copied too, so the saved resources are never touched.
static func environment_for(base: Environment, values: Dictionary[String, Variant]) -> Environment:
	var environment: Environment = base.duplicate() as Environment
	if environment.sky != null:
		var sky: Sky = environment.sky.duplicate() as Sky
		if sky.sky_material != null:
			sky.sky_material = sky.sky_material.duplicate() as Material
		environment.sky = sky
	var correction: GradientTexture1D = environment.adjustment_color_correction as GradientTexture1D
	if correction != null and correction.gradient != null:
		var copy: GradientTexture1D = correction.duplicate() as GradientTexture1D
		copy.gradient = correction.gradient.duplicate() as Gradient
		environment.adjustment_color_correction = copy
	var sky_material: ShaderMaterial = null
	if environment.sky != null:
		sky_material = environment.sky.sky_material as ShaderMaterial
	for key: String in values:
		var part: String = key.get_slice(":", 0)
		var property: String = key.substr(part.length() + 1)
		match part:
			"env":
				environment.set(property, values[key])
			"sky":
				if sky_material != null:
					sky_material.set_shader_parameter(property, values[key])
			"grade":
				var texture: GradientTexture1D = (environment.adjustment_color_correction
						as GradientTexture1D)
				if texture != null and texture.gradient != null:
					texture.gradient.set(property, values[key])
	# The painted sky and sea follow the sky's sun.
	if values.has("sky_sun:rotation") and sky_material != null:
		var turned: Vector3 = values["sky_sun:rotation"]
		for parameter: String in SUN_PARAMETERS:
			if shader_value(sky_material, parameter) != null:
				sky_material.set_shader_parameter(parameter, toward_sun(turned))
	return environment


## Which way the sun is from a DirectionalLight3D turned by [param rotation].
static func toward_sun(rotation: Vector3) -> Vector3:
	return Basis.from_euler(rotation).z.normalized()


## Where [param light] would be with its rotation set to [param rotation].
static func turned_to(light: Node3D, rotation: Vector3) -> Transform3D:
	var parent: Node3D = light.get_parent_node_3d()
	var above: Transform3D = Transform3D.IDENTITY
	if parent != null and not light.top_level:
		above = parent.global_transform
	var local: Transform3D = Transform3D(
			Basis.from_euler(rotation, light.rotation_order).scaled_local(light.scale),
			light.position)
	return above * local


## [param material]'s [param parameter], or the shader's default where it is
## left unset, or null.
static func shader_value(material: ShaderMaterial, parameter: String) -> Variant:
	if material == null:
		return null
	var value: Variant = material.get_shader_parameter(parameter)
	if value == null and material.shader != null:
		value = RenderingServer.shader_get_parameter_default(material.shader.get_rid(), parameter)
	return value


func _show_lights(parts: Dictionary[String, Object], values: Dictionary[String, Variant]) -> void:
	for part: String in LIGHTS:
		var found: Object = parts.get(part)
		var light: DirectionalLight3D = found as DirectionalLight3D
		if light == null:
			continue
		var changed: bool = false
		if values.has(part + ":light_color"):
			var colour: Color = values[part + ":light_color"]
			RenderingServer.light_set_color(light.get_base(), colour)
			changed = true
		if values.has(part + ":light_energy"):
			var energy: float = values[part + ":light_energy"]
			RenderingServer.light_set_param(light.get_base(),
					RenderingServer.LIGHT_PARAM_ENERGY, energy)
			changed = true
		if values.has(part + ":rotation") and light.is_inside_tree():
			var turned: Vector3 = values[part + ":rotation"]
			RenderingServer.instance_set_transform(light.get_instance(), turned_to(light, turned))
			changed = true
		if changed:
			_lights.append(light)


func _show_water(parts: Dictionary[String, Object], values: Dictionary[String, Variant]) -> void:
	var found: Object = parts.get("water")
	var water: ShaderMaterial = found as ShaderMaterial
	if water == null:
		return
	for key: String in values:
		if not key.begins_with("water:"):
			continue
		var parameter: String = key.trim_prefix("water:")
		RenderingServer.material_set_param(water.get_rid(), parameter, values[key])
		_water_set.append(parameter)
	if values.has("sky_sun:rotation"):
		var turned: Vector3 = values["sky_sun:rotation"]
		for parameter: String in SUN_PARAMETERS:
			if shader_value(water, parameter) != null:
				RenderingServer.material_set_param(water.get_rid(), parameter, toward_sun(turned))
				_water_set.append(parameter)
	if not _water_set.is_empty():
		_water = water


func _hang_filter(camera: Camera3D, painted: Dictionary[StringName, Variant]) -> void:
	var brush: float = painted[&"brush"]
	var filter: MeshInstance3D = PaintedPicture.make_filter("compare_not_equal", brush)
	filter.name = FILTER_NAME
	var material: ShaderMaterial = filter.mesh.surface_get_material(0) as ShaderMaterial
	PaintedPicture.set_screen_params(material, painted)
	PaintedPicture.set_scenery_params(material, painted)
	camera.add_child(filter)
	_filters.append(filter)
