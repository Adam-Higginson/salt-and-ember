extends GameTestSuite
## The practice island must be playable without borrowing a voyage or doing a job.

const Playground = preload("res://scripts/intro/island_playground.gd")
const SCENE: String = "res://scenes/prototype/islands/island_playground.tscn"

var _saved: Dictionary
var _playing: bool


func before_test() -> void:
	_saved = Game.dialogue.to_dict()
	_playing = VoyageSlots.being_played


func after_test() -> void:
	Game.dialogue.restore(_saved)
	VoyageSlots.being_played = _playing


func test_free_to_walk_and_hook_without_a_voyage_or_a_lesson() -> void:
	VoyageSlots.being_played = true
	var world: Playground = (load(SCENE) as PackedScene).instantiate() as Playground
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	hold_islanders_still(world)
	await physics_ticks(runner, 35)
	var player: Player3D = world.walk.player
	var hook: Grapple = world.get_node(^"Grapple") as Grapple
	assert_bool(VoyageSlots.being_played).is_false()
	assert_bool(world.walk.conversation.is_active()).is_false()
	assert_bool(player.controls_enabled).is_true()
	assert_bool(Game.dialogue.is_set(&"home_shown_way")).is_true()
	assert_bool(world.get_node(^"ClemComesAlong").is_physics_processing()).is_false()
	assert_bool(player.is_on_floor()).is_true()
	assert_bool(hook.can_fire()).is_true()
	assert_bool(player.toolbar.has_tool(NetFishing.TOOL.id)).is_true()
	assert_bool(Game.dialogue.is_set(Grapple.LONG_CHAIN)).is_false()
	assert_bool((world.get_node(^"AskTheBees") as AskTheBees).is_wanted()).is_true()
	for node: Node in world.walk.hud.get_children():
		if node is ObjectiveSlip:
			assert_bool((node as ObjectiveSlip).is_visible_in_tree()).is_false()
	# The second shot must work from wherever the first actually lands.
	var first: Grip = world.get_node(^"Launchers/Grips/AboveTheMill") as Grip
	for grip: Grip in [first, first.shows]:
		var eye: Transform3D = player.camera_rig.camera.global_transform.looking_at(grip.ring())
		var aimed: HookCatch = HookAim.new(player).find(eye)
		assert_int(aimed.kind).is_equal(HookCatch.Kind.LAND)
		assert_bool(hook.fire_at(aimed)).is_true()
		for tick: int in 240:
			await physics_ticks(runner, 1)
			if hook.state == Grapple.State.READY and player.is_on_floor():
				break
		assert_bool(player.controls_enabled).is_true()
		assert_float(aimed.goal.distance_to(player.global_position)).is_less(0.6)
	# The route back starts within a few strides of the second landing.
	var circuit: Playground.MillRun = world.get_node(^"MillRun") as Playground.MillRun
	var line: HookLine = circuit.across
	var approach: Vector3 = line.top.global_position
	player.camera_rig.look_along((approach - player.global_position).slide(Vector3.UP))
	assert_bool(await walk_to_3d(runner, player, approach, 55, 0.9)).is_true()
	await physics_ticks(runner, 5)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector")
	assert_object(detector.focused).is_same(line.reach)
	assert_bool(detector.try_interact()).is_true()
	assert_bool(line.is_ridden()).is_true()
	for tick: int in 240:
		await physics_ticks(runner, 1)
		if not line.is_ridden() and player.is_on_floor():
			break
	assert_bool(player.controls_enabled).is_true()
	assert_bool(player.is_on_floor()).is_true()
	assert_float(player.global_position.distance_to(line.bottom.global_position)).is_less(4.5)
	# Approaching above the planks must not light them. A landing does.
	place_player_3d(runner, circuit.boards[0].global_position + Vector3.UP)
	await physics_ticks(runner, 2)
	assert_bool(circuit.lamps[0].lit).is_false()
	await physics_ticks(runner, 35)
	assert_bool(circuit.lamps[0].lit).is_true()
	circuit.reset_lights()
	assert_bool(circuit.lamps[0].lit).is_false()
	var start: Vector3 = player.global_position
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 14)
	runner.simulate_action_release("move_up")
	assert_float(start.distance_to(player.global_position)).is_greater(0.2)
