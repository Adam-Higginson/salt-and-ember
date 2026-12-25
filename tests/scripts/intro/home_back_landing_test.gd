extends GameTestSuite

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null


func before_test() -> void:
	Game.dialogue.reset()
	Game.quests.start(&"home_errand")
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	root.title.settle_seconds = 0.1
	root.title.pullback_seconds = 0.4
	root.title.lettering_fade = 0.05
	var arrival: HomeWalk = root.get_node(^"Walk") as HomeWalk
	arrival.hold_seconds = 0.5
	arrival.view_talk = &""
	arrival.hand_over_seconds = 0.3
	arrival.wake_seconds = 0.2
	(root.get_node(^"Errand") as HomeErrand).call_delay = 0.05
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	_world = root
	(_world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(arrival.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func after_test() -> void:
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_upper_deck_keeps_both_plant_layers_clear() -> void:
	var grass: IslandGrass = _world.get_node("Island/Grass") as IslandGrass
	var meadow: IslandMeadow = _world.get_node("Island/Meadow") as IslandMeadow
	assert_float(grass.density(25.5, 105.51)).is_equal(0.0)
	assert_float(grass.density(7.65, 118.4)).is_equal(0.0)
	assert_float(grass.density(10.0, 118.08)).is_equal(0.0)
	var deck: Rect2 = Rect2(24.08, 104.53, 1.84, 1.84)
	var covered: bool = false
	for spot: IslandSpot in meadow.spots:
		if deck.has_point(Vector2(spot.position.x, spot.position.z)):
			covered = true
			break
	assert_bool(covered).is_false()


func test_walk_read_and_return() -> void:
	var player: Player3D = place_player_3d(_runner, Vector3(25, 28, 103))
	await physics_ticks(_runner, 42)
	var path: Array[Vector3] = [
		Vector3(25, 26.07, 105.45),
		Vector3(25, 24.06, 112.45),
		Vector3(8, 15.21, 112.45),
		Vector3(8, 13.39, 118.85),
		Vector3(14, 11.34, 118.85),
		Vector3(14, 8.67, 125.1),
		Vector3(14, 7.0, 130.25),
		Vector3(8, 5.45, 130.25),
	]
	await _follow(player, path)
	assert_array(Game.home_exploration.save()).contains(["back_landing"])
	var pier: Vector3 = Vector3(8, 2.35, 137.8)
	await _follow(player, [pier, path[-1]])
	await _follow(player, [Vector3(5.65, 5.45, 130.25)])
	var record: ReadableBook = _world.get_node("Island/BackLanding/KeepersRecord") as ReadableBook
	player.face_towards(record.global_position)
	await physics_ticks(_runner, 8)
	var detector: InteractionDetector3D = (
		player.get_node("InteractionDetector") as InteractionDetector3D
	)
	var reader: BookView = BookView.find(_world)
	assert_object(detector.focused).is_same(record.get_node("Reach"))
	assert_bool(detector.try_interact()).is_true()
	assert_bool(reader.is_open()).is_true()
	if not reader.is_open():
		return
	assert_bool(player.controls_enabled).is_false()
	assert_int(record.book.pages.size()).is_equal(6)
	for page: BookPage in record.book.pages:
		assert_bool(BookView.fits(page)).is_true()
	assert_bool(reader.turn_forward()).is_true()
	assert_bool(reader.turn_forward()).is_true()
	assert_int(reader.reading.left_index).is_equal(4)
	assert_bool(reader.turn_back()).is_true()
	reader.close()
	await physics_ticks(_runner, 20)
	assert_bool(player.controls_enabled).is_true()
	assert_str(str(record.read_flag)).is_empty()
	assert_bool(Game.dialogue.is_set(&"ship_read_fire_spirits")).is_false()
	path.reverse()
	await _follow(player, path)


func _follow(hero: Player3D, route: Array[Vector3]) -> void:
	for point: Vector3 in route:
		var ok: bool = await walk_to_3d(_runner, hero, point, ARRIVE_TICKS, 0.21)
		assert_bool(ok).is_true()
		assert_float(absf(hero.global_position.y - point.y)).is_less(0.5)
		if not ok:
			return
