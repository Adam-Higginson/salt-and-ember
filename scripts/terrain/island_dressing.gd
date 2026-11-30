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
const PATH_WALL_DROP: float = 0.9
const PATH_WALL_MAX_HEIGHT: float = 2.6
const PATH_WALL_LENGTH: float = 120.0
## How high a path wall stands above the path: low, a drystone edge to lean on.
const PATH_WALL_TOP: float = 0.5
## Walls holding back a bank beside the path (#306): how far from the
## path's middle they stand, how far the bank must rise just behind them to
## need one, and the tallest they get (0.45 to 0.75 m in the reference).
const BANK_WALL_REACH: float = 1.15
const BANK_WALL_FROM: float = 0.5
const BANK_WALL_TOP: float = 0.75
## Stone steps where the path climbs (#273): where and how tall each is comes
## from the walked paths ([PathLine], #306). They are this wide (the
## walkway's width), and stand this far proud of the ramp under them.
const STEP_WIDTH: float = 1.5
const STEP_PROUD: float = 0.1
## What the paths' stones are drawn with (#306).
const STONE_MATERIAL: Material = preload("res://assets/placeholder/materials/path_stone.tres")
## How far a prop's base is sunk below the lowest ground under it (#281).
const PROP_SINK: float = 0.04

## The plants, once built.
var plants: IslandPlants = null

var _shape: HomeIslandShape = HomeIslandShape.shared()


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
	if _blocks_a_path(wall):
		# The path runs here now (#306): the bank is laid for it instead.
		wall.free()
		return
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
			# Not against a path's bank, half buried in it (#306).
			if GroundSnap.measure(pots, terrain).y <= 0.0:
				pots.free()


## Retaining walls a piece at a time (#306): on the downhill side only where
## the ground really falls away past the path's rounded shoulder, and on the
## uphill side where a bank still rises steeply beside the walkway (where two
## stretches of a zig-zag pass close, or beside rock), as in the reference: a
## wall with a reason to be there, not a kerb all the way. Never in front of a
## door, and only as long as [constant PATH_WALL_LENGTH].
func _walls_along_paths() -> void:
	var built: float = 0.0
	var doors: Array[Vector2] = IslandPlanner.doors()
	var count: int = 0
	for path: PackedVector3Array in HomeIslandShape.walked(2.0):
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
					if built >= PATH_WALL_LENGTH:
						continue
					var at: Vector2 = mid + along.orthogonal() * side * PATH_WALL_REACH
					var top: float = path_height + PATH_WALL_TOP
					var drop: float = path_height - _ground(at.x, at.y)
					if drop < PATH_WALL_DROP:
						# Not falling away: is the bank rising steeply instead?
						at = mid + along.orthogonal() * side * BANK_WALL_REACH
						var behind: Vector2 = at + along.orthogonal() * side * 0.6
						var rise: float = _ground(behind.x, behind.y) - path_height
						if rise < BANK_WALL_FROM:
							continue
						top = path_height + minf(rise, BANK_WALL_TOP)
					if _too_near_a_door(at, doors) or _on_another_leg(at, along, a.distance_to(b) / steps,
							at.distance_to(mid)):
						continue
					count += 1
					if _wall_piece(at, along, top, count, a.distance_to(b) / steps):
						built += a.distance_to(b) / steps


## The paths' stones (#273, #306): the steps in the flights the walked paths
## lay, stepping stones on the landings and pebbles along the edges, as
## irregular rounded stones ([PathStones]).
func _steps_up_the_paths() -> void:
	var stones: PathStones = PathStones.new()
	stones.name = "PathStones"
	stones.ground = _ground
	add_child(stones)
	stones.build(STONE_MATERIAL)


## Where every step goes: a unit box scaled to the step (across, up, along)
## and turned along the path, from the walked paths' steps ([PathLine], #306):
## each step's top is where the line says (a few centimetres proud), its block
## reaching down past the step below so no riser shows a gap.
static func step_transforms() -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	for line: PathLine in HomeIslandShape.lines():
		for i: int in line.steps.size():
			var step: Vector4 = line.steps[i]
			var size: Vector2 = line.step_sizes[i]
			var depth: float = size.x + 0.45
			var basis: Basis = Basis(Vector3.UP, step.w) * Basis.from_scale(
					Vector3(STEP_WIDTH, depth, size.y + 0.04))
			var top: float = step.y + STEP_PROUD
			found.append(Transform3D(basis, Vector3(step.x, top - depth * 0.5, step.z)))
	return found


## Whether a wall piece centred at [param at], running along [param along]
## for [param length] metres, would stand on the walkway of another stretch
## of path (where the path doubles back on itself, or a branch meets it).
func _on_another_leg(at: Vector2, along: Vector2, length: float, reach: float) -> bool:
	for t: float in [-0.5, 0.0, 0.5]:
		var point: Vector2 = at + along * length * t
		if _shape.path_at(point.x, point.y).x < reach - 0.2:
			return true
	return false


## Whether [param wall] (a box) stands on any path's walkway (#306): its
## corners and the middle of each long side are checked.
func _blocks_a_path(wall: MeshInstance3D) -> bool:
	var size: Vector3 = (wall.mesh as BoxMesh).size
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.5]:
			var at: Vector3 = wall.global_transform * Vector3(size.x * x, 0.0, size.z * z)
			if _shape.path_at(at.x, at.z).x < HomeIslandShape.PATH_HALF_WIDTH + 0.05:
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
	if _blocks_a_path(wall):
		wall.free()
		return false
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
