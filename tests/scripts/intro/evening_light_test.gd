extends GameTestSuite
## Tests for EveningLight (#298): the home island's light steps from sunset
## to dusk only when it's told to, eases each step, lights the lamps up the
## path at the end, and ends exactly on the dusk home waters is built with.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const WATER: String = "res://assets/placeholder/materials/water_dusk.tres"
const SKY: String = "res://data/art/skies/home_dusk_sky.tres"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _light: EveningLight = null


func before_test() -> void:
	_clear_the_errand()
	Game.quests.start(&"home_errand")


func after_test() -> void:
	_clear_the_errand()


func _clear_the_errand() -> void:
	Game.dialogue.reset()


## Home waters, starting on the jetty after the title (so at sunset) when
## [param on_the_jetty], or rowing at dusk as before when not.
func _open(on_the_jetty: bool = true) -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = on_the_jetty
	(root.get_node(^"Walk") as HomeWalk).boarding_seconds = 0.3
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_light = root.get_node(^"EveningLight") as EveningLight
	await physics_ticks(_runner, 2)


func _assert_dusk_exactly() -> void:
	for key: String in _light.keys():
		assert_that(_light.value_now(key)).override_failure_message(
				"%s is %s, not dusk's %s" % [key, _light.value_now(key), _light.dusk_value(key)]) \
				.is_equal(_light.dusk_value(key))
	var water: ShaderMaterial = (_world.get_node(^"SeaSurface") as GeometryInstance3D) \
			.material_override as ShaderMaterial
	var dusk_water: ShaderMaterial = load(WATER) as ShaderMaterial
	assert_object(water).is_same(dusk_water)
	for lantern: Lantern in _light.lanterns():
		assert_bool(lantern.lit).is_true()
		assert_float(lantern.flame_burning()).is_equal(1.0)


# --- The blend, on its own ---

func test_numbers_colours_and_vectors_blend() -> void:
	var number: float = EveningLight.blend(1.0, 3.0, 0.25)
	assert_float(number).is_equal_approx(1.5, 0.0001)
	var colour: Color = EveningLight.blend(Color.BLACK, Color.WHITE, 0.5)
	assert_float(colour.r).is_equal_approx(0.5, 0.0001)
	var vector: Vector3 = EveningLight.blend(Vector3.ZERO, Vector3(2, 4, 6), 0.5)
	assert_vector(vector).is_equal_approx(Vector3(1, 2, 3), Vector3.ONE * 0.0001)
	var ramp: PackedColorArray = EveningLight.blend(PackedColorArray([Color.BLACK, Color.RED]),
			PackedColorArray([Color.WHITE, Color.BLUE]), 1.0)
	assert_that(ramp[1]).is_equal(Color.BLUE)


func test_lamps_light_one_after_another() -> void:
	var count: int = 13
	for i: int in count:
		assert_float(EveningLight.lamp_level(0.0, i, count, 0.3)).is_equal(0.0)
		assert_float(EveningLight.lamp_level(1.0, i, count, 0.3)).is_equal(1.0)
	# Partway, the lamp by the jetty is lit and the top of the path isn't yet.
	assert_float(EveningLight.lamp_level(0.4, 0, count, 0.3)).is_equal(1.0)
	assert_float(EveningLight.lamp_level(0.4, count - 1, count, 0.3)).is_equal(0.0)
	var before: float = 2.0
	for i: int in count:
		var level: float = EveningLight.lamp_level(0.5, i, count, 0.3)
		assert_float(level).is_less_equal(before)
		before = level


func test_each_errand_done_is_a_step_in_any_order() -> void:
	assert_int(EveningLight.step_for(0)).is_equal(EveningLight.SUNSET)
	assert_int(EveningLight.step_for(1)).is_equal(EveningLight.SUNSET)
	assert_int(EveningLight.step_for(2)).is_equal(EveningLight.LOW_SUN)
	assert_int(EveningLight.step_for(3)).is_equal(EveningLight.SINKING)
	assert_int(EveningLight.step_for(4)).is_equal(EveningLight.LAST_LIGHT)
	assert_int(EveningLight.step_for(5)).is_equal(EveningLight.DUSK)
	# The stew and the boat are stages too: the light stays at dusk.
	assert_int(EveningLight.step_for(6)).is_equal(EveningLight.DUSK)
	assert_int(EveningLight.step_for(7)).is_equal(EveningLight.DUSK)


# --- In home waters ---

func test_rowing_from_the_start_is_dusk_as_built() -> void:
	await _open(false)
	assert_bool(_light.is_dusk()).is_true()
	_assert_dusk_exactly()


func test_on_the_jetty_it_starts_at_sunset_with_the_lamps_out() -> void:
	await _open()
	assert_float(_light.evening).is_equal(float(EveningLight.SUNSET))
	var sunset: EveningLook = _light.looks[EveningLight.SUNSET]
	var sun: DirectionalLight3D = _world.get_node(^"Sun") as DirectionalLight3D
	var sunset_sun: Vector3 = sunset.values["sun:rotation"]
	assert_vector(sun.rotation).is_equal(sunset_sun)
	# The sun is well up: higher than at dusk.
	var dusk_sun: Vector3 = _light.dusk_value("sky_sun:rotation")
	var sky_sun: Vector3 = _light.value_now("sky_sun:rotation")
	assert_float(sky_sun.x).is_less(dusk_sun.x - 0.1)
	for lantern: Lantern in _light.lanterns():
		assert_bool(lantern.lit).is_false()


func test_there_are_five_steps_and_the_last_is_dusk() -> void:
	await _open()
	assert_int(_light.dusk_step()).is_equal(EveningLight.DUSK)
	# Every lamp post under Island/Lamps, from the jetty up the path.
	var lanterns: Array[Lantern] = _light.lanterns()
	assert_int(lanterns.size()).is_equal(
			_world.get_node(^"Island/Lamps").find_children("*", "Lantern", true, false).size())
	assert_int(lanterns.size()).is_greater_equal(13)
	for i: int in range(1, lanterns.size()):
		assert_float(lanterns[i].global_position.y).is_greater_equal(
				lanterns[i - 1].global_position.y)
	assert_array(_light.keys()).is_not_empty()


func test_nothing_changes_without_a_step() -> void:
	await _open()
	var sun: Vector3 = _light.value_now("sun:rotation")
	await physics_ticks(_runner, 240)
	assert_float(_light.evening).is_equal(0.0)
	var sun_now: Vector3 = _light.value_now("sun:rotation")
	assert_vector(sun_now).is_equal(sun)


func test_a_step_eases_over_its_seconds() -> void:
	await _open()
	_light.step_to(EveningLight.LOW_SUN, 0.5)
	await physics_ticks(_runner, 10)
	assert_float(_light.evening).is_between(0.01, 0.99)
	assert_bool(_light.is_easing()).is_true()
	assert_bool(await wait_for_signal(_light.step_reached, 2.0)).is_true()
	assert_float(_light.evening).is_equal(float(EveningLight.LOW_SUN))
	assert_bool(_light.is_easing()).is_false()


func test_the_evening_only_goes_forward() -> void:
	await _open()
	_light.snap_to(EveningLight.SINKING)
	_light.step_to(EveningLight.LOW_SUN, 0.0)
	_light.step_to(EveningLight.SINKING, 0.0)
	assert_int(_light.target).is_equal(EveningLight.SINKING)
	assert_float(_light.evening).is_equal(float(EveningLight.SINKING))


func test_stepping_through_ends_exactly_on_dusk() -> void:
	await _open()
	for step: int in range(1, EveningLight.DUSK + 1):
		_light.step_to(step, 0.1)
		assert_bool(await wait_for_signal(_light.step_reached, 2.0)).is_true()
	assert_bool(_light.is_dusk()).is_true()
	_assert_dusk_exactly()


func test_the_lamps_come_on_up_the_path_on_the_last_step() -> void:
	await _open()
	_light.snap_to(EveningLight.LAST_LIGHT)
	for lantern: Lantern in _light.lanterns():
		assert_bool(lantern.lit).is_false()
	_light.evening = float(EveningLight.LAST_LIGHT) + 0.4
	var lanterns: Array[Lantern] = _light.lanterns()
	assert_float(lanterns[0].flame_burning()).is_greater(lanterns[lanterns.size() - 1].flame_burning())
	assert_bool(lanterns[0].lit).is_true()


func test_the_buoy_lamp_is_left_for_the_lantern() -> void:
	await _open()
	var buoy_lamp: Node = _world.get_node(^"Buoy").find_child("Lamp", true, false)
	assert_object(buoy_lamp).is_not_null()
	for lantern: Lantern in _light.lanterns():
		assert_bool(buoy_lamp.is_ancestor_of(lantern) or lantern == buoy_lamp).is_false()


func test_getting_in_the_boat_brings_dusk() -> void:
	await _open()
	assert_bool(_light.is_dusk()).is_false()
	(_world.get_node(^"Walk") as HomeWalk).phase = HomeWalk.Phase.BOARDING
	await physics_ticks(_runner, 2)
	assert_int(_light.target).is_equal(EveningLight.DUSK)
	assert_bool(await wait_for_signal(_light.step_reached, 2.0)).is_true()
	_assert_dusk_exactly()


func test_closing_the_scene_leaves_the_shared_sky_and_sea_as_they_were() -> void:
	var water: ShaderMaterial = load(WATER) as ShaderMaterial
	var sky: ShaderMaterial = load(SKY) as ShaderMaterial
	var sun_colour: Color = water.get_shader_parameter("sky_sun_color")
	var sun_direction: Vector3 = water.get_shader_parameter("sky_sun_direction")
	var horizon: Color = sky.get_shader_parameter("horizon_away_color")
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	add_child(root)
	await get_tree().process_frame
	var light: EveningLight = root.get_node(^"EveningLight") as EveningLight
	assert_float(light.evening).is_equal(0.0)
	# Another scene can already have set the shared sea to sunset. Exercise both
	# title and film lighting, then verify the exact original state returns.
	var sunset: Color = water.get_shader_parameter("sky_sun_color")
	assert_that(sunset).is_equal(light.looks[EveningLight.SUNSET].values["water:sky_sun_color"])
	light.snap_to(EveningLight.LAST_LIGHT)
	assert_that(water.get_shader_parameter("sky_sun_color")).is_not_equal(sunset)
	root.free()
	assert_that(water.get_shader_parameter("sky_sun_color")).is_equal(sun_colour)
	assert_that(water.get_shader_parameter("sky_sun_direction")).is_equal(sun_direction)
	assert_that(sky.get_shader_parameter("horizon_away_color")).is_equal(horizon)


func test_the_light_follows_the_errands_flags() -> void:
	await _open()
	_light.step_seconds = 0.1
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	await physics_ticks(_runner, 2)
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
	# The chain first: the order doesn't matter.
	Game.dialogue.set_flag(&"home_chain")
	assert_int(_light.target).is_equal(EveningLight.LOW_SUN)
	Game.dialogue.set_flag(&"home_fish")
	Game.dialogue.set_flag(&"home_herbs")
	assert_int(_light.target).is_equal(EveningLight.LAST_LIGHT)
	Game.dialogue.set_flag(&"home_bells")
	assert_int(_light.target).is_equal(EveningLight.DUSK)
	assert_bool(await wait_for_signal(_light.step_reached, 2.0)).is_true()
	_assert_dusk_exactly()


func test_a_restored_round_starts_where_it_was() -> void:
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs"]:
		Game.dialogue.set_flag(flag)
	await _open()
	assert_float(_light.evening).is_equal(float(EveningLight.SINKING))


func test_window_glow_shaders_dim_and_come_back() -> void:
	# The island detail pass (#306): a pane drawn with a glow uniform, and a
	# Meshy cottage's glass, a surface override with a window_glow uniform.
	var pane_material: ShaderMaterial = _glow_material("glow", 0.8)
	var glass: ShaderMaterial = _glow_material("window_glow", 1.1)
	var cottage: Node3D = auto_free(Node3D.new())
	var pane: MeshInstance3D = MeshInstance3D.new()
	pane.name = "BigWindow"
	pane.material_override = pane_material
	cottage.add_child(pane)
	var model: Node3D = Node3D.new()
	cottage.add_child(model)
	var walls: MeshInstance3D = MeshInstance3D.new()
	walls.mesh = BoxMesh.new()
	walls.set_surface_override_material(0, glass)
	model.add_child(walls)
	add_child(cottage)
	var dark: EveningLook = EveningLook.new()
	dark.windows = 0.0
	var light: EveningLight = auto_free(EveningLight.new())
	light.looks = [dark]
	light.start_step = 0
	light.follow_errand = false
	light.cottages = [cottage]
	add_child(light)
	assert_float(_float_of(pane_material, "glow")).is_equal(0.0)
	assert_float(_float_of(glass, "window_glow")).is_equal(0.0)
	light.evening = 0.5
	assert_float(_float_of(glass, "window_glow")).is_between(0.01, 1.09)
	light.evening = 1.0
	assert_float(_float_of(pane_material, "glow")).is_equal(0.8)
	assert_float(_float_of(glass, "window_glow")).is_equal(1.1)


func test_whole_numbers_and_decimals_blend_smoothly() -> void:
	# A look file writes 3.0 as 3.
	var number: float = EveningLight.blend(3, 2.0, 0.5)
	assert_float(number).is_equal_approx(2.5, 0.0001)


func _glow_material(parameter: String, level: float) -> ShaderMaterial:
	var shader: Shader = Shader.new()
	var lines: PackedStringArray = [
		"shader_type spatial;",
		"render_mode unshaded;",
		"uniform float %s = 1.0;" % parameter,
		"void fragment() { ALBEDO = vec3(%s); }" % parameter,
	]
	shader.code = "\n".join(lines)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	# Set as the real materials do: headless tests can't read shader defaults.
	material.set_shader_parameter(parameter, level)
	return material


func _float_of(material: ShaderMaterial, parameter: String) -> float:
	var value: float = material.get_shader_parameter(parameter)
	return value


# --- Lending the light to a cutscene (@evening, #432) ---

func test_the_steps_are_named_from_sunset_to_dusk() -> void:
	await _open()
	var names: PackedStringArray = _light.step_names()
	assert_int(names.size()).is_equal(_light.dusk_step() + 1)
	assert_str(names[0]).is_equal("sunset")
	assert_str(names[names.size() - 1]).is_equal("dusk")
	assert_int(_light.step_named("dusk")).is_equal(_light.dusk_step())
	assert_int(_light.step_named("sunset")).is_equal(EveningLight.SUNSET)
	# Case and stray space don't matter; a name no step has is -1.
	assert_int(_light.step_named("  DUSK ")).is_equal(_light.dusk_step())
	assert_int(_light.step_named("midnight")).is_equal(-1)


func test_a_cutscene_can_ask_for_dusk_and_the_errand_gets_it_back() -> void:
	# On the jetty the errand puts the light at sunset, which is not what the
	# opening cinematic is composed under (#432).
	await _open()
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
	var cues: EveningCues = _world.get_node(^"Story/EveningCues") as EveningCues
	cues.handle(&"evening", PackedStringArray(["dusk"]))
	await physics_ticks(_runner, 2)
	assert_bool(_light.is_dusk()).is_true()
	_assert_dusk_exactly()
	# When the cutscene ends the island's evening carries on where it was.
	var talk: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	talk.ended.emit(&"opening_cinematic")
	await physics_ticks(_runner, 2)
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
	assert_bool(_light.is_dusk()).is_false()


func test_a_cutscene_can_hand_the_light_back_early_by_easing() -> void:
	# The opening cinematic is staged in dusk; the errand starts at sunset. The
	# film eases across its closing glide rather than snapping at its end.
	await _open()
	var cues: EveningCues = _world.get_node(^"Story/EveningCues") as EveningCues
	cues.handle(&"evening", PackedStringArray(["dusk"]))
	await physics_ticks(_runner, 2)
	assert_bool(_light.is_dusk()).is_true()
	cues.handle(&"evening", PackedStringArray(["errand", "0.5"]))
	await physics_ticks(_runner, 10)
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
	assert_float(_light.evening).is_between(0.2, float(EveningLight.DUSK) - 0.01)
	assert_bool(_light.is_easing()).is_true()
	assert_bool(await wait_for_signal(_light.step_reached, 2.0)).is_true()
	assert_float(_light.evening).is_equal(float(EveningLight.SUNSET))
	# It was handed back, not borrowed: ending the cutscene changes nothing now,
	# and the errand's own progress still moves the light on from here.
	var talk: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	talk.ended.emit(&"opening_cinematic")
	await physics_ticks(_runner, 2)
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
	_light.step_to(EveningLight.LOW_SUN, 0.0)
	assert_int(_light.target).is_equal(EveningLight.LOW_SUN)


func test_a_step_no_look_has_leaves_the_light_alone() -> void:
	await _open()
	var cues: EveningCues = _world.get_node(^"Story/EveningCues") as EveningCues
	cues.handle(&"evening", PackedStringArray(["midnight"]))
	await physics_ticks(_runner, 2)
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
