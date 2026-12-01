extends GameTestSuite
## Tests for what quest actions do when they run (#327), with a player, its
## lantern and a conversation in a small world. Their checks (problems) are in
## quest_test.gd.

var _player: Player3D
var _runner: GdUnitSceneRunner
var _context: QuestContext


func before_test() -> void:
	_player = new_player_3d_on_floor()
	_runner = scene_runner(_player.get_parent())
	var quest: Quest = Quest.new()
	quest.id = &"errand"
	quest.remarks = &"home_errand"
	_context = QuestContext.make(quest, DialogueState.new(), _player.get_tree())
	_context.set_player(_player)


func test_give_puts_the_item_on_the_toolbar_at_the_lowest_quality() -> void:
	var action: GiveItemAction = GiveItemAction.new()
	action.item = &"herring"
	action.perform(_context)
	assert_bool(_player.toolbar.has_item(&"herring")).is_true()
	assert_int(_player.toolbar.get_items()[0].quality).is_equal(ItemInstance.MIN_QUALITY)
	# The held model the toolbar change replaced is freed at the end of a frame.
	await physics_ticks(_runner, 2)


func test_give_with_a_full_toolbar_lays_it_at_your_feet() -> void:
	var onion: Item = Catalog.load_default().find_item(&"onion")
	while not _player.toolbar.is_full():
		_player.toolbar.add(ItemInstance.new(onion))
	var action: GiveItemAction = GiveItemAction.new()
	action.item = &"herring"
	action.perform(_context)
	assert_bool(_player.toolbar.has_item(&"herring")).is_false()
	var pickups: int = 0
	for node: Node in _player.get_parent().get_children():
		if node is Pickup3D:
			pickups += 1
	assert_int(pickups).is_equal(1)
	await physics_ticks(_runner, 2)


func test_take_removes_the_item_again() -> void:
	var give: GiveItemAction = GiveItemAction.new()
	give.item = &"herring"
	give.perform(_context)
	var take: GiveItemAction = GiveItemAction.new()
	take.item = &"herring"
	take.take = true
	take.perform(_context)
	assert_bool(_player.toolbar.has_item(&"herring")).is_false()
	await physics_ticks(_runner, 2)


func test_the_lantern_says_a_moment_from_the_quests_remarks_file() -> void:
	var spirit: LanternSpirit = lantern_at_shoulder(_player)
	spirit.visible = true
	var action: LanternSaysAction = LanternSaysAction.new()
	action.moment = &"bells"
	action.perform(_context)
	await physics_ticks(_runner, 2)
	assert_str(spirit.saying()).is_not_empty()


func test_no_player_is_a_warning_not_a_crash() -> void:
	var nobody: QuestContext = QuestContext.make(null, DialogueState.new(), null)
	var give: GiveItemAction = GiveItemAction.new()
	give.item = &"herring"
	give.perform(nobody)
	var says: LanternSaysAction = LanternSaysAction.new()
	says.moment = &"bells"
	says.perform(nobody)
	var play: PlaySectionAction = PlaySectionAction.new()
	play.cutscene = &"home_wake"
	play.perform(nobody)
	assert_bool(_player.toolbar.is_empty()).is_true()


func test_play_section_plays_the_cutscene() -> void:
	var conversation: Conversation = new_conversation(_player)
	_context.set_conversation(conversation)
	var action: PlaySectionAction = PlaySectionAction.new()
	action.cutscene = &"home_wake"
	action.perform(_context)
	# A moment later, so a talk finishing its own clean-up isn't started over.
	assert_bool(conversation.is_active()).is_false()
	await physics_ticks(_runner, 3)
	assert_bool(conversation.is_active()).is_true()
	assert_bool(conversation.is_cutscene()).is_true()


func test_play_section_waits_for_the_talk_that_is_on() -> void:
	var conversation: Conversation = new_conversation(_player)
	_context.set_conversation(conversation)
	play_cutscene(conversation, _player, "heron: Hello.\nheron: Still here?")
	var action: PlaySectionAction = PlaySectionAction.new()
	action.cutscene = &"home_wake"
	action.perform(_context)
	await physics_ticks(_runner, 3)
	assert_bool(conversation.where().contains("home_wake")).is_false()
	conversation.stop()
	await physics_ticks(_runner, 3)
	assert_bool(conversation.is_active()).is_true()
	assert_str(conversation.where()).contains("home_wake")
