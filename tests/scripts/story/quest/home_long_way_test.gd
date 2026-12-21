extends GameTestSuite
## Tests for the long way home (#446), the quest as data: its stages in order,
## that ignoring it never blocks the evening or steals the lantern's lean, where
## the flame points at each stage, that the validator catches a broken copy,
## and that the finds beside the route set their flag once and keep it.

const QUEST_PATH: String = "res://data/quests/home_long_way.tres"
const ERRAND_PATH: String = "res://data/quests/home_errand.tres"
## The rest of the evening (#465).
const OTHER_PATHS: Array[String] = ["res://data/quests/home_chain_round.tres",
		"res://data/quests/home_before_bells.tres", "res://data/quests/home_last_light.tres"]
## Every name the lantern can lean to in the real scene, for a book on its own.
const HERE: Array[StringName] = [&"twin", &"fisherman", &"gardener", &"summit_chain", &"boat",
		&"long_way_ridge", &"long_way_lip", &"long_way_jetty"]

var _state: DialogueState
var _book: QuestBook
var _player: Player3D
var _long: Quest
var _errand: Quest


func before_test() -> void:
	_state = DialogueState.new()
	_long = load(QUEST_PATH) as Quest
	_errand = load(ERRAND_PATH) as Quest
	_book = QuestBook.new(_state, _evening([_errand, _long]))
	_book.start(&"home_errand")
	Game.dialogue.reset()
	Game.pockets.reset()


func after_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()


func _evening(quests: Array[Quest]) -> Array[Quest]:
	for path: String in OTHER_PATHS:
		quests.append(load(path) as Quest)
	return quests


func _resolves(target: StringName) -> bool:
	return HERE.has(target)


# What the lantern leans to now: the lead quest's current stage's target.
func _leans_to() -> StringName:
	var lead: Quest = _book.lead_quest(_resolves)
	if lead == null:
		return &""
	return _book.current_stage(lead.id).hint_target


func _round_done_but_the_stew() -> void:
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs", &"home_chain"]:
		_state.set_flag(flag)


func _stage_id() -> String:
	var stage: QuestStage = _book.current_stage(&"home_long_way")
	return String(stage.id) if stage != null else ""


func test_it_starts_when_the_chain_is_done_and_not_before() -> void:
	_state.set_flag(&"home_at_nells")
	_state.set_flag(&"home_asked")
	assert_bool(_book.is_started(&"home_long_way")).is_false()
	_state.set_flag(&"home_chain")
	assert_bool(_book.is_started(&"home_long_way")).is_true()
	assert_str(_stage_id()).is_equal("set_out")


func test_the_stages_go_in_the_order_you_walk_them() -> void:
	_round_done_but_the_stew()
	var expected: Array[String] = ["ridge", "lip", "down"]
	var flags: Array[StringName] = [&"home_long_out", &"home_long_ridge", &"home_long_lip"]
	for i: int in flags.size():
		_state.set_flag(flags[i])
		assert_str(_stage_id()).is_equal(expected[i])
	_state.set_flag(&"home_long_down")
	assert_bool(_book.is_done(&"home_long_way")).is_true()


func test_the_lantern_leans_where_each_stage_points() -> void:
	_round_done_but_the_stew()
	# Not opted in: the errand's own target (the bells wait, so none).
	assert_bool(_leans_to() == StringName("long_way_ridge")).is_false()
	_state.set_flag(&"home_long_out")
	assert_bool(_leans_to() == StringName("long_way_ridge")).is_true()
	_state.set_flag(&"home_long_ridge")
	assert_bool(_leans_to() == StringName("long_way_lip")).is_true()
	_state.set_flag(&"home_long_lip")
	assert_bool(_leans_to() == StringName("long_way_jetty")).is_true()
	_state.set_flag(&"home_long_down")
	assert_bool(_leans_to() == StringName("long_way_jetty")).is_false()


func test_touching_the_chain_last_does_not_send_you_up_the_ridge() -> void:
	_round_done_but_the_stew()
	assert_str(_stage_id()).is_equal("set_out")
	# Supper and the bells have nowhere to point, and nor does the long way yet.
	assert_str(String(_leans_to())).is_equal("")


func test_ignoring_the_long_way_leaves_the_errands_lean_alone() -> void:
	_state.set_flag(&"home_at_nells")
	_state.set_flag(&"home_asked")
	assert_bool(_leans_to() == StringName("fisherman")).is_true()
	_state.set_flag(&"home_fish")
	assert_bool(_leans_to() == StringName("gardener")).is_true()
	_state.set_flag(&"home_herbs")
	assert_bool(_leans_to() == StringName("summit_chain")).is_true()
	_state.set_flag(&"home_chain")
	# The long way is going now, but you haven't taken the ridge path.
	assert_bool(_book.is_active(&"home_long_way")).is_true()
	_state.set_flag(&"home_bells")
	assert_bool(_leans_to() == StringName("twin")).is_true()
	_state.set_flag(&"home_stew")
	assert_bool(_leans_to() == StringName("boat")).is_true()


func test_the_evening_finishes_with_or_without_the_long_way() -> void:
	var alone_state: DialogueState = DialogueState.new()
	var alone: QuestBook = QuestBook.new(alone_state, _evening([load(ERRAND_PATH) as Quest]))
	alone.start(&"home_errand")
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs", &"home_chain",
			&"home_bells", &"home_stew"]:
		_state.set_flag(flag)
		alone_state.set_flag(flag)
	assert_int(_book.done_count(&"home_errand")).is_equal(alone.done_count(&"home_errand"))
	assert_str(String(_book.current_stage(&"home_last_light").id)).is_equal("boat")
	assert_bool(_book.is_done(&"home_long_way")).is_false()


func test_taking_the_short_way_home_hands_the_flame_back() -> void:
	_round_done_but_the_stew()
	_state.set_flag(&"home_bells")
	_state.set_flag(&"home_long_out")
	assert_bool(_leans_to() == StringName("long_way_ridge")).is_true()
	# The closing trigger at the jetty path sets the quest's own done flag.
	_state.set_flag(Quest.done_flag(&"home_long_way"))
	assert_bool(_leans_to() == StringName("twin")).is_true()


func test_the_lantern_says_a_line_when_you_reach_the_lip_and_the_foot() -> void:
	assert_bool(Quest.has_lines(&"home_long_way", &"lip")).is_true()
	assert_bool(Quest.has_lines(&"home_long_way", &"down")).is_true()
	assert_bool(Quest.has_lines(&"home_long_way", &"offer")).is_true()


func test_the_real_quest_has_no_problems() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	var marks: Callable = func(name: String) -> bool: return HERE.has(StringName(name))
	assert_array(_long.problems(registry, marks)).is_empty()


func test_the_validator_catches_a_broken_copy() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	var marks: Callable = func(name: String) -> bool: return HERE.has(StringName(name))
	var broken: Quest = _long.duplicate(true) as Quest
	broken.stages[1].done_when = "home_long_ridg"
	broken.stages[2].hint_target = &"long_way_nowhere"
	broken.stages[3].id = &"lip"
	broken.stages[3].nudge = &"nudge_missing"
	var found: PackedStringArray = broken.problems(registry, marks)
	var text: String = "\n".join(found)
	assert_str(text).contains("home_long_ridg")
	assert_str(text).contains("long_way_nowhere")
	assert_str(text).contains("two stages have this id")
	assert_str(text).contains("nudge_missing")


func test_the_twins_finds_set_their_flags_once_and_survive_a_save() -> void:
	var world: Node3D = await _world("res://scenes/props/home/siblings_hideout.tscn")
	var summit: PackedScene = load("res://scenes/props/home/summit_lookout.tscn") as PackedScene
	world.add_child(summit.instantiate())
	var finds: Array[Find] = []
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node is Find:
			finds.append(node as Find)
	# The new flag must not replace or reuse a discovery from existing saves.
	var original: Array[Find] = finds.filter(func(item: Find) -> bool:
		return item.id.begins_with("hideout_"))
	assert_int(original.size()).is_equal(5)
	var ids: Array[StringName] = []
	for item: Find in finds:
		assert_bool(ids.has(item.id)).is_false()
		ids.append(item.id)
	assert_bool(ids.has(&"twins_flag")).is_true()
	var player: Player3D = _player
	var tin: Find = world.find_child("TreasureTin", true, false) as Find
	var count: Array[int] = [0]
	tin.found.connect(func(_who: Player3D) -> void: count[0] += 1)
	tin.use(player)
	tin.use(player)
	assert_int(count[0]).is_equal(1)
	assert_bool(Game.dialogue.is_set(&"find_hideout_tin")).is_true()
	# The summit telescope must still use the flag written by the old hideout.
	var glass: Find = world.find_child("Spyglass", true, false) as Find
	glass.found.connect(func(_who: Player3D) -> void: count[0] += 1)
	glass.use(player)
	glass.use(player)
	assert_int(count[0]).is_equal(2)
	var saved: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.reset()
	assert_bool(Game.dialogue.is_set(&"find_hideout_tin")).is_false()
	assert_bool(Game.dialogue.is_set(&"find_hideout_spyglass")).is_false()
	Game.dialogue.restore(saved)
	assert_bool(Game.dialogue.is_set(&"find_hideout_tin")).is_true()
	assert_bool(Game.dialogue.is_set(&"find_hideout_spyglass")).is_true()
	assert_bool(glass.is_found()).is_true()


func test_the_brass_cap_is_kept_once_and_comes_back_from_a_save() -> void:
	var world: Node3D = await _world("res://scenes/props/home/brass_cap.tscn")
	var player: Player3D = _player
	var cap: Find = world as Find
	cap.use(player)
	cap.use(player)
	assert_bool(Game.pockets.has(&"brass_cap")).is_true()
	assert_int(Game.pockets.keepsakes().size()).is_equal(1)
	SaveGame.write(SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY, Game.pockets))
	var restored: Pockets = Pockets.new()
	SaveGame.restore(SaveGame.read(), null, null, null, restored)
	assert_bool(restored.has(&"brass_cap")).is_true()


# A running world with a player and a conversation, and the scene at [param path].
func _world(path: String) -> Node3D:
	_player = new_player_3d_on_floor()
	new_conversation(_player)
	var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	_player.get_parent().add_child(node)
	await physics_ticks(scene_runner(_player.get_parent()), 2)
	return node
