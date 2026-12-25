extends GameTestSuite
## Tom's crab pots on the real jetty (#1029): one swims off when you reach for it, the
## launchers pull it back, and nothing you do loses it or takes you into the sea.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const JETTY_END: Vector3 = Vector3(37.8, 1.5, 4.6)

var _runner: GdUnitSceneRunner
var _world: HomeWaters
var _player: Player3D
var _hook: Grapple
var _pot: RunawayPot


func before_test() -> void:
	Game.dialogue.reset()
	_world = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(_world)
	OpeningFlow.default_beats()[0].prepare.call(_world)
	_world.walk.view_talk = HomeWalk.VIEW_TALK
	_world.walk.hand_over_seconds = 0.1
	_world.walk.hold_seconds = 0.0
	_world.title.settle_seconds = 0.05
	_world.title.pullback_seconds = 0.1
	_world.title.lettering_fade = 0.05
	_runner = scene_runner(_world)
	hold_islanders_still(_world)
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(_runner, 45)
	_world.walk.conversation.stop()
	await physics_ticks(_runner, 45)
	_player = _world.walk.player
	_hook = _world.find_children("*", "Grapple", true, false)[0] as Grapple
	_pot = _world.find_child("Pot1", true, false) as RunawayPot


func after_test() -> void:
	await get_tree().process_frame
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_it_swims_off_and_comes_back_whatever_you_do() -> void:
	# Without the launchers there'd be no fetching it back, so it stays put.
	assert_bool(_pot.bolt()).is_false()
	await _lend()

	# Loaded while it's out there, it hangs from its arm again.
	await _let_it_run()
	assert_dict(_pot.to_dict()).is_empty()
	_pot.restore({})
	assert_bool(_pot.may_start()).is_true()

	await _let_it_run()
	assert_float(_player.global_position.distance_to(_pot.mouth())).is_less(HookAim.REACH)
	var tug: FishTug = await _hook_it()
	# Yanking at every wrong moment and never leaning: it's still on, and so are you.
	for i: int in 90:
		if not tug.is_ready():
			tug.yank()
		await physics_ticks(_runner, 1)
	assert_bool(tug.is_on()).is_true()
	assert_float(_player.global_position.y).is_greater(1.0)
	# Let go of, it waits to be hooked again.
	_hook.release(0.0)
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	assert_bool(_pot.can_be_hooked()).is_true()

	tug = await _hook_it()
	await _until(tug.is_ready)
	tug.yank()
	await _until(func() -> bool: return _pot.state == RunawayPot.State.TAKEN)
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	assert_bool(_player.toolbar.has_item(&"crab")).is_true()
	assert_bool(_player.controls_enabled).is_true()
	assert_float(_player.global_position.y).is_greater(1.0)
	assert_dict(_pot.to_dict()).is_equal({"taken": true})


func _lend() -> void:
	Game.dialogue.set_flag(LentTool.FROM)
	Game.dialogue.set_flag(Grapple.TOOL.owned_flag)
	place_player_3d(_runner, JETTY_END)
	await _until(func() -> bool: return _player.toolbar.has_tool(Grapple.TOOL.id))
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == Grapple.TOOL:
			_player.toolbar.select(i)
	await physics_ticks(_runner, 10)


func _let_it_run() -> void:
	assert_bool(_pot.bolt()).is_true()
	await _until(_pot.can_be_hooked)
	await physics_ticks(_runner, 90)


func _hook_it() -> FishTug:
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.FISH
	caught.fish = _pot
	caught.point = _pot.mouth()
	assert_bool(_hook.fire_at(caught)).is_true()
	await _until(func() -> bool: return _hook.state == Grapple.State.FISHING)
	return _hook._tug


func _until(ready: Callable) -> void:
	for i: int in 900:
		if ready.call():
			return
		await physics_ticks(_runner, 1)
	fail("It never happened")
