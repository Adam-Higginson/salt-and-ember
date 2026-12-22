extends IslandSolidSuite
## The whole errand on foot, among everything solid: from the boat up to the
## chain and back.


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
