extends GameTestSuite
## Tests for the last evening's errand (#297): your twin asks, the fisherman
## gives you the fish, you pick the herbs (and not the beans), you put a hand
## on the great chain, and then the sundown bells ring. The order is the quest
## data/quests/home_errand.tres (#327): progress is counted from the flags, and
## the lantern's flame (the Guide) leans toward whatever's next.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null
var _errand: HomeErrand = null


const NOWHERE: Vector3 = Vector3(1.0e9, 1.0e9, 1.0e9)
const QUEST: StringName = &"home_errand"
const LAST_LIGHT: StringName = &"home_last_light"
const ROUND: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain"]


func before_test() -> void:
	_clear()
	Game.quests.start(QUEST)
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	var errand: HomeErrand = root.get_node(^"Errand") as HomeErrand
	errand.bells_delay = 0.1
	errand.strike_gap = 0.05
	errand.call_delay = 0.05
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	_errand = errand
	(root.get_tree().get_first_node_in_group(HomeErrand.BELL_TOWER_GROUP) as BellTower).peal_gap = 0.05
	await physics_ticks(_runner, 2)


func after_test() -> void:
	_clear()


func _clear() -> void:
	Game.dialogue.reset()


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
	assert_int(Game.quests.done_count(QUEST)).is_equal(0)
	assert_str(String(Game.quests.current_stage(QUEST).id)).is_equal("follow")
	assert_bool(_errand.is_ready_for_stew()).is_false()


func test_progress_is_counted_from_the_flags_and_says_when_it_changes() -> void:
	var counts: Array[int] = []
	Game.quests.progressed.connect(func(quest: Quest, done: int) -> void:
			if quest.id == QUEST:
				counts.append(done))
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	Game.dialogue.set_flag(&"home_herbs")
	assert_int(Game.quests.done_count(QUEST)).is_equal(3)
	assert_array(counts).is_equal([1, 2, 3])
	# Out of order is fine: the current stage is still the first one not done.
	assert_str(String(Game.quests.current_stage(QUEST).id)).is_equal("fish")


func test_progress_comes_back_with_a_restored_voyage_and_gives_nothing_again() -> void:
	var saved: Dictionary = {&"quest.home_errand.started": 1, &"home_at_nells": 1, &"home_asked": 1,
			&"home_fish": 1, &"home_herbs": 1}
	Game.dialogue.restore(saved)
	assert_int(Game.quests.done_count(QUEST)).is_equal(4)
	assert_bool(_walk.player.toolbar.has_item(&"herring")).is_false()


func test_the_row_out_and_the_buoy_are_stages_and_finish_the_last_light() -> void:
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs", &"home_chain",
			&"home_bells", &"home_stew"]:
		Game.dialogue.set_flag(flag)
	assert_str(String(Game.quests.current_stage(LAST_LIGHT).id)).is_equal("boat")

	_walk._finish_boarding()
	assert_bool(Game.dialogue.is_set(&"home_rowed_out")).is_true()
	assert_str(String(Game.quests.current_stage(LAST_LIGHT).id)).is_equal("row")
	_world._arrive()
	assert_bool(Game.dialogue.is_set(&"home_at_buoy")).is_true()
	assert_str(String(Game.quests.current_stage(LAST_LIGHT).id)).is_equal("buoy")
	assert_bool(Game.dialogue.is_set(&"quest.home_last_light.done")).is_false()
	_world._on_tended()
	assert_bool(Game.dialogue.is_set(&"home_buoy_tended")).is_true()
	assert_bool(Game.dialogue.is_set(&"quest.home_last_light.done")).is_true()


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
	# Given once: the quest's reward, not that and the talk's hold-up as well.
	var herrings: int = 0
	for item: ItemInstance in _walk.player.toolbar.get_items():
		if item.item.id == &"herring":
			herrings += 1
	assert_int(herrings).is_equal(1)


# --- The herbs --------------------------------------------------------------

func test_the_herbs_cant_be_picked_until_youre_asked() -> void:
	assert_bool(_herb("Thyme").is_pickable()).is_false()
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	assert_bool(_herb("Thyme").is_pickable()).is_true()
	assert_bool(_herb("Parsley").is_pickable()).is_true()
	assert_str(_herb("Thyme").prompt(_walk.player)).is_equal("Pick Thyme")


func test_picking_both_herbs_is_the_herbs_done() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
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
	Game.dialogue.set_flag(&"home_at_nells")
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
	Game.dialogue.set_flag(&"home_at_nells")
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
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	Game.dialogue.set_flag(&"home_fish")
	Game.dialogue.set_flag(&"home_chain")
	await physics_ticks(_runner, 20)
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_false()

	Game.dialogue.set_flag(&"home_herbs")
	assert_bool(await wait_for_signal(_errand.bells_rang, 3.0)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_true()
	assert_int(Game.quests.done_count(QUEST)).is_equal(5)
	assert_bool(Game.quests.is_done(&"home_before_bells")).is_true()
	assert_bool(_errand.is_ready_for_stew()).is_true()


func test_the_bell_ringer_comes_back_from_his_round_to_ring() -> void:
	var routine: Islander = _crewmate(_errand.bell_ringer).get_node(^"Routine") as Islander
	routine.process_mode = Node.PROCESS_MODE_INHERIT
	# From well away, so there is a walk to stop them on wherever the rope hangs.
	var far_off: Node3D = routine.stops.get_node(^"ByTheLamp") as Node3D
	routine.crewmate.global_position = far_off.global_position
	routine.set_off()
	await physics_ticks(_runner, 40)
	Game.dialogue.set_flag(&"home_at_nells")
	var tower: BellTower = _world.get_tree().get_first_node_in_group(HomeErrand.BELL_TOWER_GROUP) as BellTower
	_errand.ring_bells()
	# Stopped to talk on the way, for longer than anybody waits for him to walk back.
	assert_bool(_crewmate(_errand.bell_ringer).start_talking(_walk.player)).is_true()
	await physics_ticks(_runner, int((HomeErrand.BACK_AT_THE_ROPE + 0.5) * 60))
	assert_int(routine.place).is_not_equal(Islander.Place.HOME)
	_walk.conversation.stop()
	# And stopped again before they get there.
	await physics_ticks(_runner, 20)
	assert_bool(_crewmate(_errand.bell_ringer).start_talking(_walk.player)).is_true()
	await physics_ticks(_runner, int((HomeErrand.BACK_AT_THE_ROPE + 0.5) * 60))
	assert_bool(tower.is_ringing()).is_false()
	assert_int(routine.place).is_not_equal(Islander.Place.HOME)
	_walk.conversation.stop()
	for i: int in 9 * 60:
		if tower.is_ringing():
			break
		await physics_ticks(_runner, 1)
	assert_bool(tower.is_ringing()).is_true()
	assert_int(routine.place).is_equal(Islander.Place.HOME)
	assert_bool(routine.is_resting()).is_true()
	if _errand.is_ringing():
		await wait_for_signal(_errand.bells_rang, 9.0)
	assert_bool(routine.is_resting()).is_false()


func test_may_leaves_her_round_while_theres_a_table_to_move() -> void:
	var routine: Islander = _crewmate(&"may").get_node(^"Routine") as Islander
	Game.dialogue.set_flag(&"home_first_watch")
	Game.dialogue.set_flag(&"home_notice")
	Game.dialogue.set_flag(&"home_hands", 3)
	await physics_ticks(_runner, 3)
	assert_bool(routine.is_resting()).is_true()
	Game.dialogue.clear(&"home_hands")
	await physics_ticks(_runner, 3)
	assert_bool(routine.is_resting()).is_false()


func test_the_bells_wait_for_your_twin_to_have_asked() -> void:
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	await physics_ticks(_runner, 30)
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_false()


# #460: the boat now waits for every stage ahead of it, so the stew must never
# be reachable without the "asked" and "bells" stages. Walks the real route:
# the stew needs the bells, the bells need your twin to have asked.
func test_by_the_time_the_stew_can_start_asked_and_bells_are_both_done() -> void:
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	await physics_ticks(_runner, 30)
	var stew: StewBeat = _world.get_node(^"Stew") as StewBeat
	assert_bool(stew.has_everything()).is_false()
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	assert_bool(await wait_for_signal(_errand.bells_rang, 3.0)).is_true()
	assert_bool(stew.has_everything()).is_true()
	assert_bool(Game.quests.is_stage_done(QUEST, &"asked")).is_true()
	assert_bool(Game.quests.is_stage_done(&"home_before_bells", &"bells")).is_true()
	Game.dialogue.set_flag(&"home_stew")
	assert_array(_walk.missing()).is_empty()


func test_the_bells_ring_only_once() -> void:
	var rang: Array[int] = [0]
	_errand.bells_rang.connect(func() -> void: rang[0] += 1)
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	await wait_for_signal(_errand.bells_rang, 3.0)
	_errand.ring_bells()
	Game.dialogue.set_flag(&"home_chain", 2)
	await physics_ticks(_runner, 30)
	assert_int(rang[0]).is_equal(1)


func test_the_bells_wait_until_nobodys_talking() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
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

# Where the lantern leans after a moment on foot: the Guide's lead, or NOWHERE
# when it isn't pointing anywhere.
func _leans_to() -> Vector3:
	_walk.phase = HomeWalk.Phase.ASHORE
	await physics_ticks(_runner, 2)
	var lead: Marker3D = _world.get_node(^"Errand/Guide/Lead") as Marker3D
	if not lead.is_in_group(LanternSpirit.LEADS_TO_GROUP):
		return NOWHERE
	return lead.global_position


func _is_at(position: Vector3, node: Node3D) -> bool:
	return position.distance_to(node.global_position) < 0.05


func test_the_lean_goes_to_whoevers_next() -> void:
	assert_bool(_is_at(await _leans_to(), _crewmate(&"twin"))).is_true()
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	assert_bool(_is_at(await _leans_to(), _crewmate(&"fisherman"))).is_true()
	Game.dialogue.set_flag(&"home_fish")
	assert_bool(_is_at(await _leans_to(), _crewmate(&"gardener"))).is_true()
	Game.dialogue.set_flag(&"home_herbs")
	var chain_top: Node3D = _world.get_node(^"Errand/SummitChain/SummitChain") as Node3D
	assert_bool(_is_at(await _leans_to(), chain_top)).is_true()
	Game.dialogue.set_flag(&"home_chain")
	# Waiting for the bells: nothing to point at.
	assert_vector(await _leans_to()).is_equal(NOWHERE)
	Game.dialogue.set_flag(&"home_bells")
	assert_bool(_is_at(await _leans_to(), _crewmate(&"twin"))).is_true()
	Game.dialogue.set_flag(&"home_stew")
	assert_bool(_is_at(await _leans_to(), _world.get_node(^"Rowboat/Boat") as Node3D)).is_true()


func test_herbs_before_the_fish_keeps_the_lean_on_the_fisherman() -> void:
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	Game.dialogue.set_flag(&"home_herbs")
	assert_bool(_is_at(await _leans_to(), _crewmate(&"fisherman"))).is_true()
	assert_int(Game.quests.done_count(QUEST)).is_equal(3)


func test_the_lead_only_leads_while_youre_on_foot() -> void:
	var lead: Marker3D = _world.get_node(^"Errand/Guide/Lead") as Marker3D
	# No title here: you're at the oars.
	await physics_ticks(_runner, 2)
	assert_bool(lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_false()
	assert_bool(_is_at(await _leans_to(), _crewmate(&"twin"))).is_true()
	_walk.phase = HomeWalk.Phase.ROWING
	await physics_ticks(_runner, 2)
	assert_bool(lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_false()
