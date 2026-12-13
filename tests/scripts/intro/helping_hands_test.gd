extends GameTestSuite
## The real offers only count after the hands-on work, in either order.

const Hands: GDScript = preload("res://scripts/intro/helping_hands.gd")
const PROPS: PackedScene = preload("res://scenes/prototype/intro/home_preparations.tscn")
const JOBS: PackedScene = preload("res://scenes/prototype/intro/helping_hands.tscn")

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
	_player.get_parent().add_child(PROPS.instantiate())
	_hands = JOBS.instantiate() as Hands
	_player.get_parent().add_child(_hands)
	_runner = scene_runner(_player.get_parent())
	await physics_ticks(_runner, 3)


func after_test() -> void:
	Input.action_release(&"interact")
	Game.dialogue.restore(_saved)


func test_each_job_can_be_left_and_all_pairs_count_once() -> void:
	for first: int in range(1, 6):
		_offer(first)
		assert_int(_hands._job).is_equal(first)
		Game.dialogue.clear(&"home_hands")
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
	_act(Hands.Spot.WEST)
	_act(Hands.Spot.WEST)
	assert_bool(Game.dialogue.is_set(&"home_helped")).is_false()
	Game.dialogue.restore({&"home_notice": 1})
	assert_bool(_player.controls_enabled).is_true()
	assert_int(_hands._job).is_equal(Hands.Job.NONE)


func test_supper_ends_an_unfinished_delivery_without_credit() -> void:
	_offer(2)
	assert_bool(_hands._props.bundle.visible).is_true()
	Game.dialogue.set_flag(&"home_reported")
	assert_bool(_hands._props.bundle.visible).is_false()
	assert_bool(Game.dialogue.is_set(&"home_hands")).is_false()
	assert_bool(Game.dialogue.is_set(&"home_help_fern")).is_false()


func test_letting_go_early_and_leaving_the_porch_allow_retry() -> void:
	for job: int in [4, 5]:
		_offer(job)
		_act(Hands.Spot.BREAD if job == 4 else Hands.Spot.LATCH)
		_hands._physics_process(0.1)
		assert_bool(Game.dialogue.is_set(Hands.DONE[job])).is_false()
		assert_bool(_hands._holding == null).is_true()
	_offer(3)
	_act(Hands.Spot.TABLE)
	_player.position += Vector3.RIGHT * 5.0
	_hands._physics_process(0.1)
	assert_bool(_hands._spots[Hands.Spot.TABLE].enabled).is_true()
	assert_bool(Game.dialogue.is_set(&"home_help_may")).is_false()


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
	match job:
		Hands.Job.FLAGS:
			_act(Hands.Spot.EAST)
			_act(Hands.Spot.WEST)
		Hands.Job.GARLAND:
			_act(Hands.Spot.SHOP)
		Hands.Job.TABLE:
			_act(Hands.Spot.TABLE)
			_player.position += Hands.TABLE_RUN
			_hands._physics_process(0.1)
			_act(Hands.Spot.TILE)
		Hands.Job.FLOUR, Hands.Job.SHUTTERS:
			_act(Hands.Spot.BREAD if job == Hands.Job.FLOUR else Hands.Spot.LATCH)
			Input.action_press(&"interact")
			_hands._physics_process(3.5)
			Input.action_release(&"interact")
	assert_bool(Game.dialogue.is_set(Hands.DONE[job])).is_true()
	assert_bool(_player.controls_enabled).is_true()


func _act(index: int) -> void:
	var spot: Interactable3D = _hands._spots[index]
	_player.global_position = spot.global_position + Vector3.DOWN * 0.85
	spot.interact(_player)
