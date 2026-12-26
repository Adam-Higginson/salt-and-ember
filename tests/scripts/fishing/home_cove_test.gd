extends GameTestSuite
## The fishing cove on the home island (#905): you can walk there and back, the net is
## lent for the free hour, and the first herring in it is Nell's.

const Shopping = preload("res://scripts/intro/shopping.gd")
const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## From the promenade along Tom's boards and the shore to the sand.
const SHORE: PackedVector3Array = [Vector3(12.0, 1.6, 12.1), Vector3(8.0, 1.6, 10.4),
		Vector3(4.6, 1.6, 10.2), Vector3(1.0, 2.8, 11.0), Vector3(-5.0, 3.3, 10.4),
		Vector3(-8.6, 2.4, 8.8), Vector3(-9.6, 1.8, 7.6), Vector3(-11.8, 0.6, 7.2),
		Vector3(-15.0, 0.6, 7.4)]
## On up the west bank from there.
const WEST: PackedVector3Array = [Vector3(-18.4, 0.9, 9.1), Vector3(-20.2, 1.8, 10.0),
		Vector3(-21.8, 2.8, 10.8), Vector3(-24.4, 4.4, 12.8)]

var _runner: GdUnitSceneRunner
var _world: HomeWaters
var _player: Player3D
var _rack: LentTool
var _net: NetFishing
var _shoal: Shoal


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
	_rack = _world.get_node(^"CoveShore/NetRack") as LentTool
	_net = _world.get_node(^"NetFishing") as NetFishing
	_shoal = _world.get_node(^"FishingCove/Shoal") as Shoal


func after_test() -> void:
	await get_tree().process_frame
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_you_can_walk_there_and_out_again_either_way() -> void:
	place_player_3d(_runner, Vector3(16.0, 2.2, 12.6))
	await physics_ticks(_runner, 20)
	await _follow(SHORE)
	var back: PackedVector3Array = SHORE.duplicate()
	back.reverse()
	await _follow(back)

	place_player_3d(_runner, SHORE[SHORE.size() - 1] + Vector3.UP * 0.5)
	await physics_ticks(_runner, 20)
	await _follow(WEST)


func test_the_net_is_lent_and_its_first_herring_is_nells() -> void:
	# Tom has it by him for the hour, so there's no helping yourself.
	Game.dialogue.set_flag(LentTool.FROM)
	assert_bool(_rack.take()).is_false()
	assert_str(_rack.prompt()).is_empty()
	Game.dialogue.set_flag(NetFishing.TOOL.owned_flag)
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == NetFishing.TOOL:
			_player.toolbar.select(i)
	assert_bool(_player.toolbar.has_tool(NetFishing.TOOL.id)).is_true()
	# Whoever loads this voyage still has it.
	var bar: Toolbar = Toolbar.new()
	bar.restore(_player.toolbar.to_dict())
	assert_bool(bar.has_tool(NetFishing.TOOL.id)).is_true()

	var first: int = await _scoop()
	assert_int(first).is_greater(0)
	assert_bool(Shopping.has_herring(Game.dialogue)).is_true()
	assert_int(_herring()).is_equal(first - 1)
	_world.walk.conversation.stop()

	await physics_ticks(_runner, ceili((Shoal.FRIGHT + 6.0) * 60.0))
	var had: int = _herring()
	var second: int = await _scoop()
	assert_int(second).is_greater(0)
	assert_int(_herring()).is_equal(had + second)

	# He doesn't buy what he didn't sell.
	var stall: ShopSession = ShopSession.new(Shop.load_shop(&"fishmonger"))
	stall.player = _player
	assert_int(stall.sell(&"herring")).is_equal(ShopSession.Result.NOTHING_TO_SELL)
	stall.close()

	Game.dialogue.set_flag(LentTool.UNTIL)
	assert_bool(_player.toolbar.has_tool(NetFishing.TOOL.id)).is_false()
	assert_bool(_rack.is_taken()).is_false()


# Wades out to the shoal, however deep it lets them, and scoops. Answers the catch.
func _scoop() -> int:
	# Aimed as a player aims it: at where the fish show from the camera, which is nearer
	# than where they swim. Twice, as the camera moves with you.
	var target: Vector3 = _shoal.middle()
	for _try: int in 2:
		# Set down on the bed: a drop would make a noise.
		var at: Vector3 = Vector3(target.x, 0.0, target.z + NetFishing.AHEAD)
		at.y = 0.04 - (_shoal.cove).depth(at)
		place_player_3d(_runner, at)
		await physics_ticks(_runner, 30)
		var fish: Vector3 = _shoal.middle()
		var eye: Vector3 = _player.camera_rig.camera.global_position
		var ring_y: float = _shoal.cove.surface(fish).y + NetFishing.RING_LIFT
		target = eye.lerp(fish, (eye.y - ring_y) / (eye.y - fish.y))
	_player.face_towards(target)
	await physics_ticks(_runner, 2)
	var caught: Array[int] = []
	_net.scooped.connect(func(many: int) -> void: caught.append(many), CONNECT_ONE_SHOT)
	_net.scoop()
	await physics_ticks(_runner, 150)
	return caught[0] if not caught.is_empty() else -1


func _follow(way: PackedVector3Array) -> void:
	for at: Vector3 in way:
		var there: bool = await walk_to_3d(_runner, _player, at, 420, 0.7)
		assert_bool(there).override_failure_message("Stopped at %s on the way to %s" % [
				_player.global_position, at]).is_true()
		if not there:
			return


func _herring() -> int:
	var many: int = 0
	for i: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = _player.toolbar.get_item(i)
		if held != null and held.item.id == &"herring":
			many += _player.toolbar.count(i)
	return many
