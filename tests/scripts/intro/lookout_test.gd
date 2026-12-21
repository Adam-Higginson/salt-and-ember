extends GameTestSuite
## Cancelling, steadying and ignoring the race must all leave a way forward.

var _saved: Dictionary


func before_test() -> void:
	_saved = Game.dialogue.to_dict()
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.restore(_saved)


func test_steadying_the_glass_unlocks_nell_before_the_twin_arrives() -> void:
	var world: HomeWaters = OpeningFlow.default_beats()[0].scene.instantiate() as HomeWaters
	auto_free(world)
	var villagers: Node = world.get_node(^"Islanders")
	var lookout: Node = villagers.get_node(^"Lookout")
	OpeningFlow.default_beats()[0].prepare.call(world)
	world.walk.view_talk = HomeWalk.VIEW_TALK
	world.walk.hand_over_seconds = 0.1
	world.walk.hold_seconds = 0.0
	world.title.settle_seconds = 0.05
	world.title.pullback_seconds = 0.1
	world.title.lettering_fade = 0.05
	var runner: GdUnitSceneRunner = scene_runner(world)
	hold_islanders_still(world)
	world.title.press()
	world.title.choice.choose(PlayerLook.Body.GIRL)
	await physics_ticks(runner, 45)
	world.walk.conversation.stop()
	await physics_ticks(runner, 45)
	var glass: Find = world.get_node(^"SummitLookout/Spyglass") as Find
	var twin: Crewmate = villagers.get_node(^"Twin") as Crewmate
	var walker: GroundWalker = twin.get_node(^"Walker") as GroundWalker
	var speed: float = walker.speed
	var start: Vector3 = twin.global_position
	var player: Player3D = world.walk.player
	var camera: Camera3D = world.get_viewport().get_camera_3d()
	var hud_was_visible: bool = world.walk.hud.visible
	glass.use(player)
	assert_bool(player.controls_enabled).is_true()
	assert_bool(world.walk.hud.visible).is_equal(hud_was_visible)
	assert_bool(glass.is_found()).is_false()
	Game.dialogue.set_flag(&"home_island_map")
	Game.quests.start(&"home_sail")
	glass.use(player)
	assert_bool(world.walk.hud.visible).is_false()
	assert_bool(player.controls_enabled).is_false()
	assert_bool(glass.is_found()).is_false()
	var lens: Camera3D = world.get_viewport().get_camera_3d()
	var wide: float = lens.fov
	var bearing: Vector3 = lens.global_basis.z
	_press(lookout, &"zoom_in")
	lookout.call(&"_process", 0.1)
	assert_float(lens.fov).is_less(wide)
	assert_bool(lens.global_basis.z.is_equal_approx(bearing)).is_true()
	assert_bool(glass.is_found()).is_false()
	_press(lookout, &"ui_cancel")
	assert_bool(world.walk.hud.visible).is_equal(hud_was_visible)
	assert_bool(player.controls_enabled).is_true()
	assert_bool(glass.is_found()).is_false()
	assert_object(world.get_viewport().get_camera_3d()).is_same(camera)
	glass.use(player)
	lens = world.get_viewport().get_camera_3d()
	assert_float(lens.fov).is_equal(wide)
	_press(lookout, &"zoom_in")
	_press(lookout, &"interact")
	await physics_ticks(runner, 60)
	assert_bool(glass.is_found()).is_true()
	assert_bool(world.walk.hud.visible).is_equal(hud_was_visible)
	assert_bool(world.walk.conversation.is_active()).is_true()
	world.walk.conversation.stop()
	await physics_ticks(runner, 5)
	assert_bool(player.controls_enabled).is_true()
	assert_bool(walker.is_walking).is_true()
	assert_float(twin.global_position.distance_to(start)).is_greater(40.0)
	assert_bool(Game.dialogue.is_set(&"home_notice")).is_false()
	walker.speed = 100.0
	await physics_ticks(runner, 130)
	assert_bool(walker.is_walking).is_false()
	assert_float(walker.speed).is_equal(speed)
	assert_float(twin.global_position.distance_to(start)).is_less(0.3)


func _press(lookout: Node, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	lookout.call(&"_input", event)
