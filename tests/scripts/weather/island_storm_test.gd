extends GameTestSuite
## Tests for the home island's night and storm (#747): the dials change
## nothing until a scene asks for them, so the last evening still stops at
## dusk; the night needs dusk and hands it back exactly; the rain is caught
## over every room someone can stand in; and the beacon going out is a moment,
## not a change to the story.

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


func test_the_rain_is_caught_over_every_room_someone_stands_in() -> void:
	await _open()
	_storm.ease_dial(&"rain", 1.0)
	var catcher: GPUParticlesCollisionHeightField3D = \
			_storm.get_node(^"RainCatcher") as GPUParticlesCollisionHeightField3D
	var camera: Camera3D = Camera3D.new()
	_world.add_child(camera)
	camera.make_current()
	var zones: Array[Node] = get_tree().get_nodes_in_group(&"shelters")
	assert_array(zones).is_not_empty()

	for node: Node in zones:
		var zone: ShelterZone = node as ShelterZone
		if zone == null or not _world.is_ancestor_of(zone):
			continue
		camera.global_position = zone.global_position
		await physics_ticks(_runner, 2)
		var reach: AABB = AABB(catcher.global_position - catcher.size / 2.0, catcher.size)
		# The drops start this high over the camera: from there down, the
		# catcher maps what is highest, the room's own ceiling.
		var drops_start: Vector3 = camera.global_position + Vector3.UP * RainEffect.STREAK_HEIGHT
		assert_bool(reach.has_point(camera.global_position) and reach.has_point(drops_start)) \
				.override_failure_message("the rain isn't caught over %s" % zone.get_path()) \
				.is_true()


func test_the_beacon_goes_out_for_the_moment_and_the_story_keeps_it_lit() -> void:
	Game.dialogue.set_flag(&"home_beacon_lit", 1)
	await _open()
	var lamp: BuoyLamp = _world.get_node(^"Buoy/Lamp") as BuoyLamp
	assert_bool(lamp.lit).is_true()

	_storm.beacon_out(0.5)
	await physics_ticks(_runner, int((lamp.out_seconds + 0.5) * 60.0))

	assert_float(lamp.glow).is_zero()
	assert_bool(lamp.lit).is_true()
	assert_bool(Game.dialogue.is_set(&"home_beacon_lit")).is_true()
	for dial: StringName in IslandStorm.DIALS:
		assert_float(_storm.dial(dial)).override_failure_message(String(dial)).is_greater(0.5)

	_storm.beacon_lit()
	await physics_ticks(_runner, int((lamp.glow_seconds + 0.5) * 60.0))

	assert_float(lamp.glow).is_equal(1.0)
