extends GameTestSuite
## What the live link is told about a talk (#602).


class ReplayingHub extends DebugHub:
	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func replay_cutscene() -> bool:
		return Conversation.find(self).replay()


var _player: Player3D
var _conversation: Conversation
var _replies: Array[Dictionary] = []


func before_test() -> void:
	Game.dialogue.reset()
	_replies = []


func after_test() -> void:
	Game.dialogue.reset()


func test_replaying_a_finished_talk_reports_nothing_as_changed() -> void:
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)
	Game.dialogue.set_flag(&"home_first_watch")
	_conversation.begin_tree(DialogueScript.parse("heron: Hello.", &"test"), _player)
	_conversation.press()
	var link: WorkspaceLink = auto_free(WorkspaceLink.new())
	link.send = func(message: String, data: Array) -> void:
		if message == LinkMessages.TALK:
			_replies.append(data[0])
	var hub: ReplayingHub = auto_free(ReplayingHub.new())
	_player.get_parent().add_child(hub)
	var talk: TalkPreview = auto_free(TalkPreview.new())
	talk.link = link
	talk.hub = hub
	_player.get_parent().add_child(talk)

	talk.replay()
	await physics_ticks(runner, 2)

	assert_int(_replies.size()).is_equal(1)
	assert_str(_replies[0]["text"]).is_equal("Hello.")
	assert_bool(_replies[0].has("changed_for_real")).is_false()
