class_name HomeGulls
extends Node3D
## The gulls round the home island (#258): a few that circle it on slow loops
## and some that sit on the jetty's posts, the buoy, the cottage roofs and a
## lamp post, fly off when the rowboat comes close and land again later. A
## handful in all (about nine), so it reads as life and not clutter.
##
## It picks its perches from the fixed things it's given, with a seed, so the
## same seed always seats the same gulls on the same spots.

## The middle of the island and how far from it things of ours may be: a bit
## past the wall that keeps the boat in (radius 44), far enough to take in the
## jetty's end, so nothing circles or hangs further out than that.
const ISLAND_CENTRE: Vector2 = Vector2(0.0, 70.0)
const ISLAND_BOUNDS: float = 52.0
## How high a post stands above its node's origin on the jetty, a cottage's
## ridge above its origin and a lamp's top, in metres.
const POST_TOP: float = 1.4
const RIDGE_HEIGHT: float = 6.4
const LAMP_TOP: float = 3.05
## The buoy's top rail, in the buoy's own space.
const BUOY_RAIL: Vector3 = Vector3(0.0, 4.5, 0.75)

## The boat the gulls keep away from.
@export var boat: Node3D = null
## How many gulls circle the island for good.
@export var circlers: int = 3
## How many sit on each kind of perch.
@export var on_jetty: int = 2
@export var on_buoy: int = 1
@export var on_roofs: int = 2
@export var on_lamps: int = 1
## The same seed makes the same flock.
@export var seed_value: int = 258

## Every gull, circlers first.
var gulls: Array[Gull] = []
## Every spot a gull could sit on.
var candidates: Array[GullPerch] = []


## The posts of [param jetty] (its nodes whose names start with Pile).
static func jetty_perches(jetty: Node3D) -> Array[GullPerch]:
	var found: Array[GullPerch] = []
	for child: Node in jetty.get_children():
		var post: Node3D = child as Node3D
		if post != null and String(post.name).begins_with("Pile"):
			found.append(GullPerch.make(GullPerch.Kind.JETTY, jetty,
					post.position + Vector3(0.0, POST_TOP, 0.0)))
	return found


## The top rail of [param buoy].
static func buoy_perches(buoy: Node3D) -> Array[GullPerch]:
	return [GullPerch.make(GullPerch.Kind.BUOY, buoy, BUOY_RAIL)] as Array[GullPerch]


## Two spots along the ridge of [param cottage]'s roof.
static func roof_perches(cottage: Node3D) -> Array[GullPerch]:
	var found: Array[GullPerch] = []
	for along: float in [-1.4, 1.4]:
		found.append(GullPerch.make(GullPerch.Kind.ROOF, cottage,
				Vector3(0.0, RIDGE_HEIGHT, along)))
	return found


## The top of [param lamp]'s post.
static func lamp_perches(lamp: Node3D) -> Array[GullPerch]:
	return [GullPerch.make(GullPerch.Kind.LAMP, lamp, Vector3(0.0, LAMP_TOP, 0.0))] \
			as Array[GullPerch]


## Whether [param at] is inside the island's bounds (x, z), as a gull must be.
static func within_island(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_to(ISLAND_CENTRE) <= ISLAND_BOUNDS


func _process(delta: float) -> void:
	step(delta, _boat_position(), WindModel.shared)


## Fills the flock: [member circlers] gulls on loops round the island, and the
## gulls on the perches in [member candidates], picked with the seed.
## [param boat_at] is where the boat is, so a gull already in range starts in the
## air.
func populate(boat_at: Vector3) -> void:
	for gull: Gull in gulls:
		gull.queue_free()
	gulls.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in circlers:
		var gull: Gull = Gull.new()
		gull.seed_value = seed_value * 31 + i
		add_child(gull)
		# Loops of different sizes and heights, spread round the island.
		var angle: float = TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / float(circlers)
		gull.circle(ISLAND_CENTRE, rng.randf_range(24.0, 34.0), rng.randf_range(20.0, 30.0),
				angle)
		gulls.append(gull)
	var quota: Dictionary[GullPerch.Kind, int] = {
		GullPerch.Kind.JETTY: on_jetty, GullPerch.Kind.BUOY: on_buoy,
		GullPerch.Kind.ROOF: on_roofs, GullPerch.Kind.LAMP: on_lamps,
	}
	var index: int = 0
	for kind: GullPerch.Kind in quota:
		for perch: GullPerch in _pick(kind, quota[kind], rng):
			var gull: Gull = Gull.new()
			gull.seed_value = seed_value * 17 + 100 + index
			index += 1
			add_child(gull)
			gull.sit_on(perch, boat_at)
			gulls.append(gull)


## Moves every gull on [param delta] seconds.
func step(delta: float, boat_at: Vector3, wind: WindModel) -> void:
	for gull: Gull in gulls:
		gull.step(delta, boat_at, wind)


## The gulls sitting on a perch now.
func perched_count() -> int:
	var count: int = 0
	for gull: Gull in gulls:
		if gull.is_perched():
			count += 1
	return count


func _pick(kind: GullPerch.Kind, count: int, rng: RandomNumberGenerator) -> Array[GullPerch]:
	var of_kind: Array[GullPerch] = []
	for perch: GullPerch in candidates:
		if perch.kind == kind:
			of_kind.append(perch)
	# A shuffle that uses our own generator, so it's the same every time.
	for i: int in range(of_kind.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: GullPerch = of_kind[i]
		of_kind[i] = of_kind[j]
		of_kind[j] = swap
	return of_kind.slice(0, mini(count, of_kind.size()))


func _boat_position() -> Vector3:
	# With no boat, a point so far off nothing is ever scared.
	return boat.global_position if boat != null else Vector3(1.0e6, 0.0, 1.0e6)
