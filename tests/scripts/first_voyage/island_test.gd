extends GameTestSuite

const Supplies = preload("res://scripts/first_voyage/supplies.gd")
const IslandRun = preload("res://scripts/first_voyage/island.gd")
const TwinsDen = preload("res://scripts/first_voyage/twins_den.gd")
const BayPlanting = preload("res://scripts/first_voyage/bay_planting.gd")


func test_patch_then_resume_aboard_and_land() -> void:
	var run: IslandRun = IslandRun.new()
	run.continue_voyage = false
	run.book.prefix = "user://first_voyage_test_%d" % OS.get_process_id()
	auto_free(run)
	var runner: GdUnitSceneRunner = scene_runner(run)
	hold_islanders_still(run.world)
	await physics_ticks(runner, 6)
	assert_bool(run.hull.is_discovered()).is_false()
	_check_dry_crossing(run.world)
	_check_everything_is_rooted(run.world)
	# Out of your depth in the bay, saving keeps you where you last stood dry.
	var dry: Vector3 = run.safe
	run._place(BayFrame.point(9.0, 18.0, -1.3))
	await physics_ticks(runner, 5)
	assert_bool(run.world.swimmer.is_swimming()).is_true()
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.world.swimmer.is_swimming()).is_false()
	assert_float(run.player.global_position.distance_to(dry)).is_less(0.5)
	await _check_the_way_down_and_back(runner, run)
	_check_lookout(run)
	run._place(dry)
	await physics_ticks(runner, 5)
	# Sap only comes away when pulled. Loading drops the loose strand.
	run.player.global_position = run.mill.global_position + Vector3.RIGHT * 1.5
	run._use()
	assert_bool(run.book.stores.is_empty()).is_true()
	run.player.global_position += Vector3.RIGHT * 3.0
	await physics_ticks(runner, 3)
	assert_bool(run.book.stores.has("resin")).is_true()
	run.book.stores.clear()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.book.stores.has("resin")).is_true()
	assert_bool(run.mill.prompt().is_empty()).is_true()
	# Finishing a stir must not turn the held direction into a step.
	run.player.global_position = Supplies.POT + Vector3.UP
	run._use()
	for action: String in ["move_left", "move_down", "move_up", "move_down",
			"move_right", "move_down"]:
		var stroke: InputEventAction = InputEventAction.new()
		stroke.action = action
		stroke.pressed = true
		run.supplies.stir(stroke)
	Input.action_press("move_right")
	await physics_ticks(runner, 4)
	assert_bool(run.book.stores.has("pitch")).is_true()
	assert_bool(run.player.controls_enabled).is_false()
	Input.action_release("move_right")
	await physics_ticks(runner, 2)
	assert_bool(run.player.controls_enabled).is_true()
	run.book.stores.clear()
	assert_bool(run.book.collect("wax")).is_true()
	run.player.global_position = DayRowing.WEST_PIER
	run.player.reset_motion()
	await physics_ticks(runner, 20)
	assert_bool(run.player.is_on_floor()).is_true()
	assert_bool(run.world.swimmer.is_swimming()).is_false()
	assert_bool(run.rowing.can_board()).is_true()
	assert_bool(run.grapple.is_in_hand()).is_false()
	run._use()
	assert_bool(run.hull.is_discovered()).is_false()
	assert_bool(run.grapple.is_in_hand()).is_false()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.book.stores.has("wax")).is_true()
	assert_bool(run.book.leak_seen.call()).is_false()
	assert_bool(run.grapple.is_in_hand()).is_false()
	run._use()
	assert_bool(run.grapple.is_in_hand()).is_true()
	assert_bool(run.hull.is_discovered()).is_true()
	assert_bool(run.hull.is_repaired()).is_false()
	assert_bool(run.book.unread).is_true()
	run.book.stores.clear()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.book.stores.has("wax")).is_true()
	assert_bool(run.book.leak_seen.call()).is_true()
	assert_bool(run.rowing.can_board()).is_true()
	assert_bool(run.grapple.is_in_hand()).is_true()
	run._use()
	assert_bool(run.hull.is_repaired()).is_true()
	assert_bool(run.book.stores.is_empty()).is_true()
	run.book.unread = false
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	assert_bool(run.book.unread).is_true()
	run.rowing.recover()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.rowing.aboard).is_true()
	assert_bool(run.hull.is_repaired()).is_true()
	assert_bool(run.book.stores.is_empty()).is_true()
	# The first meeting is a durable discovery and reopens the same journal spread.
	run.book.unread = false
	run.rowing.boat.global_position = IslandRun.RINGS
	run._at_sea(0.0)
	assert_bool(run.book.visited).is_true()
	assert_bool(run.book.unread).is_true()
	run.book.unread = false
	run._at_sea(0.0)
	assert_bool(run.book.unread).is_false()
	run.book.visited = false
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.book.visited).is_true()
	run.rowing.boat.global_position = DayRowing.BERTH
	assert_bool(run.rowing.land()).is_true()
	assert_bool(run.player.controls_enabled).is_true()
	assert_bool(run.clem.visible).is_true()
	# Going ashore, taking the lens and installing it must each be resumable.
	run.player.global_position = DayRowing.BERTH
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	run.rowing.recover()
	assert_bool(run.rowing.at_west()).is_true()
	assert_bool(run.rowing.can_board()).is_true()
	run._use()
	run.rowing.boat.global_position = DayRowing.ISLAND_BERTH
	run._use()
	assert_bool(run.rowing.at_island()).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.rowing.can_board()).is_true()
	run.player.global_position = run.gull.lens_point()
	run._use()
	assert_bool(run.book.lens_found).is_true()
	assert_bool(run.book.lens_fitted).is_false()
	run.book.lens_found = false
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.book.lens_found).is_true()
	assert_bool(run._at_lens()).is_false()
	run.player.global_position = DayRowing.JETTY
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	run.rowing.boat.global_position = DayRowing.WEST
	run._use()
	assert_bool(run.book.homecoming).is_true()
	run.player.global_position = run.hut.station()
	run.safe = run.player.global_position
	run._use()
	assert_bool(run.book.lens_fitted).is_true()
	run.book.lens_fitted = false
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.book.lens_fitted).is_true()
	run._use()
	assert_bool(run.hut.viewing()).is_true()
	run.hut.close_view()
	assert_bool(run.player.controls_enabled).is_true()
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [run.book.prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)


# Looking out over the bay works before finding the lens and leaves the chart table alone.
func _check_lookout(run: IslandRun) -> void:
	var previous: Camera3D = run.get_viewport().get_camera_3d()
	run._place(run.hut.lookout_station())
	run._use()
	assert_bool(run.hut.viewing()).is_true()
	assert_bool(run.player.controls_enabled).is_false()
	var scope: Camera3D = run.get_viewport().get_camera_3d()
	var eye: Transform3D = scope.global_transform
	var fov: float = scope.fov
	run.hut._pan(Vector2(0.15, 0.05))
	var zoom: InputEventAction = InputEventAction.new()
	zoom.action = &"zoom_in"
	zoom.pressed = true
	run.hut._input(zoom)
	run.hut._process(0.0)
	assert_bool(scope.global_position.is_equal_approx(eye.origin)).is_true()
	assert_bool(scope.global_basis.is_equal_approx(eye.basis)).is_false()
	assert_float(scope.fov).is_less(fov)
	var lower := InputEventAction.new()
	lower.action = &"interact"
	lower.pressed = true
	run._input(lower)
	assert_bool(run.hut.viewing()).is_false()
	assert_bool(previous.current).is_true()
	assert_bool(run.player.controls_enabled).is_true()
	assert_bool(run.book.lens_found).is_false()
	assert_bool(run.book.lens_fitted).is_false()


# The shrine wood, the hut, the bridge, the stair, the beach and the jetty join up on foot, both ways.
func _check_the_way_down_and_back(runner: GdUnitSceneRunner, run: IslandRun) -> void:
	var den := run.world.get_node(^"TwinsDen") as Node3D
	# Walk through the opening in the rail, not just as far as the foot of the stairs.
	var porch: Array[Vector3] = [den.to_global(Vector3(-1.67, -0.7, 3.7)),
			den.to_global(Vector3(-1.67, 0.0, 0.65))]
	await _walk(runner, run, porch, 2)
	var stops: Array[Vector3] = [TwinsDen.ENTRY]
	var path: Array[Vector2] = IslandRun.WestBay.Planting.HUT_PATH.duplicate()
	path.reverse()
	for mark: Vector2 in path:
		stops.append(BayFrame.point(mark.x, mark.y, 0.0))
	var stair: Array[Vector3] = BayFrame.line(IslandRun.WestBay.STAIR)
	stair.reverse()
	stops.append_array(stair)
	for mark: Vector2 in [Vector2(-8.8, 28.0), Vector2(-8.3, 25.0), Vector2(-7.2, 22.6)]:
		stops.append(BayFrame.point(mark.x, mark.y, 0.0))
	stops.append(IslandRun.WestBay.SHORE)
	stops.append(IslandRun.WestBay.JETTY)
	await _walk(runner, run, stops, 2)
	var wood: Array[Vector3] = []
	var spur: GrassPath = run.world.get_node("ShrineWood/HideoutSpur") as GrassPath
	for mark: Vector3 in spur.points:
		wood.append(spur.to_global(mark))
	var up: Array[Vector2] = IslandRun.WestBay.Planting.WOOD_PATH.duplicate()
	up.reverse()
	for mark: Vector2 in up:
		wood.append(BayFrame.point(mark.x, mark.y, 0.0))
	# Up is the hard way, and the wood's path is walked down only to be climbed again.
	wood.reverse()
	wood[0].y = TwinsDen.ENTRY.y
	await _walk(runner, run, wood, 1)


func _walk(runner: GdUnitSceneRunner, run: IslandRun, stops: Array[Vector3], legs: int) -> void:
	run._place(stops[0] + Vector3.UP * 0.2)
	await physics_ticks(runner, 10)
	for leg: int in legs:
		for i: int in range(1, stops.size()):
			if not await walk_to_3d(runner, run.player, stops[i], 420, 0.8):
				fail("Stuck at %s on the way to stop %d (%s), leg %d"
						% [run.player.global_position, i, stops[i], leg])
				return
			assert_bool(run.world.swimmer.is_swimming()).is_false()
		stops.reverse()


# Use the actual walkable boxes so moving or rotating the bridge keeps the check useful.
func _check_dry_crossing(world: ReefWaters) -> void:
	var deck: Node = world.get_node("WestBay/BridgeDeck")
	var bay: Node = world.get_node("WestBay")
	var sheets: Array[Node] = bay.find_children("Curtains", "MeshInstance3D", true, false)
	assert_bool(sheets.is_empty()).is_false()
	for part: Node in deck.get_children():
		var plank: CollisionShape3D = part as CollisionShape3D
		if not plank or not plank.shape is BoxShape3D:
			continue
		var size: Vector3 = (plank.shape as BoxShape3D).size
		var timber := AABB(-size * 0.5, size)
		for node: Node in sheets:
			var sheet: MeshInstance3D = node as MeshInstance3D
			var relative: Transform3D = plank.global_transform.affine_inverse() * sheet.global_transform
			if not timber.intersects(relative * sheet.mesh.get_aabb()):
				continue
			for vertex: Vector3 in sheet.mesh.get_faces():
				if timber.has_point(relative * vertex):
					fail("Falling water cuts through the bridge at " + str(plank.name))
					return


# Nothing that grows in the bay stands clear of the hill, and the brook gets to the sea.
func _check_everything_is_rooted(world: HomeWaters) -> void:
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	var bay: Node = world.get_node("WestBay")
	var den: Node3D = world.get_node("TwinsDen") as Node3D
	var under_the_hut: int = 0
	var floating: int = 0
	var seen: int = 0
	for node: Node in bay.get_node("BayPlanting").get_children():
		var growth: UnderstoryPlanter = node as UnderstoryPlanter
		if growth == null:
			continue
		for plant: Dictionary in growth.heroes:
			seen += 1
			var at: Vector3 = plant["pos"]
			var slope: Vector2 = plant["slope"]
			var sink: float = plant["sink"]
			var tall: float = plant["height"]
			var model: String = plant["model"]
			var foot: float = GroundSnap.height_at(terrain, at.x, at.z) - sink
			var reach: float = BayPlanting.SPREADS[model] * tall
			for i: int in 8:
				var way: Vector2 = Vector2.from_angle(i * TAU / 8.0) * reach
				if foot + slope.dot(way) > 0.02 \
						+ GroundSnap.height_at(terrain, at.x + way.x, at.z + way.y):
					floating += 1
					break
			var indoors: Vector3 = den.to_local(Vector3(at.x, den.global_position.y, at.z))
			if absf(indoors.x) < TwinsDen.SIZE.z * 0.5 and absf(indoors.z) < TwinsDen.SIZE.x * 0.5:
				under_the_hut += 1
	assert_int(seen).is_greater(0)
	assert_int(floating).is_zero()
	assert_int(under_the_hut).is_zero()
	var brooks: Array[Node] = bay.find_children("*", "StreamWater", true, false)
	assert_int(brooks.size()).is_equal(1)
	assert_float((brooks[0] as StreamWater).bottom).is_less(0.1)
