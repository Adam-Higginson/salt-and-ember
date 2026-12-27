extends RefCounted
## Small pictures made in code: the bee's shadow in the amber's light, the ripples under the
## float, and Clem's pencil drawings of what you brought home.

const SIZE: int = 256


## Light through amber, lying on the floor: a honey pool, uneven like the resin, with a bee's
## shadow in it. [param glowing] is the part that shines; otherwise it's the paint under it.
static func amber_pool(glowing: bool) -> ImageTexture:
	return _paint(func(at: Vector2) -> Color:
		var edge: float = at.length() + 0.05 * sin(atan2(at.y, at.x) * 5.0 + 0.7)
		var pool: float = 1.0 - smoothstep(0.68, 0.97, edge)
		var rim: float = smoothstep(0.35, 0.8, edge)
		var streak: float = 0.88 + 0.12 * sin(at.x * 9.0 + sin(at.y * 6.0) * 1.7)
		var ink: float = _bee(at * 1.05)
		if glowing:
			var gold: Color = Color("ffd24a").lerp(Color("ff8a14"), rim) * streak
			return Color(gold * pool, pool).lerp(Color(0, 0, 0, pool), minf(ink * 1.2, 1.0))
		return Color("d98a1e").lerp(Color("2a1208"), ink) * Color(1, 1, 1, pool * lerpf(0.75, 0.95, ink)))


## The bright net that moving water throws on whatever is near it. Shines [param colour].
static func ripples(colour: Color, seed_of: int) -> ImageTexture:
	var cells: FastNoiseLite = FastNoiseLite.new()
	cells.seed = seed_of
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.cellular_jitter = 0.9
	cells.frequency = 0.028
	cells.fractal_type = FastNoiseLite.FRACTAL_NONE
	cells.domain_warp_enabled = true
	cells.domain_warp_amplitude = 14.0
	cells.domain_warp_frequency = 0.02
	return _paint(func(at: Vector2) -> Color:
		# Nothing between two cells, and more towards the middle of one.
		var inside: float = (cells.get_noise_2dv(at * SIZE * 0.5) + 1.0) * 0.5
		var line: float = pow(clampf(1.0 - inside * 2.4, 0.0, 1.0), 2.2)
		var light: float = (0.06 + line) * (1.0 - smoothstep(0.45, 0.98, at.length()))
		return Color(colour * light, light))


## Clem's drawing of [param what], in pencil on paper.
static func drawing(what: String) -> ImageTexture:
	return _paint(func(at: Vector2) -> Color:
		var wobble: Vector2 = at + Vector2(sin(at.y * 17.0), cos(at.x * 15.0)) * 0.012
		var ink: float = _bee(wobble * 1.15) if what == "bee" else _shoal(wobble)
		# Pencil goes on in strokes.
		var stroke: float = 0.62 + 0.38 * sin((at.x + at.y * 1.6) * 90.0)
		var wash: Color = Color("f0b64f") if what == "bee" else Color("8cc9b4")
		var near: float = 1.0 - smoothstep(0.35, 0.8, at.length())
		return Color("efe2c4").lerp(wash, near * 0.55).lerp(Color("3f3436"), ink * stroke))


static func _paint(colour: Callable) -> ImageTexture:
	var image: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var at: Vector2 = Vector2(x + 0.5, y + 0.5) / SIZE * 2.0 - Vector2.ONE
			var pixel: Color = colour.call(at)
			image.set_pixel(x, y, pixel)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _blob(at: Vector2, middle: Vector2, size: Vector2, turn: float) -> float:
	return 1.0 - smoothstep(0.82, 1.08, ((at - middle).rotated(-turn) / size).length())


static func _line(at: Vector2, from: Vector2, to: Vector2, width: float) -> float:
	var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(at, from, to)
	return 1.0 - smoothstep(width * 0.6, width * 1.4, at.distance_to(nearest))


static func _bee(at: Vector2) -> float:
	var ink: float = 0.0
	# The tail is striped: gaps of light between the bands.
	var tail: float = _blob(at, Vector2(0.0, 0.2), Vector2(0.13, 0.25), 0.0)
	tail *= 0.55 + 0.45 * float(sin(at.y * 42.0) > -0.2)
	ink = maxf(ink, tail)
	ink = maxf(ink, _blob(at, Vector2(0.0, -0.09), Vector2(0.13, 0.13), 0.0))
	ink = maxf(ink, _blob(at, Vector2(0.0, -0.26), Vector2(0.09, 0.075), 0.0))
	for side: float in [-1.0, 1.0]:
		ink = maxf(ink, 0.55 * _blob(at, Vector2(side * 0.27, 0.0), Vector2(0.24, 0.1), side * -0.35))
		ink = maxf(ink, 0.5 * _blob(at, Vector2(side * 0.2, 0.15), Vector2(0.15, 0.07), side * 0.4))
		ink = maxf(ink, _line(at, Vector2(side * 0.03, -0.31), Vector2(side * 0.12, -0.44), 0.014))
		for leg: float in [-0.12, -0.02, 0.1]:
			ink = maxf(ink, _line(at, Vector2(side * 0.1, leg),
					Vector2(side * 0.23, leg + 0.13), 0.013))
	return ink


static func _shoal(at: Vector2) -> float:
	var ink: float = 0.0
	ink = maxf(ink, 1.0 - smoothstep(0.015, 0.035, absf(at.distance_to(Vector2(0, -0.12)) - 0.2)))
	for index: int in 5:
		var around: float = TAU * index / 5.0 + 0.4
		var middle: Vector2 = Vector2(cos(around), sin(around)) * 0.56 + Vector2(0, -0.05)
		var way: float = around + PI / 2.0
		ink = maxf(ink, _blob(at, middle, Vector2(0.14, 0.05), way))
		var tail: Vector2 = middle - Vector2.from_angle(way) * 0.13
		for fork: float in [-0.6, 0.6]:
			ink = maxf(ink, _line(at, tail, tail - Vector2.from_angle(way + fork) * 0.09, 0.02))
	return ink
