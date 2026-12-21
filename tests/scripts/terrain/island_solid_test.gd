extends GameTestSuite
## What stands solid on the home island (#495, #723): trees, rocks and cliff
## pieces stop you, pebbles don't, and nothing you have to walk or
## reach is closed off by it. Walked in the real scene with the real player.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
const NATURE: String = "res://scenes/props/home/nature/"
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


func _pieces(root: Node) -> Array[IslandPiece]:
	var found: Array[IslandPiece] = []
	for node: Node in root.find_children("*", "Node3D", true, false):
		if node is IslandPiece:
			found.append(node as IslandPiece)
	return found


func _body_of(piece: IslandPiece) -> StaticBody3D:
	for child: Node in piece.get_children(true):
		if child is StaticBody3D:
			return child as StaticBody3D
	return null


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


func test_outward_paths_stay_walkable_with_solids() -> void:
	await _compare_paths(false)


func test_return_paths_stay_walkable_with_solids() -> void:
	await _compare_paths(true)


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


# The ground [param from]'s height up or down a step, or NAN: what you could
# stand on there, the jetty's boards as well as the hill.
func _footing(space: PhysicsDirectSpaceState3D, x: float, z: float, from: float) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(x, from + 0.7, z), Vector3(x, from - 0.7, z), 1)
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		return NAN
	var normal: Vector3 = hit["normal"]
	var at: Vector3 = hit["position"]
	if normal.y < 0.72:
		return NAN
	return at.y


# A way on foot from [param from] to within [param reach] of [param to], found
# over a half-metre grid: ground no steeper than you can climb, with room for
# your body among everything solid. Empty if there is none.
func _way(from: Vector3, to: Vector3, reach: float, banned: Array[Vector2i]) -> Array[Vector3]:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.2
	var room: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	room.shape = body
	room.collision_mask = 1 | IslandPiece.SOLID_LAYER
	room.exclude = [(_runner.find_child("Player") as Player3D).get_rid()]
	var start: Vector2i = Vector2i(roundi(from.x * 2.0), roundi(from.z * 2.0))
	var came: Dictionary[Vector2i, Vector2i] = {start: start}
	var heights: Dictionary[Vector2i, float] = {start: from.y}
	var open: Array[Vector2i] = [start]
	var head: int = 0
	while head < open.size() and head < 60000:
		var cell: Vector2i = open[head]
		head += 1
		var here: float = heights[cell]
		if Vector2(cell.x * 0.5 - to.x, cell.y * 0.5 - to.z).length() < reach \
				and absf(here - to.y) < 2.5:
			var way: Array[Vector3] = []
			while cell != start:
				way.push_front(Vector3(cell.x * 0.5, heights[cell], cell.y * 0.5))
				cell = came[cell]
			# Already there counts: never empty once found.
			way.push_front(from)
			return way
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if came.has(next) or banned.has(next):
				continue
			var height: float = _footing(space, next.x * 0.5, next.y * 0.5, here)
			if is_nan(height) or absf(height - here) > 0.45:
				continue
			# Raised clear of the slope under it.
			room.transform = Transform3D(Basis.IDENTITY,
					Vector3(next.x * 0.5, height + 1.05, next.y * 0.5))
			if not space.intersect_shape(room, 1).is_empty():
				continue
			came[next] = cell
			heights[next] = height
			open.append(next)
	return []


# Walks to within 1.6 m of [param goal], finding another way round a spot the
# ground won't let you over, as you would.
func _walk_to_stop(player: Player3D, goal: Vector3) -> bool:
	var flat: Vector2 = Vector2(goal.x - player.global_position.x, goal.z - player.global_position.z)
	# Near enough: walk straight at it first.
	if flat.length() < 12.0 and await walk_to_3d(_runner, player, goal, 240, 1.6):
		return true
	var banned: Array[Vector2i] = []
	for attempt: int in 12:
		var way: Array[Vector3] = _way(player.global_position, goal, 1.6, banned)
		if way.is_empty():
			return false
		var got: bool = true
		for i: int in range(2, way.size() + 2, 3):
			var next: Vector3 = way[mini(i, way.size() - 1)]
			if not await walk_to_3d(_runner, player, next, 120, 0.45):
				banned.append(Vector2i(roundi(next.x * 2.0), roundi(next.z * 2.0)))
				got = false
				break
		if got:
			return true
	return false


# Points every 4 m up the ridge, from the end of the path [param path_name]
# nearest [param from] to its other end.
func _along(path_name: String, from: Vector3) -> Array[Vector3]:
	var path: Path3D = _world.get_node("Island/Lines/Paths/" + path_name) as Path3D
	var found: Array[Vector3] = []
	var length: float = path.curve.get_baked_length()
	var at: float = 0.0
	while at < length:
		found.append(path.to_global(path.curve.sample_baked(at)))
		at += 4.0
	found.append(path.to_global(path.curve.sample_baked(length)))
	if found[-1].distance_to(from) < found[0].distance_to(from):
		found.reverse()
	return found


# The chain is at the top: you get there by the ridge path, and come back
# down it, and the jetty path to the head of the jetty.
func test_the_errand_can_still_be_walked_from_the_boat_to_the_chain_and_back() -> void:
	await _go_ashore()
	var player: Player3D = _runner.find_child("Player") as Player3D
	await physics_ticks(_runner, 30)
	var goals: Array[Vector3] = []
	for mark: StringName in [&"twin", &"fisherman", &"gardener"]:
		goals.append(QuestGuide.find_target(_world.get_tree(), mark).global_position)
	var up: Array[Vector3] = _along("Cottage2ToCottage4", goals[-1])
	up.append_array(_along("Cottage4ToSummit", up[-1]))
	var down: Array[Vector3] = up.duplicate()
	down.reverse()
	goals.append_array(up)
	var chain: Node3D = _world.find_children("*", "SummitChain", true, false)[0] as Node3D
	goals.append(chain.global_position)
	goals.append_array(down)
	# Only the lower stretch of that path: from where the ridge met it, down.
	var boat: Vector3 = QuestGuide.find_target(_world.get_tree(), &"boat").global_position
	var jetty: Array[Vector3] = _along("JettyToSummit", boat)
	var meets: int = 0
	for i: int in jetty.size():
		if jetty[i].distance_to(down[-1]) < jetty[meets].distance_to(down[-1]):
			meets = i
	var last: Array[Vector3] = jetty.slice(0, meets)
	last.reverse()
	goals.append_array(last)
	for i: int in goals.size():
		var got: bool = await _walk_to_stop(player, goals[i])
		assert_bool(got).override_failure_message("can't get to goal %d/%d %s: stopped at %s"
				% [i, goals.size(), goals[i], player.global_position]).is_true()
		if not got:
			return
	# Back to the head of the jetty. The boards below it can be walked up but
	# not down, with or without anything solid, so the walk ends here.
	var pier: Node3D = _world.get_node(^"Island/Jetty") as Node3D
	var head: Vector3 = pier.global_position + Vector3(0.0, 1.5, 7.5)
	var back: bool = await _walk_to_stop(player, head)
	assert_bool(back).override_failure_message("can't get back to the jetty: at %s"
			% player.global_position).is_true()


func test_both_entrances_allow_an_approach_and_a_jump_but_stop_at_the_back() -> void:
	await _go_ashore()
	var terrain: Terrain3D = _world.get_node(^"Island/Terrain") as Terrain3D
	for site: String in ["Hideout", "Shrine"]:
		var parent: String = "ShrineWood/" if site == "Hideout" else "LongWay/"
		var building: Node3D = _world.get_node(parent + site) as Node3D
		var start: Vector3 = building.to_global(Vector3(0.35, 0.0, 2.2))
		start.y = maxf(start.y, GroundSnap.height_at(terrain, start.x, start.z))
		var player: Player3D = place_player_3d(_runner, start + Vector3.UP * 0.2)
		await physics_ticks(_runner, 30)
		var front: float = 0.1 if site == "Hideout" else 0.95
		var goal: Vector3 = building.to_global(Vector3(0.35, 0.0, front))
		assert_bool(await walk_to_3d(_runner, player, goal, 100, 0.2)).is_true()
		_runner.simulate_action_press("jump")
		await physics_ticks(_runner, 5)
		_runner.simulate_action_release("jump")
		assert_bool(player.jumping).is_true()
		await physics_ticks(_runner, 55)
		assert_bool(player.is_on_floor()).is_true()
		var behind: Vector3 = building.to_global(Vector3(0.35, 0.0, -2.4))
		assert_bool(await walk_to_3d(_runner, player, behind, 120, 0.2)).is_false()
