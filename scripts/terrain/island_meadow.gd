class_name IslandMeadow
extends Node3D
## The island's shrubs, scrub, flowers and long grass (#330): scattered, from
## a seed, over the ground painted with the meadow texture slot (id 7, which
## looks like grass). Paint the meadow with the Terrain3D texture brush and
## plants grow there when the game starts; erase it and they are gone. For one
## exact shrub, place it by hand as an object ([IslandPiece]) instead.
##
## [IslandPlants] draws them in a few dozen draw calls. Without the art it
## draws plain stand-ins.

## The kinds scattered and how likely each is (a share), as [IslandSpot.Kind].
const KINDS: Array[int] = [IslandSpot.Kind.SHRUB, IslandSpot.Kind.SCRUB,
		IslandSpot.Kind.FLOWER, IslandSpot.Kind.GRASS]
const SHARES: Array[float] = [0.155, 0.332, 0.126, 0.387]
## How tall each kind is, shortest and tallest, in metres (long grass is
## taller).
const SIZES: Array[Vector2] = [Vector2(0.9, 1.4), Vector2(0.5, 0.85), Vector2(0.35, 0.7),
		Vector2(0.6, 0.9)]
## How far from a path's middle plants keep, in metres.
const PATH_CLEAR: float = 1.3

## Where the ground is read from.
@export var terrain: Terrain3D = null
## Whether to scatter at all.
@export var enabled: bool = true
## What the scatter is seeded from.
@export var seed_value: int = 281
## How many plants a square metre of meadow grows.
@export_range(0.0, 2.0, 0.005) var per_square_metre: float = 0.2
## The edge of the squares meadow is looked for in, in metres.
@export_range(0.5, 4.0, 0.25) var cell: float = 1.0
## The ground looked over (x, z, width, depth), in metres.
@export var area: Rect2 = Rect2(-74.0, -6.0, 148.0, 152.0)
## Which texture slot is the meadow.
@export var meadow_id: int = IslandGrass.MEADOW

## The plants, once built.
var plants: IslandPlants = null
## Every spot, for the tests.
var spots: Array[IslandSpot] = []


func _ready() -> void:
	if enabled and terrain != null:
		build()


## Scatters the plants over the meadow, replacing any there were.
func build() -> void:
	if plants != null:
		plants.queue_free()
		plants = null
	spots = scatter()
	plants = IslandPlants.new()
	plants.name = "Plants"
	add_child(plants)
	plants.populate(spots)


## Both the grass carpet and the taller meadow plants can pierce the top steps.
static func landing_clearings(tree: SceneTree) -> Array[Rect2]:
	var areas: Array[Rect2] = []
	for node: Node in tree.get_nodes_in_group(&"keeper_landing"):
		var landing: Vector3 = (node as Node3D).global_position
		var start: Vector2 = Vector2(landing.x + 15.55, landing.z - 26.35)
		areas.append(Rect2(start, Vector2(2.9, 8.2)))
		# The two short flights through the bank share a grass-covered elbow.
		var elbow: Vector2 = Vector2(landing.x, landing.z - 11.4)
		areas.append(Rect2(elbow - Vector2(1.45, 7.8), Vector2(2.9, 9.25)))
		areas.append(Rect2(elbow - Vector2(1.45, 1.45), Vector2(8.9, 2.9)))
	return areas


## The spots the meadow grows: one try for each [member cell] square.
func scatter() -> Array[IslandSpot]:
	var found: Array[IslandSpot] = []
	if terrain == null:
		return found
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var chance: float = per_square_metre * cell * cell
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var clearings: Array[Rect2] = []
	if tree != null:
		clearings = landing_clearings(tree)
	var x: float = area.position.x
	while x < area.end.x:
		BuildWatch.breathe()
		var z: float = area.position.y
		while z < area.end.y:
			# Every draw is made whether the square is meadow or not, so one
			# square's plants never depend on how the others are painted.
			var jitter: Vector2 = Vector2(rng.randf(), rng.randf())
			var roll: float = rng.randf()
			var kind_roll: float = rng.randf()
			var size_roll: float = rng.randf()
			var model_roll: int = rng.randi()
			var yaw: float = rng.randf() * TAU
			var lean: Vector2 = Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04))
			z += cell
			var at: Vector2 = Vector2(x, z - cell) + jitter * cell
			if roll >= chance:
				continue
			if terrain.data.get_control_base_id(Vector3(at.x, 0.0, at.y)) != meadow_id:
				continue
			var ground: float = GroundSnap.height_at(terrain, at.x, at.y)
			if is_nan(ground):
				continue
			var distance: float = INF
			if tree != null:
				distance = IslandPaths.nearest(tree, at.x, at.y).x
			if distance < PATH_CLEAR:
				continue
			if _under_stairs(at, clearings):
				continue
			var index: int = _kind_index(kind_roll)
			var spot: IslandSpot = IslandSpot.new()
			spot.kind = KINDS[index]
			spot.model = _model_for(spot.kind, model_roll)
			spot.size = lerpf(SIZES[index].x, SIZES[index].y, size_roll)
			if spot.kind == IslandSpot.Kind.GRASS:
				if spot.model.contains("Tall"):
					spot.size *= 1.6
				spot.size *= IslandGrass.verge_height(distance, 3.8)
			spot.yaw = yaw
			spot.lean = lean
			spot.position = Vector3(at.x, ground, at.y)
			found.append(spot)
		x += cell
	return found


func _under_stairs(at: Vector2, clearings: Array[Rect2]) -> bool:
	for clearing: Rect2 in clearings:
		if clearing.has_point(at):
			return true
	return false


func _kind_index(roll: float) -> int:
	var total: float = 0.0
	for i: int in SHARES.size():
		total += SHARES[i]
		if roll < total:
			return i
	return SHARES.size() - 1


func _model_for(kind: int, pick: int) -> String:
	var models: PackedStringArray = IslandModels.GRASS
	match kind:
		IslandSpot.Kind.SHRUB:
			models = IslandModels.SHRUBS
		IslandSpot.Kind.SCRUB:
			models = IslandModels.SCRUB
		IslandSpot.Kind.FLOWER:
			models = IslandModels.FLOWERS
	return models[pick % models.size()]
