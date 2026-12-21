extends RefCounted
## Walk the established paths. Retrace the mill bridge to the stair fork,
## then take the bean field route and omit the spur to the hideout.


static func to_stone(world: Node3D) -> PackedVector3Array:
	var road: Path3D = world.get_node(^"NellsWay") as Path3D
	var path: PackedVector3Array = _points(road).slice(6, 12)
	path.reverse()
	var paths: Node = world.get_node(^"Island/Lines/Paths")
	var stairs: IslandPath = paths.get_node(^"JettyToSummit") as IslandPath
	var fork: PackedVector3Array = _points(paths.get_node(^"ToCottage5") as Path3D)
	# The handles cut across the bank at the hairpin. Follow the actual treads
	# between the mill road and the cottage fork.
	var steps: Curve3D = Curve3D.new()
	for point: Vector3 in stairs.line().points:
		steps.add_point(point)
	var along: float = steps.get_closest_offset(path[-1]) + 1.0
	var end: float = steps.get_closest_offset(fork[0])
	while along < end - 0.5:
		path.append(steps.sample_baked(along))
		along += 1.0
	path.append_array(fork)
	path.append_array(_points(paths.get_node(^"ToRunnerBridge") as Path3D).slice(1))
	path.append((world.get_node(^"Island/RunnerBridge") as Node3D).global_position)
	path.append_array(_points(paths.get_node(^"ToRunnerField") as Path3D).slice(0, 4))
	var gate: Node3D = world.get_node(^"ShrineWood/WoodGate") as Node3D
	path.append(gate.to_global(Vector3(1.25, 0, 0)))
	var wood: Path3D = world.get_node(^"ShrineWood/WayToTheShrine") as Path3D
	var way: PackedVector3Array = _points(wood)
	path.append_array(way.slice(2, 4))
	path.append_array(way.slice(10))
	return path


static func _points(path: Path3D) -> PackedVector3Array:
	var points: PackedVector3Array = []
	for i: int in path.curve.point_count:
		points.append(path.to_global(path.curve.get_point_position(i)))
	return points

