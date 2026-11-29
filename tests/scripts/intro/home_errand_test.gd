extends GameTestSuite
## Tests for the last evening's errand (#297): your twin asks, the fisherman
## gives you the fish, you pick the herbs (and not the beans), you put a hand
## on the great chain, and then the sundown bells ring. Progress is counted
## from the flags, and the lantern's flame leans toward whatever's next.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null
var _errand: HomeErrand = null


func before_test() -> void:
	_clear()
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	var errand: HomeErrand = root.get_node(^"Errand") as HomeErrand
	errand.bells_delay = 0.1
	errand.strike_gap = 0.05
	errand.call_delay = 0.05
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	_errand = errand
	await physics_ticks(_runner, 2)


func after_test() -> void:
	_clear()


func _clear() -> void:
	for flag: StringName in HomeErrand.FLAGS + HomeWalk.ERRANDS:
		Game.dialogue.set_flag(flag, 0)


func _herb(herb_name: String) -> Gatherable3D:
	return _world.get_node(NodePath("Errand/Herbs/" + herb_name)) as Gatherable3D


func _crewmate(id: StringName) -> Crewmate:
	for node: Node in _world.get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate.person != null and crewmate.person.id == id:
			return crewmate
	return null


# Talks to [param id] to the end, saying goodnight at every choice.
func _talk_to(id: StringName) -> bool:
	return await talk_through(_runner, _walk.conversation, _crewmate(id), _walk.player)



# --- Progress ---------------------------------------------------------------

func test_it_can_be_found_and_starts_with_nothing_done() -> void:
	assert_object(HomeErrand.find(_world.get_tree())).is_same(_errand)
	assert_int(_errand.steps_done).is_equal(0)
	assert_str(String(_errand.next_step())).is_equal("home_asked")
	assert_bool(_errand.is_ready_for_stew()).is_false()


func test_steps_done_counts_the_flags_and_says_when_it_changes() -> void:
	var counts: Array[int] = []
	_errand.progressed.connect(func(done: int) -> void: counts.append(done))
	Game.dialogue.set_flag(&"home_asked")
	Game.dialogue.set_flag(&"home_chain")
	assert_int(_errand.steps_done).is_equal(2)
	assert_array(counts).is_equal([1, 2])
	# Out of order is fine: the next thing is still the first one not done.
	assert_str(String(_errand.next_step())).is_equal("home_fish")


func test_progress_comes_back_with_a_restored_voyage() -> void:
	var saved: Dictionary = {&"home_asked": 1, &"home_fish": 1, &"home_herbs": 1}
	Game.dialogue.restore(saved)
	assert_int(_errand.steps_done).is_equal(3)
	assert_int(HomeErrand.count_steps()).is_equal(3)


# --- The fish ---------------------------------------------------------------

func test_the_fish_goes_on_your_toolbar_once() -> void:
	var toolbar: Toolbar = _walk.player.toolbar
	assert_bool(toolbar.has_item(&"herring")).is_false()
	Game.dialogue.set_flag(&"home_fish")
	assert_bool(toolbar.has_item(&"herring")).is_true()
	Game.dialogue.set_flag(&"home_fish", 2)
	var herrings: int = 0
	for item: ItemInstance in toolbar.get_items():
		if item.item.id == &"herring":
			herrings += 1
	assert_int(herrings).is_equal(1)
	# The held model the toolbar change replaced is freed at the end of a frame.
	await physics_ticks(_runner, 2)


func test_the_fisherman_only_gives_the_fish_once_your_twin_has_asked() -> void:
	assert_bool(await _talk_to(&"fisherman")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_false()

	assert_bool(await _talk_to(&"twin")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_asked")).is_true()
	assert_bool(await _talk_to(&"fisherman")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_true()
	assert_bool(_walk.player.toolbar.has_item(&"herring")).is_true()


# --- The herbs --------------------------------------------------------------

func test_the_herbs_cant_be_picked_until_youre_asked() -> void:
	assert_bool(_herb("Thyme").is_pickable()).is_false()
	Game.dialogue.set_flag(&"home_asked")
	assert_bool(_herb("Thyme").is_pickable()).is_true()
	assert_bool(_herb("Parsley").is_pickable()).is_true()
	assert_str(_herb("Thyme").prompt(_walk.player)).is_equal("Pick Thyme")


func test_picking_both_herbs_is_the_herbs_done() -> void:
	Game.dialogue.set_flag(&"home_asked")
	assert_bool(_herb("Thyme").pick(_walk.player)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_herbs")).is_false()
	assert_bool(_herb("Thyme").is_bare).is_true()
	assert_bool(_herb("Thyme").is_pickable()).is_false()
	assert_bool(_herb("Parsley").pick(_walk.player)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_herbs")).is_true()
	assert_bool(_walk.player.toolbar.has_item(&"thyme")).is_true()
	assert_bool(_walk.player.toolbar.has_item(&"parsley")).is_true()
	# The held model the toolbar change replaced is freed at the end of a frame.
	await physics_ticks(_runner, 2)


func test_her_beans_are_the_wrong_pick_and_stay_put() -> void:
	Game.dialogue.set_flag(&"home_asked")
	var gardener: Crewmate = _crewmate(&"gardener")
	place_player_3d(_runner, gardener.global_position + Vector3(1.5, 0.5, 0.0))
	var beans: Gatherable3D = _herb("BeanShoots")
	assert_bool(beans.pick(_walk.player)).is_false()
	assert_bool(beans.is_bare).is_false()
	assert_bool(beans.is_pickable()).is_true()
	assert_bool(_walk.player.toolbar.has_item(&"bean_shoots")).is_false()
	assert_bool(Game.dialogue.is_set(&"home_herbs")).is_false()
	# She saw that.
	await physics_ticks(_runner, 2)
	assert_str(gardener.head.saying).contains("bean shoots")


func test_a_full_toolbar_leaves_the_herb_growing() -> void:
	Game.dialogue.set_flag(&"home_asked")
	var toolbar: Toolbar = _walk.player.toolbar
	var onion: Item = Catalog.load_default().find_item(&"onion")
	while not toolbar.is_full():
		toolbar.add(ItemInstance.new(onion))
	assert_bool(_herb("Thyme").pick(_walk.player)).is_false()
	assert_bool(_herb("Thyme").is_bare).is_false()
	# The held model the toolbar change replaced is freed at the end of a frame.
	await physics_ticks(_runner, 2)


# --- The chain --------------------------------------------------------------

func test_a_hand_on_the_chain_hums_and_counts() -> void:
	var chain: SummitChain = _world.get_node(^"Errand/SummitChain") as SummitChain
	var mooring: Node3D = _world.get_node(^"Island/Mooring") as Node3D
	# It's moved to the mooring wherever that is.
	assert_float(chain.global_position.distance_to(mooring.global_position)).is_less(4.0)
	assert_str(chain.prompt(_walk.player)).is_equal("Put a hand on the chain")
	chain.touch(_walk.player)
	assert_bool(chain.is_humming).is_true()
	assert_bool(Game.dialogue.is_set(&"home_chain")).is_true()
	assert_str(chain.prompt(_walk.player)).is_equal("")


func test_the_hum_fades_once_you_step_away() -> void:
	var chain: SummitChain = _world.get_node(^"Errand/SummitChain") as SummitChain
	chain.hold_seconds = 0.1
	chain.fade_seconds = 0.1
	chain.touch(_walk.player)
	place_player_3d(_runner, chain.global_position + Vector3(20.0, 0.0, 0.0))
	assert_bool(await wait_for_signal(chain.settled, 2.0)).is_true()
	assert_bool(chain.is_humming).is_false()


# --- The bells --------------------------------------------------------------

func test_the_bells_ring_once_the_round_is_done() -> void:
	Game.dialogue.set_flag(&"home_asked")
	Game.dialogue.set_flag(&"home_fish")
	Game.dialogue.set_flag(&"home_chain")
	await physics_ticks(_runner, 20)
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_false()

	Game.dialogue.set_flag(&"home_herbs")
	assert_bool(await wait_for_signal(_errand.bells_rang, 3.0)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_true()
	assert_int(_errand.steps_done).is_equal(HomeErrand.STEPS)
	assert_bool(_errand.is_ready_for_stew()).is_true()


func test_the_bells_wait_for_your_twin_to_have_asked() -> void:
	for flag: StringName in HomeErrand.ROUND:
		Game.dialogue.set_flag(flag)
	await physics_ticks(_runner, 30)
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_false()


func test_the_bells_ring_only_once() -> void:
	var rang: Array[int] = [0]
	_errand.bells_rang.connect(func() -> void: rang[0] += 1)
	Game.dialogue.set_flag(&"home_asked")
	for flag: StringName in HomeErrand.ROUND:
		Game.dialogue.set_flag(flag)
	await wait_for_signal(_errand.bells_rang, 3.0)
	_errand.ring_bells()
	Game.dialogue.set_flag(&"home_chain", 2)
	await physics_ticks(_runner, 30)
	assert_int(rang[0]).is_equal(1)


func test_the_bells_wait_until_nobodys_talking() -> void:
	Game.dialogue.set_flag(&"home_asked")
	Game.dialogue.set_flag(&"home_herbs")
	Game.dialogue.set_flag(&"home_chain")
	var conversation: Conversation = _walk.conversation
	assert_bool(_crewmate(&"fisherman").start_talking(_walk.player)).is_true()
	# The fish comes last, in the middle of his talk.
	Game.dialogue.set_flag(&"home_fish")
	await physics_ticks(_runner, 40)
	assert_bool(_errand.is_ringing()).is_false()
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_false()
	conversation.stop()
	assert_bool(await wait_for_signal(_errand.bells_rang, 3.0)).is_true()


# --- The lantern's lean -----------------------------------------------------

func test_the_lean_goes_to_whoevers_next() -> void:
	assert_object(_errand.lead_target()).is_same(_crewmate(&"twin"))
	Game.dialogue.set_flag(&"home_asked")
	assert_object(_errand.lead_target()).is_same(_crewmate(&"fisherman"))
	Game.dialogue.set_flag(&"home_fish")
	assert_object(_errand.lead_target()).is_same(_crewmate(&"gardener"))
	Game.dialogue.set_flag(&"home_herbs")
	assert_object(_errand.lead_target()).is_same(_world.get_node(^"Errand/SummitChain"))
	Game.dialogue.set_flag(&"home_chain")
	# Waiting for the bells: nothing to point at.
	assert_object(_errand.lead_target()).is_null()
	Game.dialogue.set_flag(&"home_bells")
	assert_object(_errand.lead_target()).is_same(_crewmate(&"twin"))
	Game.dialogue.set_flag(&"home_stew")
	assert_object(_errand.lead_target()).is_same(_world.boat)


func test_the_lead_only_leads_while_youre_on_foot() -> void:
	var lead: Marker3D = _world.get_node(^"Errand/Lead") as Marker3D
	# No title here: you're at the oars.
	await physics_ticks(_runner, 2)
	assert_bool(lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_false()
	_walk.phase = HomeWalk.Phase.ASHORE
	await physics_ticks(_runner, 2)
	assert_bool(lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_true()
	assert_vector(lead.global_position).is_equal_approx(_crewmate(&"twin").global_position,
			Vector3(0.01, 0.01, 0.01))
	_walk.phase = HomeWalk.Phase.ROWING
