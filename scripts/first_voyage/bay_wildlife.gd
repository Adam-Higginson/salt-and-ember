extends Node3D
## Who lives in the woodland bay, and where (#1154). Places are metres right and ahead of the
## painter, as in [BayFrame]. How each of them behaves is in scripts/life/bay.

const VOICES: String = "res://assets/third_party/elevenlabs/woodland_bay/"
## The bridge's seaward rail, end to end (right, height).
const RAIL: Array[Vector2] = [
	Vector2(-7.45, 8.66), Vector2(-6.4, 8.85), Vector2(-5.35, 8.92), Vector2(-4.3, 8.98),
	Vector2(-3.25, 8.96), Vector2(-2.2, 8.88), Vector2(-1.15, 8.73), Vector2(-0.2, 8.6)]
const RAIL_AHEAD: float = 40.95
const SQUIRREL_SITS: int = 3
## Where rabbits graze, kept clear of long grass, and the cover each of them makes for.
const RABBITS: Array[Vector4] = [
	Vector4(-12.6, 26.2, -15.2, 29.4), Vector4(-13.3, 27.1, -15.6, 30.2),
	Vector4(2.9, 49.6, -2.4, 52.6), Vector4(1.9, 48.7, -3.2, 50.8)]
const LAWN: float = 0.85
const FROG_STONE: Vector2 = Vector2(2.9, 29.6)
const FROG_POOL: Vector2 = Vector2(4.6, 28.2)
const POSTS: Array[Vector3] = [
	Vector3(-8.26, 21.45, 1.84), Vector3(-7.23, 22.6, 1.75), Vector3(-6.4, 19.42, 1.76)]
const FISHING: Vector2 = Vector2(1.6, 21.6)
## Four places to each crab.
const CRAB_BEATS: Array[Vector2] = [
	Vector2(-3.4, 25.2), Vector2(-2.4, 26.6), Vector2(-4.2, 27.2), Vector2(-3.4, 28.4),
	Vector2(-1.4, 27.8), Vector2(-2.2, 29.0), Vector2(-0.6, 28.8), Vector2(-3.0, 29.4),
	Vector2(-7.4, 12.6), Vector2(-6.4, 13.6), Vector2(-7.8, 14.8), Vector2(-6.2, 11.6)]
const CRAB_SIZES: Array[float] = [1.15, 0.85, 1.0]
const DRAGONFLY_HAUNTS: Array[Vector3] = [
	Vector3(0.4, 24.6, 0.9), Vector3(2.4, 26.2, 0.7), Vector3(4.4, 24.4, 1.1),
	Vector3(3.2, 21.6, 0.8), Vector3(1.0, 30.6, 1.3), Vector3(5.2, 28.2, 1.0),
	Vector3(-0.6, 21.4, 0.8), Vector3(2.2, 23.6, 1.2), Vector3(-0.4, 26.4, 0.9)]
## Flowers, three to each pair of butterflies: right, ahead, how far the blooms stand above
## the ground.
const BLOOMS: Array[Vector3] = [
	Vector3(-12.4, 22.2, 2.6), Vector3(-11.7, 21.8, 2.3), Vector3(-10.8, 23.4, 1.2),
	Vector3(-14.7, 38.4, 1.7), Vector3(-14.2, 35.4, 0.9), Vector3(-15.1, 38.2, 1.2),
	Vector3(2.7, 43.4, 1.4), Vector3(4.6, 41.4, 1.7), Vector3(9.6, 53.4, 1.2)]

var _player: Player3D
var _terrain: Terrain3D
var _all: Array[BayCreature] = []


## Whether long grass keeps off this spot, so whoever grazes there can be seen.
static func keeps_clear(right: float, ahead: float) -> bool:
	for rabbit: Vector4 in RABBITS:
		if Vector2(rabbit.x, rabbit.y).distance_to(Vector2(right, ahead)) < LAWN:
			return true
	return false


func setup(player: Player3D, terrain: Terrain3D) -> void:
	name = "Wildlife"
	_player = player
	_terrain = terrain
	_squirrel()
	for i: int in RABBITS.size():
		_rabbit(RABBITS[i], i)
	_frog()
	_kingfisher()
	for i: int in CRAB_SIZES.size():
		var crab: BayCrab = BayCrab.new()
		_take_in(crab, "crab", CRAB_SIZES[i], i + 40)
		crab.nerve = 2.6
		var beat: Array[Vector3] = []
		for at: Vector2 in CRAB_BEATS.slice(i * 4, i * 4 + 4):
			beat.append(_on_ground(at.x, at.y))
		crab.settle(beat, func(at: Vector3) -> float:
			return GroundSnap.height_at(_terrain, at.x, at.z))
	_dragonflies()
	_butterflies()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var speed: float = _player.get_real_velocity().length()
	for creature: BayCreature in _all:
		creature.step(delta, _player.global_position, speed)


func _take_in(creature: BayCreature, kind: String, size: float, seed_value: int) -> void:
	add_child(creature)
	creature.become(kind, size, seed_value)
	_all.append(creature)


func _squirrel() -> void:
	var squirrel: BayBolter = BayBolter.new()
	_take_in(squirrel, "squirrel", 1.05, 7)
	squirrel.pastimes = [&"nibble", &"sit", &"nibble"]
	squirrel.looks_up = &"scold"
	squirrel.bounds = &"run"
	squirrel.pace = 4.6
	squirrel.bound = Vector2(0.62, 0.09)
	squirrel.nerve = 4.2
	squirrel.speak_with(VOICES + "squirrel.ogg", 30.0)
	var rail: PackedVector3Array = PackedVector3Array()
	for post: Vector2 in RAIL:
		rail.append(BayFrame.point(post.x, RAIL_AHEAD, post.y))
	var left: PackedVector3Array = rail.slice(0, SQUIRREL_SITS + 1)
	left.reverse()
	left.append_array([_on_ground(-7.5, 39.6), _on_ground(-7.6, 37.6)])
	var right: PackedVector3Array = rail.slice(SQUIRREL_SITS)
	right.append_array([_on_ground(1.3, 40.0), _on_ground(3.0, 39.2)])
	squirrel.ways = [left, right]
	squirrel.settle(rail[SQUIRREL_SITS], rail[-1] - rail[0])


func _rabbit(spot: Vector4, i: int) -> void:
	var rabbit: BayBolter = BayBolter.new()
	_take_in(rabbit, "rabbit", 1.0 if i % 2 == 0 else 0.78, i + 20)
	rabbit.pastimes = [&"graze", &"graze", &"alert"]
	rabbit.looks_up = &"alert"
	rabbit.bounds = &"hop"
	rabbit.pace = 5.2
	rabbit.bound = Vector2(1.1, 0.24)
	rabbit.nerve = 4.6
	rabbit.speak_with(VOICES + "rabbit_thump.ogg", 16.0, -3.0)
	var way: PackedVector3Array = PackedVector3Array()
	for k: int in 6:
		var at: Vector2 = Vector2(spot.x, spot.y).lerp(Vector2(spot.z, spot.w), k / 5.0)
		way.append(_on_ground(at.x, at.y))
	rabbit.ways = [way]
	var lawn: GrassClearing = GrassClearing.new()
	lawn.half_extents = Vector2.ONE * LAWN * 0.6
	lawn.margin = 0.6
	lawn.position = way[0]
	add_child(lawn)
	rabbit.settle(way[0], BayFrame.point(spot.x + 1.0, spot.y - 0.5 - i % 2, 0.0) \
			- BayFrame.point(spot.x, spot.y, 0.0))


func _frog() -> void:
	var frog: BayFrog = BayFrog.new()
	_take_in(frog, "frog", 1.1, 3)
	frog.nerve = 3.4
	frog.settle(BayFrame.point(FROG_STONE.x, FROG_STONE.y, 0.42),
			BayFrame.point(FROG_POOL.x, FROG_POOL.y, 0.0))


func _kingfisher() -> void:
	var bird: BayKingfisher = BayKingfisher.new()
	_take_in(bird, "kingfisher", 1.1, 5)
	bird.nerve = 4.4
	var posts: Array[Vector3] = BayFrame.line(POSTS)
	bird.settle(posts, BayFrame.point(FISHING.x, FISHING.y, 0.0))


func _dragonflies() -> void:
	for i: int in 3:
		var fly: BayFlyer = BayFlyer.new()
		_take_in(fly, "dragonfly", 1.15, i + 60)
		# Each has haunts of its own, so no two hang in the same air.
		for k: int in range(i, DRAGONFLY_HAUNTS.size(), 3):
			var haunt: Vector3 = DRAGONFLY_HAUNTS[k]
			fly.haunts.append(BayFrame.point(haunt.x, haunt.y, haunt.z))
		fly.pace = 5.0
		fly.waver = 0.05
		fly.nerve = 2.4
		var wings: OptionalSound3D = fly.speak_with(VOICES + "dragonfly.ogg", 5.0, -8.0)
		if wings.stream != null:
			(wings.stream as AudioStreamOggVorbis).loop = true
			wings.play()
		fly.settle(fly.haunts[0])


func _butterflies() -> void:
	for i: int in 6:
		var fly: BayFlyer = BayFlyer.new()
		_take_in(fly, "butterfly", 0.8 + 0.12 * (i % 3), i + 80)
		var bed: int = floori(i / 2.0) * 3
		for bloom: Vector3 in BLOOMS.slice(bed, bed + 3):
			fly.haunts.append(_on_ground(bloom.x, bloom.y) + Vector3.UP * bloom.z)
		fly.settles = true
		fly.pace = 1.5
		fly.waver = 0.2
		fly.stops = Vector2(2.0, 6.0)
		fly.nerve = 2.6
		fly.settle(fly.haunts[i % fly.haunts.size()])


func _on_ground(right: float, ahead: float) -> Vector3:
	var at: Vector2 = BayFrame.spot(right, ahead)
	return Vector3(at.x, GroundSnap.height_at(_terrain, at.x, at.y), at.y)
