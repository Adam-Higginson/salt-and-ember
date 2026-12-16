extends GameTestSuite
## Tests for the face cues (#415): [code]@mood[/code], [code]@gaze[/code] and
## [code]@blink[/code] reach the face of whoever they name, whatever kind it
## is, the checker catches a mistake in them, and nobody is hurt by a face
## that isn't there.

const HERON: PackedScene = preload("res://scenes/prototype/people/heron.tscn")

var _player: Player3D
var _heron: Crewmate
var _conversation: Conversation
var _actors: ActorCues
var _face: StubFace


## A face that writes down what it was asked.
class StubFace extends FacePerformer:
	var moods: Array[String] = []
	var gazes: Array[String] = []
	var blinks: int = 0
	var released: int = 0
	var lacks: Array[StringName] = [&"angry"]

	func set_mood(called: StringName, intensity: float = 1.0, seconds: float = -1.0) \
			-> FaceMoods.Support:
		moods.append("%s %.2f %.2f" % [called, intensity, seconds])
		return FaceMoods.Support.NONE if lacks.has(called) else FaceMoods.Support.EXACT

	func gaze_at(target: Node3D, seconds: float = -1.0) -> void:
		gazes.append("%s %.2f" % [target.name, seconds])

	func gaze_ahead(seconds: float = -1.0) -> void:
		gazes.append("ahead %.2f" % seconds)

	func blink() -> void:
		blinks += 1

	func release() -> void:
		released += 1


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_mood_reaches_the_face_with_its_strength_and_seconds() -> void:
	await _build()

	play_cutscene(_conversation, _player, "@mood player smile 0.5 0.3\nheron: Hm.")

	assert_array(_face.moods).contains_exactly(["smile 0.50 0.30"])


func test_mood_without_numbers_is_full_strength_and_the_faces_own_pace() -> void:
	await _build()

	play_cutscene(_conversation, _player, "@mood player worried\nheron: Hm.")

	assert_array(_face.moods).contains_exactly(["worried 1.00 -1.00"])


func test_gaze_follows_a_person_a_mark_or_looks_ahead() -> void:
	await _build()

	play_cutscene(_conversation, _player,
			"@gaze player heron 0.2\n@gaze player doorway\n@gaze player ahead 0.4\nheron: Hm.")

	var heron_name: String = String(_heron.name)
	assert_array(_face.gazes).contains_exactly(
			["%s 0.20" % heron_name, "Doorway -1.00", "ahead 0.40"])


func test_blink_blinks() -> void:
	await _build()

	play_cutscene(_conversation, _player, "@blink player\nheron: Hm.")

	assert_int(_face.blinks).is_equal(1)


func test_a_face_that_lacks_the_mood_is_a_warning_and_the_script_goes_on() -> void:
	await _build()

	play_cutscene(_conversation, _player, "@mood player angry\nheron: Still here.")

	assert_array(_face.moods).has_size(1)
	assert_bool(_conversation.is_active()).is_true()


func test_someone_with_no_face_is_a_warning_and_the_script_goes_on() -> void:
	await _build()

	play_cutscene(_conversation, _player, "@mood heron smile\n@blink heron\nheron: Still here.")

	assert_bool(_conversation.is_active()).is_true()
	assert_array(_face.moods).is_empty()


func test_a_face_cue_does_not_take_a_crewmate_out_of_their_routine() -> void:
	await _build()
	var face: StubFace = StubFace.new()
	_heron.add_child(face)

	play_cutscene(_conversation, _player, "@mood heron smile\nheron: Hm.")

	assert_array(face.moods).has_size(1)
	assert_bool(_heron.directed).is_false()


func test_the_players_face_is_handed_back_when_the_cutscene_ends() -> void:
	await _build()
	play_cutscene(_conversation, _player, "@mood player sad\nheron: Hm.")
	assert_int(_face.released).is_equal(0)

	_conversation.press()

	assert_int(_face.released).is_equal(1)


func test_skipping_makes_the_face_change_at_once() -> void:
	await _build()
	play_cutscene(_conversation, _player,
			"heron: Before.
@mood player smile 1 5
heron: After.")

	_conversation.skip()

	assert_array(_face.moods).contains_exactly(["smile 1.00 0.00"])


func test_the_cues_are_written_properly_or_say_how_they_are() -> void:
	var fine: Array[String] = ["mood twin smile", "mood twin sad 0.5", "mood twin worried 1 0.3",
			"mood twin auto", "mood twin neutral 0 0", "gaze twin player", "gaze twin ahead 0.2",
			"blink twin"]
	for written: String in fine:
		assert_str(_error(written)).override_failure_message("@%s" % written).is_empty()
	var wrong: Array[String] = ["mood", "mood twin", "mood twin hapy", "mood twin smile 1.5",
			"mood twin smile 0.5 -1", "mood twin smile 0.5 1 2", "gaze twin", "gaze twin a b c",
			"gaze twin player soon", "blink", "blink twin twice"]
	for written: String in wrong:
		assert_str(_error(written)).override_failure_message("@%s" % written).is_not_empty()


func _error(written: String) -> String:
	var words: PackedStringArray = written.split(" ")
	var cue: StringName = StringName(words[0])
	return CueList.error_in(cue, words.slice(1))


func _build() -> void:
	_player = new_player_3d_on_floor()
	var world: Node = _player.get_parent()
	_heron = HERON.instantiate() as Crewmate
	_heron.position = Vector3(0, 0, -3)
	world.add_child(_heron)
	new_marker(world, ActorCues.GROUP, "Doorway", Transform3D(Basis.IDENTITY, Vector3(4, 0, 0)))
	_face = StubFace.new()
	_player.add_child(_face)
	_conversation = new_conversation(_player)
	_actors = ActorCues.new()
	_actors.player = _player
	world.add_child(_actors)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 3)


func test_watch_turns_the_whole_head_towards_a_mark() -> void:
	await _build()
	var model: CharacterModel = _add_model()

	play_cutscene(_conversation, _player, "@watch player doorway 0.6\nheron: Hm.")

	assert_object(model.watch).is_same(_marked("Doorway"))
	# The turn eases, so let it finish before asking where the head got to.
	model._process(ActorCues.LOOK_SETTLE + 0.1)
	assert_float(model.head_turn).is_equal_approx(0.6, 0.001)


func test_watch_turns_most_of_the_way_when_the_script_gives_no_number() -> void:
	await _build()
	var model: CharacterModel = _add_model()

	play_cutscene(_conversation, _player, "@watch player doorway\nheron: Hm.")

	model._process(ActorCues.LOOK_SETTLE + 0.1)
	assert_float(model.head_turn).is_equal_approx(ActorCues.LOOK_FAR, 0.001)


func test_a_head_turned_while_skipping_is_there_at_once() -> void:
	await _build()
	var model: CharacterModel = _add_model()
	play_cutscene(_conversation, _player,
			"heron: Hm.\n-> two\n~ two\n@watch player doorway 0.6\n-> three\n~ three\nheron: There.")
	_conversation.press()

	assert_bool(_conversation.rewind_to(&"three")).is_true()

	# No time has passed for a turn to ease in.
	assert_float(model.head_turn).is_equal_approx(0.6, 0.001)


func test_a_head_a_cutscene_turned_is_handed_back_at_the_end() -> void:
	await _build()
	var model: CharacterModel = _add_model()

	play_cutscene(_conversation, _player, "@watch player doorway\nheron: Hm.")
	_conversation.press()

	assert_object(model.watch).is_null()
	assert_float(model.head_turn).is_equal_approx(0.0, 0.001)


func test_watching_nothing_warns_and_leaves_the_head_alone() -> void:
	await _build()
	var model: CharacterModel = _add_model()

	play_cutscene(_conversation, _player, "@watch player nowhere\nheron: Hm.")

	assert_float(model.head_turn).is_equal_approx(0.0, 0.001)


func test_watch_settles_the_head_over_the_seconds_the_script_gives() -> void:
	await _build()
	var model: CharacterModel = _add_model()

	play_cutscene(_conversation, _player, "@watch player doorway 0.8 0.5\nheron: Hm.")

	# Given a time it eases, so it has not arrived the moment the cue runs.
	assert_float(model.head_turn).is_less(0.8)
	model._process(0.6)
	assert_float(model.head_turn).is_equal_approx(0.8, 0.001)


# A model under the player, so the head-turning cue has something to reach.
func _add_model() -> CharacterModel:
	var model: CharacterModel = CharacterModel.new()
	model.name = "Character"
	_player.add_child(model)
	return model


# The mark of that name, as the cues find it.
func _marked(called: String) -> Node3D:
	for node: Node in get_tree().get_nodes_in_group(ActorCues.GROUP):
		if node.name == called:
			return node as Node3D
	return null
