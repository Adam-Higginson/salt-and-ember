extends GameTestSuite
## The general store standing on the home island (#448): you can walk from the
## jetty to its counter on your own feet, Interact there offers the shelves, the
## greeting shows the spice, and what you buy sets the flags the evening reads.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null


func before_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	Game.quests.start(&"home_errand")
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	root.title.settle_seconds = 0.1
	root.title.pullback_seconds = 0.4
	root.title.lettering_fade = 0.05
	var walk: HomeWalk = root.get_node(^"Walk") as HomeWalk
	walk.hold_seconds = 0.5
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	walk.wake_seconds = 0.2
	(root.get_node(^"Errand") as HomeErrand).call_delay = 0.05
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_walk = walk
	(_world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func after_test() -> void:
	var counter: ShopCounter = _counter()
	if counter != null and counter.is_open():
		counter.panel().close()
	get_tree().paused = false
	await get_tree().process_frame
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()
	Game.pockets.reset()


func _counter() -> ShopCounter:
	return _world.find_child("Counter3D", true, false) as ShopCounter


func _buy(item: StringName) -> void:
	(_counter().panel().find_child(String(item), true, false) as Button).pressed.emit()


# The shopkeeper's first-visit lines, run to the end on their own.
func _hear_the_greeting() -> void:
	var runner: DialogueRunner = DialogueRunner.new()
	runner.start(DialogueLibrary.reread(&"home_shops"), Game.dialogue, &"start")
	var guard: int = 0
	while runner.is_active() and guard < 50:
		runner.advance()
		guard += 1


func test_you_can_walk_from_the_jetty_to_the_counter_and_it_offers_the_shelves() -> void:
	var path: Path3D = _world.find_child("JettyToSummit", true, false) as Path3D
	var start: Vector3 = path.to_global(path.curve.sample_baked(0.0))
	var in_front: Vector3 = _counter().global_position + Vector3(-2.2, 0.0, 0.0)
	var player: Player3D = place_player_3d(_runner, start + Vector3.UP * 1.5)
	await physics_ticks(_runner, 30)

	var got_there: bool = await walk_to_3d(_runner, player, in_front, 400, 0.8)

	assert_bool(got_there).override_failure_message(
			"stuck on the way to the store, at %s" % player.global_position).is_true()
	player.face_towards(_counter().global_position)
	await physics_ticks(_runner, 6)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	assert_str(detector.interact_prompt()).is_equal("Browse the shelves")


func test_the_store_is_on_the_ground_and_clear_of_the_evenings_other_places() -> void:
	var counter: ShopCounter = _counter()
	var terrain: Terrain3D = _world.find_child("Terrain", true, false) as Terrain3D
	var ground: float = terrain.data.get_height(counter.global_position)
	assert_float(counter.global_position.y - 0.9).is_between(ground - 0.3, ground + 0.3)
	for mark: Node in get_tree().get_nodes_in_group("marks"):
		var near: float = (mark as Node3D).global_position.distance_to(counter.global_position)
		assert_float(near).override_failure_message(
				"the store is %.1f m from the mark %s" % [near, mark.name]).is_greater(4.0)


func test_the_first_visit_shows_the_spice_so_it_is_not_hidden() -> void:
	assert_bool(Game.dialogue.is_set(&"home_spice_seen")).is_false()

	_hear_the_greeting()

	assert_bool(Game.dialogue.is_set(&"home_spice_seen")).is_true()


func test_buying_sets_the_flags_the_evening_reads() -> void:
	Game.pockets.earn(7)
	Game.dialogue.set_flag(Shop.met_flag(&"general_store"))
	_hear_the_greeting()
	var player: Player3D = place_player_3d(_runner, _counter().global_position
			+ Vector3(-2.2, 1.0, 0.0))
	_counter().visit(player)

	_buy(&"lamp_oil")
	_buy(&"loaf")
	_buy(&"spice_packet")

	assert_bool(Game.dialogue.is_set(&"home_oil")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_loaf")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_spent_coin")).is_true()
	assert_int(Game.pockets.coins).is_equal(0)
