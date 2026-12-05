extends GameTestSuite
## Tests for the painted dusk (home waters' sky, grade and water). The sea
## shader is shared with the night scenes (the Grave, the ship's sea), so its
## dusk dials must all default to "off" and the night material must not set
## them; and home waters must use the dusk resources.

const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")
const CLEAR_SHADER: Shader = preload("res://shaders/water_clear.gdshader")
## The body both water shaders share, where the uniforms and their defaults are.
const WATER_BODY: String = "res://shaders/water.gdshaderinc"
const NIGHT_WATER: ShaderMaterial = preload("res://assets/placeholder/materials/water.tres")
const DUSK_WATER: ShaderMaterial = preload("res://assets/placeholder/materials/water_dusk.tres")
const HOME_SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const HOME_DUSK: Environment = preload("res://data/art/environments/home_dusk.tres")
## How far you see the island from when rowing in, and the buoy from the
## jetty, in metres.
const ISLAND_VIEW: float = 80.0
const BUOY_VIEW: float = 160.0
## The dusk dials: each one's default must switch its effect off.
const DUSK_DIALS: Array[StringName] = [
	&"reflect_sky", &"glitter", &"far_blend", &"foam_crisp", &"paint_waves",
	&"reflection_bands", &"reflection_floor", &"sun_path", &"sky_clouds",
	&"crest_paint", &"crest_sun", &"self_shade",
]


func test_the_water_shaders_dusk_dials_default_to_off() -> void:
	# A shader's defaults live in its code, so read them from there.
	for dial: StringName in DUSK_DIALS:
		assert_str(_default_of(dial)).is_equal("0.0")
	# Same Fresnel power and engine specular as before the dusk work.
	assert_str(_default_of(&"fresnel_power")).is_equal("4.0")
	assert_str(_default_of(&"sky_specular")).is_equal("0.5")


func test_the_night_water_leaves_the_dusk_dials_off() -> void:
	# Godot writes a shader's defaults into a material when it saves, so a dial
	# may be stored, but only at the value that switches it off.
	for dial: StringName in DUSK_DIALS:
		assert_float(_night_value(dial)).is_equal(0.0)
	assert_float(_night_value(&"fresnel_power")).is_equal(4.0)
	assert_float(_night_value(&"sky_specular")).is_equal(0.5)


func test_the_dusk_water_turns_them_on() -> void:
	for dial: StringName in DUSK_DIALS:
		assert_float(DUSK_WATER.get_shader_parameter(dial)).is_greater(0.0)


func test_the_night_water_stays_opaque() -> void:
	assert_object(NIGHT_WATER.shader).is_same(WATER_SHADER)
	# Only the clear shader reads the screen (which would make it see-through).
	assert_str(WATER_SHADER.code).not_contains("CLEAR_WATER")
	assert_str(WATER_SHADER.code).contains("depth_draw_opaque")
	assert_object(NIGHT_WATER.get_shader_parameter(&"clarity")).is_null()
	var body: String = FileAccess.get_file_as_string(WATER_BODY)
	var clear_part: int = body.find("#ifdef CLEAR_WATER")
	assert_int(clear_part).is_greater(0)
	assert_int(body.find("hint_screen_texture")).is_greater(clear_part)


func test_contact_foam_is_only_in_the_clear_water() -> void:
	# The night sea can't read depth, so it has none of the contact foam
	# (#259): its dials and the depth search are inside the CLEAR_WATER part.
	var body: String = FileAccess.get_file_as_string(WATER_BODY)
	var clear_part: int = body.find("#ifdef CLEAR_WATER")
	var clear_end: int = body.find("#endif", clear_part)
	assert_int(body.find("uniform float edge_foam")).is_between(clear_part, clear_end)
	assert_int(body.find("float contact_gap(")).is_between(clear_part, clear_end)
	assert_object(NIGHT_WATER.get_shader_parameter(&"edge_foam")).is_null()
	assert_float(DUSK_WATER.get_shader_parameter(&"edge_foam")).is_greater(0.0)
	# Every use of it in the fragment is fenced off too.
	var at: int = body.find("edge_foam", clear_end)
	while at >= 0:
		var fence: int = body.rfind("#ifdef CLEAR_WATER", at)
		var closed: int = body.rfind("#endif", at)
		assert_int(fence).is_greater(closed)
		at = body.find("edge_foam", at + 1)


func test_lamp_streaks_are_only_in_the_clear_water() -> void:
	# The lamps' warm streaks (#274) are drawn by the dusk water alone: the
	# night water's shader has none of their code, every mention of them in
	# the shared body is inside a CLEAR_WATER part, and the night material
	# sets none of their dials.
	assert_str(WATER_SHADER.code).not_contains("lamp")
	var body: String = FileAccess.get_file_as_string(WATER_BODY)
	var at: int = body.find("lamp_")
	assert_int(at).is_greater(0)
	while at >= 0:
		var fence: int = body.rfind("#ifdef CLEAR_WATER", at)
		var closed: int = body.rfind("#endif", at)
		assert_int(fence).is_greater(closed)
		at = body.find("lamp_", at + 1)
	for dial: StringName in [&"lamp_count", &"lamp_streaks", &"lamp_spot", &"lamp_color"]:
		assert_object(NIGHT_WATER.get_shader_parameter(dial)).is_null()
	assert_str(_default_of(&"lamp_streaks")).is_equal("0.0")
	assert_str(_default_of(&"lamp_count")).is_equal("0")
	assert_float(DUSK_WATER.get_shader_parameter(&"lamp_streaks")).is_greater(0.0)


func test_the_dusk_water_is_a_little_see_through() -> void:
	assert_object(DUSK_WATER.shader).is_same(CLEAR_SHADER)
	assert_str(CLEAR_SHADER.code).contains("#define CLEAR_WATER")
	var clarity: float = DUSK_WATER.get_shader_parameter(&"clarity")
	assert_float(clarity).is_greater(0.0)
	assert_float(clarity).is_less(1.0)


func test_the_haze_stays_light_and_cool_and_warms_towards_the_sun() -> void:
	# The haze (#275) is the dusk's own fog, thickened a touch and warmed
	# towards the sun; it must keep the #247 look: thin, indigo, the island
	# and the buoy clear.
	assert_bool(HOME_DUSK.fog_enabled).is_true()
	assert_int(HOME_DUSK.fog_mode).is_equal(Environment.FOG_MODE_EXPONENTIAL)
	assert_float(HOME_DUSK.fog_density).is_between(0.0008, 0.002)
	assert_float(HOME_DUSK.fog_sun_scatter).is_between(0.05, 0.3)
	assert_float(HOME_DUSK.fog_aerial_perspective).is_between(0.3, 0.8)
	assert_float(HOME_DUSK.fog_sky_affect).is_less_equal(0.25)
	var tint: Color = HOME_DUSK.fog_light_color
	assert_float(tint.b).is_greater(tint.r)
	assert_float(tint.b).is_greater(tint.g)


func test_the_haze_leaves_the_island_and_the_buoy_clear() -> void:
	# Exponential fog: the share of the haze in front of something so far away.
	var island: float = 1.0 - exp(-HOME_DUSK.fog_density * ISLAND_VIEW)
	var buoy: float = 1.0 - exp(-HOME_DUSK.fog_density * BUOY_VIEW)
	assert_float(island).is_less(0.1)
	assert_float(buoy).is_less(0.25)


func test_home_waters_uses_the_dusk_environment_and_sea() -> void:
	var runner: GdUnitSceneRunner = scene_runner(HOME_SCENE)
	var beat: HomeWaters = runner.scene() as HomeWaters
	var env: Environment = beat.world.environment
	var sky: Sky = env.sky
	assert_object(sky).is_not_null()
	var material: ShaderMaterial = sky.sky_material as ShaderMaterial
	assert_str(material.shader.resource_path).is_equal("res://shaders/painted_sky.gdshader")
	# Drifting clouds only need the ambient light updating slowly.
	assert_int(sky.process_mode).is_equal(Sky.PROCESS_MODE_INCREMENTAL)
	# The raymarched cumulus are drawn at half resolution, cut from two 3D noises.
	assert_str(material.shader.code).contains("render_mode use_half_res_pass;")
	assert_object(material.get_shader_parameter(&"cloud_shape")).is_instanceof(NoiseTexture3D)
	assert_object(material.get_shader_parameter(&"cloud_puffs")).is_instanceof(NoiseTexture3D)
	var sea: MeshInstance3D = beat.sea
	assert_object(sea.material_override).is_same(DUSK_WATER)


# The text after "=" on the water shaders' (shared body's) "uniform <type> <name> ... = <value>;".
# What the night water sets, or the shader's default where it sets nothing.
func _night_value(uniform_name: StringName) -> float:
	var stored: Variant = NIGHT_WATER.get_shader_parameter(uniform_name)
	if stored == null:
		return _default_of(uniform_name).to_float()
	var number: float = stored
	return number


func _default_of(uniform_name: StringName) -> String:
	var pattern: RegEx = RegEx.create_from_string(
			"uniform\\s+\\w+\\s+" + String(uniform_name) + "\\b[^=;]*=\\s*([^;]+);")
	var found: RegExMatch = pattern.search(FileAccess.get_file_as_string(WATER_BODY))
	assert_object(found).is_not_null()
	return found.get_string(1).strip_edges()
