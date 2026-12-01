class_name IslandGrime
extends Node3D
## Contact grime on the home island (#281): the dirt and wear that make
## things look as if they've stood there for years. All [Decal]s, built when
## the scene starts, with their pictures painted in code (no files):
## - dirt at the foot of every cottage's walls, darkest where wall meets
##   ground and creeping a little way up the stone;
## - worn earth scuffed along both edges of the paths;
## - moss in patches round the feet of the rock formations and boulders.
## A decal paints whatever lies inside its box, seen along its down axis, so
## each is a flat-ish box laid on the ground. Turn it all off with
## [member enabled].

## Where the ground is read from.
@export var terrain: Terrain3D = null
## Whether to lay the grime.
@export var enabled: bool = true

## A cottage's walls, as (width, depth) in metres, in its own frame (the
## cottage scene's body), and how far the dirt spreads out from them.
const WALLS: Vector2 = Vector2(6.0, 5.0)
const WALL_SPREAD: float = 0.9
## How high up the walls the dirt can reach, and how far down past the ground.
const WALL_REACH: float = 0.7
## One scuff every this many metres along each path edge, this big.
const WEAR_EVERY: float = 2.6
const WEAR_SIZE: Vector2 = Vector2(1.4, 2.4)
## How far out from the path's middle the scuffs sit.
const WEAR_OUT: float = 0.8
## One moss patch at every this many rock pieces' feet, this big across.
const MOSS_EVERY: int = 2
const MOSS_SIZE: Vector2 = Vector2(2.0, 3.6)

## Earthy, not sooty (#306): splashed soil at the walls' foot.
const DIRT_COLOR: Color = Color(0.38, 0.31, 0.24)
const WEAR_COLOR: Color = Color(0.36, 0.29, 0.21)
const MOSS_COLOR: Color = Color(0.27, 0.33, 0.15)
## A picture's side, in pixels.
const PICTURE: int = 128
const SEED: int = 2810

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wear_pending: bool = false


func _ready() -> void:
	if enabled and terrain != null:
		build()
		# The wear follows the paths when one is moved (after the usual wait).
		for node: Node in get_tree().get_nodes_in_group(IslandPath.GROUP):
			(node as IslandPath).rebuilt.connect(_paths_changed)


## Lays all the grime. Each kind is a child node, so the editor's tree shows
## them apart.
func build() -> void:
	_rng.seed = SEED
	var walls: Node3D = _group("WallDirt")
	var dirt: ImageTexture = frame_picture(DIRT_COLOR, WALLS, WALL_SPREAD)
	for node: Node in get_tree().get_nodes_in_group(IslandGrass.COTTAGE_GROUP):
		var cottage: Node3D = node as Node3D
		if cottage == null:
			continue
		var at: Vector3 = cottage.global_position
		var yaw: float = cottage.global_rotation.y
		var decal: Decal = _decal(walls, dirt, Vector3(WALLS.x + WALL_SPREAD * 2.0, WALL_REACH * 2.0,
				WALLS.y + WALL_SPREAD * 2.0), Vector3(at.x, _ground(at.x, at.z), at.z), yaw)
		# Straight down onto the ground and sideways onto the wall's foot alike.
		decal.normal_fade = 0.0
		decal.upper_fade = 0.9
		decal.lower_fade = 0.3
	_wear_the_paths()
	var moss: Node3D = _group("Moss")
	var mossy: ImageTexture = blot_picture(MOSS_COLOR, 0.8, 3.0)
	# Round the feet of the rock placed by hand (#317): the cliff pieces and
	# boulders under the island's Objects, wherever they are now.
	var count: int = 0
	for rock: Node in get_tree().get_nodes_in_group(IslandPiece.ROCK_GROUP):
		var piece: Node3D = rock as Node3D
		if piece == null or not get_parent().is_ancestor_of(piece):
			continue
		count += 1
		if count % MOSS_EVERY != 0:
			continue
		var size: float = _rng.randf_range(MOSS_SIZE.x, MOSS_SIZE.y)
		var at: Vector3 = piece.global_position
		var ground: float = _ground(at.x, at.z)
		if is_nan(ground) or ground < 1.2:
			continue
		var patch: Decal = _decal(moss, mossy, Vector3(size, 2.4, size),
				Vector3(at.x, ground + 0.4, at.z), _rng.randf() * TAU)
		patch.normal_fade = 0.0
		patch.upper_fade = 0.6
		patch.lower_fade = 0.4


## Worn earth along the edges of every path ([IslandPaths]).
func _wear_the_paths() -> void:
	var old: Node = get_node_or_null(^"PathWear")
	if old != null:
		remove_child(old)
		old.queue_free()
	var wear: Node3D = _group("PathWear")
	var worn: ImageTexture = blot_picture(WEAR_COLOR, 0.5, 5.0)
	for path: PackedVector3Array in IslandPaths.walked(get_tree(), 2.0):
		for i: int in path.size() - 1:
			_wear_along(wear, worn, path[i], path[i + 1])


func _paths_changed() -> void:
	if _wear_pending:
		return
	_wear_pending = true
	await get_tree().create_timer(IslandCurve.DEBOUNCE * 2.0).timeout
	_wear_pending = false
	if is_inside_tree():
		_wear_the_paths()


## How many decals are laid, of each kind together.
func laid() -> int:
	var total: int = 0
	for group: Node in get_children():
		total += group.get_child_count()
	return total


## A picture for dirt round a rectangle ([param inner] metres, in a box
## [param spread] metres bigger each side): darkest at the rectangle's edge,
## fading out over [param spread], patchy.
static func frame_picture(colour: Color, inner: Vector2, spread: float) -> ImageTexture:
	var image: Image = Image.create(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	var whole: Vector2 = inner + Vector2.ONE * spread * 2.0
	var noise: FastNoiseLite = _noise(5.0)
	for y: int in PICTURE:
		for x: int in PICTURE:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / PICTURE * whole - whole * 0.5
			# Distance outside the rectangle (0 inside it).
			var out: Vector2 = (p.abs() - inner * 0.5).max(Vector2.ZERO)
			var away: float = out.length()
			var edge: float = 1.0 - smoothstep(0.0, spread, away)
			var patchy: float = 0.6 + 0.4 * noise.get_noise_2d(x, y)
			image.set_pixel(x, y, Color(colour, clampf(edge * patchy, 0.0, 1.0) * 0.55))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A soft irregular blot: [param strength] at its heart, ragged at the rim,
## with grain [param grain] pixels across.
static func blot_picture(colour: Color, strength: float, grain: float) -> ImageTexture:
	var image: Image = Image.create(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = _noise(grain)
	var shape: FastNoiseLite = _noise(40.0)
	for y: int in PICTURE:
		for x: int in PICTURE:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / PICTURE * 2.0 - Vector2.ONE
			var rim: float = 0.75 + shape.get_noise_2d(x, y) * 0.35
			var body: float = 1.0 - smoothstep(rim * 0.4, rim, p.length())
			var grainy: float = 0.55 + 0.45 * noise.get_noise_2d(x, y)
			image.set_pixel(x, y, Color(colour, clampf(body * grainy, 0.0, 1.0) * strength))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _noise(size: float) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 1.0 / size
	return noise


func _wear_along(parent: Node3D, picture: ImageTexture, from: Vector3, to: Vector3) -> void:
	var flat: Vector2 = Vector2(to.x - from.x, to.z - from.z)
	var length: float = flat.length()
	if length < 0.01:
		return
	var along: Vector2 = flat / length
	var side: Vector2 = along.orthogonal()
	var travelled: float = _rng.randf() * WEAR_EVERY
	while travelled < length:
		for flip: float in [-1.0, 1.0]:
			if _rng.randf() < 0.3:
				continue
			var at: Vector2 = Vector2(from.x, from.z) + along * travelled \
					+ side * flip * (WEAR_OUT + _rng.randf_range(-0.2, 0.3))
			var ground: float = _ground(at.x, at.y)
			if is_nan(ground):
				continue
			var long: float = _rng.randf_range(WEAR_SIZE.x, WEAR_SIZE.y)
			var decal: Decal = _decal(parent, picture, Vector3(long * 0.6, 1.2, long),
					Vector3(at.x, ground, at.y), atan2(along.x, along.y))
			decal.upper_fade = 0.5
			decal.lower_fade = 0.5
		travelled += WEAR_EVERY * _rng.randf_range(0.7, 1.3)


func _decal(parent: Node3D, picture: Texture2D, size: Vector3, at: Vector3, yaw: float) -> Decal:
	var decal: Decal = Decal.new()
	decal.size = size
	decal.texture_albedo = picture
	decal.cull_mask = 1
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 45.0
	decal.distance_fade_length = 15.0
	decal.position = at
	decal.rotation.y = yaw
	parent.add_child(decal)
	return decal


func _group(title: String) -> Node3D:
	var group: Node3D = Node3D.new()
	group.name = title
	add_child(group)
	return group


func _ground(x: float, z: float) -> float:
	return GroundSnap.height_at(terrain, x, z)
