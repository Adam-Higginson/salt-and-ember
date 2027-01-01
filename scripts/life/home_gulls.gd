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
# Surface points measured in the fitted props' local axes. The painted piles
# taper in towards the bank and the two cottage types have different ridges.
const PILE_CAPS: Dictionary[StringName, Vector3] = {
	&"PilePort1": Vector3(-1.055, 1.608, -4.714),
	&"PilePort2": Vector3(-1.144, 1.693, -1.819),
	&"PilePort3": Vector3(-1.014, 1.65, 0.935),
	&"PilePort4": Vector3(-0.86, 1.627, 3.698),
	&"PileStarboard1": Vector3(0.819, 1.442, -4.962),
	&"PileStarboard2": Vector3(1.247, 1.698, -2.14),
	&"PileStarboard3": Vector3(1.203, 1.688, 0.733),
	&"PileStarboard4": Vector3(1.094, 1.66, 3.44),
}
# The resting gull's belly starts 4 cm above its pivot. Bed it 5 mm into
# the support so a rounded cap still touches it when the wind turns.
const REST_OFFSET: Vector3 = Vector3(0.0, 0.045, 0.0)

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


## Keep pile order stable for the seeded flock. Each grey pile is centred
## on its own origin, halfway up a four-metre cylinder.
static func jetty_perches(jetty: Node3D) -> Array[GullPerch]:
	var found: Array[GullPerch] = []
	var painted: bool = _has_art(jetty)
	for child: Node in jetty.get_children():
		var post: Node3D = child as Node3D
		if post == null or not String(post.name).begins_with("Pile"):
			continue
		var top: Vector3 = post.position + Vector3.UP * 2.0
		if painted and PILE_CAPS.has(post.name):
			top = PILE_CAPS[post.name]
		found.append(GullPerch.make(GullPerch.Kind.JETTY, jetty, top - REST_OFFSET))
	return found


## Sit on the rim of the float, clear of the ladder. The upper rail is too high
## for a passing boat to reach the gull's three-dimensional flight trigger.
static func buoy_perches(buoy: Node3D) -> Array[GullPerch]:
	var rim: Vector3 = Vector3(-1.16, 0.9, 1.36)
	if _has_art(buoy, ^"Meshy"):
		rim.y = 1.096
	return [GullPerch.make(GullPerch.Kind.BUOY, buoy, rim - REST_OFFSET)] as Array[GullPerch]


## The family cottage has a transverse ridge. The other five face gable out.
static func roof_perches(cottage: Node3D) -> Array[GullPerch]:
	var first: Vector3 = Vector3(0.0, 6.4, -1.4)
	var second: Vector3 = Vector3(0.0, 6.4, 1.4)
	if _has_art(cottage):
		if cottage.has_node(^"LanternHook"):
			first = Vector3(-1.483, 4.563, -0.357)
			second = Vector3(1.394, 4.551, -0.363)
		else:
			first = Vector3(0.1, 5.483, -1.4)
			second = Vector3(0.031, 5.741, 1.329)
	return [
		GullPerch.make(GullPerch.Kind.ROOF, cottage, first - REST_OFFSET),
		GullPerch.make(GullPerch.Kind.ROOF, cottage, second - REST_OFFSET),
	] as Array[GullPerch]


## The crown of the lamp post.
static func lamp_perches(lamp: Node3D) -> Array[GullPerch]:
	var crown: Vector3 = Vector3.UP * (3.076 if _has_art(lamp) else 3.0)
	return [GullPerch.make(GullPerch.Kind.LAMP, lamp, crown - REST_OFFSET)] as Array[GullPerch]


static func _has_art(anchor: Node3D, path: NodePath = ^"Model") -> bool:
	var dressing: ThirdPartyModel = anchor.get_node_or_null(path) as ThirdPartyModel
	return dressing != null and dressing.model != null


## Whether [param at] is inside the island's bounds (x, z), as a gull must be.
static func within_island(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_to(ISLAND_CENTRE) <= ISLAND_BOUNDS


func _process(delta: float) -> void:
	var boat_at: Vector3 = _boat_position()
	for gull: Gull in gulls:
		gull.live(delta, boat_at, WindModel.shared)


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
		BuildWatch.breathe()
		var gull: Gull = Gull.new()
		gull.seed_value = seed_value * 31 + i
		add_child(gull)
		# Loops of different sizes and heights, spread round the island.
		var angle: float = TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / float(circlers)
		gull.circle(ISLAND_CENTRE, rng.randf_range(24.0, 34.0), rng.randf_range(26.0, 36.0),
				angle)
		gulls.append(gull)
	var quota: Dictionary[GullPerch.Kind, int] = {
		GullPerch.Kind.JETTY: on_jetty, GullPerch.Kind.BUOY: on_buoy,
		GullPerch.Kind.ROOF: on_roofs, GullPerch.Kind.LAMP: on_lamps,
	}
	var index: int = 0
	for kind: GullPerch.Kind in quota:
		for perch: GullPerch in _pick(kind, quota[kind], rng):
			BuildWatch.breathe()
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
