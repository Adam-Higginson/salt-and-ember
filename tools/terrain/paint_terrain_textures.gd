extends SceneTree
## Paints the home island's terrain textures (assets/placeholder/textures/terrain/):
## grass, rock, wet rock, shingle, flagstones and earth, each as an albedo picture with
## its height in the alpha channel (name_albedo.webp) and a normal map with its
## roughness in the alpha channel (name_normal.webp), as Terrain3D wants them.
## They are saved as lossy WebP: the repo is public and the game compresses
## them again on import (to the graphics card's own format), so lossless
## files would only weigh the repo down (#270).
## They are made from seamless noise and cells in soft, blotchy colours, like
## the other painted placeholders (docs/look.md), at [constant SIZE] pixels:
## the softness is in the painting, not in a low resolution, so up close the
## ground stays crisp and far away the mipmaps soften it. The same seeds always
## paint the same files. From the project folder:
##   godot_console.exe --headless --path . --script tools/terrain/paint_terrain_textures.gd
## then import them (godot_console.exe --headless --path . --import). It takes
## a few minutes. Name some of them after a lone "--" to paint only those
## (-- earth grass).

const OUT: String = "res://assets/placeholder/textures/terrain/"
const ORIGINALS: String = "res://tools/terrain/originals/"
## Every terrain albedo's size: Terrain3D wants them all the same (#260 pass
## 4: 2048, was 512, which blurred the ground up close).
const SIZE: int = 2048
## The painting was first made at 512 pixels: its noise and offsets are
## scaled by this, so it keeps the same shapes at the new size.
const SCALE: float = SIZE / 512.0
## The normal maps' size (see [method _paint]), and the drystone wall's.
const NORMAL_SIZE: int = SIZE / 2
const WALL_SIZE: int = 1024
## How much of their quality the lossy WebP files keep (0 to 1).
const ALBEDO_QUALITY: float = 0.8
const NORMAL_QUALITY: float = 0.7
## WebP keeps an alpha channel losslessly, and a detailed height there would
## be most of each file's weight. Terrain3D only uses it to blend layers, so
## it is stored smoothed (at this size) and in this many steps.
const HEIGHT_SIZE: int = 512
const HEIGHT_STEPS: float = 32.0

## The textures to paint, and the order they go in the terrain's texture list.
const NAMES: Array[String] = ["grass", "rock", "wet_rock", "shingle", "flagstone", "earth"]

var _noises: Dictionary[String, Image] = {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for name: String in NAMES:
		if only.is_empty() or name in only:
			_paint(name)
	if only.is_empty() or "drystone_wall" in only:
		_paint_wall()
	print("PAINT_TERRAIN done")
	quit(0)


## The drystone wall's picture (a seamless painting made for the island), at
## [constant WALL_SIZE], with a normal map from its own brightness, for the
## walls and steps. It isn't a terrain layer, so it needn't match the others'
## size.
func _paint_wall() -> void:
	var source: Image = Image.load_from_file(ORIGINALS + "drystone_wall.png")
	source.convert(Image.FORMAT_RGB8)
	source.resize(WALL_SIZE, WALL_SIZE, Image.INTERPOLATE_LANCZOS)
	var size: Vector2i = source.get_size()
	var grey: Image = source.duplicate() as Image
	grey.convert(Image.FORMAT_L8)
	# A slight blur, by shrinking and growing it again, so the bumps are the
	# stones and not the brush marks.
	grey.resize(size.x / 2, size.y / 2, Image.INTERPOLATE_BILINEAR)
	grey.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	grey.bump_map_to_normal_map(4.0)
	source.save_webp(OUT + "drystone_wall_albedo.webp", true, ALBEDO_QUALITY)
	grey.save_webp(OUT + "drystone_wall_normal.webp", true, NORMAL_QUALITY)
	print("PAINTED drystone_wall")


func _paint(name: String) -> void:
	_noises.clear()
	var colours: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(SIZE * SIZE)
	var rough: float = 0.9
	match name:
		"grass":
			rough = 0.95
			_grass(colours, heights)
		"rock":
			rough = 0.88
			_rock(colours, heights)
		"wet_rock":
			rough = 0.4
			_wet_rock(colours, heights)
		"shingle":
			rough = 0.75
			_shingle(colours, heights)
		"flagstone":
			rough = 0.9
			_flagstone(colours, heights)
		"earth":
			rough = 0.95
			_earth(colours, heights)
	# Height goes in the albedo's alpha (smoothed and in steps, see
	# [constant HEIGHT_STEPS]), the normal map is made from the full one.
	var blend_heights: PackedFloat32Array = _blend_heights(heights)
	var strength: float = 3.0
	if name == "grass" or name == "earth":
		# Gentle: its bumps would otherwise draw fine dark streaks (on the
		# earth, speckles).
		strength = 0.36
	elif name == "rock":
		# Soft: big planes, not a scan's fine relief, and not the joints
		# carved as thin dark veins (#306).
		strength = 0.46
	# A height step across one pixel is a quarter as steep at four times the
	# size, so the bumps are scaled up to match.
	strength *= 8.0 * SCALE
	var normals: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var c: Color = colours.get_pixel(x, y)
			c.a = blend_heights[y * SIZE + x]
			colours.set_pixel(x, y, c)
			var dx: float = _h(heights, x + 1, y) - _h(heights, x - 1, y)
			var dy: float = _h(heights, x, y + 1) - _h(heights, x, y - 1)
			# DirectX style: green points down the picture.
			var n: Vector3 = Vector3(-dx * strength, dy * strength, 1.0).normalized()
			normals.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5,
					clampf(rough + (blend_heights[y * SIZE + x] - 0.5) * -0.15, 0.0, 1.0)))
	colours.save_webp(OUT + name + "_albedo.webp", true, ALBEDO_QUALITY)
	# The bumps are soft, so the normal maps are half the size: crisp colour
	# where it shows, and half the files' weight (Terrain3D only needs all the
	# normal maps to match each other).
	normals.resize(NORMAL_SIZE, NORMAL_SIZE, Image.INTERPOLATE_LANCZOS)
	normals.save_webp(OUT + name + "_normal.webp", true, NORMAL_QUALITY)
	print("PAINTED ", name)


## [param heights] smoothed (shrunk to [constant HEIGHT_SIZE] and grown back)
## and rounded to [constant HEIGHT_STEPS] steps, 0 to 1.
func _blend_heights(heights: PackedFloat32Array) -> PackedFloat32Array:
	var image: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, heights.to_byte_array())
	image.resize(HEIGHT_SIZE, HEIGHT_SIZE, Image.INTERPOLATE_BILINEAR)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	var smooth: PackedFloat32Array = image.get_data().to_float32_array()
	for i: int in smooth.size():
		smooth[i] = roundf(clampf(smooth[i], 0.0, 1.0) * (HEIGHT_STEPS - 1.0)) / (HEIGHT_STEPS - 1.0)
	return smooth


func _h(heights: PackedFloat32Array, x: int, y: int) -> float:
	return heights[posmod(y, SIZE) * SIZE + posmod(x, SIZE)]


## A seamless noise picture, cached for this texture: [param key] names it.
## [param frequency] is per pixel of the 512-pixel painting (scaled to the
## real size), unless [param native] is set: then it is per real pixel, for
## the fine detail only a big texture has room for.
func _noise(key: String, seed_value: int, frequency: float, octaves: int = 3,
		native: bool = false) -> Image:
	if _noises.has(key):
		return _noises[key]
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency if native else frequency / SCALE
	n.fractal_octaves = octaves
	var image: Image = n.get_seamless_image(SIZE, SIZE, false, false, 0.15, true)
	_noises[key] = image
	return image


## The noise at a pixel, 0 to 1.
func _v(image: Image, x: int, y: int) -> float:
	return image.get_pixel(x, y).r


## Cells scattered over the texture (so it tiles): returns (distance to the
## nearest point, distance to the second nearest, a random number for the
## nearest cell), the distances in cell widths.
func _cells(x: int, y: int, count: int, seed_value: int, jitter: float = 0.9) -> Vector3:
	return _cells2(x, y, count, count, seed_value, jitter)


## Cells, [param across] of them side by side and [param down] of them top to
## bottom, so they can be taller than wide (distances in cell widths).
func _cells2(x: int, y: int, across: int, down: int, seed_value: int, jitter: float = 0.9) -> Vector3:
	var cell_w: float = float(SIZE) / float(across)
	var cell_h: float = float(SIZE) / float(down)
	var gx: int = int(x / cell_w)
	var gy: int = int(y / cell_h)
	var best: float = 99.0
	var second: float = 99.0
	var which: float = 0.0
	for oy: int in range(-1, 2):
		for ox: int in range(-1, 2):
			var cx: int = gx + ox
			var cy: int = gy + oy
			var wrapped: Vector2i = Vector2i(posmod(cx, across), posmod(cy, down))
			var r: float = _hash(wrapped.x, wrapped.y, seed_value)
			var r2: float = _hash(wrapped.x, wrapped.y, seed_value + 1000)
			var px: float = (cx + 0.5 + (r - 0.5) * jitter) * cell_w
			var py: float = (cy + 0.5 + (r2 - 0.5) * jitter) * cell_h
			var d: float = Vector2((x - px) / cell_w, (y - py) / cell_h).length()
			if d < best:
				second = best
				best = d
				which = _hash(wrapped.x, wrapped.y, seed_value + 2000)
			elif d < second:
				second = d
	return Vector3(best, second, which)


func _hash(a: int, b: int, seed_value: int) -> float:
	var h: int = (a * 374761393 + b * 668265263 + seed_value * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


## Grass as broad, soft tonal patches of olive (no fine streaks, which read as
## noise from out at sea): big patches, a softer middle scale, and a fine
## grain of blades that only shows up close (far off, the mipmaps average it
## away).
func _grass(colours: Image, heights: PackedFloat32Array) -> void:
	var patches: Image = _noise("p", 101, 0.006)
	var tufts: Image = _noise("b", 102, 0.012, 2)
	var grain: Image = _noise("g", 103, 0.065, 2)
	var blades: Image = _noise("f", 104, 0.11, 2, true)
	# Olive, not yellow or emerald, less saturated and with the patches close
	# together, so from the sea it is calm (#260, pass 4); the tint map warms
	# it a little here and there.
	var deep: Color = Color(0.405, 0.455, 0.275)
	var mid: Color = Color(0.505, 0.545, 0.31)
	var light: Color = Color(0.6, 0.61, 0.36)
	for y: int in SIZE:
		for x: int in SIZE:
			var p: float = _v(patches, x, y)
			var t: float = _v(tufts, x, y)
			var g: float = _v(grain, x, y)
			var b: float = _v(blades, x, y)
			var base: Color = deep.lerp(mid, smoothstep(0.25, 0.6, p)).lerp(light, smoothstep(0.6, 0.9, p))
			base = base.lerp(deep, smoothstep(0.5, 0.85, 1.0 - t) * 0.2)
			base = base.lightened((g - 0.5) * 0.024)
			base = base.lightened((b - 0.5) * 0.009)
			colours.set_pixel(x, y, base)
			# Only the broad tufts make bumps: the fine grain drew a dark
			# stipple up close (#306).
			heights[y * SIZE + x] = 0.34 + p * 0.18 + t * 0.14


## Rock as jointed blocks in the island's one palette: a few big slabs (cells)
## each a flat tone, split into tall narrow columns by dark joints, with soft
## strata across them and a fine grain. On a cliff Terrain3D projects the
## texture sideways, its height running up the face, so the terrain's own
## rock is jointed in vertical columns like the Meshy cliff pieces beside it;
## seen from above the columns are slabs.
func _rock(colours: Image, heights: PackedFloat32Array) -> void:
	var warp: Image = _noise("w", 201, 0.006)
	var grain: Image = _noise("g", 203, 0.08, 2)
	var fine: Image = _noise("f", 205, 0.09, 2, true)
	var lichen: Image = _noise("l", 204, 0.03, 2)
	# The island's one rock palette (#260, pass 4), the same the Meshy cliff
	# pieces are drawn in, so the two merge: a warm neutral grey, lifted so
	# rock in shade reads as rock, not a hole; the joints darker.
	var dark: Color = IslandLeaves.ROCK_SHADE
	var base: Color = IslandLeaves.ROCK_MID
	var pale: Color = IslandLeaves.ROCK_LIT.lerp(IslandLeaves.ROCK_MID, 0.3)
	var crevice: Color = IslandLeaves.ROCK_SHADE.darkened(0.4)
	var rust: Color = Color(0.6, 0.5, 0.36)
	for y: int in SIZE:
		for x: int in SIZE:
			var w: float = _v(warp, x, y)
			# The cells are pushed about by the broad noise, so the slabs are
			# irregular, not a honeycomb.
			var push: int = int((w - 0.5) * 120.0 * SCALE)
			var facet: Vector3 = _cells(x + push, y - push / 2, 6, 207, 0.95)
			# Columns: 9 across, 3 down, so each is three times taller than wide.
			var column: Vector3 = _cells2(x + push / 3, y, 9, 3, 211, 0.8)
			var joint: float = 1.0 - smoothstep(0.0, 0.035, column.y - column.x + (w - 0.5) * 0.03)
			# Bedding that runs one way across every face, gently tilted (#306).
			var strata: float = 0.5 + 0.5 * sin((float(y) / SIZE + float(x) / SIZE * 0.35
					+ w * 0.15) * TAU * 3.0)
			var seam: float = 1.0 - smoothstep(0.0, 0.05, facet.y - facet.x + (w - 0.5) * 0.06)
			var g: float = _v(grain, x, y)
			var f: float = _v(fine, x, y)
			# Each slab and each column a flat tone, lit as if it faced a little
			# differently.
			# Broad planes, each a flat tone as if it faced a different way.
			var col: Color = base.lerp(pale, facet.z * 0.55).lerp(dark, (1.0 - facet.z) * 0.18)
			col = col.lerp(pale, column.z * 0.3).lerp(dark, (1.0 - column.z) * 0.12)
			col = col.lerp(dark, (1.0 - strata) * 0.15)
			col = col.lightened((g - 0.5) * 0.048)
			col = col.lightened((f - 0.5) * 0.018)
			# Soft joints: the terrain's own jointed blocks make the planes now
			# (#270), so the texture only hints at them.
			col = col.lerp(dark, seam * 0.08)
			col = col.lerp(crevice, joint * 0.07)
			col = col.lerp(rust, smoothstep(0.62, 0.8, _v(lichen, x, y)) * 0.2)
			colours.set_pixel(x, y, col)
			heights[y * SIZE + x] = clampf(0.35 * facet.z + 0.2 * column.z + 0.15 * strata + 0.055 * g
					+ 0.04 + 0.015 * f + 0.05 * (1.0 - maxf(seam, joint)), 0.0, 1.0)


func _wet_rock(colours: Image, heights: PackedFloat32Array) -> void:
	var warp: Image = _noise("w", 301, 0.012)
	var grain: Image = _noise("g", 302, 0.16, 3)
	var algae: Image = _noise("a", 303, 0.04, 2)
	# Damp rock, darker than the dry but the same family (not blue).
	var dark: Color = IslandLeaves.ROCK_DAMP.darkened(0.25)
	var base: Color = IslandLeaves.ROCK_DAMP.lightened(0.15)
	var green: Color = Color(0.22, 0.29, 0.24)
	for y: int in SIZE:
		for x: int in SIZE:
			var w: float = _v(warp, x, y)
			var g: float = _v(grain, x, y)
			var strata: float = 0.5 + 0.5 * sin((float(y) / SIZE + w * 0.15) * TAU * 6.0)
			var col: Color = dark.lerp(base, 0.3 + 0.6 * strata).lightened((g - 0.5) * 0.2)
			col = col.lerp(green, smoothstep(0.6, 0.85, _v(algae, x, y)) * 0.5)
			colours.set_pixel(x, y, col)
			heights[y * SIZE + x] = clampf(0.5 * strata + 0.5 * g, 0.0, 1.0)


func _shingle(colours: Image, heights: PackedFloat32Array) -> void:
	var grain: Image = _noise("g", 401, 0.25, 2)
	var palette: Array[Color] = [Color(0.55, 0.52, 0.5), Color(0.42, 0.4, 0.46),
			Color(0.66, 0.6, 0.52), Color(0.5, 0.4, 0.36), Color(0.36, 0.36, 0.4),
			Color(0.7, 0.66, 0.6)]
	for y: int in SIZE:
		for x: int in SIZE:
			var cell: Vector3 = _cells(x, y, 26, 5)
			var pebble: Color = palette[int(cell.z * palette.size()) % palette.size()]
			pebble = pebble.lightened((_v(grain, x, y) - 0.5) * 0.22)
			var edge: float = smoothstep(0.0, 0.18, cell.y - cell.x)
			var dome: float = clampf(1.0 - cell.x * 1.9, 0.0, 1.0)
			colours.set_pixel(x, y, Color(0.18, 0.17, 0.2).lerp(pebble, edge))
			heights[y * SIZE + x] = dome * edge


## The path is a painted picture made for the island (tools/terrain/originals/
## path_stones.png, seamless), not noise: brought to the terrain's size (it is
## 1254 pixels, so this enlarges it a little; nothing is lost), its height
## read from its own brightness (stones high, grass and gaps low) so the bumps
## line up.
func _flagstone(colours: Image, heights: PackedFloat32Array) -> void:
	var source: Image = Image.load_from_file(ORIGINALS + "path_stones.png")
	source.convert(Image.FORMAT_RGB8)
	source.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	var grey: Image = source.duplicate() as Image
	grey.convert(Image.FORMAT_L8)
	# A slight blur, by shrinking and growing it again.
	grey.resize(SIZE / 4, SIZE / 4, Image.INTERPOLATE_BILINEAR)
	grey.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	for y: int in SIZE:
		for x: int in SIZE:
			colours.set_pixel(x, y, source.get_pixel(x, y))
			heights[y * SIZE + x] = grey.get_pixel(x, y).r


## The worn earth of the paths (#306): a warm trodden track, darker and
## damper in broad hollows, scuffed lighter where feet go, with a scatter of
## small stones and grit pressed into it. Painted soft like the grass, so it
## reads as a path from the sea and as packed earth from a metre away.
func _earth(colours: Image, heights: PackedFloat32Array) -> void:
	var patches: Image = _noise("p", 601, 0.008)
	var scuffs: Image = _noise("s", 602, 0.017, 2)
	var grain: Image = _noise("g", 603, 0.062, 2)
	var grit: Image = _noise("f", 604, 0.105, 2, true)
	var damp: Color = Color(0.46, 0.37, 0.30)
	var mid: Color = Color(0.53, 0.43, 0.335)
	var worn: Color = Color(0.615, 0.51, 0.395)
	var stone: Color = Color(0.56, 0.52, 0.5)
	var stone_dark: Color = Color(0.36, 0.33, 0.34)
	for y: int in SIZE:
		for x: int in SIZE:
			var p: float = _v(patches, x, y)
			var sc: float = _v(scuffs, x, y)
			var g: float = _v(grain, x, y)
			var f: float = _v(grit, x, y)
			var col: Color = damp.lerp(mid, smoothstep(0.2, 0.55, p)).lerp(worn, smoothstep(0.55, 0.85, sc) * 0.6)
			col = col.lightened((g - 0.5) * 0.024).lightened((f - 0.5) * 0.01)
			# Small stones pressed into the track, a few centimetres across.
			var pebble: Vector3 = _cells(x, y, 43, 611, 0.95)
			var rim: float = smoothstep(0.0, 0.12, pebble.y - pebble.x)
			var is_stone: float = (0.45 if pebble.z > 0.965 else 0.0) * smoothstep(0.4, 0.22, pebble.x)
			var tone: Color = stone_dark.lerp(stone, pebble.z * 1.2 - 0.2).lightened((g - 0.5) * 0.15)
			col = col.lerp(tone.lerp(stone_dark, 1.0 - rim), is_stone)
			colours.set_pixel(x, y, col)
			heights[y * SIZE + x] = 0.2 + 0.18 * p + 0.09 * sc + 0.1 * is_stone * rim
