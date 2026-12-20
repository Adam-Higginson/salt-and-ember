extends GameTestSuite
## The last evening as five quests (#465): each can be finished, the boat waits
## for supper, the chain and the bells in whatever order they're done, the long
## way is left to you, and someone who hasn't done the chain can find that out.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const QUESTS: Array[StringName] = [&"home_errand", &"home_chain_round", &"home_before_bells",
	&"home_last_light", &"home_long_way"]
## Everything the boat waits for that the player does, in one order of many.
const HOLDING: Array[StringName] = [&"home_fish", &"home_herbs", &"home_chain"]

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func _open() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	await physics_ticks(_runner, 2)


func _twin() -> Crewmate:
	for node: Node in _world.get_tree().get_nodes_in_group(Crewmate.GROUP):
		var crewmate: Crewmate = node as Crewmate
		if crewmate.person != null and crewmate.person.id == &"twin":
			return crewmate
	return null


# What the bells wait for is the quest's own condition.
func _ring_the_bells() -> void:
	assert_bool(Game.quests.is_started(&"home_before_bells")).is_true()
	Game.dialogue.set_flag(&"home_bells")


func test_there_are_five_quests_and_each_has_nothing_wrong_with_it() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	for id: StringName in QUESTS:
		var quest: Quest = Game.quests.find(id)
		assert_object(quest).override_failure_message(id).is_not_null()
		assert_array(quest.problems(registry)).override_failure_message(id).is_empty()


func test_every_order_of_fish_herbs_and_chain_reaches_the_last_light() -> void:
	var orders: Array[Array] = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1],
		[2, 1, 0]]
	for order: Array in orders:
		Game.dialogue.reset()
		Game.quests.start(&"home_errand")
		Game.dialogue.set_flag(&"home_at_nells")
		Game.dialogue.set_flag(&"home_asked")
		for index: int in order:
			assert_bool(Game.quests.is_started(&"home_before_bells")).is_false()
			Game.dialogue.set_flag(HOLDING[index])
		_ring_the_bells()
		assert_bool(Game.quests.is_started(&"home_last_light")).is_false()
		Game.dialogue.set_flag(&"home_stew")
		for done: StringName in [&"home_errand", &"home_chain_round", &"home_before_bells"]:
			assert_bool(Game.quests.is_done(done)).override_failure_message(
					"%s after %s" % [done, order]).is_true()
		assert_bool(Game.quests.is_started(&"home_last_light")).is_true()
		for flag: StringName in [&"home_rowed_out", &"home_at_buoy", &"home_buoy_tended"]:
			Game.dialogue.set_flag(flag)
		assert_bool(Game.quests.is_done(&"home_last_light")).is_true()
		# The long way was never taken, and nothing waited for it.
		assert_bool(Game.quests.is_done(&"home_long_way")).is_false()


func test_the_long_way_can_be_finished_too() -> void:
	Game.quests.start(&"home_errand")
	Game.dialogue.set_flag(&"home_chain")
	assert_bool(Game.quests.is_started(&"home_long_way")).is_true()
	for stage: QuestStage in (Game.quests.find(&"home_long_way") as Quest).stages:
		Game.dialogue.set_flag(StringName(stage.done_when))
	assert_bool(Game.quests.is_done(&"home_long_way")).is_true()


func test_the_lantern_leans_to_supper_first_then_to_the_chain() -> void:
	var here: Callable = func(_target: StringName) -> bool: return true
	Game.quests.start(&"home_errand")
	assert_str(String(Game.quests.lead_quest(here).id)).is_equal("home_errand")
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	Game.dialogue.set_flag(&"home_fish")
	assert_str(String(Game.quests.lead_quest(here).id)).is_equal("home_errand")
	# Supper waits on the bells with nowhere to point, so the chain has the lead.
	Game.dialogue.set_flag(&"home_herbs")
	assert_str(String(Game.quests.lead_quest(here).id)).is_equal("home_chain_round")


func test_with_fish_and_herbs_but_no_chain_the_lantern_still_nudges() -> void:
	Game.quests.start(&"home_errand")
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs"]:
		Game.dialogue.set_flag(flag)
	await _open()
	var guide: QuestGuide = _world.get_node(^"Errand/Guide") as QuestGuide
	var nudges: Array[StringName] = []
	guide.nudged.connect(func(_quest: Quest, moment: StringName) -> void: nudges.append(moment))
	guide.nudge_seconds = 0.2
	_walk.phase = HomeWalk.Phase.ASHORE
	_walk.player.get_node(^"LanternSpirit").set(&"visible", true)
	await physics_ticks(_runner, 40)
	assert_array(nudges).contains([&"nudge_chain"])


func test_with_fish_and_herbs_but_no_chain_your_twin_says_so() -> void:
	Game.quests.start(&"home_errand")
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs"]:
		Game.dialogue.set_flag(flag)
	await _open()
	var heard: PackedStringArray = []
	var conversation: Conversation = _walk.conversation
	conversation.line_said.connect(
			func(_who: Person) -> void: heard.append(conversation.shown_text()))
	_walk.phase = HomeWalk.Phase.ASHORE
	assert_bool(await talk_through(_runner, conversation, _twin(), _walk.player)).is_true()
	assert_str(" ".join(heard).to_lower()).contains("chain")


func test_jumping_to_the_last_light_leaves_the_boat_open() -> void:
	# The Quest panel's "play this stage": the boat must not then say "not yet".
	assert_str(Game.quests.set_stage(&"home_last_light", &"boat")).is_empty()
	await _open()
	assert_array(_walk.missing()).is_empty()


func test_jumping_to_the_stew_leaves_the_boat_waiting_only_for_the_stew() -> void:
	assert_str(Game.quests.set_stage(&"home_errand", &"stew")).is_empty()
	await _open()
	assert_array(_walk.missing()).is_equal([&"stew"])


func test_bells_that_could_never_ring_are_reported() -> void:
	await _open()
	var errand: HomeErrand = _world.get_node(^"Errand") as HomeErrand
	assert_array(errand.bells_problems()).is_empty()
	var quest: Quest = Game.quests.find(&"home_before_bells")
	var condition: String = quest.starts_when
	quest.starts_when = ""
	var problems: Array[String] = errand.bells_problems()
	quest.starts_when = condition
	assert_int(problems.size()).is_equal(1)


# The long way set out on and left (#489): on the ridge stage, and it has not
# been closed by the jetty path (an off-path walk, or a debug jump).
func _leave_the_long_way_open(up_to_the_stew: bool) -> void:
	Game.quests.start(&"home_errand")
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs", &"home_chain",
			&"home_long_out"]:
		Game.dialogue.set_flag(flag)
	_ring_the_bells()
	if up_to_the_stew:
		Game.dialogue.set_flag(&"home_stew")
	assert_str(String(Game.quests.current_stage(&"home_long_way").id)).is_equal("ridge")


func test_after_the_stew_the_boat_leads_over_a_ridge_left_open() -> void:
	_leave_the_long_way_open(true)
	var here: Callable = func(_target: StringName) -> bool: return true
	assert_str(String(Game.quests.lead_quest(here).id)).is_equal("home_last_light")


func test_before_the_stew_the_ridge_still_leads() -> void:
	_leave_the_long_way_open(false)
	var here: Callable = func(_target: StringName) -> bool: return true
	assert_str(String(Game.quests.lead_quest(here).id)).is_equal("home_long_way")


func test_the_lantern_has_something_to_say_about_the_boat() -> void:
	var quest: Quest = Game.quests.find(&"home_last_light")
	var boat: QuestStage = quest.stages[0]
	assert_str(String(boat.nudge)).is_equal("nudge_boat")
	assert_bool(Quest.has_lines(quest.remarks, boat.nudge)).is_true()


func test_the_lantern_stops_leading_from_the_moment_you_board() -> void:
	await _open()
	_leave_the_long_way_open(true)
	var lead: Marker3D = _world.get_node(^"Errand/Guide/Lead") as Marker3D
	_walk.phase = HomeWalk.Phase.ASHORE
	await physics_ticks(_runner, 2)
	assert_bool(lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_true()
	# Rowing and the buoy have nowhere to point, so the ridge would be left to.
	for phase: HomeWalk.Phase in [HomeWalk.Phase.BOARDING, HomeWalk.Phase.ROWING]:
		_walk.phase = phase
		await physics_ticks(_runner, 2)
		assert_bool(lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_false()
