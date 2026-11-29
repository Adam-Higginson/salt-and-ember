class_name IslandDressing
extends Node3D
## What dresses the home island by script (#260): the small scatter (shrubs,
## flowers, long grass, tufts and pebbles from the Quaternius Stylized Nature
## kit), the paths' stones, the walls, the stream and the pots at the doors.
## The trees, rocks, cliffs and props are not its business any more (#317):
## they are real nodes under the island's Objects, placed by hand
## ([IslandPiece]). [IslandPlanner] worked out where the scatter goes,
## [IslandPlants] draws it in a few dozen draw calls, and each plant keeps its
## height over the ground as it is now, so it follows sculpting.
## Without the art it draws plain stand-ins. Turn it all off with
## [member enabled]. It builds no walls (#316): the box retaining walls it
## used to stand below the cottages and along the paths looked wrong up close.

## Where the ground is read from.
@export var terrain: Terrain3D = null
## Whether to build the stand-ins.
@export var enabled: bool = true

## The hydrangea pots set against each cottage's front wall.
const POTS: PackedScene = preload("res://scenes/props/home/hydrangea_pots.tscn")
## How far to each side of its door a cottage's pots stand, in metres.
const POT_SIDE: float = 1.9
## Stone steps where the path climbs (#273): where and how tall each is comes
## from the walked paths ([PathLine], #306). They are this wide (the
## walkway's width), and stand this far proud of the ramp under them.
const STEP_WIDTH: float = 1.5
const STEP_PROUD: float = 0.1
## What the paths' stones are drawn with (#306).
const STONE_MATERIAL: Material = preload("res://assets/placeholder/materials/path_stone.tres")
## How far a prop's base is sunk below the lowest ground under it (#281).
const PROP_SINK: float = 0.04

## What is placed by hand under Objects, not drawn from the plan (#317).
const BY_HAND: Array[int] = [IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING,
		IslandPlanner.Kind.LANDMARK, IslandPlanner.Kind.ROCK, IslandPlanner.Kind.BOULDER,
		IslandPlanner.Kind.CLIFF, IslandPlanner.Kind.PROP]

## The plants, once built.
var plants: IslandPlants = null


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
	plants.populate(scatter_of(plan, baked.lifts if baked != null else PackedFloat64Array()))
	_steps_up_the_paths()
	_walls_round_the_plots()
	_water_in_the_stream()
	_pots_at_the_doors()


## The scatter in [param plan]: every spot that isn't placed by hand, each
## stood as far over the ground as it was when the island was handed over
## ([param lifts], one for each spot of the plan; none leaves the heights as
## planned), so the plants follow the ground when it is sculpted.
func scatter_of(plan: Array[IslandPlanner.Spot],
		lifts: PackedFloat64Array) -> Array[IslandPlanner.Spot]:
	var scatter: Array[IslandPlanner.Spot] = []
	for i: int in plan.size():
		var spot: IslandPlanner.Spot = plan[i]
		if spot.kind in BY_HAND:
			continue
		if i < lifts.size():
			var ground: float = _ground(spot.position.x, spot.position.z)
			if not is_nan(ground):
				spot.position.y = ground + lifts[i]
		scatter.append(spot)
	return scatter


## Drystone walls holding up the crop plots and the second cottage's garden
## (#316, [DrystoneWalls]).
func _walls_round_the_plots() -> void:
	var walls: DrystoneWalls = DrystoneWalls.new()
	walls.name = "DrystoneWalls"
	walls.ground = _ground
	add_child(walls)
	walls.build(STONE_MATERIAL)


## The stream's running water (#316, [StreamWater]).
func _water_in_the_stream() -> void:
	var water: StreamWater = StreamWater.new()
	water.name = "StreamWater"
	water.ground = _ground
	water.ground_over = func(x: float, z: float) -> float:
		return GroundSnap.height_over(terrain, x, z)
	add_child(water)
	water.build(STONE_MATERIAL)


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


func _ground(x: float, z: float) -> float:
	return GroundSnap.height_at(terrain, x, z)

