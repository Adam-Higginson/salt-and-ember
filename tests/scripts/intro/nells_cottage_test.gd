extends GameTestSuite
## Nell's cottage (Scene 2): once your twin has gone in, using her
## front door takes you into the kitchen, built out of sight, with your twin
## and Nell there; using the inside of the door brings you back onto her
## step. Walked for real, with the island's own collision and story triggers.

const NellsDoor = preload("res://scripts/intro/nells_door.gd")
const Facade = preload("res://scripts/intro/nells_facade.gd")
const Family = preload("res://scripts/intro/family_supper.gd")
const NightStage = preload("res://scripts/night/night_stage.gd")
const Cleaning = preload("res://scripts/intro/cottage_cleaning.gd")
const Notes = preload("res://scripts/reading/voyage_notes.gd")
const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## How close counts as standing on a mark, in metres.
const NEAR: float = 0.6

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
	var walk: HomeWalk = root.get_node(^"Walk") as HomeWalk
	walk.hold_seconds = 0.5
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	walk.wake_seconds = 0.2
	(root.get_node(^"Errand") as HomeErrand).call_delay = 0.05
	# As a new game does: the knife is Nell's to give.
	(root.get_node(^"Player") as Player3D).start_tools = []
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	_world = root
	(_world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)
	# Your twin's "let's go inside" on the step has its own suite: here it has been and gone.
	Game.dialogue.set_flag(StoryEntityId.once_flag(&"nells_step"))


func after_test() -> void:
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_the_window_maps_the_same_sight_line_both_ways() -> void:
	var inside: PortalWindow = _world.get_node(^"NellsCottage/Window") as PortalWindow
	var outside: PortalWindow = inside.outside.get_node(^"ViewInside") as PortalWindow
	assert_object(outside).is_not_null()
	if not outside:
		return
	var eye: Transform3D = inside.global_transform.translated_local(Vector3(0.5, 0, 2))
	var mapped: Transform3D = inside.view_from(eye)
	assert_float(outside.to_local(mapped.origin).z).is_less(0.0)
	var returned: Transform3D = outside.view_from(mapped)
	assert_float(returned.origin.distance_to(eye.origin)).is_less(0.001)
	assert_bool(returned.basis.is_equal_approx(eye.basis)).is_true()


func test_each_inside_window_is_paired_with_its_own_outside_view() -> void:
	var room: Node = _world.get_node(^"NellsCottage")
	var views: Node = _world.get_node(^"NellsCottageViews")
	var marks: Array[Node] = views.find_children("*", "Marker3D", false)
	assert_array(marks).is_not_empty()
	for mark: Node in marks:
		var pane: PortalWindow = room.find_child(mark.name) as PortalWindow
		assert_object(pane).is_not_null()
		if not pane:
			continue
		assert_object(pane.outside).is_same(mark)
		assert_object(pane.blocker).is_same(room.get_node(^"Room/CeilingShape"))
		assert_array(pane.house_walls).contains([_world.get_node(^"Island/Cottage3")])


# Left open for you by nells_door, and shut again if you wander off instead.
func _check_the_door_left_open_shuts_behind_you(player: Player3D) -> void:
	var step: Vector3 = player.global_position
	var facade: Node = null
	for node: Node in _world.find_children("*", "Node3D", true, false):
		if node.get_script() == Facade:
			facade = node
	facade.call("_cue", &"walk", PackedStringArray(["twin", "nells_door"]))
	facade.call("_ended", &"nells_door")
	await physics_ticks(_runner, 45)
	var hinge: Node3D = facade.get("_pivot")
	assert_float(absf(hinge.rotation.y)).is_greater(1.0)
	place_player_3d(_runner, _mark("cine_way_on").global_position)
	await physics_ticks(_runner, 60)
	assert_float(absf(hinge.rotation.y)).is_less(0.05)
	place_player_3d(_runner, step)
	await physics_ticks(_runner, 10)


func test_the_storey_lights_list_real_lights_on_the_floor_they_name() -> void:
	var storeys: StoreyLights = _world.get_node(^"NellsCottage/StoreyLights") as StoreyLights
	assert_object(storeys).is_not_null()
	if not storeys:
		return
	assert_array(storeys.never_seen_from_downstairs).is_not_empty()
	for light: Light3D in storeys.never_seen_from_downstairs:
		assert_object(light).is_not_null()
		if light:
			assert_float(storeys.to_local(light.global_position).y).is_greater(storeys.floor_height)
	for light: Light3D in storeys.never_seen_from_upstairs:
		assert_object(light).is_not_null()
		if light:
			assert_float(storeys.to_local(light.global_position).y).is_less(storeys.floor_height)


func test_the_door_takes_you_into_the_kitchen_and_back_out() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	var arrival: Marker3D = _mark("kitchen_player")
	var cottage: Node3D = _world.get_node(^"NellsCottage") as Node3D
	assert_bool(cottage.visible).override_failure_message(
			"Nell's kitchen hangs in the sky before you've gone in.").is_false()
	await _check_the_door_left_open_shuts_behind_you(player)
	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")) \
			.override_failure_message("Nell's door didn't open once your twin had gone in.").is_true()
	assert_bool(await _until_near(player, arrival)) \
			.override_failure_message("Walking into Nell's door didn't take you into her kitchen.") \
			.is_true()
	assert_bool(cottage.visible).override_failure_message(
			"You're in Nell's kitchen but it isn't shown.").is_true()
	var cues: ActorCues = _cues()
	# Nell is only ever seen in her kitchen (#761).
	var kitchen_nell: Crewmate = cues.find_actor("nell") as Crewmate
	assert_bool(kitchen_nell.is_present()).is_true()
	# Let them go on living (the suite holds the islanders still): left there, they stay.
	for who: String in ["twin", "nell"]:
		cues.find_actor(who).process_mode = Node.PROCESS_MODE_INHERIT
	await physics_ticks(_runner, 30)
	for who: String in ["twin", "nell"]:
		var person: Node3D = cues.find_actor(who)
		var mark: Marker3D = _mark("kitchen_" + who)
		assert_bool(person.is_visible_in_tree()).override_failure_message(
				"%s isn't in the kitchen to be seen." % who).is_true()
		assert_float(_across(person.global_position, mark.global_position)).override_failure_message(
				"%s isn't at their place in the kitchen." % who).is_less(NEAR)
		assert_float(absf(person.global_position.y - mark.global_position.y)).override_failure_message(
				"%s isn't standing on the kitchen floor." % who).is_less(0.5)
	var rest: IndoorRest = _world.get_node(^"IndoorRest") as IndoorRest
	assert_bool(rest.units().any(rest.is_resting)).override_failure_message(
			"Nothing on the island rests while you're in Nell's kitchen.").is_true()
	for who: String in ["twin", "nell"]:
		assert_bool(rest.is_resting(cues.find_actor(who).get_node(^"Model") as Node3D)) \
				.override_failure_message("%s froze in the kitchen." % who).is_false()
	await _nothing_shadowed_moves(cottage)
	# Inside, the way out is the door you came in by.
	assert_bool(await _walk_through(player, _mark("kitchen_entry").global_position + Vector3(0, 0, -0.6),
			^"NellsCottage/KitchenDoorway")) \
			.override_failure_message("The kitchen door didn't let you out.").is_true()
	var step: Marker3D = _mark("nells_step_out")
	assert_bool(await _until_near(player, step)) \
			.override_failure_message("Walking to the kitchen door didn't take you back onto Nell's step.") \
			.is_true()
	await physics_ticks(_runner, 60)
	assert_bool(cottage.visible).override_failure_message(
			"Nell's kitchen is still shown after you've come out.").is_false()
	assert_bool(kitchen_nell.is_present()).override_failure_message(
			"Nell is still about outside her kitchen.").is_false()
	assert_array(rest.units()).override_failure_message(
			"The island is still resting after you've come out.").is_empty()


func test_walk_from_the_door_up_to_the_twins_chest_and_back_without_jumping() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")) \
			.is_true()
	var arrival: Marker3D = _mark("kitchen_player")
	assert_bool(await _until_near(player, arrival)).is_true()
	await physics_ticks(_runner, 60)
	var cottage: Node3D = _world.get_node(^"NellsCottage") as Node3D
	var chest: Node3D = cottage.get_node(^"Upstairs/Twins/SharedSeaChest") as Node3D
	# Steer through the turns using movement input only. The walk helper checks XZ,
	# so also check we're on the right storey at both ends.
	var route: Array[Vector3] = [
		Vector3(0.5, 0, -1.8), Vector3(-2.05, 0, -2.25), Vector3(-2.12, 0, -3.19),
		cottage.to_local(_mark("kitchen_stairs").global_position),
		Vector3(-3.2, 3.63, 3.19), Vector3(-1.55, 3.63, 3.19),
		Vector3(-1.55, 3.63, -1.95),
	]
	if not await _walk_route(player, cottage, route):
		return
	assert_bool(await walk_to_3d(_runner, player, chest.global_position, 180, 0.9)) \
			.override_failure_message("Can't walk past the bed to the chest.").is_true()
	assert_float(absf(player.global_position.y - chest.global_position.y)).is_less(0.3)
	route.reverse()
	if not await _walk_route(player, cottage, route):
		return
	assert_float(absf(player.global_position.y - arrival.global_position.y)).is_less(0.3)


func test_someone_sent_out_of_the_front_door_goes_down_the_steps() -> void:
	var stage: NightStage = NightStage.new()
	_world.add_child(stage)
	stage.setup(_world, _world.walk.player)
	var nell: Crewmate = _world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	# As the night has her: off her supper, with nobody to wait for.
	_world.get_node(^"Islanders/NellsSupper").set_process(false)
	nell.directed = true
	nell.set_present(true)
	var walker: GroundWalker = nell.get_node(^"Walker") as GroundWalker
	walker.follow_ground = false
	walker.personal_space = 0.0
	stage.put(nell, Vector3(0.7, 0.02, -3.94), Vector3(0.7, 0, -8))
	stage.send_outside(nell, PackedVector3Array([Vector3(0.72, 0, -5.4),
			Vector3(0.72, 0, -6.6)]), 1.7)
	var top: float = nell.global_position.y
	var height: float = top
	var furthest_drop: float = 0.0
	for i: int in 120:
		await physics_ticks(_runner, 1)
		furthest_drop = maxf(furthest_drop, height - nell.global_position.y)
		height = nell.global_position.y

	# Down to the grass a little at a time, never dropped through the step.
	assert_float(top - height).is_greater(0.4)
	assert_float(furthest_drop).is_less(0.12)


func test_the_twins_can_end_the_evening_only_upstairs_after_the_call() -> void:
	var house: Node3D = _world.get_node(^"NellsCottage") as Node3D
	var bedside: Interactable3D = house.get_node(^"Bedtime/WindowBed") as Interactable3D
	var other: Interactable3D = house.get_node(^"Bedtime/MapBed") as Interactable3D
	Game.dialogue.set_flag(&"home_at_nells")
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	assert_bool(await _walk_through(player, _mark("nells_door").global_position,
			^"NellsDoorway")).is_true()
	assert_bool(await _until_near(player, _mark("kitchen_player"))).is_true()
	await physics_ticks(_runner, 60)
	assert_bool(bedside.enabled or other.enabled).is_false()
	Game.dialogue.set_flag(&"home_bedtime")
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_bool(bedside.enabled and other.enabled).is_true()
	var route: Array[Vector3] = [
		Vector3(0.5, 0, -1.8), Vector3(-2.05, 0, -2.25), Vector3(-2.12, 0, -3.19),
		house.to_local(_mark("kitchen_stairs").global_position),
		Vector3(-3.2, 3.63, 3.19), Vector3(-1.55, 3.63, 3.19),
		Vector3(-1.55, 3.63, -1.95),
	]
	if not await _walk_route(player, house, route):
		return
	assert_bool(await walk_to_3d(_runner, player, bedside.global_position, 100, 1.3)).is_true()
	player.face_towards(bedside.global_position)
	await physics_ticks(_runner, 6)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") as InteractionDetector3D
	assert_object(detector.focused).is_same(bedside)
	var twin: Crewmate = _world.get_node(^"Islanders/Twin") as Crewmate
	assert_float(twin.global_position.distance_to(other.global_position)).is_less(3.0)
	var awake: Dictionary = Game.dialogue.to_dict()
	detector.try_interact()
	await physics_ticks(_runner, 110)
	assert_bool(Game.dialogue.is_set(&"home_twins_asleep")).is_true()
	assert_bool(HomeErrand.find(get_tree()).guide.enabled).is_false()
	assert_bool(Game.quests.is_done(&"home_bedtime")).is_true()
	assert_bool(bedside.enabled or other.enabled or player.controls_enabled).is_false()
	# Both doors share a script. The twins must still be able to leave in the storm.
	var exit: Interactable3D = house.get_node(^"KitchenDoorway/Handle") as Interactable3D
	assert_bool(exit.enabled).is_true()
	var outside: Interactable3D = _world.get_node(^"NellsDoorway/Handle") as Interactable3D
	assert_bool(outside.enabled).is_false()
	var door: NellsDoor = house.get_node(^"KitchenDoorway") as NellsDoor
	door.waiting_for_warning = true
	await physics_ticks(_runner, 3)
	assert_bool(exit.enabled).is_false()
	door.waiting_for_warning = false
	await physics_ticks(_runner, 3)
	assert_bool(exit.enabled).is_true()
	assert_bool(outside.enabled).is_false()
	Game.dialogue.clear(&"home_twins_asleep")
	assert_bool(player.controls_enabled).is_true()
	Game.dialogue.restore(awake)
	assert_bool(player.controls_enabled and bedside.enabled).is_true()


# Low ledges are climbed outdoors by pressing into them. Not Nell's cupboards.
func test_nobody_climbs_on_the_furniture() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	var inside: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	assert_bool(await _walk_through(inside, _mark("nells_door").global_position, ^"NellsDoorway")).is_true()
	await _finish(Conversation.find(inside))
	var room: Node3D = _world.get_node(^"NellsCottage/Dressing/FurnitureCollision") as Node3D
	# The sea chest is the low one, and the cupboard is a step up from it.
	var chest: Vector3 = Vector3(3.13, 0.1, -3.36)
	for away: Vector3 in [Vector3.LEFT, Vector3.BACK, Vector3(-0.8, 0, 0.8)]:
		var player: Player3D = place_player_3d(_runner, room.to_global(chest + away * 1.2))
		await physics_ticks(_runner, 20)
		var floor_y: float = player.global_position.y
		await walk_to_3d(_runner, player, room.to_global(chest), 90, 0.1)
		assert_float(player.global_position.y - floor_y).override_failure_message(
				"climbed onto the furniture, to %s" % player.global_position).is_less(0.2)


func test_the_map_puts_you_at_nells_cottage_while_you_are_inside() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	Game.home_exploration.reset()
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	var door: Marker3D = _mark("nells_door")
	var step_region: String = _region(player.global_position)
	assert_bool(await _walk_through(player, door.global_position, ^"NellsDoorway")).is_true()
	assert_bool(await _until_near(player, _mark("kitchen_player"))).is_true()
	await physics_ticks(_runner, 30)
	var tree: SceneTree = player.get_tree()
	var island: Transform3D = MapInterior.island_transform(tree, player.global_position)
	# The kitchen's front door is her front door on the island, and walking in
	# through one is walking in through the other.
	var doorway: Node3D = _world.get_node(^"NellsCottage/KitchenDoorway") as Node3D
	assert_float(_across(island * doorway.global_position, door.global_position)) \
			.override_failure_message("The kitchen's door isn't Nell's front door on the map.") \
			.is_less(2.0)
	var walked_in: Vector3 = player.global_position - doorway.global_position
	var mapped_in: Vector3 = island.basis * walked_in
	var door_in: Vector3 = -door.global_basis.z
	assert_float(rad_to_deg(Vector2(mapped_in.x, mapped_in.z).angle_to(
			Vector2(door_in.x, door_in.z)))).override_failure_message(
			"Indoors the map turns you away from the way you came in.").is_between(-35.0, 35.0)
	var walk: HomeWalk = _world.get_node(^"Walk") as HomeWalk
	var chart: HomeChart = HomeChart.new(walk, Game.home_exploration)
	assert_float(chart.position.distance_to(HomeExploration.point(door.global_position))) \
			.override_failure_message("The map doesn't show you in Nell's cottage.").is_less(8.0)
	var sky_region: String = _region(player.global_position)
	if sky_region != step_region:
		assert_bool(Game.home_exploration.save().has(sky_region)).override_failure_message(
				"Walking about the kitchen parted the clouds under the room in the sky.").is_false()
	assert_bool(Game.home_exploration.save().has(step_region)).is_true()
	# Outside again, the map follows your own footsteps.
	assert_bool(MapInterior.island_transform(tree, _mark("nells_step_out").global_position)
			.is_equal_approx(Transform3D.IDENTITY)).is_true()


func test_finding_the_savings_first_with_full_hands_leads_to_supper() -> void:
	await _visit(true)


func test_asking_first_and_taking_the_cleaning_job_leads_to_supper() -> void:
	await _visit(false)


func test_leaving_while_clem_carries_the_bread_finishes_it_once() -> void:
	Game.dialogue.set_flag(&"home_first_watch")
	Game.dialogue.set_flag(&"home_at_nells")
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	var talk: Conversation = Conversation.find(player)
	var nell: Crewmate = _cues().find_actor("nell") as Crewmate
	var twin: Crewmate = _cues().find_actor("twin") as Crewmate
	for actor: Crewmate in [nell, twin]:
		actor.process_mode = Node.PROCESS_MODE_INHERIT
	await physics_ticks(_runner, 4)
	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")).is_true()
	await _finish(talk)
	assert_str(twin.head.saying).is_equal("Hi Nell!")
	var kitchen: Node3D = _world.get_node(^"NellsCottage") as Node3D
	var bread: Node3D = kitchen.get_node(^"Dressing/Worktop/BreadBasket") as Node3D
	var shelf: Vector3 = bread.global_position
	place_player_3d(_runner, kitchen.to_global(Vector3(-1.65, 0, -2.18)))
	await physics_ticks(_runner, 120)
	assert_bool(nell.start_talking(player)).is_true()
	await _finish(talk)
	for tick: int in 65:
		await physics_ticks(_runner, 8)
		if bread.global_position.distance_to(shelf) > 0.55:
			break
	assert_float(bread.global_position.distance_to(shelf)).is_greater(0.55)
	# Nell tells whoever is still beside her about the song she was humming.
	if talk.is_active():
		await _finish(talk)
	place_player_3d(_runner, _mark("kitchen_player").global_position)
	assert_bool(await _walk_through(player, _mark("kitchen_entry").global_position + Vector3(0, 0, -0.6),
			^"NellsCottage/KitchenDoorway")).is_true()
	await _finish(talk)
	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")).is_true()
	await _finish(talk)
	assert_float(twin.global_position.distance_to(_mark("bread_end").global_position)).is_less(NEAR)
	var place: Node3D = kitchen.get_node(^"Marks/BreadPlace") as Node3D
	assert_float(bread.global_position.distance_to(place.global_position)).is_less(0.01)


func _visit(early: bool) -> void:
	var saved: Dictionary = Game.pockets.to_dict()
	Game.dialogue.set_flag(&"home_first_watch")
	Game.dialogue.set_flag(&"home_at_nells")
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	var talk: Conversation = Conversation.find(player)
	var nell: Crewmate = _cues().find_actor("nell") as Crewmate
	var twin: Crewmate = _cues().find_actor("twin") as Crewmate
	for actor: Crewmate in [nell, twin]:
		actor.process_mode = Node.PROCESS_MODE_INHERIT
	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")).is_true()
	await _finish(talk)
	for i: int in 300:
		if twin.global_position.distance_to(_mark("kitchen_table_end").global_position) < NEAR:
			break
		await physics_ticks(_runner, 1)
	assert_float(twin.global_position.distance_to(_mark("kitchen_table_end").global_position)) \
			.override_failure_message("Clem didn't come in as far as the table.").is_less(NEAR)
	assert_bool(Game.quests.is_active(&"home_voyage")).is_true()
	assert_bool(player.controls_enabled).is_true()
	assert_bool(Game.dialogue.is_set(&"home_journal_asked")).is_false()
	await press(_runner, "journal")
	assert_bool(BookView.find(player).is_open()).is_false()
	var chest: TreasureChest = _world.get_node(
			^"NellsCottage/Upstairs/Twins/SharedSeaChest") as TreasureChest
	if early:
		# The twins' savings are there to find, and aren't yours to take (#862).
		place_player_3d(_runner, chest.stand_mark().global_position)
		player.face_towards(chest.global_position)
		player.camera_rig.look_along(chest.global_position - player.global_position)
		await physics_ticks(_runner, 12)
		await press(_runner, "interact")
		assert_bool(chest.is_opening()).is_true()
		await _finish(talk)
		assert_bool(chest.is_opened()).is_true()
		assert_bool(chest.open_for(player)).is_false()
		assert_object(player.camera_rig.held_shot()).is_null()
		assert_bool(player.controls_enabled).is_true()
		assert_int(Game.pockets.coins).is_equal(0)
		assert_bool(Game.dialogue.is_set(&"home_journal")).is_false()
		place_player_3d(_runner, _mark("kitchen_player").global_position)
		await physics_ticks(_runner, 5)
	await _check_clem_points_to_nell(twin, player, talk)
	assert_bool(nell.start_talking(player)).is_true()
	await _check_listeners(player, nell, twin, talk)
	await _finish(talk)
	# One conversation gives you everything you need to go.
	for flag: StringName in [&"home_journal_asked", &"home_island_map", &"home_bees_told",
			&"home_journal", &"home_journal_shared"]:
		assert_bool(Game.dialogue.is_set(flag)).override_failure_message(
				"Nell's ask didn't set %s" % flag).is_true()
	for flag: StringName in [&"has_cleaning_bag", Family.KNIFE.owned_flag]:
		assert_bool(Game.dialogue.is_set(flag)).is_false()
	assert_bool(Game.pockets.has(&"voyage_journal")).is_true()
	assert_bool(Game.quests.is_active(&"home_family")).is_true()
	assert_bool(Game.quests.is_done(&"home_voyage")).is_true()
	await press(_runner, "journal")
	var view: BookView = BookView.find(player)
	assert_bool(view.is_open()).is_true()
	view.close()
	await physics_ticks(_runner, 45)
	if not early:
		await _watch_supper(nell)
		# The cleaning is hers to be asked about, not something she sends you to do.
		assert_bool(nell.start_talking(player)).is_true()
		await _finish(talk)
		assert_bool(Game.dialogue.is_set(&"has_cleaning_bag")).is_true()
	assert_bool(await _walk_through(player, _mark("kitchen_entry").global_position + Vector3(0, 0, -0.6),
			^"NellsCottage/KitchenDoorway")).is_true()
	await _finish(talk)
	assert_bool(Game.dialogue.is_set(&"home_shown_way")).is_true()
	assert_bool(twin.is_present() and twin.global_position.y < 100.0) \
			.override_failure_message("Clem didn't come out with you.").is_true()
	# Bea's thyme is no use for this: it's Gran's wild thyme or nothing (#792).
	assert_bool((_world.get_node("Errand/Herbs/Thyme") as Gatherable3D).is_pickable()).is_false()
	var bees: AskTheBees = _world.find_child("AskTheBees", true, false) as AskTheBees
	assert_bool(bees.is_wanted()).is_true()
	var onion: Item = Catalog.load_default().find_item(&"onion")
	while early and not player.toolbar.is_full():
		player.toolbar.add(ItemInstance.new(onion))
	var purse: int = Game.pockets.coins
	for get_it: Callable in ([_pick_thyme, _ask_jo, _ask_tom] if early
			else [_ask_tom, _ask_jo, _pick_thyme]):
		assert_str(Game.quests.current_stage(&"home_family").id).is_equal("gather")
		await get_it.call(player, talk)
	# Nell's two come from Clem on the way, if you met them with the thyme (#1036).
	var nells: int = 2 if Game.dialogue.is_set(&"home_supper_money") else 0
	assert_int(Game.pockets.coins).is_equal(
			purse + nells + SideJob.find(get_tree(), &"crabs").pays)
	assert_bool(bees.is_wanted()).is_false()
	assert_str(Game.quests.current_stage(&"home_family").id).is_equal("fillet")

	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")).is_true()
	await _finish(talk)
	assert_bool(nell.is_visible_in_tree()).is_true()
	if not early:
		await _finish_cleaning(player, talk)
	await _finish_stew(player, early)
	Game.pockets.restore(saved)


func _pick_thyme(player: Player3D, talk: Conversation) -> void:
	var bees: AskTheBees = _world.find_child("AskTheBees", true, false) as AskTheBees
	# As if you'd come with smoking heather.
	bees.swarm.mood = BeeSwarm.Mood.DROWSY
	assert_bool(bees.pick(player)).is_true()
	await _finish(talk)


func _ask_tom(player: Player3D, talk: Conversation) -> void:
	var counter: ShopCounter = _world.get_node(^"Promenade/Fishmonger/Browse") as ShopCounter
	assert_bool(counter.visit(player)).is_true()
	await _finish(talk)
	# He keeps it as bait until his crab pots are in (#1029).
	assert_bool(counter.is_open()).is_false()
	SideJob.find(get_tree(), &"crabs").finish()
	assert_bool(counter.visit(player)).is_true()
	await _finish(talk)
	assert_bool(Game.dialogue.is_set(&"home_supper_herring")).is_true()


func _ask_jo(player: Player3D, talk: Conversation) -> void:
	var counter: ShopCounter = _world.get_node(^"GeneralStore/Counter3D") as ShopCounter
	assert_bool(counter.visit(player)).is_true()
	await _finish(talk)
	assert_bool(Game.dialogue.is_set(&"home_lamp")).is_false()
	await _buy(counter, &"spice_packet", player)


# With the coins for it found somewhere on the way, at the counter that opened by itself.
func _buy(counter: ShopCounter, item: StringName, player: Player3D) -> void:
	assert_bool(counter.is_open()).is_true()
	Game.pockets.earn(counter.shop.row_for(item).price)
	var buying: ShopSession = ShopSession.new(counter.shop)
	buying.player = player
	assert_int(buying.buy(item)).is_equal(ShopSession.Result.BOUGHT)
	buying.close()
	counter.display.close()
	await physics_ticks(_runner, 6)


func _finish_cleaning(player: Player3D, talk: Conversation) -> void:
	var reward: TreasureChest = _world.get_node(^"NellsCottage/Dressing/Entrance/SeaChest") as TreasureChest
	assert_bool(reward.open_for(player)).is_false()
	for flag: StringName in Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys():
		assert_bool(reward.locked).is_true()
		Game.dialogue.set_flag(flag)
	# Clean, but the bucket is still full (#951).
	assert_bool(reward.locked).is_true()
	Game.dialogue.set_flag(Cleaning.BUCKET)
	var coins: int = Game.pockets.coins
	place_player_3d(_runner, reward.stand_mark().global_position)
	assert_bool(reward.open_for(player)).is_true()
	await _finish(talk)
	assert_int(Game.pockets.coins).is_equal(coins + reward.coins)
	assert_bool(reward.open_for(player)).is_false()


# Selects a slot that has [param item] in it, or one that hasn't.
func _select(player: Player3D, item: StringName, holding: bool) -> void:
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if (held != null and held.item.id == item) == holding:
			player.toolbar.select(index)
			return


func _count(player: Player3D, item: StringName) -> int:
	return player.toolbar.get_items().filter(func(held: ItemInstance) -> bool:
		return held != null and held.item.id == item).size()


func _finish_stew(player: Player3D, full: bool) -> void:
	var family: Family = _world.get_node("NellsCottage/FamilySupper") as Family
	# Nell is there to say her line over the pot as it's served (#772).
	assert_object(family.get_node_or_null(^"../../Islanders/Neighbours/Nell")).is_not_null()
	var detector: InteractionDetector3D = player.get_node("InteractionDetector") as InteractionDetector3D
	place_player_3d(_runner, family.to_global(Vector3(0.45, 0.01, 0.93)))
	player.face_towards(family.table.global_position)
	await physics_ticks(_runner, 5)
	assert_object(detector.focused).is_same(family.table)
	var fillets: int = Game.crafts.times_paid(Crafts.COOKING, Family.FILLET_XP)
	var stews: int = Game.crafts.times_paid(Crafts.COOKING, Family.STEW_XP)
	# Nell gives you the knife here, if you came straight to the table (#862).
	var talk: Conversation = Conversation.find(player)
	assert_bool(Game.dialogue.is_set(Family.KNIFE.owned_flag)).is_false()
	# And her coins for the spice, if nobody has given you them yet.
	var purse: int = Game.pockets.coins
	var owed: int = 0 if Game.dialogue.is_set(&"home_supper_money") else 2
	detector.try_interact()
	await _finish(talk)
	assert_bool(Game.dialogue.is_set(Family.KNIFE.owned_flag)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_supper_money")).is_true()
	assert_int(Game.pockets.coins).is_equal(purse + owed)
	var board: Counter3D = family.board
	assert_bool(board.is_chopping()).is_false()
	place_player_3d(_runner, family.to_global(Vector3(0.45, 0.01, 0.93)))
	player.face_towards(family.table.global_position)
	await physics_ticks(_runner, 5)
	var carried: int = _count(player, &"onion")
	assert_bool(full).is_equal(player.toolbar.is_full())
	detector.try_interact()
	# Full hands put one thing down for it, rather than sending you away.
	assert_int(_count(player, &"onion")).is_equal(carried - (1 if full else 0))
	assert_bool(board.is_chopping()).is_true()
	assert_bool(board.cut_with(player, Family.KNIFE)).is_true()
	board.stop_chopping()
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if held != null and held.item.id == &"onion":
			player.toolbar.take_item(index)
	if full:
		player.toolbar.add(ItemInstance.new(Family.THYME))
	await physics_ticks(_runner, 3)
	assert_bool(player.toolbar.has_tool(Family.KNIFE.id)).is_true()
	detector.try_interact()
	assert_bool(board.cut_with(player, Family.KNIFE)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_supper_cut")).is_false()
	assert_bool(board.cut_with(player, Family.KNIFE)).is_true()
	await physics_ticks(_runner, 55)
	assert_bool(player.controls_enabled).is_true()
	assert_str(Game.quests.current_stage(&"home_family").id).is_equal("fish")
	# The fillet pays Cooking once, when it's cut (#743).
	assert_int(Game.crafts.times_paid(Crafts.COOKING, Family.FILLET_XP)).is_equal(fillets + 1)
	var fillet: ItemInstance = board.slot.get_item().contents.get_contents()[0]
	assert_object(detector.focused).is_same(family.table)
	if full:
		while not player.toolbar.is_full():
			player.toolbar.add(ItemInstance.new(Family.HERRING))
		detector.try_interact()
		assert_bool(board.slot.get_item().contents.get_contents().has(fillet)).is_true()
	else:
		detector.try_interact()
		assert_object(player.toolbar.top()).is_same(fillet)
		assert_bool(family.table.enabled).is_false()
		assert_bool(board.slot.get_item().contents.get_contents().is_empty()).is_true()
	place_player_3d(_runner, family.to_global(Vector3(2.04, 0.01, 1.98)))
	player.face_towards(family.range_area.global_position)
	await physics_ticks(_runner, 5)
	assert_object(detector.focused).is_same(family.range_area)
	detector.try_interact()
	await _until_in_the_pot(player)
	assert_str(Game.quests.current_stage(&"home_family").id).is_equal("thyme")
	assert_bool(player.toolbar.get_items().has(fillet)).is_false()
	assert_bool(family.pot.get_contents().has(fillet)).is_true()
	# Only what's in the selected slot goes in: with something else chosen,
	# the pot takes nothing.
	_select(player, Family.THYME.id, false)
	var stock: int = family.pot.get_contents().size()
	detector.try_interact()
	await physics_ticks(_runner, 65)
	assert_int(family.pot.get_contents().size()).is_equal(stock)
	assert_str(Game.quests.current_stage(&"home_family").id).is_equal("thyme")
	_select(player, Family.THYME.id, true)
	detector.try_interact()
	await _until_in_the_pot(player)
	assert_str(Game.quests.current_stage(&"home_family").id).is_equal("simmer")
	family.pot.tick(5.0)
	await physics_ticks(_runner, 4)
	assert_str(Game.quests.current_stage(&"home_family").id).is_equal("serve")
	assert_int(Game.crafts.times_paid(Crafts.COOKING, Family.STEW_XP)).is_equal(stews)
	detector.try_interact()
	# The ladling, whoever is still talking, then Nell's line.
	for i: int in 200:
		if Game.dialogue.is_set(&"home_supper_served"):
			break
		await physics_ticks(_runner, 15)
	await physics_ticks(_runner, 100)
	# Caught on time, the stew is at least as good as the cut (the herring here is
	# the plain one: the supper's own cut sets the stars, #772).
	assert_int(Game.dialogue.value(&"home_stew_stars")).is_greater_equal(
			Game.dialogue.value(&"home_fillet_stars"))
	# Serving the stew pays Cooking once (#743).
	assert_int(Game.crafts.times_paid(Crafts.COOKING, Family.STEW_XP)).is_equal(stews + 1)
	assert_bool(Game.quests.is_done(&"home_family")).is_true()
	assert_int(player.toolbar.get_tools().count(Family.KNIFE)).is_equal(1)
	assert_bool(player.controls_enabled).is_false()
	assert_object(player.camera_rig.held_shot()).is_not_null()


# Up on the stool, the hands' work, and down again.
func _until_in_the_pot(player: Player3D) -> void:
	await physics_ticks(_runner, 5)
	for i: int in 100:
		if player.controls_enabled:
			return
		await physics_ticks(_runner, 5)


func _check_listeners(player: Player3D, nell: Crewmate, twin: Crewmate, talk: Conversation) -> void:
	var kid: CharacterModel = player.get_node(^"Model/Character") as CharacterModel
	var cook: CharacterModel = nell.get_node(^"Model/Character") as CharacterModel
	assert_object(kid.watch).is_same(nell)
	for i: int in 480:
		if talk.shown_speaker() == &"twin":
			break
		if talk.is_waiting_for_player():
			talk.press()
		await physics_ticks(_runner, 1)
	assert_str(talk.shown_speaker()).is_equal("twin")
	assert_object(kid.watch).is_same(twin)
	assert_object(cook.watch).is_same(twin)
	await physics_ticks(_runner, 25)
	assert_float(kid.head_turn).is_greater(0.5)
	assert_float(cook.head_turn).is_greater(0.5)


func _watch_supper(nell: Crewmate) -> void:
	var kitchen: Node3D = _world.get_node(^"NellsCottage") as Node3D
	var basket: Node3D = kitchen.get_node(^"Dressing/Worktop/BreadBasket") as Node3D
	var place: Node3D = kitchen.get_node(^"Marks/BreadPlace") as Node3D
	var stove: Vector3 = _mark("kitchen_nell").global_position
	assert_float(basket.global_position.distance_to(place.global_position)).is_greater(1.0)
	var player: Player3D = place_player_3d(_runner, kitchen.to_global(Vector3(-1.65, 0, -2.18)))
	var left_range: bool = false
	for tick: int in 80:
		await physics_ticks(_runner, 10)
		if nell.global_position.distance_to(stove) > 1.0:
			left_range = true
		if basket.global_position.distance_to(place.global_position) < 0.01:
			break
	assert_bool(left_range).is_true()
	assert_float(basket.global_position.distance_to(place.global_position)).is_less(0.01)
	assert_bool(player.controls_enabled).is_true()


func _check_clem_points_to_nell(twin: Crewmate, player: Player3D, talk: Conversation) -> void:
	assert_bool(twin.start_talking(player)).is_true()
	assert_object(talk.partner).is_same(twin)
	await _finish(talk)
	assert_bool(Game.dialogue.is_set(&"home_journal_asked")).is_false()
	assert_bool(Game.dialogue.is_set(&"home_journal_shared")).is_false()
	assert_bool(Game.quests.is_active(&"home_voyage")).is_true()


func _finish(talk: Conversation) -> void:
	for tick: int in 480:
		await physics_ticks(_runner, 1)
		if not talk.is_active():
			break
		if talk.is_showing_words():
			talk.press()
	await physics_ticks(_runner, 6)
	assert_bool(talk.is_active()).is_false()


func _walk_route(player: Player3D, cottage: Node3D, route: Array[Vector3]) -> bool:
	for point: Vector3 in route:
		if not await walk_to_3d(_runner, player, cottage.to_global(point), ARRIVE_TICKS, 0.13):
			fail("Stuck at %s walking towards %s." % [cottage.to_local(player.global_position), point])
			return false
	return true



func test_the_door_stays_shut_until_your_twin_has_gone_in() -> void:
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")) \
			.override_failure_message("Nell's door opened before your twin had gone in.").is_false()
	await physics_ticks(_runner, 60)
	assert_float(_across(player.global_position, _mark("kitchen_player").global_position)) \
			.override_failure_message("The door let you in before your twin had led you there.") \
			.is_greater(50.0)


func test_once_your_twin_has_asked_going_in_leaves_them_be() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	var twin: Node3D = _cues().find_actor("twin")
	var was: Vector3 = twin.global_position
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	assert_bool(await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")) \
			.override_failure_message("Nell's door didn't open after your twin had asked.").is_true()
	assert_bool(await _until_near(player, _mark("kitchen_player"))).is_true()
	assert_float(twin.global_position.distance_to(was)).override_failure_message(
			"Going in moved your twin, after the story had them elsewhere.").is_less(0.1)


func test_the_kitchen_doorway_holds_when_the_door_cant_take_you_out() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	var player: Player3D = place_player_3d(_runner, _mark("nells_step_out").global_position)
	await physics_ticks(_runner, 4)
	await _walk_through(player, _mark("nells_door").global_position, ^"NellsDoorway")
	assert_bool(await _until_near(player, _mark("kitchen_player"))).is_true()
	# As if something else were playing: the door doesn't go off.
	var door: StoryTrigger = _world.get_node(^"NellsCottage/KitchenDoorway") as StoryTrigger
	door.requires = &"not home_at_nells"
	var outside: Vector3 = _mark("kitchen_entry").global_position + Vector3(0, 0, -3.0)
	await _walk_through(player, outside, ^"NellsCottage/KitchenDoorway")
	var kitchen: Node3D = _world.get_node(^"NellsCottage") as Node3D
	var at: Vector3 = kitchen.to_local(player.global_position)
	assert_float(at.z).override_failure_message(
			"You walked out of Nell's doorway into the sky.").is_greater(-4.0)
	assert_float(at.y).override_failure_message("You fell out of Nell's kitchen.").is_greater(-0.5)


# Walks [param player] towards [param target], as a hand on the stick would (like
# [method walk_to_3d]), until the trigger at [param trigger] goes off, then lets go.
# Gives up after four seconds. Returns whether it went off.
func _walk_through(player: Player3D, target: Vector3, trigger: NodePath) -> bool:
	var door: StoryTrigger = _world.get_node(trigger) as StoryTrigger
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") as InteractionDetector3D
	var state: Dictionary[String, bool] = {"fired": false}
	var on_fired: Callable = func(_by: StoryTrigger, _what: StringName) -> void:
		state["fired"] = true
	door.fired.connect(on_fired)
	var rig: CameraRig = player.get_node(^"CameraRig") as CameraRig
	for tick: int in 240:
		if state["fired"]:
			fail("Walking alone opened the door.")
			break
		if detector.focused != null and detector.focused.get_parent() == door:
			await physics_ticks(_runner, 3)
			assert_bool(state["fired"]).override_failure_message("Walking alone opened the door.").is_false()
			detector.try_interact()
			break
		var flat: Vector3 = target - player.global_position
		flat.y = 0.0
		var stick: Vector3 = flat.normalized().rotated(Vector3.UP, -rig.view_yaw)
		Input.action_press("move_right", maxf(stick.x, 0.0))
		Input.action_press("move_left", maxf(-stick.x, 0.0))
		Input.action_press("move_down", maxf(stick.z, 0.0))
		Input.action_press("move_up", maxf(-stick.z, 0.0))
		await physics_ticks(_runner, 1)
	for action: String in ["move_right", "move_left", "move_down", "move_up"]:
		Input.action_release(action)
	door.fired.disconnect(on_fired)
	return state["fired"]


# Waits up to five seconds of game ticks for [param player] to stand on [param mark].
func _until_near(player: Player3D, mark: Marker3D) -> bool:
	for tick: int in 300:
		if _across(player.global_position, mark.global_position) < NEAR \
				and absf(player.global_position.y - mark.global_position.y) < 1.0:
			return true
		await physics_ticks(_runner, 1)
	return false


func _region(world: Vector3) -> String:
	return HomeExploration.REGIONS.region_at(Vector2i(Vector2(world.x, world.z).round()))


func _mark(mark_name: String) -> Marker3D:
	var found: Marker3D = _cues().find_mark(mark_name)
	assert_object(found).override_failure_message("No mark called %s." % mark_name).is_not_null()
	return found


func _cues() -> ActorCues:
	return get_tree().get_first_node_in_group(ActorCues.HANDLERS) as ActorCues


func _across(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_emptying_the_bucket_by_the_step_unlocks_the_coins() -> void:
	var player: Player3D = _world.get_node(^"Player") as Player3D
	var night: Cleaning.Night = _world.get_node(^"Night") as Cleaning.Night
	var cleaning: Cleaning = null
	for child: Node in _world.get_node(^"NellsCottage").get_children():
		if child is Cleaning:
			cleaning = child as Cleaning
	assert_object(cleaning).is_not_null()
	Game.dialogue.set_flag(&"has_cleaning_bag")
	var jobs: Array = Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys()
	for flag: StringName in jobs:
		assert_bool(cleaning._spot.enabled).is_false()
		Game.dialogue.set_flag(flag)
	# As a save loaded out of doors is: nobody has been inside to build the rooms' jobs.
	Game.dialogue.restored.emit()
	await physics_ticks(_runner, 2)
	assert_bool(cleaning._spot.enabled).is_true()
	assert_bool(cleaning._chest.locked).is_true()
	night.part = Cleaning.Night.Part.BELLS
	cleaning._refresh()
	assert_bool(cleaning._spot.enabled).is_false()
	night.part = Cleaning.Night.Part.DAY
	cleaning._refresh()
	var before: int = Game.crafts.xp(Crafts.CLEANING)
	cleaning._spot.interacted.emit(player)
	var pour: Cleaning.Wash = cleaning._activity
	assert_object(pour).is_not_null()
	assert_bool(player.controls_enabled).is_false()
	pour.pail.zoom = 1.0
	pour.surface.kit.water = 0.0
	pour.hold = 0.0
	for tick: int in 400:
		if cleaning._activity == null:
			break
		await physics_ticks(_runner, 1)
	assert_bool(Game.dialogue.is_set(Cleaning.BUCKET)).is_true()
	assert_bool(cleaning._chest.locked).is_false()
	assert_bool(cleaning._spot.enabled).is_false()
	assert_bool(player.controls_enabled).is_true()
	assert_int(Game.crafts.xp(Crafts.CLEANING)).is_greater(before)


func test_once_the_twins_are_asleep_nothing_is_left_to_clean() -> void:
	var player: Player3D = _world.get_node(^"Player") as Player3D
	var house: Node3D = _world.get_node(^"NellsCottage") as Node3D
	var cleaning: Cleaning = house.get_node(^"Cleaning") as Cleaning
	var done: Array[StringName] = [&"home_clean_kitchen", &"home_clean_door"]
	Game.dialogue.set_flag(&"has_cleaning_bag")
	for flag: StringName in done:
		Game.dialogue.set_flag(flag)
	house.visible = true
	await physics_ticks(_runner, 2)
	assert_bool(player.toolbar.has_tool(Cleaning.BAG)).is_true()
	var carried: Dictionary = player.toolbar.to_dict()
	var xp: int = Game.crafts.xp(Crafts.CLEANING)
	var coins: int = Game.pockets.coins
	Game.dialogue.set_flag(&"home_twins_asleep")
	await physics_ticks(_runner, 2)
	_assert_nothing_to_clean(cleaning, player)
	# A save from before this: the bag comes back with the toolbar, then is left again.
	player.toolbar.restore(carried)
	player.give_missing_tools()
	Game.dialogue.restored.emit()
	await physics_ticks(_runner, 2)
	_assert_nothing_to_clean(cleaning, player)
	for flag: StringName in Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys() + [Cleaning.BUCKET]:
		assert_bool(Game.dialogue.is_set(flag)).is_equal(flag in done)
	assert_bool(Game.dialogue.is_set(&"has_cleaning_bag")).is_true()
	assert_int(Game.crafts.xp(Crafts.CLEANING)).is_equal(xp)
	assert_int(Game.pockets.coins).is_equal(coins)
	# The journal's painted list of jobs gives way to words.
	var pages: Book = Book.new()
	Notes._house(pages, Game.dialogue)
	for page: BookPage in pages.pages:
		assert_object(page.illustration).is_null()
	# Everything washed with the bucket still full was never finished.
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_twins_asleep")
	for flag: StringName in Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys():
		state.set_flag(flag)
	var full: Book = Book.new()
	Notes._house(full, state)
	assert_object(full.pages[0].illustration).is_null()
	# A finished house keeps its painted page and ticks, the same size as before.
	state.set_flag(Cleaning.BUCKET)
	var kept: Book = Book.new()
	Notes._house(kept, state)
	assert_int(kept.pages.size()).is_equal(full.pages.size())
	assert_object(kept.pages[0].illustration).is_not_null()
	assert_bool(kept.pages[0].pencil_ticks.has(Notes.BUCKET_TICK)).is_true()


func _assert_nothing_to_clean(cleaning: Cleaning, player: Player3D) -> void:
	assert_bool(player.toolbar.has_tool(Cleaning.BAG)).is_false()
	assert_bool(cleaning._spot.enabled).is_false()
	assert_bool(cleaning._targets.is_empty()).is_false()
	for id: StringName in cleaning._targets:
		assert_bool(cleaning._areas[id].enabled).is_false()
		assert_bool(cleaning._markers[id].visible).is_false()
		if id in Cleaning.FLOORS:
			assert_bool(cleaning._targets[id].visible).is_false()
		else:
			var glass: ShaderMaterial = cleaning._targets[id].material_override as ShaderMaterial
			assert_bool(glass.get_shader_parameter("washing") == true).is_false()


func test_nell_praises_a_clean_house_once_and_only_mentions_money_still_there() -> void:
	for taken: bool in [false, true]:
		var state: DialogueState = DialogueState.new()
		for flag: StringName in [&"home_family_supper", &"has_cleaning_bag"] \
				+ Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys() + [Cleaning.BUCKET]:
			state.set_flag(flag)
		if taken:
			state.set_flag(&"home_clean_reward")
		assert_bool(_read(state).contains("chest")).is_equal(not taken)
		assert_bool(state.is_set(&"home_clean_praised")).is_true()
		assert_bool(_read(state).contains("chest")).is_false()


# The coins were easy to take before going back to her, in a voyage from before #951.
func test_nell_still_thanks_someone_paid_before_there_was_a_bucket_to_empty() -> void:
	var state: DialogueState = DialogueState.new()
	for flag: StringName in [&"home_family_supper", &"has_cleaning_bag", &"home_clean_reward"] \
			+ Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys():
		state.set_flag(flag)
	_read(state)
	assert_bool(state.is_set(&"home_clean_praised")).is_true()


# Any order (#862), and the chest only opens on the last one.
func test_nell_waits_for_the_last_job_and_the_bucket_before_she_praises_the_house() -> void:
	var places: Array = Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys() + [Cleaning.BUCKET]
	for left: StringName in places:
		var state: DialogueState = DialogueState.new()
		for flag: StringName in [&"home_family_supper", &"has_cleaning_bag"] + places:
			if flag != left:
				state.set_flag(flag)
		_read(state)
		assert_bool(state.is_set(&"home_clean_praised")).override_failure_message(
				"praised with %s left" % left).is_false()


# Before #951 the bucket was emptied after each job, so there's no flag for it.
func test_a_house_already_praised_or_paid_for_needs_no_bucket() -> void:
	for had: StringName in [&"home_clean_praised", &"home_clean_reward", Cleaning.BUCKET]:
		var state: DialogueState = DialogueState.new()
		for flag: StringName in Cleaning.WINDOWS.keys() + Cleaning.FLOORS.keys():
			state.set_flag(flag)
		assert_bool(Cleaning.finished(state)).is_false()
		state.set_flag(had)
		assert_bool(Cleaning.finished(state)).is_true()


# Saved half-way through the old cleaning, or sent upstairs for the journal (#862).
func test_a_voyage_part_way_through_the_old_errand_gets_the_whole_ask() -> void:
	for had: Array in [
		[&"home_journal_asked", &"has_cleaning_bag"],
		[&"home_journal_asked", &"has_cleaning_bag", &"home_clean_kitchen", &"home_clean_door"],
		[&"home_journal_asked", &"has_cleaning_bag", &"home_clean_kitchen", &"home_clean_door",
				&"home_island_map"],
		[&"home_journal"],
		[&"home_journal_asked", &"has_cleaning_bag", &"home_clean_kitchen", &"home_clean_door",
				&"home_island_map", &"home_journal"],
	]:
		var state: DialogueState = DialogueState.new()
		for flag: StringName in had:
			state.set_flag(flag)
		_read(state)
		for flag: StringName in [&"home_island_map", &"home_bees_told", &"home_journal",
				&"home_journal_shared", &"home_family_supper"]:
			assert_bool(state.is_set(flag)).override_failure_message(
					"%s was left without %s" % [had, flag]).is_true()


# One sting is enough for her to say how your gran did it, and she says it once, whether
# or not you've been to the hives.
func test_nell_sees_your_stung_hands_and_tells_you_about_the_smoke() -> void:
	for asked: bool in [true, false]:
		var state: DialogueState = DialogueState.new()
		state.set_flag(&"home_bees_told")
		state.set_flag(&"home_bees_first_sting")
		if asked:
			state.set_flag(&"home_hives_asked")
		assert_str(_read(state, &"thyme")).contains("smoking heather")
		assert_str(_read(state, &"thyme")).not_contains("smoking heather")


# What Nell says from [param section], taking the first reply each time.
func _read(state: DialogueState, section: StringName = DialogueTree.START) -> String:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(&"nells_journal"), state, section)).is_true()
	var said: String = ""
	for step: int in 40:
		if not talk.is_active():
			break
		if talk.line != null:
			said += talk.line.text
		if talk.choices.is_empty():
			talk.advance()
		else:
			talk.choose(0)
	assert_bool(talk.is_active()).is_false()
	return said


# One thing that casts a shadow and never keeps still makes every lamp in reach
# redraw the whole room each frame, for as long as you're in the house.
func _nothing_shadowed_moves(cottage: Node3D) -> void:
	var before: Dictionary[GeometryInstance3D, Transform3D] = {}
	for node: Node in cottage.find_children("*", "GeometryInstance3D", true, false):
		var shape: GeometryInstance3D = node as GeometryInstance3D
		if shape.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			before[shape] = shape.global_transform
	await physics_ticks(_runner, 20)
	for shape: GeometryInstance3D in before:
		assert_bool(shape.global_transform.is_equal_approx(before[shape])).override_failure_message(
				"%s moves and casts a shadow: turn its shadow off, or keep it still." \
				% cottage.get_path_to(shape)).is_true()
