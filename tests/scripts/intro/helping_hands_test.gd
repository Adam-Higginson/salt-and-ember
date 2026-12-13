extends GameTestSuite
## The real offers only count after the hands-on work, in either order.

const Hands: GDScript = preload("res://scripts/intro/helping_hands.gd")
const BOARD: PackedScene = preload("res://scenes/prototype/intro/helping_hands.tscn")

var _hands: Hands
var _player: Player3D
var _runner: GdUnitSceneRunner
var _saved: Dictionary


func before_test() -> void:
	_saved = Game.dialogue.to_dict()
	Game.dialogue.reset()
	Game.dialogue.set_flag(&"home_first_watch")
	Game.dialogue.set_flag(&"home_notice")
	_player = new_player_3d_on_floor()
	_hands = BOARD.instantiate() as Hands
	_player.get_parent().add_child(_hands)
	_runner = scene_runner(_player.get_parent())
	await physics_ticks(_runner, 3)


func after_test() -> void:
	Input.action_release(&"interact")
	Game.dialogue.restore(_saved)


func test_each_job_can_be_left_and_all_pairs_count_once() -> void:
	for first: int in range(1, 6):
		_offer(first)
		_hands._process(0.01)
		assert_bool(_hands.visible).is_true()
		_tap(&"move_left")
		_tap(&"ui_cancel")
		assert_bool(_player.controls_enabled).is_true()
		assert_bool(Game.dialogue.is_set(&"home_helped")).is_false()
		for second: int in range(1, 6):
			if first == second:
				continue
			_complete(first)
			_offer(first)
			assert_int(Game.dialogue.value(&"home_hands")).is_equal(0)
			assert_bool(Game.dialogue.is_set(&"home_helped")).is_true()
			assert_bool(Game.dialogue.is_set(&"home_welcome")).is_false()
			_complete(second)
			assert_bool(Game.dialogue.is_set(&"home_welcome")).is_true()
			Game.dialogue.restore({&"home_notice": 1, &"home_first_watch": 1})


func test_restoring_during_a_task_releases_control_without_credit() -> void:
	_offer(1)
	_hands._process(0.01)
	_tap(&"move_left")
	_tap(&"move_left")
	_hands._process(1.0)
	assert_bool(Game.dialogue.is_set(&"home_helped")).is_false()
	Game.dialogue.restore({&"home_notice": 1})
	assert_bool(_player.controls_enabled).is_true()
	assert_bool(_hands.visible).is_false()


func _offer(job: int) -> void:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(Hands.PEOPLE[job]), Game.dialogue)).is_true()
	for step: int in 16:
		if not talk.is_active():
			return
		if talk.is_choosing():
			talk.choose(0)
		else:
			talk.advance()
	assert_bool(talk.is_active()).is_false()


func _complete(job: int) -> void:
	_offer(job)
	assert_int(Game.dialogue.value(&"home_hands")).is_equal(job)
	_hands._process(0.01)
	assert_bool(_player.controls_enabled).is_false()
	var moves: Array[String] = ["", "20", "131313", "12223", "0323003230", "4"]
	for digit: String in moves[job]:
		_tap(Hands.KEYS[digit.to_int()])
	if job == Hands.Job.SHUTTERS:
		Input.action_press(&"interact")
		_hands._process(1.0)
		Input.action_release(&"interact")
	_hands._process(1.0)
	assert_bool(Game.dialogue.is_set(Hands.DONE[job])).is_true()
	assert_bool(_player.controls_enabled).is_true()


func _tap(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_hands._input(event)
