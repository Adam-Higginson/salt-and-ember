extends GameTestSuite
## Tests for the errand (#297) with you really on foot: the title played
## through, standing on the island's ground. You can reach the herbs and the
## chain, your twin calls you over, and #305's stand-in at the summit can't
## skip your twin's ask. The errand's logic is in home_errand_test.gd.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null
var _errand: HomeErrand = null


func before_test() -> void:
	_clear()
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
	var errand: HomeErrand = root.get_node(^"Errand") as HomeErrand
	errand.call_delay = 0.05
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	_world = root
	_walk = walk
	_errand = errand
	# The lantern's wake-up clip, quicker: it's #294's to test.
	(_world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func after_test() -> void:
	Game.set_look(PlayerLook.Body.BOY)
	_clear()


func _clear() -> void:
	Game.dialogue.reset()


func _crewmate(id: StringName) -> Crewmate:
	for node: Node in _world.get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate.person != null and crewmate.person.id == id:
			return crewmate
	return null


# Stands you [param away] from [param spot], facing it, lets you settle on
# the ground, and returns what Interact would do there.
func _prompt_beside(spot: Vector3, away: Vector3) -> String:
	var player: Player3D = place_player_3d(_runner, spot + away + Vector3.UP * 1.5)
	await physics_ticks(_runner, 30)
	player.face_towards(spot)
	await physics_ticks(_runner, 10)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	return detector.interact_prompt()


func test_your_twin_calls_you_over_as_you_come_ashore() -> void:
	await physics_ticks(_runner, 20)
	assert_str(_crewmate(&"twin").head.saying).is_equal("They're coming. Can you see them?")


func test_you_can_reach_both_herbs_on_foot() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	var thyme: Gatherable3D = _world.get_node(^"Errand/Herbs/Thyme") as Gatherable3D
	assert_str(await _prompt_beside(thyme.global_position, Vector3(0.9, 0.0, 0.0))) \
			.is_equal("Pick Thyme")
	var parsley: Gatherable3D = _world.get_node(^"Errand/Herbs/Parsley") as Gatherable3D
	assert_str(await _prompt_beside(parsley.global_position, Vector3(0.9, 0.0, 0.0))) \
			.is_equal("Pick Parsley")


func test_you_can_reach_the_chain_on_foot() -> void:
	var chain: SummitChain = _world.get_node(^"Errand/SummitChain") as SummitChain
	assert_str(await _prompt_beside(chain.global_position, Vector3(0.0, 0.0, 1.0))) \
			.is_equal("Put a hand on the chain")


func test_climb_the_stone_steps_but_stop_at_the_iron() -> void:
	var centre: Vector3 = _walk.summit.global_position
	var player: Player3D = place_player_3d(_runner, centre + Vector3(6.5, 1.2, 0.0))
	await physics_ticks(_runner, 35)
	assert_bool(await walk_to_3d(_runner, player, centre, 240, 1.45)).is_true()
	assert_float(player.global_position.y - centre.y).is_greater(1.7)
	assert_bool(await walk_to_3d(_runner, player, centre, 45, 0.5)).is_false()
	assert_float(player.global_position.x - centre.x).is_greater(0.85)
	player.face_towards(centre)
	await physics_ticks(_runner, 5)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	assert_str(detector.interact_prompt()).is_equal("Put a hand on the chain")
	assert_bool(_walk.at_summit()).is_true()


func test_the_summit_first_still_leaves_your_twins_ask() -> void:
	# Up to the summit and a hand on the chain before anything else: #305's
	# stand-in used to set flags here, and nothing may skip your twin's ask.
	Game.dialogue.set_flag(&"home_at_nells")
	var chain: SummitChain = _world.get_node(^"Errand/SummitChain") as SummitChain
	var summit: Node3D = _world.get_node(^"Island/Mooring") as Node3D
	place_player_3d(_runner, summit.global_position + Vector3(1.4, 2.0, 0.0))
	await physics_ticks(_runner, 5)
	chain.touch(_walk.player)
	assert_bool(Game.dialogue.is_set(&"home_chain")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_stew")).is_false()
	assert_bool(await talk_through(_runner, _walk.conversation, _crewmate(&"twin"), _walk.player)) \
			.is_true()
	assert_bool(Game.dialogue.is_set(&"home_asked")).is_true()
	assert_int(Game.quests.done_count(&"home_errand")).is_greater(0)
	assert_str(String(Game.quests.current_stage(&"home_errand").id)).is_equal("fish")
