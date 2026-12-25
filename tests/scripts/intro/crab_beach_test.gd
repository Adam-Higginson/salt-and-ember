extends GameTestSuite
## The crab's beach on the home island (#906): you can walk there and back, creep round
## the crab, bait it or hook the packet, and being caught only costs a heart.

const Shopping = preload("res://scripts/intro/shopping.gd")
const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const DOWN: PackedVector3Array = [Vector3(-41.6, 3.8, 25.2), Vector3(-43.6, 3.1, 24.7),
		Vector3(-45.4, 2.3, 24.9), Vector3(-46.9, 1.5, 26.0)]
## Round behind the rocks on the south side, from the foot of the way down.
const BEHIND: PackedVector3Array = [Vector3(-46.6, 1.2, 28.0), Vector3(-46.6, 1.1, 30.0),
		Vector3(-47.0, 1.1, 31.2), Vector3(-47.9, 1.0, 32.5), Vector3(-49.2, 0.9, 33.0),
		Vector3(-50.6, 0.7, 32.6), Vector3(-52.3, 0.6, 32.3)]
## Up on the rocks south of the crate, in the hook's reach.
const ROCKS_ABOVE: Vector3 = Vector3(-44.95, 8.87, 33.8)

var _runner: GdUnitSceneRunner
var _world: HomeWaters
var _player: Player3D
var _beach: CrabBeach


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
	_beach = _world.get_node(^"CrabBeach") as CrabBeach


func after_test() -> void:
	await get_tree().process_frame
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_you_can_creep_round_the_crab_and_walk_out() -> void:
	assert_bool(_beach.crab.visible).is_false()
	place_player_3d(_runner, _beach.crab.global_position + Vector3(2.0, 0.3, 0.0))
	await physics_ticks(_runner, 5)
	var lock: LockOn = _player.get_node(^"LockOn") as LockOn
	lock.press()
	assert_object(lock.target).is_null()
	Game.dialogue.set_flag(LentTool.FROM)
	assert_bool(_beach.crab.visible).is_true()
	place_player_3d(_runner, DOWN[0] + Vector3.UP * 0.3)
	await physics_ticks(_runner, 20)
	await press(_runner, String(Sneaker.ACTION))
	assert_bool(_beach.sneaker.is_sneaking()).is_true()
	await _follow(DOWN)
	await _follow(BEHIND)
	assert_int(_beach.crab.mood).is_not_equal(HungryCrab.Mood.FIGHTING)
	assert_float(_player.global_position.distance_to(_beach.packet.global_position)).is_less(1.2)
	_beach._take()
	_world.walk.conversation.stop()
	assert_bool(Shopping.has_spice(Game.dialogue)).is_true()
	assert_bool(_beach.packet.visible).is_false()
	# Whoever loads this voyage finds it gone too.
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_bool(_beach.packet.visible).is_false()

	var back: PackedVector3Array = BEHIND.duplicate()
	back.reverse()
	await _follow(back)
	back = DOWN.duplicate()
	back.reverse()
	await _follow(back)


func test_a_nip_costs_a_heart_and_never_the_last() -> void:
	Game.dialogue.set_flag(LentTool.FROM)
	var hearts: Hearts = duellist_of(_player).hearts
	var full: int = hearts.halves
	await _be_caught()
	assert_int(hearts.halves).is_equal(full - CrabBeach.NIP)
	assert_float(_player.global_position.distance_to(_beach.way_in.global_position)).is_less(1.0)
	assert_bool(_player.controls_enabled or _world.walk.conversation.is_active()).is_true()
	assert_int(_beach.crab.mood).is_equal(HungryCrab.Mood.CALM)
	_world.walk.conversation.stop()

	hearts.hurt(hearts.halves - 1)
	await _be_caught()
	assert_int(hearts.halves).is_equal(1)
	assert_float(_player.global_position.distance_to(_beach.way_in.global_position)).is_less(1.0)


func test_bait_dropped_in_the_shallows_still_draws_the_crab() -> void:
	Game.dialogue.set_flag(LentTool.FROM)
	place_player_3d(_runner, DOWN[0] + Vector3.UP * 0.3)
	await physics_ticks(_runner, 20)
	# A crab is no bait for a crab.
	var thrower: Thrower = _world.find_children("*", "Thrower", true, false)[0] as Thrower
	_player.toolbar.add(ItemInstance.new(load("res://data/items/crab.tres") as Item))
	assert_bool(thrower.can_throw()).is_false()
	_player.toolbar.take_top()
	var herring: ItemInstance = ItemInstance.new(load("res://data/items/herring.tres") as Item)
	_player.toolbar.add(herring)
	assert_bool(thrower.can_throw()).is_true()
	_player.toolbar.take_top()
	var edge: Vector3 = _beach.crab.global_position + Vector3(-4.6, 0.0, 1.0)
	ThrownFood.throw(_world, Vector3(edge.x, 0.5, edge.z), Vector3.ZERO, herring)
	for i: int in 900:
		if _beach.crab.is_eating():
			break
		await physics_ticks(_runner, 1)
	assert_bool(_beach.crab.is_eating()).is_true()


func test_the_hook_can_fetch_the_packet_from_the_rocks() -> void:
	Game.dialogue.set_flag(LentTool.FROM)
	Game.dialogue.set_flag(Grapple.TOOL.owned_flag)
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == Grapple.TOOL:
			_player.toolbar.select(i)
	var hook: Grapple = _world.get_node(^"Grapple") as Grapple
	place_player_3d(_runner, ROCKS_ABOVE + Vector3.UP * 0.3)
	await physics_ticks(_runner, 30)
	_runner.simulate_action_press("interact")
	for i: int in 25:
		var way: Vector3 = _beach.packet.global_position \
				- _player.camera_rig.camera.global_position
		_player.camera_rig.yaw = CameraRig.yaw_along(way)
		_player.camera_rig.pitch = asin(way.normalized().y)
		await physics_ticks(_runner, 1)
	var aimed: HookCatch = hook.aim
	_runner.simulate_action_release("interact")
	assert_int(aimed.kind).is_equal(HookCatch.Kind.FETCH)
	hook.fire_at(aimed)
	for i: int in 400:
		if Shopping.has_spice(Game.dialogue):
			break
		await physics_ticks(_runner, 1)
	_world.walk.conversation.stop()
	assert_bool(Shopping.has_spice(Game.dialogue)).is_true()
	assert_bool(_player.toolbar.has_item(&"spice_packet")).is_false()


# Walks up to the crab's face, and waits until the way in again.
func _be_caught() -> void:
	var back: Array[bool] = []
	_beach.nipped.connect(func() -> void: back.append(true), CONNECT_ONE_SHOT)
	place_player_3d(_runner, _beach.crab.global_position - _beach.crab.global_basis.z * 1.6)
	for i: int in 900:
		if not back.is_empty():
			break
		await physics_ticks(_runner, 1)
	assert_bool(back.is_empty()).is_false()


func _follow(way: PackedVector3Array) -> void:
	for at: Vector3 in way:
		var there: bool = await walk_to_3d(_runner, _player, at, 600, 0.5)
		assert_bool(there).override_failure_message("Stopped at %s on the way to %s" % [
				_player.global_position, at]).is_true()
		if not there:
			return
