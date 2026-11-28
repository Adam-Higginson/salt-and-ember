class_name CloudShadows
extends Node3D
## Soft cloud shadows sliding over the island in the wind's direction (#258).
## Each is a [Decal], a texture projected down onto whatever is under it (the
## land, the sea, the boat), so there's no light to set up and it costs next to
## nothing. A few big, slow, irregular shapes drift along the shared wind
## ([WindModel.shared]), faster when it blows harder, and each fades out as it
## reaches the far end of its run and in again at the start, so none ever
## pops.
##
## Where each one is comes from the wind's running total ([member
## WindModel.travel]), not from time times speed, so a gust or a change of
## strength quickens them without a jump.

## How many shadows are over the island at once.
@export var shadows: int = 3
## The middle of their run, in the world (x, y, z): the island's middle.
@export var centre: Vector3 = Vector3(0.0, 15.0, 70.0)
## How far each runs along the wind before it wraps round, in metres.
@export var span: float = 260.0
## How fast they slide, in metres per second at the usual breeze. Slow.
@export var speed: float = 1.6
## How dark the shadows are at their strongest, 0 to 1.
@export_range(0.0, 1.0) var darkness: float = 0.3
## How tall the box they project through is, in metres: it must reach from the
## sea to the summit.
@export var depth: float = 110.0
## The same seed makes the same shapes.
@export var seed_value: int = 258

var _decals: Array[Decal] = []
var _starts: Array[Vector2] = []
var _sizes: Array[Vector2] = []


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	build()


func _process(_delta: float) -> void:
	update(WindModel.shared)


## Makes the shadows: shapes, sizes and where along the run each begins.
func build() -> void:
	for decal: Decal in _decals:
		decal.queue_free()
	_decals.clear()
	_starts.clear()
	_sizes.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in shadows:
		var size: Vector2 = Vector2(rng.randf_range(60.0, 95.0), rng.randf_range(38.0, 60.0))
		_sizes.append(size)
		# Spread along the run and across it, so they don't travel in a file.
		var along: float = span * (float(i) / float(shadows) - 0.5) + rng.randf_range(-15.0, 15.0)
		var across: float = rng.randf_range(-30.0, 30.0)
		_starts.append(Vector2(along, across))
		var decal: Decal = Decal.new()
		decal.size = Vector3(size.x, depth, size.y)
		decal.texture_albedo = shadow_texture(seed_value + i)
		decal.modulate = Color(0.0, 0.0, 0.0, 1.0)
		decal.albedo_mix = 1.0
		decal.upper_fade = 0.05
		decal.lower_fade = 0.05
		add_child(decal)
		_decals.append(decal)
	update(WindModel.shared)


## How many shadows there are.
func count() -> int:
	return _decals.size()


## Where shadow [param index] is, as an offset from [member centre] along the
## ground (x, z), with [param wind] blowing: where its start was, carried by
## the wind's total travel, wrapped to stay within [member span] along the
## wind's current direction.
func offset_of(index: int, wind: WindModel) -> Vector2:
	var carried: Vector2 = _starts[index] + wind.travel * speed
	var direction: Vector2 = wind.direction()
	# Wrap the way along the wind, leaving the cross-wind part as it is.
	var along: float = carried.dot(direction)
	var wrapped: float = fposmod(along + span * 0.5, span) - span * 0.5
	return carried - direction * (along - wrapped)


## How much of its darkness shadow [param index] has, 0 to 1: full over the
## middle of its run, fading to nothing at both ends.
func fade_of(index: int, wind: WindModel) -> float:
	var along: float = absf(offset_of(index, wind).dot(wind.direction()))
	return 1.0 - smoothstep(span * 0.5 - 60.0, span * 0.5, along)


## Moves the shadows to where [param wind] has carried them.
func update(wind: WindModel) -> void:
	var direction: Vector3 = wind.direction3()
	var facing: Basis = Basis(direction, Vector3.UP, direction.cross(Vector3.UP))
	for i: int in _decals.size():
		var offset: Vector2 = offset_of(i, wind)
		_decals[i].global_transform = Transform3D(
				facing, centre + Vector3(offset.x, 0.0, offset.y))
		_decals[i].albedo_mix = darkness * fade_of(i, wind) * minf(wind.strength * 2.0, 1.0)


## A soft, irregular cloud-shaped blotch for the shadows: black, with its
## alpha fading from the middle out and roughened with noise so no two edges
## are alike.
static func shadow_texture(noise_seed: int) -> ImageTexture:
	var side: int = 96
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var from_middle: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / float(side) * 2.0 \
					- Vector2.ONE
			var edge: float = 1.0 - clampf(from_middle.length(), 0.0, 1.0)
			var lumpy: float = 0.65 + 0.7 * noise.get_noise_2d(float(x), float(y))
			var alpha: float = smoothstep(0.05, 0.6, edge * lumpy)
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha))
	return ImageTexture.create_from_image(image)
