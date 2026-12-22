extends GameTestSuite
## The home island's paths walked for real, with the real collision and floor
## rules: both climbs to the summit, the ridge path down to the jetty, the way
## through Shrine Wood and its spur to the hideout. This is what keeps them
## walkable if the island is reshaped. Also that every find in the hideout, and
## the summit telescope, can be reached.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## Metres between the points the walker aims for.
const STEP: float = 3.0
## On the shelf under the wood's cliff, over the bridge to the foot of its trail,
## and from the top of the trail to the village.
const SHELF: Array[Vector3] = [
	Vector3(-50.2, 7.4, 88),
	Vector3(-51.8, 7.2, 85.5),
	Vector3(-51.8, 7, 81.2),
	Vector3(-51.8, 6.7, 77),
]
const ABOVE_THE_SHELF: Array[Vector3] = [
	Vector3(-43, 12.4, 50),
	Vector3(-41, 12.5, 47),
	Vector3(-38, 12.6, 43.5),
	Vector3(-34, 13.2, 42),
	Vector3(-30, 14.3, 41),
	Vector3(-30, 14.3, 37.5),
	Vector3(-28.5, 14.3, 34.2),
	Vector3(-27.6, 14.2, 32.2),
]

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null


func before_test() -> void:
	Game.dialogue.reset()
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
	hold_islanders_still(root)
	_world = root
	_walk = walk
	(_world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func after_test() -> void:
	Game.pockets.reset()
	Game.set_look(PlayerLook.Body.BOY)
	Game.dialogue.reset()


# The points of the path called [param path_name], every STEP metres, in world
# space, from its first end or its last.
func _points(path_name: String, from_end: bool) -> Array[Vector3]:
	var path: Path3D = _world.find_child(path_name, true, false) as Path3D
	var found: Array[Vector3] = []
	var length: float = path.curve.get_baked_length()
	var at: float = 0.0
	while at < length:
		found.append(path.to_global(path.curve.sample_baked(at)))
		at += STEP
	found.append(path.to_global(path.curve.sample_baked(length)))
	if from_end:
		found.reverse()
	return found


# The centre of a footpath may be clear while a player cutting the inside of a
# hairpin hits a vertical lip. Use the real player and the same stride as the descent.
func test_both_climbs_can_be_walked_up_to_the_chain() -> void:
	for lane: String in ["JettyToSummit", "Cottage4ToSummit"]:
		var route: Array[Vector3] = _points(lane, false)
		var player: Player3D = place_player_3d(_runner, route[0] + Vector3.UP * 1.3)
		await physics_ticks(_runner, 35)
		for i: int in range(1, route.size()):
			var reached: bool = await walk_to_3d(_runner, player, route[i], 175, 0.72)
			assert_bool(reached).override_failure_message(
					"%s blocked at %s towards %s" % [lane, player.global_position, route[i]]
					).is_true()
			if not reached:
				return
	assert_array(Game.home_exploration.save()).contains(["jetty", "garden_store", "mill_valley",
			"great_chain", "ridge_hives"])


func test_the_ridge_path_can_be_walked_from_the_summit_to_the_jetty() -> void:
	var route: Array[Vector3] = []
	route.append_array(_points("Cottage4ToSummit", true))
	route.append_array(_points("Cottage2ToCottage4", true))
	var player: Player3D = place_player_3d(_runner, route[0] + Vector3.UP * 1.5)
	await physics_ticks(_runner, 30)
	for i: int in range(1, route.size()):
		var got_there: bool = await walk_to_3d(_runner, player, route[i], 240, 1.6)
		assert_bool(got_there).override_failure_message(
				"stuck going to point %d of %d, %s, from %s"
				% [i, route.size(), route[i], player.global_position]).is_true()
		if not got_there:
			return


# The shrine wood (#647) stands 70 solid trunks and a ring of rocks on the
# terrace: the way through it to the stone must stay walkable.
func test_the_way_through_the_wood_to_the_shrine_can_be_walked() -> void:
	Game.pockets.restore({"wood_unlocked": true})
	var route: Array[Vector3] = _points("WayToTheShrine", false)
	var player: Player3D = place_player_3d(_runner, route[0] + Vector3.UP * 1.3)
	await physics_ticks(_runner, 30)
	for i: int in range(1, route.size()):
		var got_there: bool = await walk_to_3d(_runner, player, route[i], 240, 0.9)
		assert_bool(got_there).override_failure_message(
				"stuck going to point %d of %d, %s, from %s"
				% [i, route.size(), route[i], player.global_position]).is_true()
		if not got_there:
			return


# The editor handles cut inside this bend. Follow the dressed steps themselves
# and skim the low side where the terrain drops below their ends.
func test_the_jetty_stair_bend_is_walkable_across_its_width() -> void:
	var path: IslandPath = _world.find_child("JettyToSummit", true, false) as IslandPath
	var stairs: Curve3D = Curve3D.new()
	for at: Vector3 in path.line().points:
		stairs.add_point(at)
	for offset: float in [0.0, -0.75, 0.90]:
		var start: Vector3 = stairs.sample_baked(40.0) + Vector3.UP * 0.24
		var player: Player3D = place_player_3d(_runner, start)
		player.reset_motion()
		await physics_ticks(_runner, 20)
		_runner.simulate_action_press("sprint")
		for metre: int in range(41, 49):
			var along: Vector3 = stairs.sample_baked(metre + 0.1) - stairs.sample_baked(metre - 0.1)
			var goal: Vector3 = stairs.sample_baked(metre) + along.cross(Vector3.UP).normalized() * offset
			var reached: bool = await walk_to_3d(_runner, player, goal, 60, 0.38)
			if not reached:
				_runner.simulate_action_release("sprint")
				assert_bool(reached).override_failure_message("Stuck %s m along the steps at offset %s, %s" % [
						metre, offset, player.global_position]).is_true()
				return
		_runner.simulate_action_release("sprint")


func test_each_find_in_the_hideout_can_be_used_from_the_ground() -> void:
	var finds: Array[Find] = []
	for node: Node in _world.find_children("*", "Node3D", true, false):
		var find: Find = node as Find
		if find != null and String(find.id).begins_with("hideout_"):
			finds.append(find)
	assert_int(finds.size()).is_equal(5)
	for find: Find in finds:
		var approach: Vector3 = Vector3(0.9, 1.6, 0.0)
		if find.get_parent().name == &"Shelter":
			approach = Vector3(-0.9, 1.6, 0.0)
		var player: Player3D = place_player_3d(_runner, find.global_position + approach)
		await physics_ticks(_runner, 40)
		player.face_towards(find.global_position)
		await physics_ticks(_runner, 6)
		var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
				as InteractionDetector3D
		assert_str(detector.interact_prompt()).override_failure_message(
				"wrong prompt at %s" % find.id).is_equal(find.prompt())


func test_the_spyglass_can_be_used_from_the_summit_path() -> void:
	var summit: Vector3 = _points("JettyToSummit", true)[0]
	var player: Player3D = place_player_3d(_runner, summit + Vector3.UP)
	await physics_ticks(_runner, 25)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	var glass: Find = _world.get_node(^"SummitLookout/Spyglass") as Find
	await _inspect_from(player, detector, glass, Vector3(0.9, 0, 0))


func test_the_woodland_spur_leads_to_the_drawings_and_back() -> void:
	Game.pockets.restore({"wood_unlocked": true})
	var way: Path3D = _world.get_node(^"ShrineWood/WayToTheShrine") as Path3D
	var route: Array[Vector3] = []
	for i: int in range(way.curve.point_count - 1, 5, -1):
		route.append(way.to_global(way.curve.get_point_position(i)))
	var player: Player3D = place_player_3d(_runner, route[0] + Vector3.UP)
	await physics_ticks(_runner, 25)
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	for point: Vector3 in route:
		if not await _reach(player, point):
			return
	var shelter: Node3D = _world.get_node(^"ShrineWood/Hideout/Shelter") as Node3D
	if not await _reach(player, shelter.to_global(Vector3(-1.9, 0, 2.35))):
		return
	if not await _reach(player, shelter.to_global(Vector3(0.45, 0, 2.35))):
		return
	if not await _reach(player, shelter.to_global(Vector3(0.45, 0, 1.9))):
		return
	await _inspect_from(player, detector, shelter.get_node(^"IslandDrawings") as Find,
			Vector3(-0.9, 0, 0.3))
	if not await _reach(player, shelter.to_global(Vector3(0.5, 0, 2.35))):
		return
	if not await _reach(player, shelter.to_global(Vector3(-2.1, 0, 2.35))):
		return
	route.reverse()
	for point: Vector3 in route:
		if not await _reach(player, point):
			return


func _reach(player: Player3D, point: Vector3) -> bool:
	var reached: bool = await walk_to_3d(_runner, player, point, 155, 0.35)
	assert_bool(reached).override_failure_message("Stopped at %s going to %s" % [
			player.global_position, point]).is_true()
	return reached


func _inspect_from(player: Player3D, detector: InteractionDetector3D, find: Find,
		offset: Vector3) -> void:
	if not await _reach(player, find.global_position + offset):
		return
	player.face_towards(find.global_position)
	await physics_ticks(_runner, 6)
	assert_str(detector.interact_prompt()).is_equal(find.prompt())


# Under the cliff west of the wood there's a shelf you can drop to and nobody
# goes by (snag list, December). There has to be a way back up to the village.
func test_the_shelf_below_the_wood_has_a_way_back() -> void:
	var way: Array[Vector3] = SHELF + _points("ShelfTrail", false) + ABOVE_THE_SHELF
	var player: Player3D = place_player_3d(_runner, way[0] + Vector3.UP * 1.3)
	await physics_ticks(_runner, 35)
	for i: int in range(1, way.size()):
		var reached: bool = await walk_to_3d(_runner, player, way[i], 175, 0.9)
		assert_bool(reached).override_failure_message("Blocked at %s towards %s" % [
				player.global_position, way[i]]).is_true()
		if not reached:
			return
