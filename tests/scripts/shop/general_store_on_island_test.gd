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
	hold_islanders_still(root)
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
		counter.display.close()
	get_tree().paused = false
	await get_tree().process_frame
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()
	Game.pockets.reset()


func _counter() -> ShopCounter:
	return _world.find_child("Counter3D", true, false) as ShopCounter


func _buy(item: StringName) -> void:
	var display: ShopDisplay = _counter().display
	display.move_selection(Vector2.DOWN)
	for i: int in display._goods.size():
		if (display._selected as ShopGood).item == item:
			break
		display.move_selection(Vector2.RIGHT)
	display.confirm()
	assert_int(display.trade()).is_equal(ShopSession.Result.BOUGHT)
	display._process(1.0)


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
	var player: Player3D = place_player_3d(_runner, start + Vector3.UP * 1.5)
	await physics_ticks(_runner, 30)

	# Climb past the garden, then turn off the ridge onto the shop trail.
	var route: Array[Vector3] = [
		Vector3(35.3, 1.6, 16.5), Vector3(32, 3.5, 22.5), Vector3(28.3, 5.49, 26.7),
		Vector3(24.2, 7.05, 22.5), Vector3(20, 9, 22.8), Vector3(20, 9.5, 25.5),
		Vector3(23, 9.83, 27), Vector3(26.5, 9.83, 28.5), Vector3(27, 9.83, 30),
		Vector3(28.4, 9.84, 31.4), Vector3(30, 10.6, 36.7),
	]
	var trail: IslandPath = _world.get_node(^"Island/Lines/Paths/ShopWalk") as IslandPath
	route.append_array(trail.world_points())
	for step: Vector3 in route:
		var reached: bool = await walk_to_3d(_runner, player, step, 240, 0.75)
		assert_bool(reached).override_failure_message(
				"stuck at %s heading to %s" % [player.global_position, step]).is_true()
		if not reached:
			return
	player.face_towards(_counter().global_position)
	await physics_ticks(_runner, 6)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	assert_str(detector.interact_prompt()).is_equal("Browse the shelves")

	var keeper: Crewmate = _counter().keeper
	assert_object(keeper).is_not_null()
	assert_str(String(keeper.person.id)).is_equal("shopkeeper")
	assert_bool(keeper.is_present()).is_true()
	assert_float(keeper.position.z).is_between(-1.5, -0.8)
	assert_bool(_counter().visit(player)).is_true()
	await physics_ticks(_runner, 35)
	var model: Node3D = keeper.get_node(^"Model") as Node3D
	var toward: Vector3 = player.global_position - keeper.global_position
	toward.y = 0.0
	assert_float((-model.global_basis.z).dot(toward.normalized())).is_greater(0.95)


# Points round the store's edge in world space, from its roof, back wall and
# posts: the footprint, at every half metre.
func _footprint() -> Array[Vector3]:
	var store: Node3D = _world.find_child("GeneralStore", true, false) as Node3D
	var found: Array[Vector3] = []
	var across: float = -2.8
	while across <= 2.8:
		for deep: float in [-1.75, 1.2]:
			found.append(store.to_global(Vector3(across, 0.0, deep)))
		across += 0.56
	for deep: float in [-1.0, -0.3, 0.4]:
		for side: float in [-2.8, 2.8]:
			found.append(store.to_global(Vector3(side, 0.0, deep)))
	return found


func test_the_fish_counter_is_reachable_over_deep_water_and_sells_the_catch() -> void:
	var counter: ShopCounter = _world.get_node(^"Promenade/Fishmonger/Browse") as ShopCounter
	var path: Path3D = _world.get_node(^"NellsWay") as Path3D
	var start: Vector3 = path.to_global(path.curve.get_point_position(1))
	var player: Player3D = place_player_3d(_runner, start + Vector3.UP)
	await physics_ticks(_runner, 30)
	# Pass inside the jetty lamp, then follow the bend out over the water.
	var route: Array[Vector3] = [
		Vector3(33.6, 1.6, 15.5), Vector3(32.75, 1.6, 13.55),
		Vector3(32, 1.6, 12.05), counter.global_position,
	]
	for step: Vector3 in route:
		var reached: bool = await walk_to_3d(_runner, player, step, 180, 0.45)
		assert_bool(reached).override_failure_message(
				"stuck at %s heading to %s" % [player.global_position, step]).is_true()
		if not reached:
			return
	player.face_towards(counter.global_position)
	await physics_ticks(_runner, 6)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	assert_str(detector.interact_prompt()).is_equal(counter.prompt)
	var price: int = counter.shop.row_for(&"herring").price
	Game.pockets.earn(price)
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	assert_bool(detector.try_interact()).is_true()
	assert_bool(counter.is_open()).is_true()
	assert_object(player.get_viewport().get_camera_3d()).is_not_same(camera)
	counter.display.move_selection(Vector2.DOWN)
	counter.display.confirm()
	counter.display.close()
	assert_object(player.get_viewport().get_camera_3d()).is_same(camera)
	assert_int(Game.pockets.coins).is_equal(price)
	assert_bool(player.toolbar.has_item(&"herring")).is_false()
	assert_bool(detector.try_interact()).is_true()
	counter.display.move_selection(Vector2.DOWN)
	counter.display.confirm()
	var bought: Node3D = counter.display._selected
	assert_int(counter.display.trade()).is_equal(ShopSession.Result.BOUGHT)
	assert_bool(player.toolbar.has_item(&"herring")).is_true()
	assert_int(Game.pockets.coins).is_equal(0)
	counter.display.close()
	assert_bool(bought.visible).is_false()
	var saved: Dictionary = Game.dialogue.to_dict()
	var count: int = counter.shop.row_for(&"herring").stock_count
	assert_int(counter.display._goods.size()).is_equal(count - 1)
	Game.dialogue.clear(&"home_herring_gaps")
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_int(counter.display._goods.size()).is_equal(count - 1)
	assert_bool(bought.visible).is_true()
	Game.dialogue.restore(saved)
	assert_bool(bought.visible).is_false()
	assert_bool(counter.visit(player)).is_true()
	counter.display.move_selection(Vector2.DOWN)
	counter.display.confirm()
	assert_int(counter.display.trade()).is_equal(ShopSession.Result.TOO_POOR)
	counter.display.close()
	assert_int(counter.display._goods.size()).is_equal(count - 1)
	Game.pockets.earn(price * count)
	assert_bool(counter.visit(player)).is_true()
	for i: int in range(1, count):
		counter.display.move_selection(Vector2.DOWN)
		counter.display.confirm()
		var chosen: Node3D = counter.display._selected
		assert_bool(chosen.visible).is_true()
		assert_int(counter.display.trade()).is_equal(ShopSession.Result.BOUGHT)
		counter.display._process(1.0)
		assert_bool(chosen.visible).is_false()
		assert_int(counter.display._goods.size()).is_equal(count - i - 1)
	counter.display.move_selection(Vector2.RIGHT)
	assert_object(counter.display._selected).is_same(counter.keeper)
	assert_int(counter.display._session.buy(&"herring")).is_equal(ShopSession.Result.SOLD_OUT)
	assert_int(Game.pockets.coins).is_equal(price)
	counter.display.close()


func test_inspecting_a_fish_keeps_the_hoop_moving_and_the_player_at_the_counter() -> void:
	var counter: ShopCounter = _world.get_node(^"Promenade/Fishmonger/Browse") as ShopCounter
	var hoop: RigidBody3D = _world.get_node(^"PromenadeLife/Hoop") as RigidBody3D
	for child: String in ["Dot", "Otis"]:
		var routine: Node = _world.get_node("Islanders/Neighbours/%s/Routine" % child)
		routine.process_mode = Node.PROCESS_MODE_INHERIT
	var player: Player3D = place_player_3d(_runner, counter.global_position)
	await physics_ticks(_runner, 20)
	var start: Vector3 = player.global_position
	var wheel: Vector3 = hoop.global_position
	assert_bool(counter.visit(player)).is_true()
	counter.display.move_selection(Vector2.DOWN)
	counter.display.confirm()
	assert_bool(get_tree().paused).is_false()
	assert_bool(player.controls_enabled).is_false()
	await walk(_runner, "move_right", 45)
	assert_bool(counter.is_open()).is_true()
	assert_float(player.global_position.distance_to(start)).is_less(0.05)
	assert_bool(hoop.freeze).is_false()
	assert_bool(hoop.global_position.is_equal_approx(wheel)).is_false()
	counter.display.close()
	assert_bool(player.controls_enabled).is_true()
	assert_bool(player.camera_rig.can_process()).is_true()
	assert_bool(player.is_physics_processing()).is_true()


func test_choosing_tom_at_the_counter_talks_without_buying() -> void:
	var counter: ShopCounter = _world.get_node(^"Promenade/Fishmonger/Browse") as ShopCounter
	var player: Player3D = place_player_3d(_runner, counter.global_position)
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	var conversation: Conversation = _walk.conversation
	assert_bool(counter.visit(player)).is_true()
	counter.display.move_selection(Vector2.DOWN)
	counter.display.move_selection(Vector2.UP)
	counter.display.confirm()
	assert_bool(conversation.is_active()).is_true()
	assert_bool(get_tree().paused).is_false()
	assert_bool(counter.is_open()).is_false()
	for i: int in 50:
		if not conversation.is_active():
			break
		if conversation.choices_waiting() > 0:
			conversation.move_choice(-1 - conversation.selected_choice())
		conversation.press()
		await physics_ticks(_runner, 2)
	assert_bool(conversation.is_active()).is_false()
	assert_bool(player.controls_enabled).is_true()
	assert_object(player.get_viewport().get_camera_3d()).is_same(camera)
	assert_bool(player.toolbar.has_item(&"herring")).is_false()


func test_fish_with_an_empty_purse_and_a_full_toolbar() -> void:
	var counter: ShopCounter = _world.get_node(^"Promenade/Fishmonger/Browse") as ShopCounter
	var player: Player3D = place_player_3d(_runner, counter.global_position)
	assert_bool(counter.visit(player)).is_true()
	counter.display.move_selection(Vector2.DOWN)
	counter.display.confirm()
	assert_int(counter.display.trade()).is_equal(ShopSession.Result.TOO_POOR)
	assert_bool(player.toolbar.has_item(&"herring")).is_false()
	counter.display.close()
	fill_toolbar(player.toolbar)
	assert_bool(player.toolbar.is_full()).is_true()
	Game.pockets.earn(counter.shop.row_for(&"herring").price)
	assert_bool(counter.visit(player)).is_true()
	counter.display.move_selection(Vector2.DOWN)
	counter.display.confirm()
	assert_int(counter.display.trade()).is_equal(ShopSession.Result.BOUGHT)
	counter.display.close()
	var dropped: bool = false
	for child: Node in player.get_parent().get_children():
		var pickup: Pickup3D = child as Pickup3D
		if pickup != null and pickup.item != null and pickup.item.item.id == &"herring":
			dropped = pickup.global_position.distance_to(player.global_position) < 1.0
	assert_bool(dropped).is_true()


func test_toms_stew_fish_is_reachable_without_paying_at_the_counter() -> void:
	var stall: Node3D = _world.get_node(^"Promenade/Fishmonger") as Node3D
	var counter: ShopCounter = stall.get_node(^"Browse") as ShopCounter
	var tom: Crewmate = _world.get_node(^"Islanders/Fisherman") as Crewmate
	var player: Player3D = place_player_3d(_runner, counter.global_position)
	player.face_towards(stall.global_position)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	Game.dialogue.set_flag(&"home_asked")
	await physics_ticks(_runner, 30)
	assert_object(counter.keeper).is_same(tom)
	assert_str(detector.interact_prompt()).is_equal(tom.prompt())
	assert_int(Game.pockets.coins).is_equal(0)
	assert_bool(await talk_through(_runner, _walk.conversation, tom, player)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_true()
	assert_bool(player.toolbar.has_item(&"herring")).is_true()
	assert_bool(counter.is_open()).is_false()
	await physics_ticks(_runner, 6)
	assert_str(detector.interact_prompt()).is_equal(counter.prompt)


func test_the_hoop_changes_hands_and_waits_for_both_children() -> void:
	var hoop: RigidBody3D = _world.get_node(^"PromenadeLife/Hoop") as RigidBody3D
	var dot: Crewmate = _world.get_node(^"Islanders/Neighbours/Dot") as Crewmate
	var otis: Crewmate = _world.get_node(^"Islanders/Neighbours/Otis") as Crewmate
	for child: Crewmate in [dot, otis]:
		child.get_node(^"Routine").process_mode = Node.PROCESS_MODE_INHERIT
	var start: Vector3 = hoop.position
	var turned: bool = false
	var froze_in_play: bool = false
	# Require a pass across the lane. The small rock before the first push
	# also reverses the wheel, but is not an exchange between the children.
	for tick: int in 600:
		await physics_ticks(_runner, 1)
		froze_in_play = froze_in_play or hoop.freeze
		if hoop.position.x > maxf(start.x, 0.0) and hoop.linear_velocity.x < -0.1:
			turned = true
			break
	assert_bool(turned).is_true()
	assert_bool(froze_in_play).is_false()
	var hands: CharacterModel = dot.get_node(^"Model/Character") as CharacterModel
	assert_object(hands.grip_left).is_not_null()
	assert_bool(hoop.visible).is_true()
	dot.set_present(false)
	await physics_ticks(_runner, 3)
	assert_bool(hoop.visible).is_false()
	assert_bool(hoop.freeze).is_true()
	assert_object(hands.grip_left).is_null()
	assert_object(hands.grip_right).is_null()
	dot.set_present(true)
	var resumed: bool = false
	for tick: int in 600:
		await physics_ticks(_runner, 1)
		if hoop.position.x < 0.0 and hoop.linear_velocity.x > 0.1:
			resumed = true
			break
	assert_bool(resumed).is_true()
	assert_bool(hoop.visible).is_true()


func test_the_whole_of_the_store_stands_on_the_ground() -> void:
	var store: Node3D = _world.find_child("GeneralStore", true, false) as Node3D
	var terrain: Terrain3D = _world.find_child("Terrain", true, false) as Terrain3D
	for point: Vector3 in _footprint():
		var ground: float = terrain.data.get_height(point)
		# A little of the back of the slope may rise round a post, never a drop.
		assert_float(ground - store.global_position.y).override_failure_message(
				"the ground at %s is %.2f" % [point, ground]).is_between(-0.2, 1.0)


func test_the_store_is_clear_of_the_evenings_other_places() -> void:
	for mark: Node in get_tree().get_nodes_in_group("marks"):
		var at: Vector3 = (mark as Node3D).global_position
		for point: Vector3 in _footprint():
			var near: float = Vector2(at.x - point.x, at.z - point.z).length()
			assert_float(near).override_failure_message(
					"the store is %.1f m from the mark %s" % [near, mark.name]).is_greater(1.0)


func test_the_wall_stops_the_player_at_the_bend_and_beside_the_counter() -> void:
	var player: Player3D = place_player_3d(_runner, Vector3(37, 14, 42.9))
	await physics_ticks(_runner, 30)
	var over_bend: bool = await walk_to_3d(_runner, player, Vector3(37, 12, 39), 90, 0.3)
	assert_bool(over_bend).is_false()
	assert_float(player.global_position.z).is_between(41.2, 42.2)
	player = place_player_3d(_runner, Vector3(40.5, 14.5, 45))
	await physics_ticks(_runner, 30)
	var over_edge: bool = await walk_to_3d(_runner, player, Vector3(45, 12, 45), 80, 0.3)
	assert_bool(over_edge).is_false()
	assert_float(player.global_position.x).is_between(41.7, 43.2)
	assert_bool(player.is_on_floor()).is_true()


func test_the_receipt_and_garland_follow_the_store() -> void:
	var shop: Node3D = _world.get_node(^"GeneralStore") as Node3D
	var prep: Node = _world.find_child("HomePreparations", true, false)
	for helper: String in ["Tess", "Fern"]:
		var props: Node3D = prep.get_node(NodePath(helper)) as Node3D
		assert_bool(props.global_transform.is_equal_approx(shop.global_transform)).is_true()


func test_the_store_does_not_touch_the_jetty_cottage() -> void:
	var cottage: Node3D = _world.find_child("JettyCottage", true, false) as Node3D
	var nearest: float = INF
	for mesh: Node in cottage.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = mesh as MeshInstance3D
		var bounds: AABB = instance.global_transform * instance.mesh.get_aabb()
		for point: Vector3 in _footprint():
			var closest: Vector3 = point.clamp(bounds.position, bounds.end)
			nearest = minf(nearest, Vector2(closest.x - point.x, closest.z - point.z).length())
	assert_float(nearest).is_greater(0.3)


func test_the_first_visit_shows_the_spice_so_it_is_not_hidden() -> void:
	assert_bool(Game.dialogue.is_set(&"home_spice_seen")).is_false()

	_hear_the_greeting()

	assert_bool(Game.dialogue.is_set(&"home_spice_seen")).is_true()


func test_buying_sets_the_flags_the_evening_reads() -> void:
	for item: StringName in [&"lamp_oil", &"loaf", &"spice_packet"]:
		Game.pockets.earn(_counter().shop.row_for(item).price)
	Game.dialogue.set_flag(Shop.met_flag(&"general_store"))
	_hear_the_greeting()
	var player: Player3D = place_player_3d(_runner, _counter().global_position
			+ Vector3(0, 0.3, -0.9))
	_counter().visit(player)

	_buy(&"lamp_oil")
	_buy(&"loaf")
	_buy(&"spice_packet")

	assert_bool(Game.dialogue.is_set(&"home_oil")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_loaf")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_spent_coin")).is_true()
	assert_int(Game.pockets.coins).is_equal(0)


func test_with_the_crabs_spice_jo_says_why_she_has_none_once() -> void:
	Game.dialogue.set_flag(&"home_family_supper")
	Game.dialogue.set_flag(&"home_supper_spice")
	Game.dialogue.set_flag(&"home_spice_from_crab")
	var player: Player3D = place_player_3d(_runner, _counter().global_position)

	assert_bool(_counter().visit(player)).is_true()

	assert_bool(_walk.conversation.is_active()).is_true()
	assert_str(String(_walk.conversation._runner.section())).is_equal("crabs_packet")
	_walk.conversation.stop()
	# Told is told, over a save and a load too, and there's none to buy.
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_bool(_counter().shop.has_errand(Game.dialogue)).is_false()
	for offer: ShopSession.Offer in ShopSession.new(_counter().shop, Game.dialogue,
			Game.pockets).offers():
		assert_str(String(offer.row.item)).is_not_equal("spice_packet")


func test_jo_can_be_talked_to_at_her_counter() -> void:
	Game.dialogue.set_flag(&"home_spice_seen")
	Game.dialogue.set_flag(Shop.met_flag(&"general_store"))
	var player: Player3D = place_player_3d(_runner, _counter().global_position)
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	assert_bool(_counter().visit(player)).is_true()
	_counter().display.move_selection(Vector2.UP)
	assert_object(_counter().display._selected).is_same(_counter().keeper)
	_counter().display.confirm()

	assert_bool(_walk.conversation.is_active()).is_true()
	assert_bool(_counter().is_open()).is_false()
	# Not her first-visit welcome over again.
	assert_str(String(_walk.conversation._runner.section())).is_equal("browsing")
	_walk.conversation.stop()
	assert_bool(player.controls_enabled).is_true()
	assert_object(player.get_viewport().get_camera_3d()).is_same(camera)


func test_a_save_from_before_shared_counters_keeps_its_gap_on_toms_trays() -> void:
	var counter: ShopCounter = _world.get_node(^"Promenade/Fishmonger/Browse") as ShopCounter
	var places: Array[ShopGood] = counter.display._places_for(&"herring", false)
	# The names and the bit are what those saves hold: the second fish along.
	Game.dialogue.restore({"shop.fishmonger.herring": 1, "home_herring_gaps": 2})

	for i: int in places.size():
		assert_bool(places[i].visible).is_equal(i != 1)
