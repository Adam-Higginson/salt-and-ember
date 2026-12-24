extends GameTestSuite
## Tests for the home island's night and storm (#747): the dials change
## nothing until a scene asks for them, so the last evening still stops at
## dusk; the night needs dusk and hands it back exactly; the rain is caught
## over every room someone can stand in; the beacon going out is a moment,
## not a change to the story; the fog comes in as a front from the beacon,
## drowning the lamps nearest it first; and the storm's sky doesn't depend on
## which dial moved last.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _storm: IslandStorm = null
var _light: EveningLight = null


func before_test() -> void:
	Game.dialogue.reset()
	Game.quests.start(&"home_errand")


func after_test() -> void:
	Game.dialogue.reset()


## Home waters, starting on the jetty after the title, so at sunset.
func _open() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_storm = root.get_node(^"IslandStorm") as IslandStorm
	_light = root.get_node(^"EveningLight") as EveningLight
	await physics_ticks(_runner, 2)
	hold_islanders_still(root)


func test_the_dials_start_at_nothing_and_leave_the_evening_where_it_is() -> void:
	await _open()

	for dial: StringName in IslandStorm.DIALS:
		assert_float(_storm.dial(dial)).override_failure_message(String(dial)).is_zero()
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
	assert_float(_light.night).is_zero()
	await physics_ticks(_runner, 30)
	assert_int(_light.target).is_equal(EveningLight.SUNSET)
	assert_bool(_light.is_dusk()).is_false()


func test_asking_for_the_night_brings_dusk_first_and_putting_it_back_is_dusk_exactly() -> void:
	await _open()

	_storm.ease_dial(&"night", 1.0)

	assert_bool(_light.is_dusk()).is_true()
	assert_float(_light.night).is_equal(1.0)
	var changed: int = 0
	for key: String in _light.keys():
		if _light.value_now(key) != _light.dusk_value(key):
			changed += 1
	assert_int(changed).override_failure_message("the night changed nothing").is_greater(0)

	_storm.ease_dial(&"night", 0.0)

	for key: String in _light.keys():
		assert_that(_light.value_now(key)).override_failure_message(
				"%s is %s, not dusk's %s" % [key, _light.value_now(key), _light.dusk_value(key)]) \
				.is_equal(_light.dusk_value(key))


func test_no_rain_falls_under_a_roof_and_it_falls_out_of_doors() -> void:
	await _open()
	_storm.ease_dial(&"rain", 1.0)
	var camera: Camera3D = _camera()
	var zones: Array[ShelterZone] = _shelters()
	assert_array(zones).is_not_empty()

	for zone: ShelterZone in zones:
		camera.global_position = zone.global_position
		await physics_ticks(_runner, 2)
		assert_bool(_storm.rain_shows()).override_failure_message(
				"it rains inside %s" % zone.get_path()).is_false()
	camera.global_position = (_world.get_node(^"HomeCentre") as Node3D).global_position \
			+ Vector3.UP * 3.0
	await physics_ticks(_runner, 2)

	assert_bool(_storm.rain_shows()).is_true()


func test_the_rain_catcher_goes_wherever_the_camera_goes_rooms_and_all() -> void:
	await _open()
	_storm.ease_dial(&"rain", 1.0)
	var catcher: GPUParticlesCollisionHeightField3D = \
			_storm.get_node(^"RainCatcher") as GPUParticlesCollisionHeightField3D
	var camera: Camera3D = _camera()

	for zone: ShelterZone in _shelters():
		camera.global_position = zone.global_position
		await physics_ticks(_runner, 2)
		var reach: AABB = AABB(catcher.global_position - catcher.size / 2.0, catcher.size)
		# The drops start this high over the camera: from there down, the
		# catcher maps the highest thing, a roof before the room.
		var drops_start: Vector3 = camera.global_position + Vector3.UP * RainEffect.STREAK_HEIGHT
		assert_bool(reach.has_point(camera.global_position) and reach.has_point(drops_start)) \
				.override_failure_message("the catcher isn't round %s" % zone.get_path()) \
				.is_true()


func test_the_beacon_goes_out_for_the_moment_and_the_story_keeps_it_lit() -> void:
	Game.dialogue.set_flag(&"home_beacon_lit", 1)
	await _open()
	var lamp: BuoyLamp = _world.get_node(^"Buoy/Lamp") as BuoyLamp
	assert_bool(lamp.lit).is_true()

	_storm.beacon_out(0.5)
	await physics_ticks(_runner, int((lamp.out_seconds + 0.5) * 60.0))

	assert_float(lamp.glow).is_zero()
	assert_bool(lamp.flame.is_visible_in_tree()).is_false()
	assert_bool(lamp.lit).is_true()
	assert_bool(Game.dialogue.is_set(&"home_beacon_lit")).is_true()
	for dial: StringName in IslandStorm.DIALS:
		assert_float(_storm.dial(dial)).override_failure_message(String(dial)).is_greater(0.5)

	_storm.beacon_lit()
	await physics_ticks(_runner, int((lamp.glow_seconds + 0.5) * 60.0))

	assert_float(lamp.glow).is_equal(1.0)
	assert_bool(lamp.flame.is_visible_in_tree()).is_true()


func test_a_script_sets_the_dials_and_they_stay_when_it_ends() -> void:
	await _open()
	var conversation: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	var player: Player3D = _world.get_node(^"Player") as Player3D

	play_cutscene(conversation, player,
			"@night 1\n@rain 0.8\n@fog 0.5\nheron: Dark now.\n@beacon out 0\nheron: Out.")

	assert_float(_storm.night).is_equal(1.0)
	assert_float(_storm.rain).is_equal_approx(0.8, 0.001)
	assert_float(_storm.fog).is_equal_approx(0.5, 0.001)
	await physics_ticks(_runner, 40)
	conversation.press()
	await physics_ticks(_runner, 2)
	assert_float(_storm.fog).is_equal(1.0)
	assert_bool((_world.get_node(^"Buoy/Lamp") as BuoyLamp).doused).is_true()
	await physics_ticks(_runner, 40)
	conversation.press()
	await physics_ticks(_runner, 2)

	assert_bool(conversation.is_active()).is_false()
	assert_float(_storm.night).is_equal(1.0)
	assert_float(_storm.fog).is_equal(1.0)


func test_a_skipped_cutscene_lands_where_its_easing_would_have_ended() -> void:
	await _open()
	var conversation: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	var player: Player3D = _world.get_node(^"Player") as Player3D
	play_cutscene(conversation, player, "@fog 1 30\n@night 0.7 30\nheron: Here it comes.\nheron: Gone.")
	await physics_ticks(_runner, 10)
	assert_bool(_storm.is_easing()).is_true()

	conversation.skip()
	await physics_ticks(_runner, 2)

	assert_bool(_storm.is_easing()).is_false()
	assert_float(_storm.fog).is_equal(1.0)
	assert_float(_storm.night).is_equal_approx(0.7, 0.001)


func test_a_skipped_cutscene_lands_with_the_puddles_as_full_as_the_rain() -> void:
	await _open()
	var conversation: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	var player: Player3D = _world.get_node(^"Player") as Player3D
	var puddles: IslandPuddles = _storm.get_node(^"Puddles") as IslandPuddles
	play_cutscene(conversation, player, "@rain 0.8 30\nheron: Here it comes.\nheron: Wet.")
	await physics_ticks(_runner, 10)
	assert_float(puddles.fill).is_less(0.5)

	conversation.skip()
	await physics_ticks(_runner, 2)

	assert_float(puddles.fill).is_equal_approx(0.8, 0.001)


func test_rain_a_skip_runs_through_lands_with_the_puddles_full() -> void:
	await _open()
	var conversation: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	var player: Player3D = _world.get_node(^"Player") as Player3D
	var puddles: IslandPuddles = _storm.get_node(^"Puddles") as IslandPuddles
	play_cutscene(conversation, player, "heron: Here it comes.\n@rain 0.7 30\nheron: Wet.")
	await physics_ticks(_runner, 10)

	conversation.skip()
	await physics_ticks(_runner, 2)

	assert_float(_storm.rain).is_equal_approx(0.7, 0.001)
	assert_float(puddles.fill).is_equal_approx(0.7, 0.001)


func test_leaving_in_the_rain_gives_the_shared_sky_back_as_it_was() -> void:
	await _open()
	var sky: ShaderMaterial = _light.world.environment.sky.sky_material as ShaderMaterial
	var cover: float = sky.get_shader_parameter(&"cloud_cover")
	var lining: float = sky.get_shader_parameter(&"silver_lining")
	_storm.ease_dial(&"night", 1.0)
	_storm.ease_dial(&"rain", 1.0)
	_storm.ease_dial(&"fog", 0.5)

	_world.queue_free()
	await get_tree().process_frame

	assert_float(sky.get_shader_parameter(&"cloud_cover")).is_equal_approx(cover, 0.0001)
	assert_float(sky.get_shader_parameter(&"silver_lining")).is_equal_approx(lining, 0.0001)


func test_the_storm_blows_a_gale_and_leaving_gives_the_wind_back() -> void:
	await _open()
	var calm: float = WindModel.shared.target_strength
	_storm.ease_dial(&"rain", 1.0)
	assert_float(WindModel.shared.target_strength).is_equal_approx(maxf(calm, _storm.storm_wind), 0.001)

	_world.queue_free()
	await get_tree().process_frame

	assert_float(WindModel.shared.target_strength).is_equal_approx(calm, 0.001)


func test_the_fog_comes_and_goes_at_the_buoy_too() -> void:
	await _open()
	var environment: Environment = _world.world.environment
	var before: float = environment.fog_density
	_world.at_buoy = true

	_storm.ease_dial(&"fog", 1.0)

	assert_float(environment.fog_density).is_greater(before)

	_storm.ease_dial(&"fog", 0.0)

	assert_float(environment.fog_density).is_equal_approx(before, 0.00001)


func test_a_film_can_have_the_fog_close_slowly_however_fast_the_front_goes_by() -> void:
	await _open()
	_storm.closing_seconds = 1.0
	_storm.fog = 1.0
	assert_float(_storm._closing).is_less(0.05)
	await physics_ticks(_runner, 20)
	assert_float(_storm._closing).is_between(0.05, 0.95)
	await physics_ticks(_runner, 120)
	assert_float(_storm._closing).is_equal(1.0)
	# Cutting to a place with no fog waits for nothing.
	_storm.closing_seconds = 0.0
	_storm.fog = 0.0
	assert_float(_storm._closing).is_equal(0.0)


func test_a_scene_saved_at_night_starts_with_its_horizon_dark() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	var storm: IslandStorm = root.get_node(^"IslandStorm") as IslandStorm
	# As a world look saves it: set before anything is ready.
	storm.night = 1.0
	storm.fog = 1.0
	auto_free(root)
	_runner = scene_runner(root)
	await physics_ticks(_runner, 2)

	var banks: MeshInstance3D = root.get_node(^"HorizonFog") as MeshInstance3D
	var paint: ShaderMaterial = banks.material_override as ShaderMaterial
	var light: float = paint.get_shader_parameter(&"light_level")
	var veiled: float = paint.get_shader_parameter(&"veiled")
	assert_float(light).is_less(1.0)
	assert_float(veiled).is_greater(0.0)


func test_the_blackout_survives_fog_updates_and_leaves_distant_lamps_alone() -> void:
	await _open()
	_storm.night = 1.0
	var lamps: Array[Lantern] = _light.lanterns()
	var first: Lantern = lamps[0]
	var last: Lantern = lamps[-1]
	for lamp: Lantern in lamps:
		if _from_the_beacon(lamp) < _from_the_beacon(first):
			first = lamp
		if _from_the_beacon(lamp) > _from_the_beacon(last):
			last = lamp
	var between: float = (_from_the_beacon(first) + _from_the_beacon(last)) * 0.5
	_light.blackout(_storm.fog_origin(), between)
	_storm.fog = 0.1
	assert_float(first.flame_burning()).is_zero()
	assert_float(last.flame_burning()).is_equal(1.0)
	_light.blackout(_storm.fog_origin(), -INF)
	assert_float(first.flame_burning()).is_equal(1.0)


func test_the_fog_drowns_the_lamps_nearest_the_beacon_first_and_none_ahead_of_it() -> void:
	await _open()
	_storm.ease_dial(&"night", 1.0)
	var lamps: Array[Lantern] = _light.lanterns()
	assert_int(lamps.size()).is_greater(1)
	var some_under_some_not: bool = false

	for step: int in range(1, 20):
		_storm.ease_dial(&"fog", float(step) / 20.0)
		var front: float = _storm.fog_front()
		var under: int = 0
		for i: int in lamps.size():
			var away: float = _from_the_beacon(lamps[i])
			if away >= front:
				assert_float(_light.drowned(i)).override_failure_message(
						"lamp %d drowned ahead of the fog" % i).is_zero()
				assert_float(lamps[i].flame_burning()).is_equal(1.0)
			else:
				under += 1
			for j: int in lamps.size():
				if away < _from_the_beacon(lamps[j]):
					assert_float(_light.drowned(i)).is_greater_equal(_light.drowned(j))
		if under > 0 and under < lamps.size():
			some_under_some_not = true

	assert_bool(some_under_some_not).override_failure_message(
			"the front never stood among the lamps").is_true()


func test_fog_after_the_evening_reaches_dusk_leaves_the_lamps_ahead_of_it_lit() -> void:
	await _open()
	_light.snap_to(_light.dusk_step())
	var lamps: Array[Lantern] = _light.lanterns()
	_storm.ease_dial(&"fog", 0.3)
	var front: float = _storm.fog_front()
	var ahead: int = 0

	for lamp: Lantern in lamps:
		if _from_the_beacon(lamp) >= front + _storm.drown_depth and lamp.lit:
			ahead += 1
			assert_float(lamp.flame_burning()).is_equal(1.0)

	assert_int(ahead).override_failure_message("no lamp stood ahead of the fog").is_greater(0)


func test_fog_cleared_before_dusk_leaves_the_evening_s_own_fog_colour() -> void:
	await _open()
	_light.snap_to(EveningLight.SUNSET)
	var environment: Environment = _light.world.environment
	var before: Color = environment.fog_light_color

	_storm.ease_dial(&"fog", 0.6)
	_storm.ease_dial(&"fog", 0.0)

	assert_bool(environment.fog_light_color.is_equal_approx(before)).override_failure_message(
			"fog colour %s, not the evening's %s" % [environment.fog_light_color, before]).is_true()


func test_the_fog_s_colour_is_the_same_whether_the_evening_or_the_fog_moved_last() -> void:
	await _open()
	var environment: Environment = _light.world.environment
	_storm.ease_dial(&"fog", 0.6)
	_light.snap_to(EveningLight.SUNSET)
	var evening_last: Color = environment.fog_light_color

	_storm.ease_dial(&"fog", 0.0)
	_storm.ease_dial(&"fog", 0.6)

	assert_bool(environment.fog_light_color.is_equal_approx(evening_last)).override_failure_message(
			"fog laid last %s, the evening last %s" % [environment.fog_light_color, evening_last]).is_true()


func test_the_fog_in_drowns_every_lamp_and_clearing_it_gives_them_back_exactly() -> void:
	await _open()
	_storm.ease_dial(&"night", 1.0)
	var lamps: Array[Lantern] = _light.lanterns()
	var lit: Array[bool] = []
	var halos: Array[Transform3D] = []
	var halo_seen: Array[float] = []
	for lamp: Lantern in lamps:
		lit.append(lamp.lit)
		var halo: GeometryInstance3D = lamp.find_child("Halo", true, false) as GeometryInstance3D
		halos.append(halo.transform if halo != null else Transform3D.IDENTITY)
		halo_seen.append(halo.transparency if halo != null else 0.0)

	# As a skipped cutscene lands it.
	_storm.ease_dial(&"fog", 1.0)

	for i: int in lamps.size():
		assert_float(_light.drowned(i)).is_equal(1.0)
		assert_float(lamps[i].flame_burning()).is_zero()

	_storm.ease_dial(&"fog", 0.0)

	for i: int in lamps.size():
		assert_float(_light.drowned(i)).is_zero()
		assert_bool(lamps[i].lit).is_equal(lit[i])
		var halo: GeometryInstance3D = lamps[i].find_child("Halo", true, false) as GeometryInstance3D
		if halo != null:
			assert_bool(halo.transform.is_equal_approx(halos[i])).is_true()
			assert_float(halo.transparency).is_equal_approx(halo_seen[i], 0.0001)


func test_the_storm_sky_is_the_same_whatever_order_the_dials_moved_in() -> void:
	await _open()
	_storm.ease_dial(&"night", 1.0)
	_storm.ease_dial(&"rain", 1.0)
	_storm.ease_dial(&"fog", 0.5)
	var first: Dictionary[StringName, float] = _storm_sky()

	for dial: StringName in IslandStorm.DIALS:
		_storm.ease_dial(dial, 0.0)
	_storm.ease_dial(&"rain", 1.0)
	_storm.ease_dial(&"fog", 0.8)
	_storm.ease_dial(&"night", 1.0)
	# The fog moving on, as it does when the camera walks, leaves the sky be.
	_storm.ease_dial(&"fog", 0.5)
	var second: Dictionary[StringName, float] = _storm_sky()

	for setting: StringName in first:
		assert_float(second[setting]).override_failure_message(String(setting)) \
				.is_equal_approx(first[setting], 0.0001)


func _storm_sky() -> Dictionary[StringName, float]:
	var sky: ShaderMaterial = _light.world.environment.sky.sky_material as ShaderMaterial
	var seen: Dictionary[StringName, float] = {}
	for setting: StringName in _storm.storm_sky:
		seen[setting] = sky.get_shader_parameter(setting)
	seen[&"cloud_cover"] = sky.get_shader_parameter(&"cloud_cover")
	return seen


func _from_the_beacon(lamp: Lantern) -> float:
	var origin: Vector3 = _storm.fog_origin()
	var at: Vector3 = lamp.global_position
	return Vector2(at.x - origin.x, at.z - origin.z).length()


func _camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	_world.add_child(camera)
	camera.make_current()
	return camera


## Every roof in home waters: the rooms someone is faded into.
func _shelters() -> Array[ShelterZone]:
	var found: Array[ShelterZone] = []
	for node: Node in get_tree().get_nodes_in_group(&"shelters"):
		var zone: ShelterZone = node as ShelterZone
		if zone != null and _world.is_ancestor_of(zone):
			found.append(zone)
	return found
