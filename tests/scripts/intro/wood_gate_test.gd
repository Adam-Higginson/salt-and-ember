extends GameTestSuite
## The wood stays closed even from the stream, the far meadow or a drop
## from above. Unlocking with the key must survive a save and a fresh start.

const HOME: PackedScene = preload("res://scenes/prototype/intro/home_waters.tscn")


func after_test() -> void:
	Game.pockets.reset()
	Game.dialogue.reset()


func test_the_whole_wood_is_closed_until_the_saved_opening() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	var home: HomeWaters = HOME.instantiate() as HomeWaters
	home.title.enabled = true
	auto_free(home)
	var runner: GdUnitSceneRunner = scene_runner(home)
	hold_islanders_still(home)
	await physics_ticks(runner, 5)
	var field: IslandPath = home.get_node(^"Island/Lines/Paths/ToRunnerField") as IslandPath
	var trail: PackedVector3Array = field.world_points()
	var player: Player3D = place_player_3d(runner, trail[-2] + Vector3.UP * 0.35)
	await physics_ticks(runner, 25)
	player.controls_enabled = true
	var saved: Dictionary = Game.pockets.to_dict()
	var through: bool = await walk_to_3d(runner, player, trail[-1], 90, 0.3)
	assert_bool(through).is_false()
	var gate: Node3D = home.get_node(^"ShrineWood/WoodGate") as Node3D
	assert_float(player.global_position.z).is_less(gate.global_position.z)
	# Sweep at cliff height and below the footings. Exclude tree trunks and
	# other solids as we meet them so they cannot mask any gap in the ring.
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var path: Path3D = home.get_node(^"ShrineWood/WayToTheShrine") as Path3D
	var middle: int = floori(path.curve.point_count * 0.5)
	var centre: Vector3 = path.to_global(path.curve.get_point_position(middle))
	var boundary: StaticBody3D = gate.get_node(^"Boundary") as StaticBody3D
	var ignored: Array[RID] = []
	for height: float in [1.0, 50.0]:
		centre.y = height
		for angle: int in 360:
			var end: Vector3 = centre + Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle)) * 80.0
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					centre, end, player.collision_mask & IslandPiece.SOLID_LAYER, ignored)
			var hit: Dictionary = space.intersect_ray(ray)
			while not hit.is_empty() and hit.get("collider") != boundary:
				var obstacle: RID = hit["rid"]
				ignored.append(obstacle)
				ray.exclude = ignored
				hit = space.intersect_ray(ray)
			assert_bool(hit.get("collider") == boundary).override_failure_message(
					"Gap at %d degrees, height %s" % [angle, height]).is_true()
			if hit.is_empty():
				return
	var reach: Interactable3D = gate.get_node(^"Reach") as Interactable3D
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") as InteractionDetector3D
	player.face_towards(reach.global_position)
	await physics_ticks(runner, 5)
	assert_object(detector.focused).is_same(reach)
	assert_bool(detector.try_interact()).is_true()
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	assert_bool(player.toolbar.add(ItemInstance.new(preload("res://data/items/crab.tres")))).is_true()
	Game.dialogue.set_flag(&"has_old_woodland_key")
	assert_bool(player.toolbar.has_item(Pockets.WOODLAND_KEY)).is_true()
	assert_bool(detector.try_use()).is_false()
	reach.use(player)
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	assert_int(boundary.collision_layer).is_not_equal(0)
	for slot: int in Toolbar.SLOT_COUNT:
		var item: ItemInstance = player.toolbar.get_item(slot)
		if item != null and item.item.id == Pockets.WOODLAND_KEY:
			player.toolbar.select(slot)
	assert_bool(detector.try_interact()).is_true()
	assert_bool(Game.dialogue.is_set(&"home_wood_unlocked")).is_false()
	assert_bool(detector.try_use()).is_true()
	assert_bool(player.toolbar.has_item(Pockets.WOODLAND_KEY)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_wood_unlocked")).is_true()
	var open: Dictionary = Game.pockets.to_dict()
	await physics_ticks(runner, 1)
	assert_int(boundary.collision_layer).is_not_equal(0)
	# Restoring while it swings must cancel the pending opening.
	Game.pockets.restore(saved)
	await physics_ticks(runner, 3)
	assert_bool(await walk_to_3d(runner, player, trail[-1], 60, 0.3)).is_false()
	Game.pockets.restore(open)
	assert_int(boundary.collision_layer).is_equal(0)
	await physics_ticks(runner, 3)
	assert_bool(await walk_to_3d(runner, player, trail[-1], 120, 0.3)).is_true()
	Game.pockets.restore(saved)
	await physics_ticks(runner, 24)
	assert_float(player.global_position.z).is_less(gate.global_position.z)
	assert_bool(player.is_on_floor()).is_true()
	reach.use(player)
	for tick: int in 300:
		if boundary.collision_layer == 0:
			break
		await physics_ticks(runner, 1)
	assert_int(boundary.collision_layer).is_equal(0)
	assert_bool(await walk_to_3d(runner, player, trail[-1], 120, 0.3)).is_true()


func test_tess_returns_to_the_beans_between_the_shop_and_the_landing() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	var home: HomeWaters = HOME.instantiate() as HomeWaters
	auto_free(home)
	var runner: GdUnitSceneRunner = scene_runner(home)
	hold_islanders_still(home)
	await physics_ticks(runner, 3)
	var tess: Crewmate = home.get_node(^"Islanders/Neighbours/Tess") as Crewmate
	var gate: Node3D = home.get_node(^"ShrineWood/WoodGate") as Node3D
	var field: Vector3 = tess.global_position
	assert_float(field.distance_to(gate.global_position)).is_less(5.0)
	var dot: Islander = home.get_node(^"Islanders/Neighbours/Dot/Routine") as Islander
	assert_object(dot.errand).is_null()
	Game.dialogue.set_flag(&"home_notice")
	assert_object(dot.errand).is_not_null()
	var shop: Vector3 = tess.global_position
	assert_float(shop.distance_to(field)).is_greater(5.0)
	var baking: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.set_flag(&"home_reported")
	assert_vector(tess.global_position).is_equal_approx(field, Vector3.ONE * 0.05)
	Game.dialogue.restore(baking)
	assert_vector(tess.global_position).is_equal_approx(shop, Vector3.ONE * 0.05)
