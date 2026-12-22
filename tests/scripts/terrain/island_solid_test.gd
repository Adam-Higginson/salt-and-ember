extends IslandSolidSuite
## What stands solid on the home island (#495, #723): trees, rocks and cliff
## pieces stop you, pebbles don't, and nothing you have to walk or
## reach is closed off by it. Walked in the real scene with the real player.

const NATURE: String = "res://scenes/props/home/nature/"


func _pieces(root: Node) -> Array[IslandPiece]:
	var found: Array[IslandPiece] = []
	for node: Node in root.find_children("*", "Node3D", true, false):
		if node is IslandPiece:
			found.append(node as IslandPiece)
	return found


func _new_piece(model: String, stretch: Vector3) -> IslandPiece:
	var piece: IslandPiece = (load(NATURE + model + ".tscn") as PackedScene).instantiate() \
			as IslandPiece
	piece.scale = stretch
	auto_free(piece)
	add_child(piece)
	return piece


func test_trees_rocks_and_cliffs_are_solid_and_pebbles_are_not() -> void:
	var files: PackedStringArray = ResourceLoader.list_directory(NATURE)
	assert_int(files.size()).is_equal(18)
	for file: String in files:
		var solid: bool = not file.begins_with("pebble")
		var piece: IslandPiece = _new_piece(file.get_basename(), Vector3.ONE)
		assert_bool(_body_of(piece) != null).override_failure_message(file).is_equal(solid)


# A body wider than the model would be an invisible wall beside it.
func test_every_solid_body_stays_within_its_model() -> void:
	for file: String in ResourceLoader.list_directory(NATURE):
		var piece: IslandPiece = _new_piece(file.get_basename(), Vector3.ONE)
		var box: AABB = piece.model_box.grow(0.001)
		for point: Vector3 in piece.solid_shape:
			assert_bool(box.has_point(point)).override_failure_message(
					"%s: %s" % [file, point]).is_true()
		if piece.solid_half == Vector2.ZERO:
			continue
		var low: Vector2 = piece.solid_middle - piece.solid_half
		var high: Vector2 = piece.solid_middle + piece.solid_half
		var inside: bool = low.x >= box.position.x and low.y >= box.position.z \
				and high.x <= box.end.x and high.y <= box.end.z
		assert_bool(inside).override_failure_message(file).is_true()


# A cliff piece is solid in its own shape, stretched as the piece is.
func test_a_piece_with_a_shape_is_solid_in_that_shape() -> void:
	var stretch: Vector3 = Vector3(4.0, 12.0, 5.0)
	var piece: IslandPiece = _new_piece("cliff_a", stretch)
	assert_int(piece.solid_shape.size()).is_greater(3)
	var body: StaticBody3D = _body_of(piece)
	var points: PackedVector3Array = ((body.get_child(0) as CollisionShape3D).shape \
			as ConvexPolygonShape3D).points
	assert_int(points.size()).is_equal(piece.solid_shape.size())
	for i: int in points.size():
		assert_vector(points[i]).is_equal_approx(piece.solid_shape[i] * stretch,
				Vector3.ONE * 0.001)


# Lamp posts and pot clusters stand beside paths and doors all over the
# island: you bump into them, and the camera doesn't (#723).
func test_lamp_posts_and_pots_stop_you_but_not_the_camera() -> void:
	for path: String in ["res://scenes/props/home/lamp_post.tscn",
			"res://scenes/props/home/hydrangea_pots.tscn"]:
		var prop: Node = (load(path) as PackedScene).instantiate()
		auto_free(prop)
		var bodies: Array[Node] = prop.find_children("*", "StaticBody3D", true, false)
		assert_int(bodies.size()).override_failure_message(path).is_equal(1)
		var body: StaticBody3D = bodies[0] as StaticBody3D
		assert_int(body.collision_layer).override_failure_message(path) \
				.is_equal(IslandPiece.SOLID_LAYER)
		assert_int(body.get_child_count()).override_failure_message(path).is_greater(0)


func test_a_stretched_piece_is_stretched_in_its_shape_not_its_body() -> void:
	var piece: IslandPiece = _new_piece("rock_medium_1", Vector3(2.0, 1.0, 0.5))
	var body: StaticBody3D = _body_of(piece)
	assert_int(body.collision_layer).is_equal(IslandPiece.SOLID_LAYER)
	assert_vector(body.global_basis.get_scale()).is_equal_approx(Vector3.ONE,
			Vector3.ONE * 0.001)
	var shape: CollisionShape3D = body.get_child(0) as CollisionShape3D
	var points: PackedVector3Array = (shape.shape as ConvexPolygonShape3D).points
	var box: AABB = AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(point)
	assert_float(box.size.x).is_equal_approx(piece.solid_half.x * 4.0, 0.01)
	assert_float(box.size.z).is_equal_approx(piece.solid_half.y, 0.01)


func test_one_piece_can_be_made_to_walk_through() -> void:
	var piece: IslandPiece = _new_piece("boulders", Vector3.ONE)
	piece.walk_through = true
	assert_object(_body_of(piece)).is_null()
	piece.walk_through = false
	assert_object(_body_of(piece)).is_not_null()


func test_trees_and_rocks_cannot_be_walked_through() -> void:
	await _go_ashore()
	var terrain: Terrain3D = _world.get_node(^"Island/Terrain") as Terrain3D
	for kind: String in ["tree", "rock_medium"]:
		var blocked: int = 0
		var tried: int = 0
		for piece: IslandPiece in _pieces(_world):
			if tried == 4 or not piece.scene_file_path.get_file().contains(kind):
				continue
			var middle: Vector3 = piece.global_transform \
					* Vector3(piece.solid_middle.x, 0.0, piece.solid_middle.y)
			var from: Vector3 = middle + Vector3.LEFT * 2.5
			from.y = GroundSnap.height_at(terrain, from.x, from.z)
			var to: Vector3 = middle
			to.y = GroundSnap.height_at(terrain, to.x, to.z)
			# Only where the ground itself would let you get there.
			if is_nan(from.y) or is_nan(to.y) or from.y < 0.5 or absf(from.y - to.y) > 0.6:
				continue
			var player: Player3D = place_player_3d(_runner, from + Vector3.UP * 0.6)
			await physics_ticks(_runner, 30)
			if player.global_position.distance_to(from) > 1.2:
				continue
			tried += 1
			if not await walk_to_3d(_runner, player, to, 150, 0.1):
				blocked += 1
			elif kind == "rock_medium":
				# Reaching the centre in XZ can mean a climb. Let the mantle finish
				# and verify the actual rock is directly beneath the boots.
				await physics_ticks(_runner, 30)
				var feet: Vector3 = player.global_position
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
						feet + Vector3.UP * 0.12, feet - Vector3.UP * 0.12,
						player.collision_mask, [player.get_rid()])
				var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
				if player.is_on_floor() and hit.get("collider") == _body_of(piece):
					blocked += 1
		assert_int(tried).is_greater(0)
		assert_int(blocked).override_failure_message(
				"%s: blocked or climbed %d of %d" % [kind, blocked, tried]).is_equal(tried)


func test_nothing_you_walk_to_or_use_is_inside_something_solid() -> void:
	await _go_ashore()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.05
	query.shape = ball
	query.collision_mask = IslandPiece.SOLID_LAYER
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var spots: Array[Node3D] = []
	for node: Node in _world.find_children("*", "Node3D", true, false):
		# A KeepClear marks a rock the rowboat steers round, not a place you go.
		if (node is Marker3D and not node is KeepClear) or node is Interactable3D:
			spots.append(node as Node3D)
	assert_int(spots.size()).is_greater(20)
	var buried: PackedStringArray = []
	for spot: Node3D in spots:
		query.transform = Transform3D(Basis.IDENTITY, spot.global_position + Vector3.UP * 0.6)
		var hits: Array[Dictionary] = space.intersect_shape(query, 1)
		if not hits.is_empty():
			var body: Node = instance_from_id(int(str(hits[0]["collider_id"]))) as Node
			buried.append("%s in %s" % [_world.get_path_to(spot),
					_world.get_path_to(body.get_parent())])
	assert_array(buried).override_failure_message("\n".join(buried)).is_empty()


func test_no_solid_stands_on_the_middle_of_a_path() -> void:
	await _go_ashore()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.6
	query.shape = ball
	query.collision_mask = IslandPiece.SOLID_LAYER
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var blocked: Dictionary = {}
	for node: Node in _world.get_node(^"Island/Lines/Paths").get_children():
		var path: Path3D = node as Path3D
		var at: float = 0.0
		while at < path.curve.get_baked_length():
			var on: Vector3 = path.to_global(path.curve.sample_baked(at))
			at += 0.25
			query.transform = Transform3D(Basis.IDENTITY, on + Vector3.UP * 0.9)
			for hit: Dictionary in space.intersect_shape(query, 8):
				var body: Node = instance_from_id(int(str(hit["collider_id"]))) as Node
				blocked["%s on %s" % [body.get_parent().name, path.name]] = on.snappedf(0.1)
	assert_dict(blocked).override_failure_message(str(blocked)).is_empty()


func test_the_hideout_entrance_allows_an_approach_and_a_jump_but_stop_at_the_back() -> void:
	await _go_ashore()
	var terrain: Terrain3D = _world.get_node(^"Island/Terrain") as Terrain3D
	var building: Node3D = _world.get_node(^"ShrineWood/Hideout") as Node3D
	var start: Vector3 = building.to_global(Vector3(0.35, 0.0, 2.2))
	start.y = maxf(start.y, GroundSnap.height_at(terrain, start.x, start.z))
	var player: Player3D = place_player_3d(_runner, start + Vector3.UP * 0.2)
	await physics_ticks(_runner, 30)
	var goal: Vector3 = building.to_global(Vector3(0.35, 0.0, 0.1))
	assert_bool(await walk_to_3d(_runner, player, goal, 100, 0.2)).is_true()
	_runner.simulate_action_press("jump")
	await physics_ticks(_runner, 5)
	_runner.simulate_action_release("jump")
	assert_bool(player.jumping).is_true()
	await physics_ticks(_runner, 55)
	assert_bool(player.is_on_floor()).is_true()
	var behind: Vector3 = building.to_global(Vector3(0.35, 0.0, -2.4))
	assert_bool(await walk_to_3d(_runner, player, behind, 120, 0.2)).is_false()
