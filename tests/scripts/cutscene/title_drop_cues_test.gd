extends GameTestSuite
## Tests for the title drop in a cutscene (#231): @title_drop shows the
## game's name once and holds the script until it has gone, never shows in a
## skipped cutscene, and never outlasts the cutscene.

const TITLE_DROP: PackedScene = preload("res://ui/title_drop.tscn")

var _player: Player3D
var _conversation: Conversation
var _title: TitleDrop
var _cues: TitleDropCues
var _lines: int


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_it_holds_the_script_until_the_title_has_gone() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@title_drop\nheron: Well.")
	await physics_ticks(runner, 10)
	assert_bool(_title.is_showing).is_true()
	assert_int(_lines).is_equal(0)

	await physics_ticks(runner, 40)
	assert_bool(_title.is_showing).is_false()
	assert_int(_lines).is_equal(1)


func test_it_drops_only_once() -> void:
	_build()
	var drops: Array[int] = [0]
	_title.dropped.connect(func() -> void: drops[0] += 1)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@title_drop\n@title_drop\nheron: Again?")
	await physics_ticks(runner, 50)
	# The second asks for nothing: the line comes straight after the first.
	assert_int(_lines).is_equal(1)
	assert_int(drops[0]).is_equal(1)


func test_a_skipped_cutscene_never_shows_it() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@wait 1.0\n@title_drop\n@wait 1.0")
	_conversation.skip()
	await physics_ticks(runner, 5)
	assert_bool(_conversation.is_active()).is_false()
	assert_bool(_title.has_dropped).is_false()
	assert_bool(_title.visible).is_false()


func test_skipping_while_its_up_takes_it_away() -> void:
	_build()
	_cues.hold_seconds = 5.0
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 3)

	play_cutscene(_conversation, _player, "@title_drop\n@wait 1.0")
	await physics_ticks(runner, 5)
	assert_bool(_title.is_showing).is_true()
	_conversation.skip()
	await physics_ticks(runner, 5)
	assert_bool(_title.is_showing).is_false()
	assert_bool(_conversation.is_active()).is_false()


func _build() -> void:
	_lines = 0
	_player = new_player_3d_on_floor()
	var world: Node = _player.get_parent()
	_conversation = new_conversation(_player)
	_conversation.line_said.connect(func(_speaker: Person) -> void: _lines += 1)
	_title = TITLE_DROP.instantiate() as TitleDrop
	world.add_child(_title)
	_cues = TitleDropCues.new()
	_cues.title = _title
	_cues.hold_seconds = 0.3
	_cues.fade_seconds = 0.2
	world.add_child(_cues)
	world.add_child(WaitCues.new())
