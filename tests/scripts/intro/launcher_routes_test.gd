extends GameTestSuite
## The chain launchers on the home island (#904): taking them and giving them back,
## every ring and slide used as a player would, and where they must never lead.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## How far apart the rings of a route may be, leaving slack in the chain.
const EASY: float = 13.0
## Where you'd fire at each ring from: another ring's landing (by name), or a
## spot on the ground.
const FROM: Dictionary[String, Variant] = {
	"AboveTheMill": Vector3(-15.9, 14.4, 34.2),
	"ByIvosCottage": "AboveTheMill",
	"OnTheStair": Vector3(0.5, 26.6, 43.4),
	"UnderTheSummit": "OnTheStair",
	"BackToTheSummit": Vector3(13.2, 31.2, 78.5),
	"UpFromTheGarden": Vector3(20.5, 14.8, 41.5),
	"RockRing": Vector3(38.2, 1.05, 6.3),
	"JettyRing": Vector3(49.0, 1.05, 1.6),
}
## The same for the rings only the longer chain reaches (#908).
const FAR: Dictionary[String, Vector3] = {
	"OverTheMill": Vector3(-18.0, 14.3, 32.5),
	"OverTheLane": Vector3(27.7, 10.3, 36.0),
	"BackFromTheWest": Vector3(-43.8, 8.9, 33.3),
}

var _runner: GdUnitSceneRunner
var _world: HomeWaters
var _player: Player3D
var _hook: Grapple
var _board: LauncherBoard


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
	_hook = _world.get_node(^"Grapple") as Grapple
	_board = _world.get_node(^"Launchers/Board") as LauncherBoard


func after_test() -> void:
	await get_tree().process_frame
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


func test_they_are_lent_by_tom_until_you_go_to_bed() -> void:
	# Tom hands them over: nobody takes them off the board.
	Game.dialogue.set_flag(LauncherBoard.FROM)
	assert_bool(_board.take()).is_false()
	_world.walk.conversation.stop()
	assert_bool(_player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	_take_them()
	assert_bool(_hook.is_in_hand()).is_true()
	assert_bool(_board.is_taken()).is_true()

	# A saved toolbar brings them back.
	var kept: Toolbar = Toolbar.new()
	kept.restore(_player.toolbar.to_dict())
	assert_bool(kept.has_tool(Grapple.TOOL.id)).is_true()

	# Cooking supper leaves them with you (#1060), and the slides open.
	Game.dialogue.set_flag(LauncherBoard.UNTIL)
	assert_bool(_player.toolbar.has_tool(Grapple.TOOL.id)).is_true()
	for line: HookLine in _slides():
		assert_bool(line.is_open()).is_true()

	Game.dialogue.set_flag(_board.back_at)
	assert_bool(_player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	assert_bool(_board.is_taken()).is_false()
	assert_str(_board.prompt()).not_contains("Take")
	_player.give_owned_tools()
	assert_bool(_player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	for line: HookLine in _slides():
		assert_bool(line.ride(_player)).is_false()
		assert_str(line.reach.describe_interact.call(_player)).is_empty()


# They're still with you in the wood (#1060), where the same buttons lock on and cut.
func test_in_a_duel_the_launchers_leave_the_buttons_alone() -> void:
	_take_them()
	assert_bool(_hook.can_fire()).is_true()
	var detector: InteractionDetector3D = _player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	detector.duelling = true
	assert_bool(_hook.can_fire()).is_false()
	_runner.simulate_action_press("lock_on")
	await physics_ticks(_runner, 5)
	assert_bool(_hook.is_aiming()).is_false()
	_runner.simulate_action_release("lock_on")
	detector.duelling = false


# One walk for all of it: starting the island costs seconds.
func test_every_ring_and_slide_works_and_none_leads_where_it_should_not() -> void:
	_take_them()
	await _check_rings(false)
	Game.dialogue.set_flag(Grapple.LONG_CHAIN)
	await _check_rings(true)
	await _check_slides()
	_check_the_wood_and_the_thyme()
	_check_the_great_chain()


func _check_rings(longer: bool) -> void:
	for node: Node in get_tree().get_nodes_in_group(Grip.GROUP):
		var grip: Grip = node as Grip
		var why: String = "%s: " % grip.name
		var beyond: bool = FAR.has(String(grip.name))
		assert_bool(beyond or FROM.has(String(grip.name))).override_failure_message(
				why + "say in FROM where you'd fire at it from").is_true()
		if beyond != longer and not beyond:
			continue
		var from: Vector3 = FAR[String(grip.name)] if beyond else _from(FROM[String(grip.name)])
		await _stand(from)
		var far: float = (_player.global_position + Vector3.UP * HookAim.HEAD).distance_to(grip.ring())
		assert_float(far).override_failure_message(why + "%.1f m from there" % far).is_less(
				HookAim.LONGEST_REACH - 1.0 if beyond else EASY)
		await _sight(grip.ring())
		var aimed: HookCatch = _hook.aim
		if beyond and not longer:
			assert_float(far).is_greater(HookAim.REACH + 0.5)
			assert_int(aimed.kind).override_failure_message(why + "needs no longer chain") \
					.is_not_equal(HookCatch.Kind.LAND)
			_runner.simulate_action_release("interact")
			await physics_ticks(_runner, 20)
			continue
		assert_int(aimed.kind).override_failure_message(why + "it can't be hooked from %s" % from) \
				.is_equal(HookCatch.Kind.LAND)
		_runner.simulate_action_release("interact")
		_hook.fire_at(aimed)
		await _until(func() -> bool: return _hook.is_busy())
		await _until(func() -> bool: return not _hook.is_busy() and _player.is_on_floor())
		await physics_ticks(_runner, 40)
		var land: Vector3 = grip.landing([_player.get_rid()])
		assert_float(_player.global_position.distance_to(land)).override_failure_message(
				why + "ended at %s, not %s" % [_player.global_position, land]).is_less(1.0)
		assert_bool(_player.controls_enabled).is_true()


func _check_slides() -> void:
	for line: HookLine in _slides():
		var why: String = "%s: " % line.name
		await _stand(line.top.global_position + Vector3.DOWN * 1.9 - line.direction(0.0).slide(Vector3.UP))
		# Food left on it would be gone from a saved voyage.
		var fish: ItemInstance = ItemInstance.new(load("res://data/items/herring.tres") as Item)
		assert_bool(line.hang(fish)).override_failure_message(why + "food can be hung on it").is_false()
		assert_bool(line.ride(_player)).override_failure_message(why + "can't ride").is_true()
		var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
		var brushed: String = ""
		for i: int in 900:
			if not line.is_ridden():
				break
			if line.along > 0.06 and line.along < 0.94:
				var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				var shape: CapsuleShape3D = CapsuleShape3D.new()
				shape.radius = 0.3
				shape.height = 1.6
				body.shape = shape
				body.transform = Transform3D(Basis.IDENTITY, _player.global_position + Vector3.UP * 0.9)
				body.collision_mask = HookAim.SOLID
				body.exclude = [_player.get_rid()]
				var hits: Array[Dictionary] = space.intersect_shape(body, 1)
				if not hits.is_empty() and brushed.is_empty():
					brushed = "%s at %s" % [hits[0]["collider"], _player.global_position]
			await physics_ticks(_runner, 1)
		assert_str(brushed).override_failure_message(why + "goes through " + brushed).is_empty()
		await _until(func() -> bool: return _player.is_on_floor())
		await physics_ticks(_runner, 30)
		var foot: Vector3 = line.bottom.global_position
		assert_float(_player.global_position.slide(Vector3.UP).distance_to(foot.slide(Vector3.UP))) \
				.override_failure_message(why + "ended at %s" % _player.global_position).is_less(7.0)


# Even with the longer chain.
func _check_the_wood_and_the_thyme() -> void:
	var wood: AABB = AABB(Vector3(-60, 0, 57), Vector3(48, 80, 63))
	var thyme: Vector3 = Vector3(30, 23, 105)
	for node: Node in get_tree().get_nodes_in_group(Grip.GROUP):
		var grip: Grip = node as Grip
		assert_bool(wood.has_point(grip.landing())).is_false()
		assert_float(grip.landing().distance_to(thyme)).is_greater(HookAim.LONGEST_REACH)
	for line: HookLine in _slides():
		assert_bool(wood.has_point(line.bottom.global_position)).is_false()
		assert_float(line.bottom.global_position.distance_to(thyme)) \
				.is_greater(HookAim.LONGEST_REACH)
	for body: Node in _world.find_children("*", "PhysicsBody3D", true, false):
		var solid: PhysicsBody3D = body as PhysicsBody3D
		if solid.collision_layer & HookAim.SOLID and wood.has_point(solid.global_position):
			assert_bool(HookAim.bites(solid)).override_failure_message(
					"The hook holds on %s, inside the wood" % solid.get_path()).is_false()


func _slides() -> Array[HookLine]:
	var found: Array[HookLine] = []
	for node: Node in _world.get_node(^"Launchers/Slides").get_children():
		found.append(node as HookLine)
	return found


func _take_them() -> void:
	Game.dialogue.set_flag(LauncherBoard.FROM)
	Game.dialogue.set_flag(Grapple.TOOL.owned_flag)
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == Grapple.TOOL:
			_player.toolbar.select(i)


func _from(where: Variant) -> Vector3:
	if where is Vector3:
		var spot: Vector3 = where
		return spot
	return (_world.get_node("Launchers/Grips/%s" % where) as Grip).landing(
			[_player.get_rid()])


func _stand(at: Vector3) -> void:
	place_player_3d(_runner, at + Vector3.UP * 0.6)
	await physics_ticks(_runner, 30)


func _sight(at: Vector3) -> void:
	_runner.simulate_action_press("interact")
	for i: int in 25:
		var way: Vector3 = at - _player.camera_rig.camera.global_position
		_player.camera_rig.yaw = CameraRig.yaw_along(way)
		_player.camera_rig.pitch = asin(way.normalized().y)
		await physics_ticks(_runner, 1)


func _until(ready: Callable) -> void:
	for i: int in 400:
		if ready.call():
			return
		await physics_ticks(_runner, 1)
	fail("It never happened (hook %s, at %s)" % [_hook.state, _player.global_position])


# It rings, but never holds.
func _check_the_great_chain() -> void:
	var chain: HangingChain = _world.get_node(^"Chain") as HangingChain
	var link: Vector3 = chain.to_global(chain.point_at(0.5))
	assert_vector(chain.struck_at(link + Vector3.LEFT * 8.0, link)).is_not_equal(Vector3.INF)
	assert_vector(chain.struck_at(link + Vector3(-8, 9, 0), link + Vector3.UP * 9.0)) \
			.is_equal(Vector3.INF)
	assert_bool(HookAim.bites(chain)).is_false()
	assert_bool(HookAim.bites(_world.get_node(^"Island/Jetty/Walkway"))).is_false()
