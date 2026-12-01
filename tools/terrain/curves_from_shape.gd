extends SceneTree
## The one-off migration of the home island's formulas into things you can
## edit (#330). Run once, with the art in place (assets/third_party):
##   godot_console.exe --headless --path . --script tools/terrain/curves_from_shape.gd
## It then goes in the same commit as its output and is deleted with the
## formulas (it reads HomeIslandShape and the baked plan, which go too).
##
## What it does to scenes/props/home/home_island.tscn:
## - Lines/Paths: an [IslandPath] for each of HomeIslandShape.paths.
## - Lines/Walls: a closed [IslandWall] round each walled plot, and an open one
##   for each run of garden wall the old builder laid beside a path.
## - Lines/Stream: an [IslandStream] from the stream's points.
## - Objects/Props: the hydrangea pots at the cottage doors, where the old
##   dressing stood them.
## - Meadow: an [IslandMeadow] in place of the old Dressing node, and the
##   meadow texture painted (slot 7) where the plan had shrubs, scrub, flowers
##   and long grass, saved into the terrain's region files.
## - The cottages are put in group "cottage" and the lamps in "lamp".
## It prints how many cells of the grass carpet changed from the old baked map
## to the painted-ground rule, and paints grass back where the paint alone
## took it away.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
const DIRECTORY: String = "res://data/terrain/home_island"
const POTS: PackedScene = preload("res://scenes/props/home/hydrangea_pots.tscn")
## The names of the paths, in the order of HomeIslandShape.paths.
const PATH_NAMES: PackedStringArray = ["JettyToSummit", "ToCottage3", "Cottage2ToCottage4",
		"JettyToJettyCottage", "Cottage4ToSummit", "ToCottage5"]
## How far round each plant of the old plan the meadow is painted, in metres.
const MEADOW_REACH: float = 1.4
## A garden-wall run is thinned to a point about this often, in metres.
const WALL_POINT_EVERY: float = 1.0
## Where the old carpet map and the new rule are compared, in metres apart.
const CARPET_STEP: float = 1.0

var _ground: Terrain3D = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not IslandModelStore.has_art:
		_fail("the art isn't here (assets/third_party)")
		return
	IslandGrass.grows_by_itself = false
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate(
			PackedScene.GEN_EDIT_STATE_MAIN) as Node3D
	if island.has_node(^"Lines"):
		_fail("%s already has its Lines: the migration has been done" % ISLAND)
		return
	var plan: IslandPlan = IslandPlan.load_baked()
	if plan == null:
		_fail("there is no plan to read")
		return
	var terrain: Terrain3D = island.get_node(^"Terrain") as Terrain3D
	_ground = Terrain3D.new()
	_ground.vertex_spacing = terrain.vertex_spacing
	_ground.data_directory = terrain.data_directory
	_ground.add_to_group(GroundSnap.GROUND_GROUP)
	root.add_child(_ground)
	await process_frame

	var lines: Node3D = _plain(island, island, "Lines")
	var paths: Node3D = _plain(lines, island, "Paths")
	var walls: Node3D = _plain(lines, island, "Walls")
	_paths(paths, island)
	_plots(walls, island)
	_garden_walls(walls, island)
	_stream(lines, island)
	_pots(island)
	var painted: Vector2 = _meadow(island, plan, terrain)
	_groups(island)

	var carpet: String = await _carpet(island)
	_ground.data.save_directory(DIRECTORY)
	var packed: PackedScene = PackedScene.new()
	var packed_ok: Error = packed.pack(island)
	var saved: Error = ResourceSaver.save(packed, ISLAND)
	print("MIGRATE meadow: %d plants over %.0f m2 painted, %.3f plants a m2" % [
			painted.x, painted.y, painted.x / maxf(painted.y, 1.0)])
	print("MIGRATE carpet: " + carpet)
	print("MIGRATE pack %s, save %s" % [error_string(packed_ok), error_string(saved)])
	island.free()
	quit(0 if packed_ok == OK and saved == OK else 1)


func _fail(why: String) -> void:
	printerr("MIGRATE ERROR: " + why)
	quit(1)


func _plain(parent: Node, owned_by: Node, name: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = name
	parent.add_child(node)
	node.owner = owned_by
	return node


func _curve(node: IslandCurve, points: PackedVector3Array) -> void:
	node.curve = Curve3D.new()
	for at: Vector3 in points:
		node.curve.add_point(at)


func _paths(parent: Node3D, island: Node3D) -> void:
	for i: int in HomeIslandShape.paths.size():
		var path: IslandPath = IslandPath.new()
		path.name = PATH_NAMES[i]
		path.seed_value = 306 + i
		_curve(path, HomeIslandShape.paths[i])
		parent.add_child(path)
		path.owner = island


## A closed wall round each plot, its face just outside the plot's edge.
func _plots(parent: Node3D, island: Node3D) -> void:
	for i: int in HomeIslandShape.PLOTS.size():
		var plot: Dictionary = HomeIslandShape.PLOTS[i]
		var centre: Vector2 = plot["centre"]
		var half: Vector2 = plot["half"]
		var yaw: float = plot["yaw"]
		var level: float = GroundSnap.height_at(_ground, centre.x, centre.y)
		var wall: IslandWall = IslandWall.new()
		wall.name = plot["name"]
		wall.closed = true
		wall.seed_value = 316 + i
		var points: PackedVector3Array = PackedVector3Array()
		var reach: Vector2 = half + Vector2.ONE * DrystoneWalls.FACE_OUT
		for local: Vector2 in [Vector2(-reach.x, -reach.y), Vector2(reach.x, -reach.y),
				Vector2(reach.x, reach.y), Vector2(-reach.x, reach.y)]:
			var at: Vector2 = centre + local.rotated(-yaw)
			points.append(Vector3(at.x, level + DrystoneWalls.PROUD, at.y))
		_curve(wall, points)
		parent.add_child(wall)
		wall.owner = island


## The runs of garden wall the old builder laid beside the paths, thinned to a
## point about every metre.
func _garden_walls(parent: Node3D, island: Node3D) -> void:
	var old: DrystoneWalls = DrystoneWalls.new()
	old.recording = true
	old.ground = func(x: float, z: float) -> float:
		return GroundSnap.height_at(_ground, x, z)
	old._walls_under_gardens()
	var runs: int = 0
	for run: Dictionary in old.recorded:
		var face: PackedVector2Array = run["face"]
		var outs: PackedVector2Array = run["outs"]
		var tops: PackedFloat32Array = run["tops"]
		if face.size() < 2:
			continue
		var points: PackedVector3Array = PackedVector3Array()
		var last: Vector2 = Vector2(INF, INF)
		for i: int in face.size():
			if i == 0 or i == face.size() - 1 or face[i].distance_to(last) >= WALL_POINT_EVERY:
				points.append(Vector3(face[i].x, tops[i], face[i].y))
				last = face[i]
		var along: Vector2 = face[face.size() - 1] - face[0]
		var wall: IslandWall = IslandWall.new()
		runs += 1
		wall.name = "GardenWall%d" % runs
		wall.closed = false
		wall.seed_value = 400 + runs
		# The wall's face looks to the walkway; it holds up the bank behind.
		wall.faces = IslandWall.Holds.LEFT if outs[0].dot(along.orthogonal()) < 0.0 \
				else IslandWall.Holds.RIGHT
		_curve(wall, points)
		parent.add_child(wall)
		wall.owner = island
	print("MIGRATE garden walls: %d runs" % runs)


func _stream(parent: Node3D, island: Node3D) -> void:
	var stream: IslandStream = IslandStream.new()
	stream.name = "Stream"
	stream.seed_value = 317
	var points: PackedVector3Array = PackedVector3Array()
	for at: Vector2 in HomeIslandShape.STREAM:
		var height: float = GroundSnap.height_at(_ground, at.x, at.y)
		points.append(Vector3(at.x, 0.0 if is_nan(height) else height, at.y))
	_curve(stream, points)
	parent.add_child(stream)
	stream.owner = island


## The pots the old dressing stood at each cottage's door, as real nodes.
func _pots(island: Node3D) -> void:
	var props: Node3D = island.get_node(^"Objects/Props") as Node3D
	var made: int = 0
	for i: int in HomeIslandShape.SHELVES.size():
		var shelf: Dictionary = HomeIslandShape.SHELVES[i]
		var pos: Vector3 = shelf["pos"]
		var half: Vector2 = shelf["half"]
		var yaw: float = shelf["yaw"]
		var facing: Vector2 = Vector2(sin(yaw), cos(yaw))
		var right: Vector2 = Vector2(facing.y, -facing.x)
		for side: float in [1.0, -1.0]:
			if i == 0 and side < 0.0:
				continue
			var at: Vector2 = Vector2(pos.x, pos.z) + facing * half.y * 0.97 \
					+ right * side * IslandDressing.POT_SIDE
			if absf(GroundSnap.height_at(_ground, at.x, at.y) - pos.y) > 0.3:
				continue
			var trial: Node3D = POTS.instantiate() as Node3D
			trial.position = Vector3(at.x, pos.y, at.y)
			trial.rotation.y = yaw
			root.add_child(trial)
			GroundSnap.drop(trial, _ground, 0.03)
			var placed: Transform3D = trial.global_transform
			var keep: bool = GroundSnap.measure(trial, _ground).y > 0.0
			trial.free()
			if not keep:
				continue
			var pots: Node3D = POTS.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
			pots.name = "Pots%d%s" % [i + 1, "R" if side > 0.0 else "L"]
			props.add_child(pots)
			pots.owner = island
			pots.transform = placed
			made += 1
	print("MIGRATE pots: %d sets" % made)


## Paints the meadow slot round every shrub, scrub, flower and grass of the old
## plan, where the ground is grass, and puts the meadow node in the old
## dressing's place. Returns the plants and the area painted.
func _meadow(island: Node3D, plan: IslandPlan, terrain: Terrain3D) -> Vector2:
	var count: int = 0
	var cells: Dictionary[Vector2i, bool] = {}
	var step: float = _ground.vertex_spacing
	for spot: IslandPlanner.Spot in plan.spots():
		if not spot.kind in [IslandPlanner.Kind.SHRUB, IslandPlanner.Kind.SCRUB,
				IslandPlanner.Kind.FLOWER, IslandPlanner.Kind.GRASS]:
			continue
		count += 1
		var box: Rect2 = Rect2(spot.position.x - MEADOW_REACH, spot.position.z - MEADOW_REACH,
				MEADOW_REACH * 2.0, MEADOW_REACH * 2.0)
		for at: Vector2 in IslandCurve.vertices_in(_ground, box):
			if at.distance_to(Vector2(spot.position.x, spot.position.z)) > MEADOW_REACH:
				continue
			if _ground.data.get_control_base_id(Vector3(at.x, 0.0, at.y)) != IslandGrass.GRASS:
				continue
			IslandCurve.paint(_ground.data, at.x, at.y, IslandGrass.MEADOW)
			cells[Vector2i(roundi(at.x / step), roundi(at.y / step))] = true
	var area: float = cells.size() * step * step
	var dressing: Node = island.get_node(^"Dressing")
	island.remove_child(dressing)
	dressing.free()
	var meadow: IslandMeadow = IslandMeadow.new()
	meadow.name = "Meadow"
	meadow.per_square_metre = snappedf(float(count) / maxf(area, 1.0), 0.001)
	island.add_child(meadow)
	meadow.owner = island
	meadow.terrain = terrain
	return Vector2(count, area)


func _groups(island: Node3D) -> void:
	for shelf: Dictionary in HomeIslandShape.SHELVES:
		var shelf_name: String = shelf["name"]
		var cottage: Node = island.get_node_or_null(NodePath(shelf_name))
		if cottage != null:
			cottage.add_to_group(IslandGrass.COTTAGE_GROUP, true)
	for lamp: Node in island.get_node(^"Lamps").get_children():
		lamp.add_to_group(IslandGrass.LAMP_GROUP, true)


## Compares the old baked carpet with the new rule, with the paths, lamps and
## cottages in the tree. Where the carpet was and the paint alone takes it
## away, paints grass back. Returns what it found.
func _carpet(island: Node3D) -> String:
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	for path_node: Node in island.get_node(^"Lines/Paths").get_children():
		var copy: IslandPath = (path_node as IslandPath).duplicate() as IslandPath
		holder.add_child(copy)
	for lamp: Node in island.get_node(^"Lamps").get_children():
		var marker: Node3D = Node3D.new()
		marker.position = (lamp as Node3D).position
		marker.add_to_group(IslandGrass.LAMP_GROUP)
		holder.add_child(marker)
	for shelf: Dictionary in HomeIslandShape.SHELVES:
		var shelf_name: String = shelf["name"]
		var cottage: Node3D = island.get_node_or_null(NodePath(shelf_name)) as Node3D
		if cottage != null:
			var marker: Node3D = Node3D.new()
			marker.position = cottage.position
			marker.add_to_group(IslandGrass.COTTAGE_GROUP)
			holder.add_child(marker)
	var grass: IslandGrass = IslandGrass.new()
	grass.terrain = _ground
	holder.add_child(grass)
	await process_frame
	var old: IslandGrassMap = IslandGrassMap.load_baked()
	var report: String = ""
	for pass_index: int in 2:
		var both: int = 0
		var lost: int = 0
		var gained: int = 0
		var repainted: int = 0
		var x: float = IslandGrassMap.AREA.position.x
		while x < IslandGrassMap.AREA.end.x:
			var z: float = IslandGrassMap.AREA.position.y
			while z < IslandGrassMap.AREA.end.y:
				var was: bool = old.density(x, z) > 0.5
				var now: bool = grass.density(x, z) > 0.5
				if was and now:
					both += 1
				elif was:
					lost += 1
					# Only the paint took it away: paint grass back.
					var id: int = _ground.data.get_control_base_id(Vector3(x, 0.0, z))
					if pass_index == 0 and id != IslandGrass.GRASS and id != IslandGrass.MEADOW:
						IslandCurve.paint(_ground.data, x, z, IslandGrass.GRASS)
						repainted += 1
				elif now:
					gained += 1
				z += CARPET_STEP
			x += CARPET_STEP
		report += "pass %d: kept %d, lost %d (%.1f%%), gained %d, repainted %d; " % [
				pass_index, both, lost, 100.0 * lost / maxf(both + lost, 1), gained, repainted]
		IslandCurve._update(_ground.data)
	holder.free()
	return report
