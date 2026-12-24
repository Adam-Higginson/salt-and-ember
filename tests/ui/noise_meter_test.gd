extends GameTestSuite
## Tests for the noise meter (#873): it answers to any creature with a
## [SenseDial], not one kind of them.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"

var _runner: GdUnitSceneRunner = null
var _meter: NoiseMeter = null
var _beach: TestBeach = null


func test_it_burns_red_when_any_kind_of_creature_hears_you() -> void:
	await _start()
	var ears: SenseDial = _new_creature()
	ears.hearing = func(_at: Vector3, metres: float) -> bool: return metres > 6.0
	var at: Vector3 = _beach.player.global_position

	Sneaker.noise(get_tree(), at, 5.0)
	assert_bool(_meter.is_heard()).is_false()

	Sneaker.noise(get_tree(), at, 7.0)
	assert_bool(_meter.is_heard()).is_true()


func test_with_several_after_you_it_shows_the_one_nearest_to_catching_you() -> void:
	await _start()
	_new_creature().chase = 0.3
	_new_creature().chase = 0.8
	_new_creature()

	await physics_ticks(_runner, 3)

	assert_float(_meter.chase).is_equal_approx(0.8, 0.001)


# It's drawn over rocks, so it once showed from right across the island (#908).
func test_the_glass_over_its_head_shows_only_from_near_it() -> void:
	await _start()
	var dial: SenseDial = _new_creature()

	assert_float(dial.visibility_range_end).is_between(15.0, 40.0)


func _start() -> void:
	_runner = scene_runner(BEACH)
	_beach = _runner.scene() as TestBeach
	_beach.crab.process_mode = Node.PROCESS_MODE_DISABLED
	_meter = _beach.get_node("Meter/NoiseMeter") as NoiseMeter
	await physics_ticks(_runner, 3)


# Not a crab: only something with a glass over its head.
func _new_creature() -> SenseDial:
	var creature: Node3D = Node3D.new()
	_beach.add_child(creature)
	var dial: SenseDial = SenseDial.new()
	creature.add_child(dial)
	return dial


func test_it_only_speaks_of_a_creature_you_have_seen() -> void:
	await _start()
	_beach.crab.hide()
	var camera: Camera3D = _runner.scene().get_viewport().get_camera_3d()
	var creature: Node3D = _new_creature().get_parent() as Node3D
	var ahead: Vector3 = -camera.global_basis.z
	var player: Vector3 = _beach.player.global_position

	creature.global_position = camera.global_position - ahead * 4.0
	assert_str(_meter.quarry()).is_empty()

	creature.global_position = camera.global_position + ahead * 2.0
	assert_str(_meter.quarry()).is_equal("Creep past it")
	# Then it's remembered while it's near, though a rock comes between you.
	creature.global_position = camera.global_position - ahead * 4.0
	assert_str(_meter.quarry()).is_equal("Creep past it")

	creature.global_position = player + Vector3.RIGHT * (NoiseMeter.NEAR_CREATURE + 1.0)
	assert_str(_meter.quarry()).is_empty()
	creature.global_position = camera.global_position - ahead * 4.0
	assert_str(_meter.quarry()).is_empty()
