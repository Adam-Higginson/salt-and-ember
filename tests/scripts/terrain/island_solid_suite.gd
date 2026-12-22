class_name IslandSolidSuite
extends GameTestSuite
## What the suites about solid things on the home island share (#495, #723):
## getting ashore in the real scene, and walking its paths.
##
## The long walks are a suite each so CI can run them side by side (#857).

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## Metres between the points the walker aims for.
const STEP: float = 3.0

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null


func after_test() -> void:
	Game.pockets.reset()
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


# The real island, ashore and ready to walk.
func _go_ashore() -> void:
	Game.dialogue.reset()
	# Compare all routes when available. WoodGateTest covers the locked perimeter.
	Game.pockets.restore({"wood_unlocked": true})
	Game.quests.start(&"home_errand")
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	root.title.settle_seconds = 0.1
	root.title.pullback_seconds = 0.4
	root.title.lettering_fade = 0.05
	var walk: HomeWalk = root.get_node(^"Walk") as HomeWalk
	walk.hold_seconds = 0.5
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	walk.wake_seconds = 0.2
	(root.get_node(^"Errand") as HomeErrand).call_delay = 0.05
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	(_world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func _body_of(piece: IslandPiece) -> StaticBody3D:
	for child: Node in piece.get_children(true):
		if child is StaticBody3D:
			return child as StaticBody3D
	return null


# How many of [param route]'s points the player reaches in turn, colliding
# with [param mask].
func _points_reached(route: Array[Vector3], mask: int) -> int:
	var player: Player3D = place_player_3d(_runner, route[0] + Vector3.UP * 1.0)
	# Teleporting between trials must not carry momentum or a mantle across.
	player.reset_motion()
	player.collision_mask = mask
	await physics_ticks(_runner, 30)
	for i: int in range(1, route.size()):
		if not await walk_to_3d(_runner, player, route[i], 240, 1.6):
			return i
	return route.size()


# Compare each direction separately so long walks fit within the test clock.
# A steep bend may stop a straight approach even with solids disabled.
func _compare_paths(backwards: bool) -> void:
	await _go_ashore()
	# The islanders are solid and keep their rounds on a random clock, and one
	# who meets you stops and waits for you to move. The gardener's round
	# crosses HerbWalk, and a walker that only pushes straight at its goal
	# never steps round her, so whether a path was walked came down to where
	# she happened to be. People aren't what this compares: walk through them.
	for person: Node in _world.find_children("*", "Crewmate", true, false):
		(person as Crewmate).collision_layer = 0
	# Nor is the story: ToCottage3 ends on Nell's step, whose trigger plays a
	# cutscene that holds you there, and the next walk would never start.
	for trigger: Node in _world.find_children("*", "StoryTrigger", true, false):
		(trigger as StoryTrigger).monitoring = false
	var worse: PackedStringArray = []
	for node: Node in _world.get_node(^"Island/Lines/Paths").get_children():
		var path: Path3D = node as Path3D
		var route: Array[Vector3] = []
		var length: float = path.curve.get_baked_length()
		var at: float = 0.0
		while at < length:
			route.append(path.to_global(path.curve.sample_baked(at)))
			at += STEP
		route.append(path.to_global(path.curve.sample_baked(length)))
		if backwards:
			route.reverse()
		var bare: int = await _points_reached(route, 1)
		var solid: int = await _points_reached(route, 1 | IslandPiece.SOLID_LAYER)
		if solid < bare:
			worse.append("%s: %d of %d, was %d" % [path.name, solid, route.size(), bare])
	assert_array(worse).override_failure_message("\n".join(worse)).is_empty()
