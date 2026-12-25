extends GameTestSuite
## Finding Gran's wild thyme (#792): the hives answer only once Nell has told
## you to ask, the thyme can be picked once and is never lost to a full
## toolbar, and the ledge it grows on can be walked down to and back up from.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null
var _bees: AskTheBees = null


func before_test() -> void:
	Game.dialogue.reset()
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
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	(root.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world = root
	_walk = walk
	_bees = root.find_child("AskTheBees", true, false) as AskTheBees
	await physics_ticks(_runner, 5)


func after_test() -> void:
	Game.pockets.reset()
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func _hive(whose: StringName) -> Beehive:
	for node: Node in _world.get_tree().get_nodes_in_group(Beehive.GROUP):
		if (node as Beehive).hive == whose:
			return node as Beehive
	return null


# Through the title, so the player can be walked.
func _come_ashore() -> void:
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)
	assert_bool(_walk.player.controls_enabled).is_true()


# The free hour as a player has it: Nell has asked, and the evening is where their voyage
# has it (the first watch is at dusk, with the lamps lit).
func _free_hour() -> void:
	for told: StringName in [&"home_first_watch", &"home_family_supper", &"home_bees_told",
			AskTheBees.WARNED]:
		Game.dialogue.set_flag(told)
	var evening: EveningLight = _world.get_node(^"EveningLight") as EveningLight
	evening.snap_to(evening.errand_step())


# Puts lit heather in [param player]'s hand, so the bees let them by.
func _light_heather(player: Player3D) -> void:
	for told: StringName in [AskTheBees.PULLED, AskTheBees.LIT]:
		Game.dialogue.set_flag(told)
	player.toolbar.add(ItemInstance.new(AskTheBees.HEATHER))
	_bees.light_heather(player)
	_bees.smoke.burn_seconds = 600.0
	_bees.smoke._left = 600.0


func _hush() -> void:
	while _walk.conversation.is_active():
		_walk.conversation.skip()
		await physics_ticks(_runner, 2)


func test_each_hive_has_bees_of_its_own_and_only_answers_once_nell_has_said() -> void:
	for whose: StringName in [&"green", &"yellow"]:
		var hive: Beehive = _hive(whose)
		assert_object(hive.bees).is_not_null()
		assert_str(hive.bees.hive).is_equal(whose)
		assert_bool(hive.can_ask()).is_false()
	Game.dialogue.set_flag(&"home_bees_told")
	for whose: StringName in [&"green", &"yellow"]:
		assert_bool(_hive(whose).can_ask()).is_true()
	# Asking is never a wrong turn: both can be asked, whatever you've tasted.
	assert_bool(Game.dialogue.is_set(&"home_honey_green")).is_false()
	_hive(&"yellow").ask(_walk.player)
	assert_bool(_walk.conversation.is_active()).is_true()
	await _hush()
	assert_bool(Game.dialogue.is_set(&"home_hives_asked")).is_true()
	# One string to follow at a time: the hive you asked is out, the other's in.
	_hive(&"green").ask(_walk.player)
	await _hush()
	assert_float(_hive(&"green").bees.bustle).is_greater(_hive(&"yellow").bees.bustle)
	assert_object(_walk.player.camera_rig.held_shot()).is_null()


func test_the_green_bees_end_at_the_thyme_and_the_yellow_ones_dont() -> void:
	var ends: Dictionary[StringName, float] = {}
	for line: BeeLine in _bees.lines:
		var end: Vector3 = line.to_global(line.curve.sample_baked(line.curve.get_baked_length()))
		ends[line.hive] = end.distance_to(_bees.thyme.global_position)
	assert_float(ends[&"green"]).is_less(2.5)
	assert_float(ends[&"yellow"]).is_greater(8.0)


func test_the_thyme_is_picked_once_and_only_when_its_wanted() -> void:
	var player: Player3D = _walk.player
	assert_bool(_bees.pick(player)).is_false()
	await _hush()
	assert_bool(player.toolbar.has_item(&"thyme")).is_false()
	Game.dialogue.set_flag(&"home_bees_told")
	var onion: Item = Catalog.load_default().find_item(&"onion")
	while not player.toolbar.is_full():
		player.toolbar.add(ItemInstance.new(onion))
	assert_bool(_bees.pick(player)).is_false()
	await _hush()
	_bees.swarm.mood = BeeSwarm.Mood.DROWSY
	# Hands full of other things don't stop you: Nell's range hands you a sprig.
	assert_bool(_bees.pick(player)).is_true()
	await _hush()
	assert_bool(Game.dialogue.is_set(&"home_supper_thyme")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_thyme_found")).is_true()
	# What you came all this way for is never a stray click from the sea.
	assert_bool((load("res://data/items/thyme.tres") as Item).throwable).is_false()
	player.toolbar.take_item(Toolbar.SLOT_COUNT - 1)
	assert_bool(_bees.pick(player)).is_false()
	await _hush()
	await physics_ticks(_runner, 2)


# The real player, collision and floor rules, down the worn way and back up it.
func test_the_ledge_can_be_walked_down_to_and_back_up_from() -> void:
	await _come_ashore()
	Game.dialogue.set_flag(&"home_bees_told")
	var way: Array[Vector3] = [Vector3(21.8, 28, 98.2), Vector3(25.5, 27, 100.5),
			Vector3(28.0, 26.4, 101.3), Vector3(30.0, 25.6, 101.9), Vector3(31.3, 24.8, 103.0),
			Vector3(31.65, 24.1, 104.1), Vector3(31.0, 23.2, 105.3), Vector3(30.2, 22.95, 105.3)]
	var player: Player3D = place_player_3d(_runner, way[0] + Vector3.UP)
	_light_heather(player)
	await physics_ticks(_runner, 30)
	for back: bool in [false, true]:
		if back:
			way.reverse()
		for i: int in range(1, way.size()):
			var reached: bool = await walk_to_3d(_runner, player, way[i], 200, 0.6)
			assert_bool(reached).override_failure_message("blocked at %s towards %s, %s"
					% [player.global_position, way[i], "back up" if back else "down"]).is_true()
			if not reached:
				return
		if not back:
			await physics_ticks(_runner, 5)
			var detector: InteractionDetector3D = player.get_node(
					^"InteractionDetector") as InteractionDetector3D
			assert_str(detector.interact_prompt()).is_equal("Pick wild thyme")
	assert_int(duellist_of(player).hearts.halves).is_equal(6)


# Trusting the bees has to work: straight after them, over the edge, no path.
func test_walking_straight_after_the_green_bees_lands_you_at_the_thyme() -> void:
	await _come_ashore()
	Game.dialogue.set_flag(&"home_bees_told")
	var player: Player3D = place_player_3d(_runner, Vector3(24.9, 28.0, 100.3))
	await physics_ticks(_runner, 20)
	_light_heather(player)
	await walk_to_3d(_runner, player, Vector3(29.4, 23.0, 105.0), 300, 0.6)
	await physics_ticks(_runner, 45)
	assert_float(player.global_position.distance_to(Vector3(29.4, 23.2, 105.0))
			).override_failure_message("ended up at %s" % player.global_position).is_less(1.5)


# The step stops you short, facing the door: that has to be near enough.
func test_nells_door_opens_from_square_in_front_of_it() -> void:
	await _come_ashore()
	Game.dialogue.set_flag(&"home_at_nells")
	var player: Player3D = place_player_3d(_runner, Vector3(-25.0, 14.6, 32.5))
	await physics_ticks(_runner, 20)
	await walk_to_3d(_runner, player, Vector3(-23.8, 14.35, 34.2), 90, 0.3)
	await physics_ticks(_runner, 5)
	var detector: InteractionDetector3D = player.get_node(
			^"InteractionDetector") as InteractionDetector3D
	assert_str(detector.interact_prompt()).is_equal("Open door")


func test_nobody_walks_off_the_lip_of_the_ledge() -> void:
	await _come_ashore()
	for towards: Vector3 in [Vector3(29.9, 23, 112), Vector3(33, 23, 111), Vector3(36, 23, 106)]:
		var player: Player3D = place_player_3d(_runner, Vector3(30.4, 23.6, 105.8))
		await physics_ticks(_runner, 20)
		var from: Vector3 = player.global_position
		await walk_to_3d(_runner, player, towards, 150, 0.5)
		assert_float(player.global_position.distance_to(from)).is_greater(0.3)
		assert_float(player.global_position.y).override_failure_message(
				"fell to %s going towards %s" % [player.global_position, towards]).is_greater(22.0)


# The steps run beside the drop, and a fresh player walked over it going home.
func test_nobody_walks_off_the_side_of_the_steps() -> void:
	await _come_ashore()
	for from: Vector3 in [Vector3(31.2, 23.8, 105.2), Vector3(31.6, 24.6, 104.1),
			Vector3(31.4, 25.2, 103.2), Vector3(31.3, 25.6, 102.2), Vector3(31.6, 26.0, 101.0)]:
		for aside: Vector3 in [Vector3(8, 0, 0), Vector3(6, 0, -3), Vector3(6, 0, 3)]:
			var player: Player3D = place_player_3d(_runner, from)
			await physics_ticks(_runner, 20)
			await walk_to_3d(_runner, player, from + aside, 120, 0.5)
			assert_float(player.global_position.y).override_failure_message(
					"fell to %s from %s" % [player.global_position, from]).is_greater(22.0)


# Two paths can pass close on the page with a cliff between them, so this walks
# the pencilled way for real, from outside Nell's door to the hives.
func test_nells_pencilled_way_can_be_walked_and_goes_once_youve_been() -> void:
	Game.dialogue.set_flag(&"home_bees_told")
	var been: HomeExploration = HomeExploration.new()
	var hives: HomeChart.Place = null
	for place: HomeChart.Place in HomeChart.landmarks(_world, been):
		if place.pointed_out:
			hives = place
	assert_object(hives).is_not_null()
	await _come_ashore()
	var out: Vector3 = (_world.get_node(^"NellsStepOut") as Marker3D).global_position
	var player: Player3D = place_player_3d(_runner, out + Vector3.UP * 0.5)
	await physics_ticks(_runner, 20)
	for i: int in range(2, hives.way.size(), 2):
		var cell: Vector2 = hives.way[i] + Vector2(HomeExploration.ORIGIN)
		var reached: bool = await walk_to_3d(_runner, player, Vector3(cell.x, 0, cell.y), 240, 1.2)
		assert_bool(reached).override_failure_message("Nell's way is blocked at %s, going to %s"
				% [player.global_position, cell]).is_true()
		if not reached:
			return
	assert_float(player.global_position.distance_to(_hive(&"green").global_position)).is_less(6.0)
	been.visit(_hive(&"green").global_position)
	for place: HomeChart.Place in HomeChart.landmarks(_world, been):
		assert_array(place.way).is_empty()


# One visit for all of it: starting the island costs seconds.
func test_the_swarm_warns_you_stings_and_sends_you_home_with_everything() -> void:
	await _come_ashore()
	Game.dialogue.set_flag(&"home_bees_told")
	var swarm: BeeSwarm = _bees.swarm
	# The top step is far enough.
	var player: Player3D = place_player_3d(_runner, Vector3(30.0, 26.1, 101.9))
	var hearts: Hearts = duellist_of(player).hearts
	await physics_ticks(_runner, 150)
	assert_int(swarm.mood).is_equal(BeeSwarm.Mood.SETTLED)
	# The first time they rise you're told they mind, once, and it costs you nothing.
	var talk: Conversation = _walk.conversation
	assert_bool(Game.dialogue.is_set(AskTheBees.WARNED)).is_false()
	place_player_3d(_runner, Vector3(30.4, 23.3, 105.8))
	await physics_ticks(_runner, 10)
	assert_bool(talk.is_active()).is_true()
	assert_bool(Game.dialogue.is_set(AskTheBees.WARNED)).is_true()
	await physics_ticks(_runner, 200)
	assert_int(hearts.halves).is_equal(6)
	await _hush()
	place_player_3d(_runner, Vector3(30.0, 26.1, 101.9))
	await physics_ticks(_runner, 150)
	# A moment's warning, and time to step back.
	place_player_3d(_runner, Vector3(30.4, 23.3, 105.8))
	await physics_ticks(_runner, 50)
	assert_int(swarm.mood).is_equal(BeeSwarm.Mood.LIFTED)
	assert_int(hearts.halves).is_equal(6)
	place_player_3d(_runner, Vector3(30.0, 26.1, 101.9))
	await physics_ticks(_runner, 180)
	assert_int(swarm.mood).is_equal(BeeSwarm.Mood.SETTLED)
	assert_int(hearts.halves).is_equal(6)
	# Reaching for it says why not, and reading that costs you nothing.
	place_player_3d(_runner, Vector3(30.4, 23.3, 105.8))
	await physics_ticks(_runner, 20)
	assert_str(_bees.prompt()).is_not_empty()
	assert_bool(_bees.pick(player)).is_false()
	await physics_ticks(_runner, 200)
	assert_int(hearts.halves).is_equal(6)
	assert_bool(Game.dialogue.is_set(AskTheBees.FIRST_STING)).is_false()
	await _hush()
	# Stay, and they see you off.
	player.toolbar.add(ItemInstance.new(AskTheBees.HEATHER))
	var slot: int = 0
	while player.toolbar.get_item(slot) == null \
			or player.toolbar.get_item(slot).item.id != &"heather":
		slot += 1
	place_player_3d(_runner, Vector3(30.4, 23.3, 105.8))
	for i: int in 900:
		if Game.dialogue.is_set(AskTheBees.STUNG):
			break
		await physics_ticks(_runner, 1)
	assert_float(player.global_position.distance_to(_bees.wake_spot.global_position)).is_less(1.0)
	assert_int(hearts.halves).is_equal(6)
	assert_bool(player.toolbar.has_item(&"heather")).is_true()
	assert_bool(_bees.is_wanted()).is_true()
	await _hush()
	assert_bool(player.controls_enabled).is_true()
	# Smoke settles them until it's spent. Put away, it makes none.
	Game.dialogue.set_flag(AskTheBees.LIT)
	player.toolbar.select(slot)
	_bees.light_heather(player)
	place_player_3d(_runner, Vector3(30.4, 23.3, 105.8))
	await physics_ticks(_runner, 10)
	assert_int(swarm.mood).is_equal(BeeSwarm.Mood.DROWSY)
	assert_bool(_bees.smoke.can_light(player.toolbar.top())).is_false()
	player.toolbar.select((slot + 1) % Toolbar.SLOT_COUNT)
	await physics_ticks(_runner, 5)
	assert_bool(_bees.smoke.is_smoking()).is_false()
	player.toolbar.select(slot)
	_bees.smoke._left = 0.05
	await physics_ticks(_runner, 10)
	assert_bool(player.toolbar.has_item(&"heather")).is_false()
	assert_bool(_bees.smoke.is_lit()).is_false()
	# Smoke that runs out beside them still brings the warning before the first sting.
	var rises: Array[int] = [0]
	swarm.lifted.connect(func() -> void: rises[0] += 1)
	swarm._drowsy = 0.05
	await physics_ticks(_runner, 10)
	assert_int(rises[0]).is_equal(1)
	# But once stung you know, so there is nothing to be told.
	Game.dialogue.clear(AskTheBees.WARNED)
	swarm.settle()
	await physics_ticks(_runner, 10)
	assert_int(rises[0]).is_equal(2)
	assert_bool(Game.dialogue.is_set(AskTheBees.WARNED)).is_false()


func test_something_sweet_a_hook_or_the_thyme_itself_gets_you_past_the_bees() -> void:
	await _come_ashore()
	Game.dialogue.set_flag(LauncherBoard.FROM)
	Game.dialogue.set_flag(&"home_bees_told")
	var player: Player3D = place_player_3d(_runner, Vector3(28.4, 27.0, 101.6))
	var sweet: ItemInstance = ItemInstance.new(load("res://data/items/blackberries.tres") as Item)
	ThrownFood.throw(_world, Vector3(31.6, 25.4, 104.4), Vector3.ZERO, sweet)
	for i: int in 400:
		if _bees.swarm.mood == BeeSwarm.Mood.FEEDING:
			break
		await physics_ticks(_runner, 1)
	assert_int(_bees.swarm.mood).is_equal(BeeSwarm.Mood.FEEDING)
	assert_bool(_bees.swarm.lets_you_pick()).is_true()
	_bees.swarm._meal_left = 0.1
	await physics_ticks(_runner, 20)
	assert_bool(_bees.swarm.lets_you_pick()).is_false()

	(_world.get_node(^"Launchers/Board") as LauncherBoard).take()
	await _hush()
	var hook: Grapple = _world.get_node(^"Grapple") as Grapple
	_runner.simulate_action_press("interact")
	for i: int in 25:
		var way: Vector3 = _bees.swarm.global_position - player.camera_rig.camera.global_position
		player.camera_rig.yaw = CameraRig.yaw_along(way)
		player.camera_rig.pitch = asin(way.normalized().y)
		await physics_ticks(_runner, 1)
	var aimed: HookCatch = hook.aim
	_runner.simulate_action_release("interact")
	assert_int(aimed.kind).is_equal(HookCatch.Kind.FETCH)
	hook.fire_at(aimed)
	for i: int in 400:
		if Game.dialogue.is_set(&"home_supper_thyme"):
			break
		await physics_ticks(_runner, 1)
	assert_bool(Game.dialogue.is_set(&"home_supper_thyme")).is_true()
	await _hush()
	# Calm for good, and for whoever loads this voyage.
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_bool(_bees.swarm.guards).is_false()


func test_the_bees_are_in_bed_before_you_are() -> void:
	Game.dialogue.set_flag(&"home_bees_told")
	Game.dialogue.set_flag(&"home_bedtime")
	for line: BeeLine in _bees.lines:
		assert_bool(line.visible).is_false()
	assert_bool(_hive(&"green").can_ask()).is_false()


func test_the_ground_follows_the_camera_you_look_through() -> void:
	var ground: Terrain3D = _world.get_node(^"Island/Terrain") as Terrain3D
	for i: int in 2:
		var camera: Camera3D = Camera3D.new()
		_world.add_child(camera)
		camera.make_current()
		await await_idle_frame()
		await await_idle_frame()
		assert_object(ground.get_camera()).is_same(camera)
		camera.free()


# What #996 added shares a running island between checks: starting one costs seconds.
func test_lamps_light_heather_and_it_is_held_on_to_at_the_patch() -> void:
	await _come_ashore()
	_free_hour()
	_check_the_lamp_by_the_hives()
	_check_anything_in_the_flames_group()
	await _check_any_lit_flame_lights_heather()
	await _check_the_patch_with_lit_heather()
	await _check_the_view_tilts_up()


func test_the_hints_the_net_and_the_launchers_in_the_free_hour() -> void:
	await _come_ashore()
	_free_hour()
	await _check_the_words_above_the_toolbar()
	await _start_over()
	await _check_the_net_beside_a_hive()
	await _start_over()
	await _check_the_net_and_what_is_done_with()
	await _start_over()
	await _check_an_aim_already_begun()
	await _start_over()
	await _check_landing_on_the_first_ring()
	await _start_over()
	await _check_maras_fire()


# The fire by Mara's door lights heather, and stands clear of the ways people walk (#1007).
func _check_maras_fire() -> void:
	var fire: CookFire = _bees.get_node(^"MarasFire") as CookFire
	var beside: Vector3 = fire.global_position + Vector3(-1.1, 0.2, 0.0)
	assert_object(Flames.near(_world.get_tree(), beside)).is_not_null()
	var middle: Vector2 = _flat(fire)
	for spot: Node in _world.get_node(^"Islanders/RidgePaths").get_children():
		assert_float(_flat(spot).distance_to(middle)).override_failure_message(
				"The fire is in the way at %s." % spot.name).is_greater(1.1)
	# The ways they really walk: along the footpaths, or straight between stops close together.
	for round_name: String in ["MaraRound", "AshRound"]:
		var stops: Array[Node] = _world.get_node(
				"Islanders/Neighbours/" + round_name).get_children()
		for from: Node in stops:
			for to: Node in stops:
				assert_float(_clearance(middle, from as Node3D, to as Node3D)) \
						.override_failure_message("The fire is in the way from %s to %s."
						% [from.name, to.name]).is_greater(0.9)
	# The bunch beside it is for the taking while the thyme is wanted, one at a time.
	var player: Player3D = _walk.player
	var reach: Interactable3D = fire.get_node(^"Bunch/Reach") as Interactable3D
	assert_str(reach.interact_prompt(player)).is_equal("Take some heather")
	reach.interact(player)
	assert_bool(player.toolbar.has_item(AskTheBees.HEATHER.id)).is_true()
	await _hush()
	assert_str(reach.interact_prompt(player)).is_not_equal("Take some heather")


# How near to [param middle] somebody comes, walking from one stop to another.
func _clearance(middle: Vector2, from: Node3D, to: Node3D) -> float:
	var start: Vector3 = from.global_position
	var end: Vector3 = to.global_position
	var way: PackedVector3Array = PackedVector3Array()
	if start.distance_to(end) >= Islander.A_FEW_STEPS:
		way = Walkways.footpaths_near(from, start).route_in_world(start, end)
	way.insert(0, start)
	way.append(end)
	var least: float = INF
	for i: int in way.size() - 1:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(middle,
				Vector2(way[i].x, way[i].z), Vector2(way[i + 1].x, way[i + 1].z))
		least = minf(least, nearest.distance_to(middle))
	return least


func _flat(node: Node) -> Vector2:
	var at: Vector3 = (node as Node3D).global_position
	return Vector2(at.x, at.z)


# Back to the start of the free hour, for the next check on the same island.
func _start_over() -> void:
	await _hush()
	Game.dialogue.reset()
	_bees.smoke.put_out()
	var bar: Toolbar = _walk.player.toolbar
	for slot: int in Toolbar.SLOT_COUNT:
		if bar.get_item(slot) != null:
			bar.take_item(slot)
	_free_hour()


# The one by the hives is the one the quest sends you past (#996).
func _check_the_lamp_by_the_hives() -> void:
	var lamp: Lantern = _world.get_node(^"Island/Lamps/Lamp17/LanternHook/Lantern") as Lantern
	assert_bool(lamp.lit and lamp.is_visible_in_tree()).is_true()
	var under: Vector3 = lamp.global_position + Vector3(0.0, -2.5, -1.0)
	assert_object(Flames.near(_world.get_tree(), under)).is_not_null()


# A candle isn't a lantern, and is a flame all the same; one you can't see isn't.
func _check_anything_in_the_flames_group() -> void:
	var candle: Node3D = auto_free(Node3D.new())
	_world.add_child(candle)
	candle.global_position = Vector3(0.0, 500.0, 0.0)
	var feet: Vector3 = candle.global_position + Vector3(1.0, -1.0, 0.0)
	assert_object(Flames.near(_world.get_tree(), feet)).is_null()
	candle.add_to_group(Flames.GROUP)
	assert_object(Flames.near(_world.get_tree(), feet)).is_not_null()
	candle.hide()
	assert_object(Flames.near(_world.get_tree(), feet)).is_null()


# Any real flame, not one lamp in particular (#996).
func _check_any_lit_flame_lights_heather() -> void:
	Game.dialogue.set_flag(AskTheBees.PULLED)
	var player: Player3D = _walk.player
	player.toolbar.add(ItemInstance.new(AskTheBees.HEATHER))
	for slot: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(slot)
		if held != null and held.item.id == &"heather":
			player.toolbar.select(slot)
	var detector: InteractionDetector3D = player.get_node(
			^"InteractionDetector") as InteractionDetector3D
	var lamps: Array[Node] = _world.get_tree().get_nodes_in_group(Lantern.GROUP)
	var lit: int = 0
	for node: Node in lamps:
		var lamp: Lantern = node as Lantern
		if not lamp.lit or not lamp.is_visible_in_tree():
			continue
		lit += 1
		var feet: Vector3 = lamp.global_position + Vector3(0.5, -2.5, 0.0)
		assert_bool(Flames.near(_world.get_tree(), feet) != null).override_failure_message(
				"%s lights nothing" % lamp.get_path()).is_true()
		assert_object(Flames.near(_world.get_tree(), feet + Vector3(6, 0, 6))).is_not_equal(
				lamp.global_position)
	assert_int(lit).is_greater(1)
	# Nowhere near one, the hint says where to take it.
	place_player_3d(_runner, Vector3(25.6, 28.6, 95.5))
	await physics_ticks(_runner, 20)
	assert_bool(_bees.can_light_here(player)).is_false()
	assert_str(_bees.hud_hint()).is_not_empty()
	# Unlit, the screen doesn't offer to throw it, though it can still be thrown.
	var thrower: Thrower = _world.find_child("Thrower", true, false) as Thrower
	assert_bool(thrower.can_throw()).is_true()
	assert_str(detector.tool_prompt()).is_empty()
	# By the lamp at the mill, which has its own thing to do, Use still lights it.
	var board: Node3D = _world.get_node(^"Launchers/Board/Lantern") as Node3D
	place_player_3d(_runner, Vector3(board.global_position.x, 14.35,
			board.global_position.z - 1.2))
	await physics_ticks(_runner, 30)
	assert_bool(_bees.can_light_here(player)).is_true()
	assert_str(detector.tool_prompt()).is_equal("Light the heather")
	assert_bool(thrower.can_throw()).is_false()
	assert_bool(detector.try_use()).is_true()
	assert_bool(_bees.smoke.is_lit()).is_true()


func _check_the_patch_with_lit_heather() -> void:
	var player: Player3D = _walk.player
	_bees.smoke.burn_seconds = 600.0
	_bees.smoke._left = 600.0
	for slot: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(slot)
		if held != null and held.item.id == &"heather":
			player.toolbar.select(slot)
	await _hush()
	var detector: InteractionDetector3D = player.get_node(
			^"InteractionDetector") as InteractionDetector3D
	place_player_3d(_runner, _bees.swarm.global_position + Vector3(1.2, -0.2, 0.3))
	await physics_ticks(_runner, 90)
	await _hush()
	assert_bool(_bees.swarm.lets_you_pick()).is_true()
	assert_str(detector.tool_prompt()).not_contains("Throw")
	assert_str(_bees.hud_hint()).is_not_empty()


# Already facing it, there's only the tilt to do.
func _check_the_view_tilts_up() -> void:
	var rig: CameraRig = _walk.player.camera_rig
	rig.yaw = 0.0
	rig.pitch = 0.0
	rig.show_point(_walk.player.global_position + Vector3(0.0, 30.0, -6.0))
	await physics_ticks(_runner, 150)
	assert_float(rad_to_deg(rig.pitch)).is_equal_approx(CameraRig.SHOW_PITCH_DEGREES, 1.0)
	# And it's let go: nothing pulls the view back afterwards.
	rig.orbit(0.0, -30.0)
	var left: float = rig.pitch
	await physics_ticks(_runner, 30)
	assert_float(rig.pitch).is_equal_approx(left, 0.001)


func _check_the_words_above_the_toolbar() -> void:
	var hint: KeyHint = _world.get_node(^"Meter/KeyHint") as KeyHint
	var board: LauncherBoard = _world.get_node(^"Launchers/Board") as LauncherBoard
	var player: Player3D = _walk.player
	# Nothing to say in the middle of nowhere.
	place_player_3d(_runner, Vector3(0.0, 500.0, 0.0))
	assert_str(board.hud_hint()).is_empty()
	assert_str(hint.wanted()).is_empty()
	# Beside the peg, with the launchers still on it.
	place_player_3d(_runner, board.global_position + Vector3(1.0, 0.5, 1.0))
	assert_bool(board.is_taken()).is_false()
	assert_str(board.hud_hint()).is_not_empty()
	assert_str(String(board.hud_hint_action())).is_empty()
	assert_str(hint.wanted()).is_equal(board.hud_hint())
	# Not with heather in hand, when it has its own to say, and one of them speaks.
	_bees.smoke.put_out()
	player.toolbar.add(ItemInstance.new(AskTheBees.HEATHER))
	for slot: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(slot)
		if held != null and held.item.id == &"heather":
			player.toolbar.select(slot)
	assert_str(board.hud_hint()).is_empty()
	assert_str(hint.wanted()).is_equal(_bees.hud_hint())
	# Never over a conversation.
	assert_bool(_walk.conversation.play(&"look", player, &"thyme_patch")).is_true()
	assert_str(hint.wanted()).is_empty()
	await _hush()
	Game.dialogue.set_flag(&"home_thyme_found")
	assert_str(board.hud_hint()).is_empty()


# Pressed for real: the hive is in focus, and the net still swings.
func _check_the_net_beside_a_hive() -> void:
	var player: Player3D = _walk.player
	Game.dialogue.set_flag(NetFishing.TOOL.owned_flag)
	player.give_owned_tools()
	for slot: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_tool(slot) == NetFishing.TOOL:
			player.toolbar.select(slot)
	var hive: Beehive = _hive(&"green")
	place_player_3d(_runner, hive.global_position + Vector3(0.1, 0.4, -1.2))
	player.face_towards(hive.global_position)
	# The net swings the way you're looking.
	player.camera_rig.look_along(hive.global_position - player.global_position)
	await physics_ticks(_runner, 30)
	var detector: InteractionDetector3D = player.get_node(
			^"InteractionDetector") as InteractionDetector3D
	assert_object(detector.focused).is_same(hive.get_node(^"Reach"))
	_runner.simulate_action_press("use_tool")
	await physics_ticks(_runner, 10)
	_runner.simulate_action_release("use_tool")
	for i: int in 40:
		if _walk.conversation.is_active():
			break
		await physics_ticks(_runner, 6)
	assert_bool(_walk.conversation.is_active()).is_true()
	await _hush()
	# It's the net's answer, not some other talk.
	assert_bool(Game.dialogue.is_set(AskTheBees.SMOKE_KNOWN)).is_true()


func _check_the_net_and_what_is_done_with() -> void:
	Game.dialogue.set_flag(&"home_bees_told")
	var net: NetFishing = _bees.net
	# A swing anywhere else is only a swing.
	net.swung.emit(Vector3.ZERO)
	assert_bool(_walk.conversation.is_active()).is_false()
	net.swung.emit(_bees.swarm.global_position)
	assert_bool(_walk.conversation.is_active()).is_true()
	await _hush()
	assert_bool(Game.dialogue.is_set(AskTheBees.SMOKE_KNOWN)).is_true()
	assert_bool(_hive(&"green").can_ask()).is_true()
	Game.dialogue.set_flag(&"home_thyme_found")
	Game.dialogue.set_flag(&"home_supper_thyme")
	assert_bool(_hive(&"green").can_ask()).is_false()
	# And a swing at the bees gets no more advice.
	net.swung.emit(_bees.swarm.global_position)
	assert_bool(_walk.conversation.is_active()).is_false()
	# The jar is only looked at: the lines end with nothing to taste.
	assert_bool(_walk.conversation.play(&"look", _walk.player, &"honey")).is_true()
	await _hush()
	assert_bool(Game.dialogue.is_set(&"home_honey_green")).is_false()
	assert_bool(_walk.conversation.is_active()).is_false()


func _check_an_aim_already_begun() -> void:
	Game.dialogue.set_flag(AskTheBees.PULLED)
	var player: Player3D = _walk.player
	player.toolbar.add(ItemInstance.new(AskTheBees.HEATHER))
	for slot: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(slot)
		if held != null and held.item.id == &"heather":
			player.toolbar.select(slot)
	var thrower: Thrower = _world.find_child("Thrower", true, false) as Thrower
	place_player_3d(_runner, Vector3(25.6, 28.6, 95.5))
	await physics_ticks(_runner, 10)
	_runner.simulate_action_press("use_tool")
	await physics_ticks(_runner, 10)
	var lamp: Node3D = _world.get_node(^"Island/Lamps/Lamp17/LanternHook/Lantern") as Node3D
	place_player_3d(_runner, lamp.global_position + Vector3(0.0, -2.5, -1.0))
	await physics_ticks(_runner, 10)
	assert_bool(_bees.can_light_here(player)).is_true()
	assert_object(thrower.throw()).is_not_null()
	_runner.simulate_action_release("use_tool")
	# A frame for what was thrown to settle in, or ending here leaves its nodes behind.
	await physics_ticks(_runner, 2)


func _check_landing_on_the_first_ring() -> void:
	var player: Player3D = _walk.player
	var board: LauncherBoard = _world.get_node(^"Launchers/Board") as LauncherBoard
	place_player_3d(_runner, Vector3(-15.9, 14.4, 34.2))
	await physics_ticks(_runner, 10)
	assert_bool(board.take()).is_true()
	await _hush()
	var first: Grip = _world.get_node(^"Launchers/Grips/AboveTheMill") as Grip
	var hook: Grapple = _world.get_node(^"Grapple") as Grapple
	assert_bool(hook.fire_at(first.caught(player))).is_true()
	await physics_ticks(_runner, 240)
	var camera: Camera3D = player.camera_rig.camera
	assert_bool(camera.is_position_behind(first.shows.ring())).is_false()
	assert_bool(_world.get_viewport().get_visible_rect().has_point(
			camera.unproject_position(first.shows.ring()))).is_true()
	# Looking down again gives the usual limit back.
	player.camera_rig.orbit(0.0, -60.0)
	player.camera_rig.orbit(0.0, 90.0)
	assert_float(rad_to_deg(player.camera_rig.pitch)).is_equal_approx(
			CameraRig.PITCH_MAX_DEGREES, 0.1)
