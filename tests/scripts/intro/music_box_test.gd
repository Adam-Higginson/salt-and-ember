extends GameTestSuite
## Play both untimed performances and the optional pocket flute with a real player.

const INSTRUMENT: PackedScene = preload("res://scenes/prototype/intro/music_box.tscn")

var _box: MusicBox
var _player: Player3D
var _talk: Conversation
var _runner: GdUnitSceneRunner


func before_test() -> void:
	Game.dialogue.reset()
	_player = new_player_3d_on_floor()
	_talk = Conversation.new()
	_player.get_parent().add_child(_talk)
	_box = INSTRUMENT.instantiate() as MusicBox
	_player.get_parent().add_child(_box)
	_runner = scene_runner(_player.get_parent())
	await physics_ticks(_runner, 3)


func after_test() -> void:
	Game.dialogue.reset()


func test_box_waits_for_the_net_and_the_end_of_the_conversation() -> void:
	Game.dialogue.set_flag(MusicBox.OPEN)
	await physics_ticks(_runner, 3)
	assert_bool(_box.is_playing()).is_false()
	assert_bool(_talk.begin(&"home_stew_hand", _player)).is_true()
	Game.dialogue.set_flag(MusicBox.CLEAR)
	await physics_ticks(_runner, 3)
	assert_bool(_box.is_playing()).is_false()
	_talk.stop()
	await physics_ticks(_runner, 3)
	assert_bool(_box.is_playing()).is_true()
	assert_bool(_player.controls_enabled).is_false()
	_box.perform_note(0)
	_box.perform_note(2)
	_box.perform_note(1)
	_box.perform_note(2)
	assert_bool(Game.dialogue.is_set(MusicBox.AWAKE)).is_false()
	_box.perform_note(0)
	_press(&"interact")
	await physics_ticks(_runner, 180)
	assert_bool(_box.is_playing()).is_true()
	_box.perform_note(1)
	_box.perform_note(2)
	assert_bool(Game.dialogue.is_set(MusicBox.AWAKE)).is_true()
	assert_bool(Game.dialogue.is_set(MusicBox.RUNG)).is_false()
	assert_bool(_player.controls_enabled).is_true()
	assert_bool(_box.is_playing()).is_false()


func test_back_can_be_followed_by_another_try_on_both_instruments() -> void:
	Game.dialogue.set_flag(MusicBox.CLEAR)
	for request: StringName in [MusicBox.OPEN, MusicBox.RING]:
		Game.dialogue.set_flag(request)
		await physics_ticks(_runner, 3)
		_press(&"move_left")
		_press(&"ui_cancel")
		assert_bool(Game.dialogue.is_set(request)).is_false()
		assert_bool(_player.controls_enabled).is_true()
		Game.dialogue.set_flag(request)
		await physics_ticks(_runner, 3)
		_press(&"move_up")
		_press(&"move_right")
		assert_bool(_box.is_playing()).is_true()
		_press(&"move_left")
		_press(&"move_up")
		_press(&"move_right")
		assert_bool(_box.is_playing()).is_false()
		assert_bool(_player.controls_enabled).is_true()
		assert_bool(Game.dialogue.is_set(MusicBox.AWAKE)).is_true()
	assert_bool(Game.dialogue.is_set(MusicBox.RUNG)).is_true()


func test_flute_requires_learning_the_song_and_never_advances_the_story() -> void:
	assert_bool(_box.open_free_play()).is_false()
	Game.dialogue.set_flag(MusicBox.AWAKE)
	_player.controls_enabled = false
	assert_bool(_box.open_free_play()).is_false()
	_player.controls_enabled = true
	assert_bool(_box.open_free_play()).is_true()
	assert_bool(_box.open_free_play()).is_false()
	var before: Dictionary = Game.dialogue.to_dict().duplicate()
	for action: StringName in MusicBox.NOTES:
		_press(action)
	assert_bool(_box.is_playing()).is_true()
	assert_bool(_player.controls_enabled).is_false()
	for key: String in ["A", "C", "B", "G", "E"]:
		var tine: AudioStreamPlayer = _box.get_node(key) as AudioStreamPlayer
		assert_object(tine.stream).is_not_null()
	_press(&"ui_cancel")
	assert_bool(_player.controls_enabled).is_true()
	assert_dict(Game.dialogue.to_dict()).is_equal(before)


func test_restoring_a_completed_song_releases_the_player() -> void:
	Game.dialogue.set_flag(MusicBox.OPEN)
	Game.dialogue.set_flag(MusicBox.CLEAR)
	await physics_ticks(_runner, 3)
	assert_bool(_box.is_playing()).is_true()
	Game.dialogue.restore({MusicBox.AWAKE: 1, MusicBox.RING: 1, MusicBox.RUNG: 1})
	await physics_ticks(_runner, 3)
	assert_bool(_box.is_playing()).is_false()
	assert_bool(_player.controls_enabled).is_true()


func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_box._input(event)
