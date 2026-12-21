extends GameTestSuite
## The far sea melts into the sky by painting the sky's own horizon colours,
## held in the water's material and in each evening look (#542). If the two
## drift apart, the horizon turns back into a hard line, so they're checked
## here. (The sky colours the water mirrors are its own, a deeper navy.)

const SKY: String = "res://data/art/skies/home_dusk_sky.tres"
const WATER: String = "res://assets/placeholder/materials/water_dusk.tres"
const LOOKS: String = "res://data/art/evening"
## The sky shader's colour, and the water's colour that must be the same.
const PAIRS: Dictionary[String, String] = {
	"horizon_color": "horizon_haze_color",
	"horizon_away_color": "horizon_haze_color_away",
}


func test_the_horizon_haze_paints_the_skys_horizon_at_dusk() -> void:
	for sky_name: String in PAIRS:
		var sky: Color = _dusk(SKY, sky_name)
		var water: Color = _dusk(WATER, PAIRS[sky_name])
		assert_bool(water.is_equal_approx(sky)) \
				.override_failure_message("dusk: water %s is %s, the sky's %s is %s"
						% [PAIRS[sky_name], water, sky_name, sky]) \
				.is_true()


func test_the_horizon_haze_paints_the_skys_horizon_at_each_evening_step() -> void:
	var files: PackedStringArray = ResourceLoader.list_directory(LOOKS)
	# All pre-dusk steps and the separate lamplit walk after the speech.
	assert_int(files.size()).is_equal(EveningLight.DUSK + 1)
	for file: String in files:
		var look: EveningLook = _fresh(LOOKS.path_join(file)) as EveningLook
		for sky_name: String in PAIRS:
			var water_name: String = PAIRS[sky_name]
			# Whatever a look leaves out is as it is at dusk.
			var sky: Color = look.values.get("sky:" + sky_name, _dusk(SKY, sky_name))
			var water: Color = look.values.get("water:" + water_name, _dusk(WATER, water_name))
			assert_bool(water.is_equal_approx(sky)) \
					.override_failure_message("%s: water %s is %s, the sky's %s is %s"
							% [look.label, water_name, water, sky_name, sky]) \
					.is_true()


# A copy straight from the file: the evening light writes to the shared one.
func _fresh(path: String) -> Resource:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)


func _dusk(path: String, parameter: String) -> Color:
	var material: ShaderMaterial = _fresh(path) as ShaderMaterial
	var value: Color = material.get_shader_parameter(parameter)
	return value
