class_name SeaStacks
extends Node3D
## The rocks standing in the sea off the home island (#275), like the stacks
## at the island's foot in the painting: they give the sea some scale, frame
## the view from the sea ([code]HeroView[/code] in home waters), and give the
## contact foam and the splashes something to hit.
##
## Its children are [SeaStack]s (where each stands, how wide and tall).
## Each is built here from a few of the island's own Meshy cliff pieces: a
## tall corner piece for its core, shorter faces round it that overlap it and
## all dip the same way as the island's rock beds, and a boulder or two at the
## waterline. One [IslandPlants] draws them all, so they share the island's
## rock shader: the same warm grey, damp rock at the waterline and grass on
## the tops. Without the art (CI) they're plain boxes.

## How far below the sea each stack reaches, in metres: deep enough that the
## see-through water has faded it to navy before its foot would show.
const DEPTH: float = 5.0
## The same for the boulders at a stack's foot.
const BOULDER_DEPTH: float = 2.5
## The least room kept between the rock and the boat's middle, in metres: a
## stack's [member KeepClear.radius] must reach this far past its rock.
const BOAT_ROOM: float = 2.5

## The splashes that throw water up against the stacks' sides (handed each
## stack's middle and radius). Empty: none.
@export var splashes: SeaSplashes

## The drawn rock, once built.
var rock: IslandPlants = null


func _ready() -> void:
	var spots: Array[IslandPlanner.Spot] = []
	for stack: SeaStack in stacks():
		spots.append_array(plan(stack.centre(), stack.width, stack.height, stack.seed_value))
	rock = IslandPlants.new()
	rock.name = "Rock"
	# The pieces are planned in world space.
	rock.top_level = true
	add_child(rock)
	rock.global_transform = Transform3D.IDENTITY
	rock.populate(spots)
	if splashes != null:
		splashes.rocks = rocks()


## The stacks, in order.
func stacks() -> Array[SeaStack]:
	var found: Array[SeaStack] = []
	for child: Node in get_children():
		if child is SeaStack:
			found.append(child as SeaStack)
	return found


## Each stack as world x, z and its radius at the waterline, for the
## splashes.
func rocks() -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	for stack: SeaStack in stacks():
		found.append(Vector3(stack.centre().x, stack.centre().y, stack.width * 0.5))
	return found


## The cliff pieces and boulders one stack is built from, standing at
## [param centre] (x, z), [param width] across at the waterline and
## [param height] tall above the sea. The same every time for a seed.
static func plan(centre: Vector2, width: float, height: float, seed_value: int) -> Array[IslandPlanner.Spot]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var spots: Array[IslandPlanner.Spot] = []
	var dip: float = rng.randf_range(IslandPlanner.DIP.x, IslandPlanner.DIP.y)
	var turn: float = rng.randf() * TAU
	# The core: a corner piece as tall as the stack.
	var core: float = width * 0.72
	spots.append(_piece(IslandModels.CLIFFS[1], centre, turn,
			Vector3(core, height + DEPTH, core), dip, -rng.randf_range(0.03, 0.1), height))
	# Shorter faces round it, each facing out and overlapping it, so it is one
	# broken mass with a stepped top.
	var shoulders: int = 3 if width >= 6.5 else 2
	for i: int in shoulders:
		var yaw: float = turn + TAU * (i + 0.5) / shoulders + rng.randf_range(-0.35, 0.35)
		var out: Vector2 = Vector2(sin(yaw), cos(yaw))
		var top: float = height * rng.randf_range(0.45, 0.8)
		var deep: float = width * 0.42
		var wide: float = width * rng.randf_range(0.6, 0.8)
		var at: Vector2 = centre + out * (width * 0.5 - deep * 0.5)
		spots.append(_piece(IslandModels.CLIFFS[0], at, yaw, Vector3(wide, top + DEPTH, deep),
				dip + rng.randf_range(-0.05, 0.05), -rng.randf_range(0.05, 0.15), top))
	# A boulder or two at the waterline, round its foot.
	for i: int in 2:
		var angle: float = rng.randf() * TAU
		var out: Vector2 = Vector2(sin(angle), cos(angle))
		var grow: float = width * rng.randf_range(0.07, 0.1)
		var top: float = rng.randf_range(0.5, 1.0)
		var boulder: IslandPlanner.Spot = IslandPlanner.Spot.new()
		boulder.kind = IslandPlanner.Kind.BOULDER
		boulder.model = IslandModels.BOULDER_MODEL
		boulder.yaw = angle + rng.randf_range(-0.6, 0.6)
		# Only its top shows: it reaches down out of sight in the water.
		boulder.scale3 = Vector3(grow, (top + BOULDER_DEPTH) / IslandModels.FIT[boulder.model].y, grow)
		boulder.size = IslandModels.FIT[boulder.model].y * boulder.scale3.y
		boulder.ground = -DEPTH
		var at: Vector2 = centre + out * width * 0.45
		boulder.position = Vector3(at.x, top - boulder.size, at.y)
		spots.append(boulder)
	return spots


## How far the furthest corner of [param spots] reaches from
## [param centre], flat across the water.
static func reach(spots: Array[IslandPlanner.Spot], centre: Vector2) -> float:
	var furthest: float = 0.0
	for spot: IslandPlanner.Spot in spots:
		for corner: Vector3 in IslandPlanner.piece_corners(spot):
			furthest = maxf(furthest, Vector2(corner.x, corner.z).distance_to(centre))
	return furthest


## One cliff piece of [param model] whose box is [param size] (width,
## height, depth, before it is tilted), facing [param yaw], its foot
## [constant DEPTH] under the sea and its highest corner at [param top].
static func _piece(model: String, at: Vector2, yaw: float, size: Vector3, dip: float, lean: float,
		top: float) -> IslandPlanner.Spot:
	var fit: Vector3 = IslandModels.FIT[model]
	var stretch: Vector3 = size / fit
	# Taller than wide, but never stretched up more than the island's pieces.
	stretch.x = clampf(stretch.x, stretch.y / IslandPlanner.MAX_STRETCH, stretch.y)
	var spot: IslandPlanner.Spot = IslandPlanner.Spot.new()
	spot.kind = IslandPlanner.Kind.CLIFF
	spot.model = model
	spot.yaw = yaw
	# Every piece dips the same way across the world, as the island's do.
	var facing: Vector2 = Vector2(sin(yaw), cos(yaw))
	var across: Vector2 = Vector2(facing.y, -facing.x)
	spot.dip = dip * (1.0 if across.dot(IslandPlanner.STRATA) >= 0.0 else -1.0)
	spot.lean = Vector2(lean, 0.0)
	spot.scale3 = stretch
	spot.size = fit.y * stretch.y
	spot.ground = -DEPTH
	spot.position = Vector3(at.x, -DEPTH, at.y)
	# Its tilt moves its top: lift or lower it so the highest corner is at
	# [param top].
	var high: float = -INF
	for corner: Vector3 in IslandPlanner.piece_corners(spot):
		high = maxf(high, corner.y)
	spot.position.y += top - high
	return spot
