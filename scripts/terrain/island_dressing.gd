class_name IslandDressing
extends Node3D
## What dresses the home island (#260): trees, shrubs, flowers, long grass and
## loose rocks from the Quaternius Stylized Nature kit, and drystone walls
## below the cottages and along the path. [IslandPlanner] works out where
## everything goes from the terrain's own heights (so it follows any change
## to the heightmap and nothing hovers or sinks), [IslandPlants] draws the
## plants in a few dozen draw calls, and the walls are dropped onto the
## ground with [GroundSnap]. Without the art it draws plain stand-ins. Turn
## it all off with [member enabled].

## Where the ground is read from.
@export var terrain: Terrain3D = null
## Whether to build the stand-ins.
@export var enabled: bool = true
## The stone texture the walls are boxed in.
@export var wall_material: Material = null

## How far each piece is sunk below the lowest ground under it, so no edge
## shows a gap on a slope.
const SINK: float = 0.12
## The hydrangea pots set against each cottage's front wall.
const POTS: PackedScene = preload("res://scenes/props/home/hydrangea_pots.tscn")
## How far to each side of its door a cottage's pots stand, in metres.
const POT_SIDE: float = 1.9
## The tallest a retaining wall gets, in metres.
const WALL_MAX_HEIGHT: float = 3.0
## Walls along the path: how far from its middle they stand (past its edge),
## how long each piece is, how far the ground must fall away to need one, the
## tallest one built, and the most length of them in all.
const PATH_WALL_REACH: float = 1.95
const PATH_WALL_PIECE: float = 3.2
const PATH_WALL_DROP: float = 0.2
const PATH_WALL_MAX_HEIGHT: float = 2.6
const PATH_WALL_LENGTH: float = 120.0
## How high a path wall stands above the path: low, a drystone edge to lean on.
const PATH_WALL_TOP: float = 0.5
## Stone steps where the path climbs (#273): wherever a stretch is steeper
## than [constant STEP_FROM] degrees it is laid as steps this deep (the
## tread) and as wide as the path's stones, each riser rising what the slope
## does over one tread.
const STEP_FROM: float = 9.0
const STEP_TREAD: float = 0.4
const STEP_WIDTH: float = 1.9
const STEP_PROUD: float = 0.1
## How far a prop's base is sunk below the lowest ground under it (#281).
const PROP_SINK: float = 0.04

## The plants, once built.
var plants: IslandPlants = null

var _shape: HomeIslandShape = HomeIslandShape.new()


func _ready() -> void:
	if enabled and terrain != null:
		_build()


func _build() -> void:
	# The plan the terrain's build tool baked, if there is one (planning
	# afresh takes a couple of seconds on the grown island).
	var baked: IslandPlan = IslandPlan.load_baked()
	var plan: Array[IslandPlanner.Spot] = baked.spots() if baked != null \
			else IslandPlanner.new(_ground).plan()
	plants = IslandPlants.new()
	plants.name = "Plants"
	add_child(plants)
	plants.populate(plan)
	_props_from(plan)
	for i: int in range(1, HomeIslandShape.SHELVES.size()):
		_wall_below(i)
	_walls_along_paths()
	_steps_up_the_paths()
	_pots_at_the_doors()


## A drystone retaining wall (a box) along the downhill edge of shelf
## [param index]: its top just above the shelf, its foot reaching down to the
## lowest ground under it.
func _wall_below(index: int) -> void:
	var shelf: Dictionary = HomeIslandShape.SHELVES[index]
	var pos: Vector3 = shelf["pos"]
	var half: Vector2 = shelf["half"]
	var downhill: Vector2 = Vector2(
			_ground(pos.x - 1.0, pos.z) - _ground(pos.x + 1.0, pos.z),
			_ground(pos.x, pos.z - 1.0) - _ground(pos.x, pos.z + 1.0))
	# Heading away from the middle of the island if the shelf is flat.
	if downhill.length() < 0.01:
		downhill = Vector2(pos.x, pos.z) - HomeIslandShape.CENTRE
	downhill = downhill.normalized()
	var at: Vector2 = Vector2(pos.x, pos.z) + downhill * (maxf(half.x, half.y) \
			+ HomeIslandShape.SHELF_MARGIN)
	if is_nan(_ground(at.x, at.y)):
		return
	var wall: MeshInstance3D = MeshInstance3D.new()
	wall.name = "Wall%d" % (index + 1)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(7.0, 1.0, 0.6)
	wall.mesh = mesh
	wall.material_override = wall_material
	wall.position = Vector3(at.x, pos.y, at.y)
	wall.rotation.y = atan2(-downhill.y, downhill.x) + PI * 0.5
	add_child(wall)
	# Stretch it down to the lowest ground along it, so its foot meets the
	# bank all the way along, then stand it there.
	var lowest: float = GroundSnap.ground_under(terrain, GroundSnap.footprint(wall)).x
	var top: float = pos.y + 0.6
	if top - lowest + SINK > WALL_MAX_HEIGHT:
		# Too tall a bank for a wall: leave the rock showing instead.
		wall.free()
		return
	mesh.size.y = maxf(top - lowest + SINK, 0.8)
	wall.position.y = top - mesh.size.y * 0.5
	GroundSnap.drop(wall, terrain, SINK)


## The plan's props (#281): crates, barrels, rope and tools by the doors and
## the jetty, driftwood and rope on the coves. Each is its own scene (its
## Meshy model, or a greybox without the art), stood on the ground with
## [GroundSnap]: crates and barrels upright, rope, tools and driftwood
## leaning to the slope they lie on.
func _props_from(plan: Array[IslandPlanner.Spot]) -> void:
	var count: int = 0
	for spot: IslandPlanner.Spot in plan:
		if spot.kind != IslandPlanner.Kind.PROP:
			continue
		var scene: PackedScene = load(spot.model) as PackedScene
		if scene == null:
			continue
		var prop: Node3D = scene.instantiate() as Node3D
		count += 1
		prop.name = "Prop%d" % count
		prop.position = spot.position
		prop.rotation.y = spot.yaw
		prop.scale = Vector3.ONE * spot.size
		add_child(prop)
		# Crates and barrels stand upright; low things (rope, a can, wood)
		# lie on the slope.
		GroundSnap.drop(prop, terrain, PROP_SINK, not spot.model in IslandModels.UPRIGHT_PROPS)


## Hydrangea pots against the wall on either side of every cottage's door (the
## jetty cottage already has a set on one side, from its own scene).
func _pots_at_the_doors() -> void:
	for i: int in HomeIslandShape.SHELVES.size():
		var shelf: Dictionary = HomeIslandShape.SHELVES[i]
		var pos: Vector3 = shelf["pos"]
		var half: Vector2 = shelf["half"]
		var yaw: float = shelf["yaw"]
		var facing: Vector2 = Vector2(sin(yaw), cos(yaw))
		var right: Vector2 = Vector2(facing.y, -facing.x)
		for side: float in [1.0, -1.0]:
			# The jetty cottage's own pots stand on its -right side.
			if i == 0 and side < 0.0:
				continue
			var at: Vector2 = Vector2(pos.x, pos.z) + facing * half.y * 0.97 + right * side * POT_SIDE
			# Only where the ground is level with the doorstep.
			if absf(_ground(at.x, at.y) - pos.y) > 0.3:
				continue
			var pots: Node3D = POTS.instantiate() as Node3D
			pots.name = "Pots%d%s" % [i + 1, "R" if side > 0.0 else "L"]
			pots.position = Vector3(at.x, pos.y, at.y)
			pots.rotation.y = yaw
			add_child(pots)
			GroundSnap.drop(pots, terrain, 0.03)


## Retaining walls on the downhill side of the path wherever the ground falls
## away from it, a piece at a time, so the path runs along a built-up edge.
## Never in front of a door, and only as long as [constant PATH_WALL_LENGTH].
func _walls_along_paths() -> void:
	var built: float = 0.0
	var doors: Array[Vector2] = IslandPlanner.doors()
	var count: int = 0
	for path: PackedVector3Array in HomeIslandShape.paths:
		for i: int in path.size() - 1:
			var a: Vector2 = Vector2(path[i].x, path[i].z)
			var b: Vector2 = Vector2(path[i + 1].x, path[i + 1].z)
			var steps: int = ceili(a.distance_to(b) / PATH_WALL_PIECE)
			var along: Vector2 = (b - a).normalized()
			for step: int in steps:
				var t: float = (step + 0.5) / steps
				var mid: Vector2 = a.lerp(b, t)
				var path_height: float = lerpf(path[i].y, path[i + 1].y, t)
				for side: float in [1.0, -1.0]:
					var at: Vector2 = mid + along.orthogonal() * side * PATH_WALL_REACH
					if built >= PATH_WALL_LENGTH or path_height - _ground(at.x, at.y) < PATH_WALL_DROP:
						continue
					if _too_near_a_door(at, doors) or _on_another_leg(at, along, a.distance_to(b) / steps):
						continue
					count += 1
					if _wall_piece(at, along, path_height + PATH_WALL_TOP, count, a.distance_to(b) / steps):
						built += a.distance_to(b) / steps


## Stone steps (blocks, one MultiMesh) up every stretch of path steeper than
## [constant STEP_FROM] degrees (#273): each step's top is the path's height
## at its far edge, so the flight sits on the path's ramp with its risers
## facing downhill, and its block reaches down into the ground.
func _steps_up_the_paths() -> void:
	var transforms: Array[Transform3D] = step_transforms()
	if transforms.is_empty():
		return
	var block: BoxMesh = BoxMesh.new()
	block.size = Vector3.ONE
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = block
	multi.instance_count = transforms.size()
	for i: int in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var steps: MultiMeshInstance3D = MultiMeshInstance3D.new()
	steps.name = "Steps"
	steps.multimesh = multi
	steps.material_override = wall_material
	add_child(steps)


## Where every step goes: a unit box scaled to the step (across, up, along)
## and turned along the path.
static func step_transforms() -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	var steepest: float = tan(deg_to_rad(STEP_FROM))
	for path: PackedVector3Array in HomeIslandShape.paths:
		for i: int in path.size() - 1:
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			var run: float = Vector2(b.x - a.x, b.z - a.z).length()
			if run < 0.01 or absf(b.y - a.y) / run < steepest:
				continue
			# Climbing from the lower end to the higher.
			var low: Vector3 = a if a.y < b.y else b
			var high: Vector3 = b if a.y < b.y else a
			var along: Vector2 = Vector2(high.x - low.x, high.z - low.z) / run
			var count: int = maxi(roundi(run / STEP_TREAD), 1)
			var tread: float = run / count
			var rise: float = (high.y - low.y) / count
			var yaw: float = atan2(along.x, along.y)
			for k: int in count:
				var middle: Vector2 = Vector2(low.x, low.z) + along * tread * (k + 0.5)
				# A few centimetres proud, so no step is lost in the ramp under it.
				var top: float = low.y + rise * (k + 1) + STEP_PROUD
				var depth: float = rise + 0.45
				var basis: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(
						Vector3(STEP_WIDTH, depth, tread + 0.04))
				found.append(Transform3D(basis, Vector3(middle.x, top - depth * 0.5, middle.y)))
	return found


## Whether a wall piece centred at [param at], running along [param along]
## for [param length] metres, would stand on the walkway of another stretch
## of path (where the path doubles back on itself, or a branch meets it).
func _on_another_leg(at: Vector2, along: Vector2, length: float) -> bool:
	for t: float in [-0.5, 0.0, 0.5]:
		var point: Vector2 = at + along * length * t
		if _shape.path_at(point.x, point.y).x < PATH_WALL_REACH - 0.2:
			return true
	return false


func _too_near_a_door(at: Vector2, doors: Array[Vector2]) -> bool:
	for door: Vector2 in doors:
		if door.distance_to(at) < 4.5:
			return true
	return false


## One piece of path wall centred at [param at], running along [param along],
## its top at [param top]; false if the bank is too tall for a wall.
func _wall_piece(at: Vector2, along: Vector2, top: float, index: int, length: float) -> bool:
	var wall: MeshInstance3D = MeshInstance3D.new()
	wall.name = "PathWall%d" % index
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(length + 0.15, 1.0, 0.5)
	wall.mesh = mesh
	wall.material_override = wall_material
	wall.position = Vector3(at.x, top - 0.5, at.y)
	wall.rotation.y = atan2(-along.y, along.x)
	add_child(wall)
	var under: Vector2 = GroundSnap.ground_under(terrain, GroundSnap.footprint(wall))
	var lowest: float = under.x
	# Never lower than the highest ground along it, so no end is buried.
	top = maxf(top, under.y + 0.12)
	if is_nan(lowest) or top - lowest + SINK > PATH_WALL_MAX_HEIGHT:
		wall.free()
		return false
	mesh.size.y = maxf(top - lowest + SINK, 0.6)
	wall.position.y = top - mesh.size.y * 0.5
	GroundSnap.drop(wall, terrain, SINK)
	return true


func _ground(x: float, z: float) -> float:
	return terrain.data.get_height(Vector3(x, 0.0, z))


func _flat(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.95
	return material
