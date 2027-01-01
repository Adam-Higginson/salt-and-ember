@tool
extends RefCounted
## The island sea under the mill, lit by lamps instead of sky.

const OCEAN: ShaderMaterial = preload("res://assets/placeholder/materials/water_dusk.tres")


static func build(host: Node3D, plunge: bool = false) -> void:
	# The same home-water material, with the sky replaced by the light in the cave.
	var surface: ShaderMaterial = OCEAN.duplicate() as ShaderMaterial
	# The shader cuts a hole around the ship. Park that cutout outside the hall.
	var away: Transform3D = Transform3D(Basis.IDENTITY, Vector3(100, 0, 100))
	surface.set_shader_parameter(&"hull_inverse", Projection(away))
	surface.set_shader_parameter(&"reflect_sky", 0.0)
	surface.set_shader_parameter(&"sky_reflection", Color("35586a"))
	surface.set_shader_parameter(&"deep_color", Color("06222f"))
	surface.set_shader_parameter(&"crest_color", Color("1b5a62"))
	surface.set_shader_parameter(&"clear_tint", Color("2c6f72"))
	surface.set_shader_parameter(&"foam_color", Color("8fb4b4"))
	surface.set_shader_parameter(&"edge_foam", 0.45)
	surface.set_shader_parameter(&"edge_foam_width", 0.38)
	surface.set_shader_parameter(&"edge_foam_sun", 0.0)
	surface.set_shader_parameter(&"crest_foam_from", 0.78)
	surface.set_shader_parameter(&"night_glow", 0.22)
	surface.set_shader_parameter(&"glimmer", 0.34)
	surface.set_shader_parameter(&"glitter", 0.0)
	surface.set_shader_parameter(&"sun_path", 0.0)
	surface.set_shader_parameter(&"sky_clouds", 0.0)
	surface.set_shader_parameter(&"lamp_streaks", 0.58)
	surface.set_shader_parameter(&"lamp_streak_width", 0.043)
	surface.set_shader_parameter(&"lamp_reach", 18.0)
	surface.set_shader_parameter(&"paint_wave_length", 2.8)
	surface.set_shader_parameter(&"detail_scale", 0.13)
	surface.set_shader_parameter(&"detail_strength", 0.27)
	if plunge:
		surface.set_shader_parameter(&"paint_waves", 1.24)
		surface.set_shader_parameter(&"paint_wave_length", 1.82)
		surface.set_shader_parameter(&"detail_strength", 0.44)
		surface.set_shader_parameter(&"sky_reflection", Color("285762"))
		surface.set_shader_parameter(&"foam_color", Color("66a4a9"))
		surface.set_shader_parameter(&"glimmer", 0.72)
		surface.set_shader_parameter(&"crest_paint", 0.28)
		surface.set_shader_parameter(&"foam_crisp", 0.14)
		surface.set_shader_parameter(&"lamp_streaks", 0.32)
		surface.set_shader_parameter(&"deep_color", Color("053d47"))
		surface.set_shader_parameter(&"crest_color", Color("217e89"))
		surface.set_shader_parameter(&"edge_foam", 0.07)
		surface.set_shader_parameter(&"night_glow", 0.34)
	var grid: PlaneMesh = PlaneMesh.new()
	grid.size = Vector2(20, 22) if plunge else Vector2(47, 47)
	grid.subdivide_width = 127 if plunge else 223
	grid.subdivide_depth = 127 if plunge else 223
	var pool: Sea = Sea.new()
	pool.name = "MillPool"
	pool.mesh = grid
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.material_override = surface
	pool.position.y = -0.26 if plunge else -2.30
	pool.settings = WaveSettings.new()
	pool.settings.time_scale = 0.74
	pool.settings.layers = [
		_swell(238, 4.3, 0.076, 0.22),
		_swell(114, 2.1, 0.038, 0.14),
		_swell(27, 1.2, 0.021, 0.12),
	]
	host.add_child(pool)
	if not Engine.is_editor_hint():
		_reflect_lamps.call_deferred(pool)


static func _swell(direction: float, length_m: float, height: float, peak: float) -> WaveLayer:
	var layer: WaveLayer = WaveLayer.new()
	layer.direction_degrees = direction
	layer.wavelength = length_m
	layer.amplitude = height
	layer.peak = peak
	return layer


static func _reflect_lamps(pool: Sea) -> void:
	if not is_instance_valid(pool) or not pool.is_inside_tree():
		return
	var lights: LampReflections = LampReflections.new()
	lights.sea = pool
	lights.search = pool.get_parent().get_parent()
	pool.add_child(lights)
	# The workshop lanterns are built directly, outside the island lantern system.
	for source: Node in lights.search.find_children("*", "OmniLight3D", true, false):
		var light: OmniLight3D = source as OmniLight3D
		if light.light_color == Color("ffae56") and not lights.lights.has(light):
			lights.lights.append(light)


## The same dark water in another shape, black and nearly still, for the Gullet's cistern.
static func sheet(host: Node3D, size: Vector2, cuts: int, at: float) -> Sea:
	build(host)
	var pool: Sea = host.get_node(^"MillPool") as Sea
	var grid: PlaneMesh = PlaneMesh.new()
	grid.size = size
	grid.subdivide_width = cuts
	grid.subdivide_depth = cuts
	pool.mesh = grid
	pool.position.y = at
	var surface: ShaderMaterial = pool.material_override as ShaderMaterial
	surface.set_shader_parameter(&"deep_color", Color("020b12"))
	surface.set_shader_parameter(&"crest_color", Color("0a252e"))
	surface.set_shader_parameter(&"clear_tint", Color("0c2a33"))
	surface.set_shader_parameter(&"sky_reflection", Color("0b2029"))
	surface.set_shader_parameter(&"night_glow", 0.1)
	# It lies a hand's breadth under the paving: no swell to wash over it, and no surf.
	surface.set_shader_parameter(&"edge_foam", 0.0)
	surface.set_shader_parameter(&"edge_foam_swell", 0.0)
	surface.set_shader_parameter(&"far_color", Color("06141b"))
	surface.set_shader_parameter(&"clarity", 0.6)
	surface.set_shader_parameter(&"clear_depth", 0.7)
	surface.set_shader_parameter(&"glimmer", 0.1)
	for layer: WaveLayer in pool.settings.layers:
		layer.amplitude *= 0.22
	return pool
