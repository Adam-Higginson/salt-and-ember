extends GameTestSuite
## The long way home (#446) walked for real: the player is put at the head of
## the ridge path on the summit and walked, with the real collision and floor
## rules, along the island's own paths down to the jetty. The route is only
## existing paths, so this is what keeps it true if the island is reshaped.
## Also that every mark the quest leans to is in the scene, and every find
## beside the route can be reached.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## Metres between the points the walker aims for.
const STEP: float = 3.0

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null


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
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


# The points of the path called [param path_name], every STEP metres, in world
# space, from its first end or its last.
func _points(path_name: String, from_end: bool) -> Array[Vector3]:
	var path: Path3D = _world.find_child(path_name, true, false) as Path3D
	var found: Array[Vector3] = []
	var length: float = path.curve.get_baked_length()
	var at: float = 0.0
	while at < length:
		found.append(path.to_global(path.curve.sample_baked(at)))
		at += STEP
	found.append(path.to_global(path.curve.sample_baked(length)))
	if from_end:
		found.reverse()
	return found


func test_the_ridge_path_can_be_walked_from_the_summit_to_the_jetty() -> void:
	var route: Array[Vector3] = []
	route.append_array(_points("Cottage4ToSummit", true))
	route.append_array(_points("Cottage2ToCottage4", true))
	var player: Player3D = place_player_3d(_runner, route[0] + Vector3.UP * 1.5)
	await physics_ticks(_runner, 30)
	for i: int in range(1, route.size()):
		var got_there: bool = await walk_to_3d(_runner, player, route[i], 240, 1.6)
		assert_bool(got_there).override_failure_message(
				"stuck going to point %d of %d, %s, from %s"
				% [i, route.size(), route[i], player.global_position]).is_true()
		if not got_there:
			return


func test_every_mark_the_quest_leans_to_is_in_the_scene() -> void:
	var quest: Quest = Game.quests.find(&"home_long_way")
	for stage: QuestStage in quest.stages:
		if stage.hint_target == &"":
			continue
		assert_object(QuestGuide.find_target(_world.get_tree(), stage.hint_target)) \
				.override_failure_message("no mark '%s' for stage %s" % [stage.hint_target,
				stage.id]).is_not_null()


func test_each_find_beside_the_route_can_be_used_from_the_ground() -> void:
	var finds: Array[Find] = []
	for node: Node in _world.find_children("*", "Node3D", true, false):
		var find: Find = node as Find
		if find != null and (String(find.id).begins_with("hideout_")
				or String(find.id).begins_with("shrine_") or find.id == &"brass_cap"):
			finds.append(find)
	assert_int(finds.size()).is_equal(8)
	for find: Find in finds:
		var player: Player3D = place_player_3d(_runner,
				find.global_position + Vector3(0.9, 1.6, 0.0))
		await physics_ticks(_runner, 40)
		player.face_towards(find.global_position)
		await physics_ticks(_runner, 6)
		var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
				as InteractionDetector3D
		assert_str(detector.interact_prompt()).override_failure_message(
				"wrong prompt at %s" % find.id).is_equal(find.prompt())


# Comes to the head of the ridge path with the chain done, and gives reply
# [param reply] (0 yes, 1 not tonight) to the lantern's offer.
func _answer_the_offer(reply: int) -> void:
	Game.dialogue.set_flag(&"home_chain")
	var conversation: Conversation = _walk.conversation
	var offered: Array[bool] = [false]
	conversation.choices_offered.connect(func() -> void: offered[0] = true)
	place_player_3d(_runner, Vector3(7.5, 40.5, 73.0))
	await physics_ticks(_runner, 20)
	assert_bool(conversation.is_active()).is_true()
	for i: int in 60:
		if not conversation.is_active():
			break
		if offered[0]:
			offered[0] = false
			conversation.move_choice(reply - conversation.selected_choice())
		conversation.press()
		await physics_ticks(_runner, 4)
	assert_bool(conversation.is_active()).is_false()


func test_saying_no_to_the_offer_leaves_the_ridge_alone() -> void:
	await _answer_the_offer(1)
	assert_bool(Game.quests.is_done(&"home_long_way")).is_true()
	# Walking up there anyway: he still doesn't lead.
	Game.dialogue.set_flag(&"home_long_out")
	assert_bool(Game.quests.is_active(&"home_long_way")).is_false()


func test_saying_yes_to_the_offer_leaves_the_long_way_to_walk() -> void:
	await _answer_the_offer(0)
	assert_bool(Game.quests.is_active(&"home_long_way")).is_true()
	assert_str(String(Game.quests.current_stage(&"home_long_way").id)).is_equal("set_out")
	place_player_3d(_runner, Vector3(7.0, 40.5, 79.0))
	await physics_ticks(_runner, 10)
	assert_str(String(Game.quests.current_stage(&"home_long_way").id)).is_equal("ridge")
