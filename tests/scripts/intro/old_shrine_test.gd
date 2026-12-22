extends GameTestSuite
## Gran's old stone by daylight (#818): it plays through, gives the controls
## back wherever it's stopped, and keeps the night's secret.

const Memory = preload("res://scripts/intro/old_shrine.gd")

var _runner: GdUnitSceneRunner
var _waters: HomeWaters


func before_test() -> void:
	Game.dialogue.reset()
	_waters = (load("res://scenes/prototype/intro/home_waters.tscn") as PackedScene) \
			.instantiate() as HomeWaters
	_waters.title.enabled = true
	_waters.title.settle_seconds = 0.1
	_waters.title.pullback_seconds = 0.4
	_waters.title.lettering_fade = 0.05
	var walk: HomeWalk = _waters.walk
	walk.hold_seconds = 0.5
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	auto_free(_waters)
	_runner = scene_runner(_waters)
	hold_islanders_still(_waters)
	await physics_ticks(_runner, 2)
	_waters.title.press()
	_waters.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func after_test() -> void:
	Input.action_release(&"interact")
	Game.dialogue.reset()


func test_it_plays_to_the_end_and_gives_the_controls_back() -> void:
	var memory: Memory = _start()
	var over: Array[bool] = [false]
	memory.finished.connect(func() -> void: over[0] = true)
	assert_bool(_waters.walk.player.controls_enabled).is_false()
	for i: int in 500:
		if over[0]:
			break
		_runner.simulate_action_press("interact")
		await physics_ticks(_runner, 4)
		_runner.simulate_action_release("interact")
		await physics_ticks(_runner, 8)
	assert_bool(over[0]).is_true()
	_check_put_back(memory)


func test_stopping_during_a_line_gives_the_controls_back() -> void:
	var memory: Memory = _start()
	for i: int in 300:
		if _waters.walk.conversation.is_active():
			break
		await physics_ticks(_runner, 2)
	assert_bool(_waters.walk.conversation.is_active()).is_true()
	_check_put_back(memory)


func test_the_stone_can_only_be_looked_at_once_clem_has_knocked() -> void:
	var look: Interactable3D = _waters.get_node(^"ShrineWood/LookAtStone/Reach") as Interactable3D
	assert_bool(look.enabled).is_false()
	Game.dialogue.set_flag(&"home_briar_cleared")
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_bool(look.enabled).is_true()
	Game.dialogue.set_flag(&"home_bedtime")
	assert_bool(look.enabled).is_false()


func _start() -> Memory:
	var stone: Node3D = _waters.get_node(^"ShrineWood/ShrineStone") as Node3D
	var memory: Memory = Memory.new()
	_waters.add_child(memory)
	memory.begin(_waters.walk, _waters.get_node(^"Islanders/Twin") as Crewmate, stone)
	return memory


func _check_put_back(memory: Memory) -> void:
	memory.stop()
	assert_bool(_waters.walk.conversation.is_active()).is_false()
	assert_bool(_waters.walk.player.controls_enabled).is_true()
	assert_bool(_waters.walk.hud.visible).is_true()
