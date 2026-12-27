extends GameTestSuite
## Tom's crab pots on the real jetty (#1029): one swims off when you reach for it, the
## launchers pull it back, and nothing you do loses it or takes you into the sea.

const Shopping = preload("res://scripts/intro/shopping.gd")
const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const JETTY_END: Vector3 = Vector3(37.8, 1.5, 4.6)

var _runner: GdUnitSceneRunner
var _world: HomeWaters
var _player: Player3D
var _hook: Grapple
var _pot: RunawayPot


func before_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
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
	Game.pockets.reset()
	Game.dialogue.reset()


func test_both_pots_come_in_whatever_you_do_and_tom_pays_once() -> void:
	# Without the launchers there'd be no fetching it back, so it stays put.
	assert_bool(_pot.bolt()).is_false()
	await _lend()
	# One at a time, the easy one first.
	assert_bool((_world.find_child("Pot2", true, false) as RunawayPot).bolt()).is_false()

	# Loaded while it's out there, it hangs from its arm again.
	await _let_it_run()
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_int(_pot.state).is_equal(RunawayPot.State.HUNG)
	assert_bool(_pot.may_start()).is_true()

	await _let_it_run()
	assert_float(_player.global_position.distance_to(_pot.mouth())).is_less(HookAim.REACH)
	var before: float = _pot.mouth().y
	var tug: FishTug = await _hook_it()
	# Pulled under, and later let go of, it goes there: it isn't suddenly there.
	assert_float(absf(_pot.mouth().y - before)).is_less(0.2)
	# Yanking at every wrong moment and never leaning: it's still on, and so are you.
	for i: int in 90:
		if not tug.is_ready():
			tug.yank()
		await physics_ticks(_runner, 1)
	assert_bool(tug.is_on()).is_true()
	assert_float(_player.global_position.y).is_greater(1.0)
	# Let go of, it waits to be hooked again.
	before = _pot.mouth().y
	_hook.release(0.0)
	await physics_ticks(_runner, 1)
	assert_float(absf(_pot.mouth().y - before)).is_less(0.2)
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	assert_bool(_pot.can_be_hooked()).is_true()

	tug = await _hook_it()
	await _until(tug.is_ready)
	tug.yank()
	await _until(func() -> bool: return _pot.state == RunawayPot.State.TAKEN)
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	assert_bool(_player.controls_enabled).is_true()
	assert_float(_player.global_position.y).is_greater(1.0)
	# Stood on the boards, it hasn't a rope going up to nothing (#1059).
	var line: Node3D = _pot.get_node(^"Cage").find_child("Line", true, false) as Node3D
	assert_bool(line.visible).is_false()
	assert_bool(_pot.get_node(^"Cage/Swing").is_physics_processing()).is_false()
	# It's in for good, and nothing went in your hands to be lost.
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_int(_pot.state).is_equal(RunawayPot.State.TAKEN)
	assert_bool(_player.toolbar.is_empty()).is_true()
	assert_int(Game.dialogue.value(&"job_crabs")).is_not_equal(SideJob.State.DONE)
	await _fetch_the_big_one()
	await _be_paid()


# From the rock: there's no hooking it from the jetty.
func _fetch_the_big_one() -> void:
	var big: RunawayPot = _world.find_child("Pot2", true, false) as RunawayPot
	_pot = big
	assert_bool(big.bolt()).is_true()
	await _until(func() -> bool: return big.state == RunawayPot.State.WEDGED)
	# Not from the jetty, even with the longer chain: you have to cross.
	assert_bool(big.can_be_hooked()).is_false()
	assert_str(big.hud_hint()).is_not_empty()
	await _cross("RockRing")
	# It's in reach from where you can stand, and it's what you'd grab.
	place_player_3d(_runner, Vector3(50.7, 1.3, 0.6))
	_player.face_towards(big.mouth())
	await physics_ticks(_runner, 20)
	assert_float(_player.global_position.y).is_greater(0.8)
	var detector: InteractionDetector3D = _player.get_node(
			^"InteractionDetector") as InteractionDetector3D
	assert_bool(detector.try_interact()).is_true()
	await _until(big.can_be_hooked)
	await physics_ticks(_runner, 90)
	# Missing over and over makes it easier.
	var before: float = big.aim_help()
	big.missed()
	assert_float(big.aim_help()).is_greater(before)
	var tug: FishTug = await _hook_it()
	for i: int in 2:
		await _until(tug.is_ready)
		tug.yank()
		await physics_ticks(_runner, 40)
	await _until(func() -> bool: return big.state == RunawayPot.State.TAKEN)
	await _until(func() -> bool: return _hook.state == Grapple.State.READY)
	assert_int(Game.dialogue.value(&"job_crabs")).is_equal(SideJob.State.DONE)
	await _cross("JettyRing")
	assert_float(_player.global_position.distance_to(JETTY_END)).is_less(3.0)


# Tom pays as soon as you speak to him, and only once.
func _be_paid() -> void:
	var coins: int = Game.pockets.coins
	for time: int in 2:
		assert_bool(_world.walk.conversation.begin(&"fisherman", _player)).is_true()
		await _hear_out()
		assert_int(Game.pockets.coins).is_equal(coins + 3)
	assert_bool(Shopping.has_herring(Game.dialogue)).is_true()
	assert_bool(_player.toolbar.has_tool(NetFishing.TOOL.id)).is_true()


# Aims at the ring as a player would, and is set down where it leads.
func _cross(ring: String) -> void:
	var grip: Grip = _world.find_child(ring, true, false) as Grip
	_runner.simulate_action_press("interact")
	for i: int in 25:
		var way: Vector3 = grip.ring() - _player.camera_rig.camera.global_position
		_player.camera_rig.yaw = CameraRig.yaw_along(way)
		_player.camera_rig.pitch = asin(way.normalized().y)
		await physics_ticks(_runner, 1)
	var aimed: HookCatch = _hook.aim
	_runner.simulate_action_release("interact")
	assert_int(aimed.kind).override_failure_message("%s can't be hooked" % ring).is_equal(
			HookCatch.Kind.LAND)
	_hook.fire_at(aimed)
	await _until(func() -> bool: return _hook.is_busy())
	await _until(func() -> bool: return not _hook.is_busy() and _player.is_on_floor())
	assert_bool(_player.controls_enabled).is_true()
	assert_float(_player.global_position.distance_to(aimed.goal)).is_less(0.35)
	await physics_ticks(_runner, 20)
	assert_float(_player.global_position.y).is_greater(0.8)


func _hear_out() -> void:
	var talk: Conversation = _world.walk.conversation
	for i: int in 600:
		if not talk.is_active():
			return
		if talk.choices_waiting() > 0:
			# The last one says goodnight.
			talk.move_choice(talk.choices_waiting() - 1 - talk.selected_choice())
		talk.press()
		await physics_ticks(_runner, 2)
	fail("He never finished")


func _lend() -> void:
	Game.dialogue.set_flag(LentTool.FROM)
	# With no room for them, the pot stays put and says why.
	fill_toolbar(_player.toolbar)
	Game.dialogue.set_flag(Grapple.TOOL.owned_flag)
	place_player_3d(_runner, JETTY_END)
	await physics_ticks(_runner, 4)
	assert_bool(_pot.bolt()).is_false()
	assert_str(_pot.prompt()).is_not_empty()
	for i: int in Toolbar.SLOT_COUNT:
		_player.toolbar.select(i)
		if _player.toolbar.selected_tool() == null:
			_player.toolbar.take_top()
	await _until(func() -> bool: return _player.toolbar.has_tool(Grapple.TOOL.id))
	await physics_ticks(_runner, 10)


func _let_it_run() -> void:
	assert_bool(_pot.bolt()).is_true()
	assert_bool(_hook.is_in_hand()).is_true()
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
