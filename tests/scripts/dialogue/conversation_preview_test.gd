extends GameTestSuite
## A preview (#602) shows a talk without it counting: nothing in the game hears
## what it sets, nothing is given or paid, and nothing waiting on the talk's
## end is told it ended.

const TALK: String = "heron: One.\nset heron_told\n@give bread\nheron: Two."
const AGAIN: String = "? talked.test\nheron: You again.\n? else\nheron: Hello."

var _player: Player3D
var _conversation: Conversation
var _ended: Array[StringName] = []
var _cues: Array[StringName] = []


func before_test() -> void:
	Game.dialogue.reset()
	_ended = []
	_cues = []


func after_test() -> void:
	Game.dialogue.reset()


func test_a_preview_leaves_the_story_as_it_was() -> void:
	await _build()
	var state: DialogueState = Game.dialogue.copy()

	assert_bool(_show(TALK, state)).is_true()
	_advance()
	_advance()

	assert_bool(_conversation.is_active()).is_false()
	assert_dict(Game.dialogue.to_dict()).is_empty()
	assert_array(_ended).is_empty()
	assert_array(_cues).is_empty()
	assert_array(_conversation.skipped_cues).contains_exactly(["give bread"])
	assert_bool(_conversation.preview_sets().has("heron_told")).is_true()


func test_a_preview_does_not_take_over_a_real_talk() -> void:
	await _build()
	_conversation.begin_tree(DialogueScript.parse(TALK, &"test"), _player)

	assert_bool(_show(TALK, Game.dialogue.copy())).is_false()
	assert_bool(_conversation.is_preview()).is_false()


func test_a_finished_talk_replays_as_it_began_and_counts_no_more() -> void:
	await _build()
	_conversation.begin_tree(DialogueScript.parse(AGAIN, &"test"), _player)
	_advance()
	var counted: Dictionary = Game.dialogue.to_dict()

	assert_bool(_conversation.replay()).is_true()

	# Met for the first time again, though the game remembers the first.
	assert_str(_conversation.shown_text()).is_equal("Hello.")
	_advance()
	assert_dict(Game.dialogue.to_dict()).is_equal(counted)
	assert_array(_ended).has_size(1)


func test_a_talk_started_over_part_way_counts_once() -> void:
	await _build()
	_conversation.begin_tree(DialogueScript.parse("heron: One.\nheron: Two.", &"test"), _player)

	assert_bool(_conversation.replay()).is_true()
	assert_bool(_conversation.is_preview()).is_false()
	_advance()
	_advance()

	assert_array(_ended).has_size(1)
	assert_int(Game.dialogue.value(&"talked.test")).is_equal(1)


func test_a_previewed_talk_leaves_the_film_to_jump_about_in() -> void:
	await _build()
	play_cutscene(_conversation, _player, "heron: Film.")
	_advance()

	_show(TALK, Game.dialogue.copy())
	_advance()
	_advance()

	assert_object(_conversation.last_film()).is_not_null()


func test_a_scene_opens_with_a_film_only_when_nothing_else_was_asked() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.home_entry = BeatPreset.HomeEntry.NEW_GAME
	assert_bool(BeatStarter.opens_with_film(preset)).is_true()

	var request: LaunchRequest = LaunchRequest.make(&"any")
	request.run = "something"
	assert_bool(BeatStarter.opens_with_film(preset, request)).is_false()

	preset.home_entry = BeatPreset.HomeEntry.NONE
	preset.kind = BeatPreset.Kind.CUTSCENE
	assert_bool(BeatStarter.opens_with_film(preset)).is_false()


func test_a_copy_of_the_story_is_heard_by_nobody_else() -> void:
	Game.dialogue.set_flag(&"heron_told")
	var copy: DialogueState = Game.dialogue.copy()

	copy.clear(&"heron_told")

	assert_bool(Game.dialogue.is_set(&"heron_told")).is_true()
	assert_bool(copy.is_set(&"heron_told")).is_false()


func _build() -> void:
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	_conversation.ended.connect(func(id: StringName) -> void: _ended.append(id))
	_conversation.cue.connect(func(cue_name: StringName, _args: PackedStringArray) -> void:
		_cues.append(cue_name))
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)


func _show(text: String, state: DialogueState) -> bool:
	var tree: DialogueTree = DialogueScript.parse(text, &"test")
	return _conversation.preview(tree, _player, null, DialogueTree.START, state)


# On to the next line. (With no box, there's nothing still typing.)
func _advance() -> void:
	_conversation.press()
