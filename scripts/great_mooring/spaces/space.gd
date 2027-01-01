extends "res://scripts/great_mooring/roots/grotto.gd"
## One space of the connected dungeon. The world is in island metres, as on the
## map, and every space is always there: nothing loads as you walk.

const NEST_DOOR: String = "stair/nest"
const Map = preload("res://scripts/great_mooring/map_data.gd")
const GoldRing = preload("res://scripts/great_mooring/spaces/gold_ring.gd")
const Companion = preload("res://scripts/night/clem_follows.gd")
const Room = preload("res://scripts/great_mooring/room.gd")
## As long as the recording takes to reach its stop.
const GATE_TIME: float = 2.58
const Cave = preload("res://scripts/great_mooring/cave.gd")
const FERN: String = "res://assets/placeholder/home_props/broad_fern.glb"
const Sounds = preload("res://scripts/great_mooring/sounds.gd")
const Look = preload("res://scripts/great_mooring/spaces/look.gd")
const HandsOn = preload("res://scripts/great_mooring/hands_on.gd")
const THICK: float = 0.5
const DOOR_HEIGHT: float = 4.5

## How cold the rock is here: warm and brown by the way in, blue and violet at the roots.
var chill: float = 0.5
var launcher: Grapple
var companion: Companion
## Water to land in, in island metres. The top of each box is the surface.
var pools: Array[AABB] = []
## How the pools lie in this space, for one that is turned to its room.
var pool_frame: Transform3D = Transform3D.IDENTITY
## Below this height in island metres, you are put back on the last safe floor.
var fall_line: float = -INF
## Set while a cave is being cut: the plain room goes to it.
var _rock: Cave

const OLD_BRASS: Color = Color("8a6a36")

## Clem's own call and point, made by tools/anim/hail_clips.py.
const HAIL: StringName = &"Hail_Below"
const HAIL_CLIP: String = "res://assets/placeholder/anims/hail/%s/Hail_Below.glb"
## Worried until the wave is over, then only pointing.
const CALLS_FOR: float = 1.45
const CROWN: Shader = preload("res://shaders/great_mooring/water_crown.gdshader")
const SPRAY: Shader = preload("res://shaders/great_mooring/spray_drop.gdshader")
const PUDDLE: Shader = preload("res://shaders/great_mooring/puddle.gdshader")
const FOAM: Shader = preload("res://shaders/great_mooring/pool_ring.gdshader")

static var _leaf: StandardMaterial3D
## The roots that hang in the high rooms, darker than the daylight they were painted for.
static var _bark: StandardMaterial3D
static var _rust_run: ImageTexture
var _bound: bool = false
## The camera for a look at what something here has just done.
var look: Look = Look.new()
var _holds: Dictionary[Node3D, HandsOn] = {}
# The ring the camera has turned round for, and how much longer it turns.
var _faced: Grip
var _comes_round: float = 0.0


## Each physics tick, whether or not the player is here.
func run(_delta: float) -> void:
	pass


## Set the finished things as they were left, without playing them again.
func restore() -> void:
	pass


## From island metres to this space's own.
func inside(at: Vector3) -> Vector3:
	return transform.affine_inverse() * at


static func spot(key: String) -> Transform3D:
	var row: Array = Map.ROOMS[key]
	var x: float = row[0]
	var z: float = row[1]
	var turn: float = row[4]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, 0, z))


static func half(key: String) -> Vector2:
	var row: Array = Map.ROOMS[key]
	var x: float = row[2]
	var z: float = row[3]
	return Vector2(x, z)


## Like [method shell], but living rock. Give back what [method Cave.finish] wants, or
## use [method hew], once anything standing in it has been added.
func cave(key: String, clear: String = "", floored: bool = true, roofed: bool = true,
		walks: PackedFloat32Array = [], even: bool = false) -> Cave:
	var row: Array = Map.ROOMS[key]
	var rock: Cave = Cave.new()
	rock.half = half(key)
	rock.low = row[6]
	rock.top = row[7]
	rock.into = transform.affine_inverse() * spot(key)
	rock.open = clear
	rock.walks = walks
	rock.even = even
	for face: int in 4:
		var across: bool = face < 2
		var away: float = 1.0 if face % 2 == 0 else -1.0
		for gap: Vector4 in _openings(key, face):
			if gap.y >= (rock.half.y if across else rock.half.x) - 0.01:
				rock.open += "ewsn"[face]
				continue
			var height: float = (gap.z + gap.w) * 0.5
			var middle: Vector3 = Vector3(rock.half.x * away, height, gap.x) if across \
					else Vector3(gap.x, height, rock.half.y * away)
			rock.doors.append([middle, Vector3.BACK if across else Vector3.RIGHT, gap.y,
					(gap.w - gap.z) * 0.5])
	_rock = rock
	shell(key, STONE, floored, clear, roofed)
	_rock = null
	return rock


## Puts [param rock] in the room, with so much moss and water on it.
func hew(rock: Cave, growth: float = 0.2, damp: float = 0.55) -> void:
	var view: GeometryInstance3D = rock.finish(growth, damp)
	view.set_instance_shader_parameter(&"chill", chill)
	add_child(view)


## Plain straight rock round a passage, behind whatever it is lined with.
func lining(key: String, along: Vector3, tuck: float = 0.45) -> void:
	hew(cave(key, "", true, true, [], true), 0.1, 0.5)
	# Drawn in at both ends, or its edges stand out of the next room's wall.
	var skin: Node3D = get_child(-1) as Node3D
	var amid: Transform3D = transform.affine_inverse() * spot(key)
	var draw_in: Vector3 = Vector3.ONE - along.abs() * tuck / (half(key).x if absf(along.x) > 0.5 else half(key).y)
	skin.transform = amid * Transform3D(Basis.from_scale(draw_in)) * amid.affine_inverse() * skin.transform


## Lines a passage the way its builders left it: round ribs of cut stone let into the
## rock, courses of wall between them and worn paving. It is only dressing, sunk in the
## walls, so there is as much room to walk as before. [param along] runs the way you walk,
## [param ribs] is how many, [param old] which of them has slipped and been strapped, and
## [param shrine] which bay has the niche, on the right when positive. [param lit] hangs an
## island lantern under the old rib.
func vaulted(key: String, along: Vector3, ribs: int, old: int = -1, shrine: int = 0,
		lit: bool = true, tuck: float = 0.45) -> void:
	lining(key, along, tuck)
	var row: Array = Map.ROOMS[key]
	var low: float = row[6]
	var top: float = row[7]
	var size: Vector2 = half(key)
	var lies: bool = absf(along.x) > 0.5
	var long: float = size.x if lies else size.y
	var wide: float = size.y if lies else size.x
	var axes: Basis = Basis.looking_at(along)
	var into: Transform3D = transform.affine_inverse() * spot(key) * Transform3D(axes, Vector3.UP * low)
	var high: float = minf(top - low + 0.12, 4.6)
	var bay: float = (long * 2.0 - 0.7) / (ribs - 1)
	for i: int in ribs:
		var z: float = bay * i - long + 0.35
		rib(into * Vector3(0, 0, z), wide, high, into.basis * Basis(Vector3.UP, PI * (i % 2)), i == old)
	for i: int in ribs - 1:
		for side: float in [-1.0, 1.0]:
			var turn: Basis = into.basis * Basis(Vector3.UP, -side * PI / 2)
			var tall: float = high * 0.62
			var middle: Vector3 = Vector3(side * (wide + 0.02), 0, bay * (i + 0.5) - long + 0.35)
			var deep: Vector3 = Vector3(bay + 0.05, tall, 0.42)
			var holy: bool = absi(shrine) == i + 1 and signf(shrine) == side
			if holy and fit(MODEL_NICHE, into * (middle + Vector3.UP * tall * 0.5), deep, turn):
				continue
			if not fit(MODEL_WALL, into * (middle + Vector3.UP * tall * 0.5), deep, turn):
				block(into * (middle + Vector3.UP * tall * 0.5), deep, STONE, turn)
			if (i + int(side)) % 2 == 0:
				root_down(into * (middle + Vector3(-side * 0.25, tall + 0.3, 0)), tall, turn)
		_barrel(into, wide, high, bay, bay * (i + 0.5) - long + 0.35)
	# Flags in two courses, never quite level, their joints out of step.
	var rows: int = maxi(2, roundi(long * 2.0 / 1.7))
	var tile: Vector3 = Vector3(wide, 0.19, long * 2.0 / rows)
	for i: int in rows:
		for side: float in [-1.0, 1.0]:
			var share: float = 0.5 + 0.09 * sin(i * 2.7)
			var broad: float = wide * 2.0 * (share if side < 0.0 else 1.0 - share)
			var tip: Basis = Basis(Vector3.BACK, 0.006 * sin(i * 4.1 + side))
			fit(MODEL_SLAB, into * Vector3(side * (wide - broad * 0.5), -0.07 + 0.012 * sin(i * 3.3 + side),
					tile.z * (i + 0.5) - long), Vector3(broad - 0.02, 0.19, tile.z - 0.02),
					into.basis * tip * Basis(Vector3.UP, PI * ((i + int(side > 0.0)) % 2)))
	if lit:
		var under: Vector3 = into * Vector3(0, high * 0.8, bay * maxi(old, 0) - long + 0.35)
		links(under, under + Vector3.DOWN * 0.42, 0.12)
		_lamp(under + Vector3.DOWN * 0.72, 7.5, 0.8)


# The roof of one bay, in three leaves of cut stone from wall to wall.
func _barrel(into: Transform3D, wide: float, high: float, bay: float, z: float) -> void:
	var spring: float = high * 0.58
	for i: int in 3:
		var ends: Array[Vector3] = []
		for k: int in 2:
			var angle: float = PI * (i + k) / 3.0
			ends.append(Vector3(cos(angle) * (wide + 0.12), spring + sin(angle) * (high - 0.24 - spring), z))
		var middle: Vector3 = (ends[0] + ends[1]) * 0.5
		var way: Vector3 = (ends[1] - ends[0]).normalized()
		var face: Vector3 = Vector3(-way.y, way.x, 0)
		if face.dot(Vector3(0, spring, z) - middle) < 0.0:
			face = -face
		var axes: Basis = into.basis * Basis(way.cross(face), way, face)
		var size: Vector3 = Vector3(bay + 0.05, ends[0].distance_to(ends[1]) + 0.16, 0.4)
		if not fit(MODEL_WALL, into * middle, size, axes):
			block(into * middle, size, STONE, axes)


## One rib with its feet at [param at], round an opening [param wide] either side of it.
func rib(at: Vector3, wide: float, high: float, axes: Basis, old: bool = false) -> void:
	var size: Vector3 = Vector3(wide * 2.0 + 0.95, high, 0.72)
	var middle: Vector3 = at + Vector3.UP * (high * 0.5 - 0.06)
	for side: float in [-1.0, 1.0]:
		barrier(at + axes.x * side * (wide + 0.28) + Vector3.UP * high * 0.4, Vector3(0.4, high * 0.8, 0.6), axes)
	var made: Node3D = fit(MODEL_RIB_OLD if old else MODEL_RIB, middle, size, axes)
	if made:
		_clears_the_lens(made)
		return
	for side: float in [-1.0, 1.0]:
		block(at + axes.x * side * (wide + 0.22) + Vector3.UP * high * 0.4,
				Vector3(0.5, high * 0.8, 0.6), STONE, axes)
	block(at + Vector3.UP * (high - 0.25), Vector3(wide * 2.0, 0.5, 0.6), STONE, axes)


# Thins away when the camera comes right up against it, as it does in every doorway.
func _clears_the_lens(made: Node3D) -> void:
	for child: Node in made.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		var paint: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
		if paint == null:
			continue
		# The model's own paint is shared, so this reaches every arch at once.
		paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		paint.distance_fade_min_distance = 0.55
		paint.distance_fade_max_distance = 1.35


## Cut stone standing against the bare rock from [param a] to [param b], which are its feet in
## this space's own metres, facing the left hand of whoever walks that way backwards: +z for
## a wall that runs along +x. No two lengths are as high. Nothing is built within reach of
## [param gaps]. A wall made in several calls says how many lengths came before in
## [param first]. It is solid, or the camera goes inside it.
func courses(a: Vector3, b: Vector3, high: float, gaps: Array[Vector3] = [], reach: float = 2.9,
		first: int = 0) -> void:
	var way: Vector3 = (b - a).normalized()
	var face: Vector3 = way.cross(Vector3.UP)
	var axes: Basis = Basis(way, Vector3.UP, face)
	var count: int = maxi(1, roundi(a.distance_to(b) / 2.7))
	var long: float = a.distance_to(b) / count
	for i: int in count:
		var foot: Vector3 = a + way * long * (i + 0.5)
		if gaps.any(func(gap: Vector3) -> bool: return foot.distance_to(gap) < reach):
			continue
		var luck: float = sin(foot.x * 1.7 + foot.z * 2.9)
		var tall: float = high * (0.86 + 0.16 * sin(foot.x * 3.1 + foot.z))
		var fallen: bool = luck < -0.72
		if fallen:
			tall *= 0.5
			heap(foot + face * 0.8, 1.5, foot.x + foot.z)
		# Turned over every so often, so that nobody sees the same stones twice running.
		var lies: Basis = axes * Basis(Vector3.BACK, PI * ((i + first) % 2))
		var size: Vector3 = Vector3(long + 0.06, tall, 0.5)
		if not fit(MODEL_WALL, foot + Vector3.UP * tall * 0.5, size, lies):
			block(foot + Vector3.UP * tall * 0.5, size, STONE, axes)
		barrier(foot + Vector3.UP * high * 0.5, Vector3(long, high, 0.5), axes)
		if luck > 0.1:
			root_down(foot + face * 0.3 + Vector3.UP * (tall + 0.15), tall * 0.9, axes)
		elif not fallen:
			_old_iron(foot + face * 0.27 + Vector3.UP * minf(1.9, tall * 0.6), face)
		if (i + first) % 2 == 0 and not fallen:
			var pier: Vector3 = foot - way * long * 0.5
			var up: float = high * 1.12
			pillar(pier + face * 0.1, up, 0.95, axes)


## A square pier of big stones with its foot at [param at].
func pillar(at: Vector3, high: float, wide: float, axes: Basis, deep: float = 0.7) -> void:
	barrier(at + Vector3.UP * high * 0.5, Vector3(wide, high, deep), axes)
	var count: int = maxi(1, roundi(high / (wide * 0.72)))
	var tall: float = high / count
	for i: int in count:
		var middle: Vector3 = at + Vector3.UP * tall * (i + 0.5)
		# Each a little out of true with the one below.
		var lies: Basis = axes * Basis(Vector3.UP, 0.05 * sin(i * 2.6 + at.x))
		var broad: float = wide * (1.0 + 0.05 * sin(i * 3.7 + at.z))
		# A stone's thin edge is drawn out into streaks, so each side has a worn face of its own.
		for side: float in [-1.0, 1.0]:
			_air_dry(fit(MODEL_SLAB, middle + lies.x * side * (broad * 0.5 - 0.03), Vector3(deep + 0.02, 0.1, tall - 0.03),
					lies * Basis(Vector3.UP, side * PI / 2) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI * (i % 2))))
		if wide > 1.2 and ResourceLoader.exists(MODEL_SLAB):
			# Two stones to a course in a broad one, the joint never over the last.
			var cut: float = 0.42 if i % 2 == 0 else 0.58
			for part: int in 2:
				var share: float = cut if part == 0 else 1.0 - cut
				var aside: float = broad * (cut * 0.5 - 0.5 if part == 0 else cut * 0.5)
				_air_dry(fit(MODEL_SLAB, middle + lies.x * aside, Vector3(broad * share - 0.03, deep, tall - 0.02),
						lies * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI * ((i + part) % 2))))
			continue
		# One worn stone to a course, its trodden face outwards.
		var stone: Node3D = fit(MODEL_SLAB, middle, Vector3(broad, deep, tall - 0.02),
				lies * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI * (i % 2)))
		_air_dry(stone)
		if stone == null:
			block(middle, Vector3(wide, tall, deep), STONE, axes)


## Worn flags of uneven lengths over the floor between two corners, lying just proud of it.
## Whatever is walked on is under them already.
func paving(a: Vector3, b: Vector3) -> void:
	var size: Vector3 = (b - a).abs()
	var low: Vector3 = a.min(b)
	var rows: int = maxi(1, roundi(size.z / 1.45))
	var deep: float = size.z / rows
	# Dark earth in the joints, or whatever light falls on a floor draws a bright grid on it.
	block(low + Vector3(size.x * 0.5, -0.031, size.z * 0.5), Vector3(size.x - 0.04, 0.07, size.z - 0.04), EARTH)
	for row: int in rows:
		var x: float = 0.0
		var i: int = 0
		while x < size.x - 0.05:
			var wide: float = minf(1.75 + 0.55 * sin(row * 5.3 + i * 2.9 + a.x), size.x - x)
			if size.x - x - wide < 0.7:
				wide = size.x - x
			var at: Vector3 = low + Vector3(x + wide * 0.5, -0.068 + 0.012 * sin(row * 3.1 + i * 7.7), deep * (row + 0.5))
			var tip: Basis = Basis(Vector3.BACK, 0.007 * sin(row * 2.2 + i * 4.3))
			var stone: Vector3 = Vector3(wide - 0.05, 0.19, deep - 0.05)
			if not fit(MODEL_SLAB, at, stone, tip * Basis(Vector3.UP, PI * ((row + i) % 2))):
				block(at, stone, SLATE, tip)
			x += wide
			i += 1


## Old paving that the sand has nearly had back, in island metres: each stone is its place and
## how it lies turned. It stands a finger proud, so there is nothing to trip on.
func sunken(stones: Array[Vector4]) -> void:
	for stone: Vector4 in stones:
		var size: Vector3 = Vector3(1.25 + 0.3 * sin(stone.x * 3.7), 0.2, 0.95 + 0.2 * sin(stone.z * 2.9))
		# Every third one has broken, and the sand has the other half.
		if absf(sin(stone.x * 7.7 + stone.z)) > 0.75:
			size.x *= 0.52
		var lies: Basis = Basis(Vector3.UP, stone.w) * Basis(Vector3.BACK, 0.065 * sin(stone.x * 5.1 + stone.z)) \
				* Basis(Vector3.RIGHT, 0.04 * sin(stone.z * 4.3))
		_air_dry(fit(MODEL_SLAB, inside(Vector3(stone.x, stone.y - 0.092, stone.z)), size, basis.inverse() * lies))


# Something was fixed here once. The stub that is left has wept rust down the stone. There is
# never a ring on it: every ring down here is one to hook.
func _old_iron(at: Vector3, face: Vector3) -> void:
	drum(at, 0.06, 0.1, IRON, face)
	(get_child(-1) as GeometryInstance3D).visibility_range_begin = 1.6
	var stain: Decal = Decal.new()
	stain.size = Vector3(0.5, 0.5, 1.5)
	stain.texture_albedo = _rust()
	stain.modulate = Color("5e3a26")
	stain.albedo_mix = 0.6
	stain.position = at + Vector3.DOWN * 0.75
	# A decal paints down its own y: laid against the wall, with its length down the stone.
	stain.basis = Basis(Vector3.UP.cross(face), face, Vector3.UP).orthonormalized()
	stain.distance_fade_enabled = true
	stain.distance_fade_begin = 16.0
	stain.distance_fade_length = 6.0
	add_child(stain)


static func _rust() -> ImageTexture:
	if _rust_run != null:
		return _rust_run
	var image: Image = Image.create_empty(32, 96, true, Image.FORMAT_RGBA8)
	for y: int in 96:
		for x: int in 32:
			var across: float = absf(x - 15.5) / 16.0
			var down: float = 1.0 - y / 95.0
			var run: float = 0.55 + 0.45 * sin(x * 1.9) * sin(x * 0.7 + 1.0)
			var strong: float = smoothstep(0.75, 0.0, across) * pow(1.0 - down, 0.8) * lerpf(run, 1.0, 1.0 - down)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(strong, 0.0, 1.0)))
	image.generate_mipmaps()
	_rust_run = ImageTexture.create_from_image(image)
	return _rust_run


## A squared stone lying where it fell, [param big] metres to half its length.
func fallen(at: Vector3, big: float, turn: float) -> void:
	var lies: Basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.3 * sin(turn * 3.1)) \
			* Basis(Vector3.BACK, 0.26 * cos(turn * 1.7))
	var size: Vector3 = Vector3(big * 2.1, big * 1.05, big * 1.35)
	var stone: Node3D = fit(MODEL_SLAB, at, size, lies)
	_air_dry(stone)
	if stone == null:
		block(at, size, STONE, lies)


## Water lying on the floor, [param half] its size, where a trickle comes down at [param lands]
## from its middle.
func puddle(at: Vector3, half: Vector2, lands: Vector2, splash: float) -> MeshInstance3D:
	var look_of_it: ShaderMaterial = ShaderMaterial.new()
	look_of_it.shader = PUDDLE
	look_of_it.set_shader_parameter(&"noise",
			(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	look_of_it.set_shader_parameter(&"half_size", half)
	look_of_it.set_shader_parameter(&"lands", lands)
	look_of_it.set_shader_parameter(&"splash", splash)
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = half * 2.0
	sheet.material = look_of_it
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = sheet
	view.position = at
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return view


## Fallen stone against a wall, in this space's own metres.
func rubble(at: Vector3, wide: float, turn: float) -> void:
	_carved(at, wide, turn)


## What fell out of a wall, stone by stone: no two heaps alike.
func heap(at: Vector3, wide: float, luck: float) -> void:
	for i: int in 7:
		var way: float = luck + i * 2.4
		var out: float = wide * 0.34 * sqrt(i / 6.0)
		var big: float = wide * (0.3 - 0.028 * i) * (1.0 + 0.2 * sin(luck * 3.0 + i * 1.9))
		var up: float = big * 0.3 + (wide * 0.13 if i == 1 else 0.0)
		fallen(at + Vector3(cos(way) * out, up, sin(way) * out), big, way * 1.7)


## A thick root that has come over the top of a wall at [param at] and found its way down it.
func root_down(at: Vector3, drop: float, axes: Basis) -> void:
	var lean: float = 0.1 * sin(at.x * 2.3 + at.z)
	var root: Node3D = fit(MODEL_ROOT, at + Vector3.DOWN * drop * 0.5, Vector3(drop, minf(drop * 0.4, 1.1), 0.42),
			axes * Basis(Vector3.BACK, PI / 2 + lean))
	if root:
		_clears_the_lens(root)
	else:
		moss(at, 0.9, drop, axes)


# The old carved stones. There are only two heaps of these, or they look like a stamp.
func _carved(at: Vector3, wide: float, turn: float) -> void:
	fit(MODEL_RUBBLE, at + Vector3.UP * wide * 0.21, Vector3(wide, wide * 0.46, wide * 0.85),
			Basis(Vector3.UP, turn))


## A solid ledge of rock between two corners, in island metres.
func crag(rock: Cave, a: Vector3, b: Vector3) -> void:
	var back: Transform3D = rock.into.affine_inverse()
	rock.ledge(back * inside(a), back * inside(b))
	barrier(inside((a + b) * 0.5), (b - a).abs(), basis.inverse())


## Plain walls, floor and roof for a room on the map, open wherever it joins
## another. [param clear] names faces to leave out: "e", "w", "s" or "n".
func shell(key: String, tint: Color = STONE, floored: bool = true, clear: String = "",
		roofed: bool = true) -> void:
	var row: Array = Map.ROOMS[key]
	var low: float = row[6]
	var top: float = row[7]
	var size: Vector2 = half(key)
	var into: Transform3D = transform.affine_inverse() * spot(key)
	if floored:
		_slab(into, Vector3(0, low - THICK * 0.5, 0), Vector3(size.x * 2, THICK, size.y * 2), tint)
	if roofed:
		_slab(into, Vector3(0, top + THICK * 0.5, 0),
				Vector3(size.x * 2 + 1, THICK, size.y * 2 + 1), DARK)
	for face: int in 4:
		if "ewsn"[face] in clear:
			continue
		var across: bool = face < 2
		var away: float = 1.0 if face % 2 == 0 else -1.0
		var reach: float = size.y if across else size.x
		var out: float = ((size.x if across else size.y) + THICK * 0.5) * away
		var gaps: Array[Vector4] = _openings(key, face)
		if gaps.size() == 1 and gaps[0].y >= reach - 0.01:
			continue
		gaps.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.x < b.x)
		var from: float = -reach
		for gap: Vector4 in gaps:
			_wall(into, across, out, from, gap.x - gap.y, low - THICK, top, tint)
			_wall(into, across, out, gap.x - gap.y, gap.x + gap.y, low - THICK, gap.z, tint)
			_wall(into, across, out, gap.x - gap.y, gap.x + gap.y, gap.w, top, tint)
			from = gap.x + gap.y
		_wall(into, across, out, from, reach, low - THICK, top, tint)


# Each opening: middle along the wall, half its width, bottom and top.
func _openings(key: String, face: int) -> Array[Vector4]:
	var found: Array[Vector4] = []
	var size: Vector2 = half(key)
	var row: Array = Map.ROOMS[key]
	var top: float = row[7]
	for join: String in Map.JOINS:
		var names: PackedStringArray = join.split("/")
		if key not in names:
			continue
		var other: String = names[1] if names[0] == key else names[0]
		var at: Vector3 = spot(key).affine_inverse() * Map.JOINS[join]
		var across: bool = absf(absf(at.x) - size.x) < absf(absf(at.z) - size.y)
		var mine: int = (0 if at.x > 0 else 1) if across else (2 if at.z > 0 else 3)
		if mine != face:
			continue
		var wide: float = size.y if across else size.x
		if other not in ["hall", "well"]:
			var axis: Vector3 = spot(key).basis.z if across else spot(key).basis.x
			var theirs: Vector2 = half(other)
			var along: bool = absf(spot(other).basis.x.dot(axis)) > 0.7
			wide = minf(wide, theirs.x if along else theirs.y)
		if wide > 3.0:
			wide = 1.6
		if join == NEST_DOOR:
			# Wider on the side of the stair, or its jamb fills the view of whoever turns in.
			wide = 2.1
			at.z -= 0.5
		var beyond: Array = Map.ROOMS[other]
		var over: float = beyond[7]
		found.append(Vector4(at.z if across else at.x, wide, at.y,
				minf(minf(top, over), at.y + DOOR_HEIGHT)))
	return found


func _wall(into: Transform3D, across: bool, out: float, from: float, to: float,
		low: float, top: float, tint: Color) -> void:
	if to - from < 0.03 or top - low < THICK + 0.03 and top - low < 0.03:
		return
	var middle: float = (from + to) * 0.5
	var at: Vector3 = Vector3(out, (low + top) * 0.5, middle) if across \
			else Vector3(middle, (low + top) * 0.5, out)
	var size: Vector3 = Vector3(THICK, top - low, to - from) if across \
			else Vector3(to - from, top - low, THICK)
	_slab(into, at, size, tint)


func _slab(into: Transform3D, at: Vector3, size: Vector3, tint: Color) -> void:
	if _rock != null:
		_rock.slab(at, size)
		barrier(into * at, size, into.basis)
		return
	block(into * at, size, tint, into.basis, true)


## A solid block given by two opposite corners in island metres.
func mass(a: Vector3, b: Vector3, tint: Color = STONE) -> void:
	block(inside((a + b) * 0.5), (b - a).abs(), tint, basis.inverse(), true)


## A flight of stairs. You walk on a smooth slope under the treads.
func flight(a: Vector3, b: Vector3, width: float, tint: Color = STONE) -> void:
	var level: Vector3 = (b - a).slide(Vector3.UP)
	var slope: Basis = Basis.looking_at((b - a).normalized())
	barrier((a + b) * 0.5 - slope.y * 0.2, Vector3(width, 0.4, a.distance_to(b)), slope)
	var count: int = maxi(1, ceili(absf(b.y - a.y) / 0.27))
	var base: float = minf(a.y, b.y) - 0.3
	for i: int in count:
		var at: Vector3 = a.lerp(b, (i + 0.5) / count)
		var tall: float = at.y - base
		block(Vector3(at.x, base + tall * 0.5, at.z), Vector3(width, tall, level.length() / count),
				tint, Basis.looking_at(level.normalized()))


## Green hanging down the rock nearest [param at] (island metres), [param drop] long.
func trail(rock: Cave, at: Vector3, drop: float, wide: float) -> void:
	var hold: Vector3 = rock.surface(inside(at))
	var out: Vector3 = (rock.into.origin - hold).slide(Vector3.UP).normalized()
	var lie: Basis = Basis.looking_at(-out)
	# Never one alone: the longest in the middle, shorter ones either side.
	var first: int = get_child_count()
	for i: int in 3:
		var share: float = [1.0, 0.62, 0.45][i]
		var side: float = [0.0, 0.62, -0.7][i]
		var top: Vector3 = rock.surface(hold + lie.x * wide * side + Vector3.UP * 0.2 * i)
		moss(top + out * 0.03 + Vector3.UP * 0.35, wide * (0.6 + share * 0.4), drop * share, lie)
	for i: int in range(first, get_child_count()):
		for child: Node in get_child(i).find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = child as MeshInstance3D
			if _bark == null:
				var pale: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
				if pale == null:
					continue
				_bark = pale.duplicate() as StandardMaterial3D
				_bark.albedo_color = Color(0.3, 0.27, 0.26)
				_bark.roughness = 0.95
			mesh.material_override = _bark


# The hook swings you round with your back to the wall. The camera comes round as well, so
# that [param work], in the world, is in front of you: it is what the other hook is for.
func face_work(work: Vector3, delta: float, pitch: float) -> void:
	var held: Grip = launcher.hangs_from()
	if held != _faced:
		_faced = held
		_comes_round = 1.1 if held else 0.0
	if _comes_round <= 0.0:
		return
	_comes_round -= delta
	var rig: CameraRig = player.camera_rig
	if rig.is_steered() or launcher.is_aiming():
		_comes_round = 0.0
		return
	var share: float = 1.0 - exp(-6.0 * delta)
	rig.yaw = lerp_angle(rig.yaw, CameraRig.yaw_along(work - player.global_position), share)
	rig.pitch = lerpf(rig.pitch, pitch, share)


## An old brass chain from [param a] to [param b], hanging by [param sag] in the middle.
## Duller than the rings: bright gold is only for what can be hooked.
func links(a: Vector3, b: Vector3, sag: float = 0.0, holder: Node3D = self) -> void:
	var link: TorusMesh = TorusMesh.new()
	link.inner_radius = 0.045
	link.outer_radius = 0.085
	link.rings = 10
	link.ring_segments = 6
	link.material = Finish.surface(OLD_BRASS, false)
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = link
	many.instance_count = maxi(1, ceili(a.distance_to(b) / 0.25))
	for i: int in many.instance_count:
		var t: float = (i + 0.5) / many.instance_count
		var at: Vector3 = a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var way: Vector3 = (b - a + Vector3.DOWN * sag * 4.0 * (1.0 - 2.0 * t)).normalized()
		var up: Vector3 = Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT
		var lie: Basis = Basis.looking_at(way, up) * Basis(Vector3.BACK, PI / 2 * (i % 2))
		many.set_instance_transform(i, Transform3D(lie * Basis.from_scale(Vector3(1, 1, 1.9)), at))
	var view: MultiMeshInstance3D = MultiMeshInstance3D.new()
	view.multimesh = many
	holder.add_child(view)


## Ferns, each its place in island metres and how big it is.
func ferns(places: Array[Vector4]) -> void:
	for place: Vector4 in places:
		fern(inside(Vector3(place.x, place.y, place.z)), place.w)


## One fern, in this space's own metres, painted for the dark: its colours are in its leaves.
func fern(at: Vector3, size: float) -> void:
	var plant: Node3D = prop(FERN, at - Vector3.UP * 0.04, Vector3.ONE * size * 0.62, at.x * 3.1 + at.z)
	if plant == null:
		return
	if _leaf == null:
		_leaf = StandardMaterial3D.new()
		_leaf.vertex_color_use_as_albedo = true
		_leaf.albedo_color = Color(0.3, 0.42, 0.33)
		_leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
		_leaf.roughness = 0.75
		_leaf.metallic_specular = 0.2
		_leaf.backlight_enabled = true
		_leaf.backlight = Color(0.06, 0.09, 0.03)
	for child: Node in plant.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_override = _leaf


## A flight hewn out of the rock and laid with worn treads, no two alike. Here and there one
## has gone, or has broken off short.
func hewn_flight(rock: Cave, a: Vector3, b: Vector3, width: float) -> void:
	var level: Vector3 = (b - a).slide(Vector3.UP)
	var way: Vector3 = level.normalized()
	var across: Vector3 = way.cross(Vector3.UP) * width * 0.5
	var slope: Basis = Basis.looking_at((b - a).normalized())
	barrier((a + b) * 0.5 - slope.y * 0.2, Vector3(width, 0.4, a.distance_to(b)), slope)
	var count: int = maxi(1, ceili(absf(b.y - a.y) / 0.3))
	var back: Transform3D = rock.into.affine_inverse()
	for i: int in count:
		var start: Vector3 = a.lerp(b, float(i) / count)
		var end: Vector3 = a.lerp(b, (i + 1.0) / count)
		var high: float = (start.y + end.y) * 0.5
		var reach: Vector3 = across * (1.0 + 0.05 * sin(i * 4.3))
		rock.ledge(back * (Vector3(start.x, high, start.z) - reach - way * 0.04),
				back * (Vector3(end.x, minf(a.y, b.y) - 0.3, end.z) + reach))
		_tread(Vector3((start.x + end.x) * 0.5, high, (start.z + end.z) * 0.5), way, width,
				level.length() / count, i)


# The stones of one step, whose top is at [param at].
func _tread(at: Vector3, way: Vector3, width: float, deep: float, i: int) -> void:
	var axes: Basis = Basis(way.cross(Vector3.UP), Vector3.UP, -way)
	var parts: int = maxi(2, roundi(width / 1.6))
	var left: float = -0.5
	for part: int in parts:
		var right: float = 0.5 if part == parts - 1 else (part + 1.0) / parts - 0.5 + 0.09 * sin(i * 2.7 + part * 1.9)
		var luck: float = sin(i * 5.3 + part * 3.7)
		var outer: bool = part == 0 or part == parts - 1
		var wide: float = (right - left) * width
		var middle: Vector3 = at + axes.x * (left + right) * 0.5 * width
		left = right
		# Bare rock where one has gone, never in the middle where they walk.
		if outer and luck < -0.86:
			continue
		var short: float = 0.13 if luck > 0.8 else 0.0
		var lies: Basis = axes * Basis(Vector3.BACK, 0.014 * luck) * Basis(Vector3.RIGHT, 0.012 * sin(i * 3.9 + part))
		_air_dry(fit(MODEL_SLAB, middle + Vector3.DOWN * (0.12 - 0.012 * luck) - way * short * 0.5,
				Vector3(wide - 0.03, 0.33, deep + 0.09 - short), lies * Basis(Vector3.UP, PI * ((i + part) % 2))))


## Walls or floor in a ring round this space's middle. Each opening is its angle,
## half its width, its bottom and its top.
func ring_wall(radius: float, low: float, top: float, deep: float, count: int, tint: Color,
		openings: Array[Vector4] = []) -> void:
	var wide: float = 2.0 * (radius + deep * 0.5) * tan(PI / count) + 0.04
	for i: int in count:
		var angle: float = TAU * i / count
		var free: bool = true
		for gap: Vector4 in openings:
			if absf(angle_difference(angle, gap.x)) * radius < gap.y + wide * 0.5:
				free = false
		if free:
			_ring_piece(angle, radius, 0, Vector3(wide, top - low, deep), low, tint)
	for gap: Vector4 in openings:
		for side: float in [-1.0, 1.0]:
			_ring_piece(gap.x, radius, side * (gap.y + wide * 0.5),
					Vector3(wide, top - low, deep), low, tint)
		if gap.z > low + 0.05:
			_ring_piece(gap.x, radius, 0, Vector3(gap.y * 2, gap.z - low, deep), low, tint)
		if gap.w < top - 0.05:
			_ring_piece(gap.x, radius, 0, Vector3(gap.y * 2, top - gap.w, deep), gap.w, tint)


func _ring_piece(angle: float, radius: float, shift: float, size: Vector3, low: float,
		tint: Color) -> void:
	var axes: Basis = Basis(Vector3.UP, angle)
	block(axes.z * radius + axes.x * shift + Vector3.UP * (low + size.y * 0.5), size, tint,
			axes, true)


## A barred gate that slides up into the wall.
func bars(at: Vector3, axes: Basis, wide: float, tall: float) -> StaticBody3D:
	var gate: StaticBody3D = StaticBody3D.new()
	gate.transform = Transform3D(axes, at)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(wide, tall, 0.3)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	shape.position.y = tall * 0.5
	gate.add_child(shape)
	var count: int = ceili(wide / 0.42)
	for i: int in count + 1:
		chunk(gate, Vector3((float(i) / count - 0.5) * (wide - 0.14), tall * 0.5, 0),
				Vector3(0.12, tall, 0.12), IRON)
	for h: float in [0.25, tall * 0.55, tall - 0.2]:
		chunk(gate, Vector3(0, h, 0), Vector3(wide, 0.16, 0.18), IRON)
	add_child(gate)
	return gate


## Slides [param gate] by [param height] from where it was built.
func slide_gate(gate: StaticBody3D, height: float, seconds: float) -> void:
	var rest: float = gate.get_meta(&"rest", gate.position.y)
	gate.set_meta(&"rest", rest)
	if seconds <= 0.0:
		gate.position.y = rest + height
		return
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
			.tween_property(gate, "position:y", rest + height, seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The same, heard: it grinds up and stops with a clank as the iron lands.
func haul_gate(gate: StaticBody3D, height: float, volume: float = 5.0) -> void:
	slide_gate(gate, height, GATE_TIME)
	say(&"gate_rises", gate.position, volume, 0.95, 0.4)
	knock(preload("res://assets/audio/ship/hull_creak_3.ogg"), gate.position, volume - 3.0, 0.6)
	get_tree().create_timer(GATE_TIME, false, true).timeout.connect(knock.bind(
			preload("res://assets/audio/ship/door_knock_2.ogg"), gate.position, volume, 0.5))


## A long handle on a low block, the size [HandsOn] and its clip are made for. Returns the
## part that swings. You pull it from the side [param axes] calls back.
func lever(at: Vector3, axes: Basis = Basis.IDENTITY, metal: Color = GOLD) -> Node3D:
	var foot: Vector3 = at + Vector3.UP * HandsOn.PIVOT * 0.5
	# Slimmer to walk into than to look at, so there is room to stand over it.
	barrier(foot, Vector3(0.5, HandsOn.PIVOT, 0.2), axes)
	block(foot + Vector3.DOWN * 0.05, Vector3(0.44, HandsOn.PIVOT - 0.1, 0.2), OAK, axes)
	for side: float in [-1.0, 1.0]:
		block(foot + axes.x * side * 0.21 + Vector3.DOWN * 0.04, Vector3(0.07, HandsOn.PIVOT - 0.08, 0.25), IRON, axes)
	for up: float in [-0.3, 0.32]:
		block(foot + Vector3.UP * HandsOn.PIVOT * up, Vector3(0.52, 0.07, 0.26), IRON, axes)
		for side: float in [-1.0, 1.0]:
			drum(foot + axes * Vector3(side * 0.13, HandsOn.PIVOT * up, 0.135), 0.022, 0.03, metal, axes.z)
	block(at + Vector3.UP * 0.06, Vector3(0.64, 0.12, 0.3), IRON, axes)
	var stand: Node3D = Node3D.new()
	stand.transform = Transform3D(axes, at + Vector3.UP * HandsOn.PIVOT)
	add_child(stand)
	for side: float in [-1.0, 1.0]:
		chunk(stand, Vector3(side * 0.085, -0.03, 0), Vector3(0.05, 0.2, 0.2), IRON)
	drum(Vector3.ZERO, 0.035, 0.27, metal, Vector3.RIGHT, stand)
	# The toothed quarter it swings over.
	for i: int in 9:
		var turn: Basis = Basis(Vector3.RIGHT, (i - 4) * 0.21)
		var tooth: MeshInstance3D = chunk(stand, turn * Vector3(-0.085, 0.19, 0),
				Vector3(0.04, 0.05 if i % 2 else 0.075, 0.045), IRON)
		tooth.basis = turn * tooth.basis
	var handle: Node3D = Node3D.new()
	handle.rotation.x = -HandsOn.SWING
	stand.add_child(handle)
	chunk(handle, Vector3.UP * (HandsOn.ARM - 0.04) * 0.5,
			Vector3(0.06, HandsOn.ARM - 0.04, 0.06), IRON)
	var bar: Vector3 = Vector3.UP * HandsOn.ARM
	drum(bar, HandsOn.GRIP, 0.5, metal, Vector3.RIGHT, handle)
	drum(bar, 0.036, 0.1, IRON, Vector3.RIGHT, handle)
	for side: float in [-1.0, 1.0]:
		drum(bar + Vector3.RIGHT * side * 0.25, 0.03, 0.03, metal, Vector3.RIGHT, handle)
	return handle


## The machine's own way of moving it, with nobody's hands on it.
func throw_lever(handle: Node3D, thrown: bool = true) -> void:
	create_tween().tween_property(handle, "rotation:x",
			HandsOn.SWING if thrown else -HandsOn.SWING, 0.28) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The hands of [param whose]: the player's, or Clem's.
func hands_of(whose: Node3D) -> HandsOn:
	if not _holds.has(whose):
		_holds[whose] = HandsOn.new(whose, look)
		add_child(_holds[whose])
	return _holds[whose]


## Has [param whose] pull [param handle] over. [param moves] is called as it starts to go
## and [param lands] as it stops, both at once if there are no hands to do it with. They hang
## on to it until [param keeps] says no.
func pull_lever(whose: Node3D, handle: Node3D, moves: Callable,
		lands: Callable = Callable(), keeps: Callable = Callable()) -> void:
	if hands_of(whose).pull(handle, moves, lands, keeps):
		return
	throw_lever(handle)
	if moves.is_valid():
		moves.call()
	if lands.is_valid():
		lands.call()


## A brass plate that sinks under whoever stands on it.
func plate(at: Vector3, axes: Basis = Basis.IDENTITY) -> MeshInstance3D:
	block(at + Vector3.UP * 0.01, Vector3(1.9, 0.05, 1.9), IRON, axes)
	# Set in a worn stone kerb, too low to trip on.
	for side: float in [-1.0, 1.0]:
		block(at + axes * Vector3(side * 1.07, 0.02, 0), Vector3(0.26, 0.09, 2.4), SLATE, axes * Basis(Vector3.UP, 0.012 * side))
		block(at + axes * Vector3(0, 0.02, side * 1.07), Vector3(1.88, 0.09, 0.26), SLATE, axes * Basis(Vector3.UP, 0.01 * side))
	var slab: MeshInstance3D = chunk(self, at + Vector3.UP * 0.09, Vector3(1.6, 0.12, 1.6), OLD_BRASS)
	# A sun cut into it, like the one on the mill's door.
	var sun: Node3D = Node3D.new()
	slab.add_child(sun)
	sun.scale = Vector3.ONE / slab.scale
	slab.basis = axes * slab.basis
	hoop(Vector3.UP * 0.061, 0.42, 0.07, GOLD, Vector3.UP, sun).scale.y *= 0.2
	drum(Vector3.UP * 0.06, 0.2, 0.012, GOLD, Vector3.UP, sun)
	for i: int in 8:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0)
		var ray: MeshInstance3D = chunk(sun, way * 0.6 + Vector3.UP * 0.061, Vector3(0.07, 0.01, 0.2), GOLD)
		ray.rotation.y = TAU * i / 8.0
	return slab


func weigh(plate_view: MeshInstance3D, at: Vector3, down: bool) -> void:
	plate_view.position.y = move_toward(plate_view.position.y, at.y + (0.0 if down else 0.09), 0.012)


## Sends Clem along [param points], in island metres, at a run.
func send_clem(points: PackedVector3Array, pace: float = 4.4) -> void:
	companion.halt()
	clem.set_present(true)
	clem.directed = true
	var walker: GroundWalker = clem.get_node(^"Walker") as GroundWalker
	walker.follow_ground = false
	walker.speed = pace
	walker.walk_via(points)
	(clem.get_node(^"Animator") as CrewAnimator).direct(&"Jog_Fwd", &"loop")
	_bound = true


## Whether Clem has just got there. Stands them still, looking at [param toward].
func clem_got_there(toward: Vector3) -> bool:
	if not _bound or (clem.get_node(^"Walker") as GroundWalker).is_walking:
		return false
	_bound = false
	(clem.get_node(^"Animator") as CrewAnimator).release_pose()
	clem.face_towards(toward)
	return true


func stand_clem(at: Vector3, toward: Vector3) -> void:
	companion.halt()
	_bound = false
	clem.set_present(true)
	clem.directed = true
	(clem.get_node(^"Walker") as GroundWalker).follow_ground = false
	(clem.get_node(^"Reach") as Interactable3D).enabled = false
	clem.global_position = at
	clem.reset_physics_interpolation()
	clem.face_towards(toward)


## Clem, standing still, calls out and points at [param toward]: here I am, and there it is.
func hail(toward: Vector3) -> void:
	clem.face_towards(toward)
	var animator: CrewAnimator = clem.get_node(^"Animator") as CrewAnimator
	# Clem is always the other twin.
	var path: String = HAIL_CLIP % ("girl" if Game.look == PlayerLook.Body.BOY else "boy")
	if animator.character and animator.character.learn(HAIL, path):
		animator.direct(HAIL)
		var face: ShapeFace = animator.character.get_node_or_null(^"Face") as ShapeFace
		if face:
			face.set_mood(&"surprised", 1.0, 0.15)
			get_tree().create_timer(CALLS_FOR, false, true).timeout.connect(
					face.set_mood.bind(&"worried", 1.0, 0.2))
			get_tree().create_timer(CALLS_FOR + 1.4, false, true).timeout.connect(
					face.set_mood.bind(FaceMoods.AUTO, 1.0, 0.5))
	call_out()


## Clem's voice alone, for when their hands are full.
func call_out() -> void:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.bus = &"MooringCavern"
	voice.unit_size = 14.0
	voice.volume_db = 2.0
	voice.position = Vector3.UP * 1.3
	clem.add_child(voice)
	ReactionVoices.play(voice, clem.person, Commotion.Kind.FLY_PAST, false, RandomNumberGenerator.new())
	get_tree().create_timer(3.0, false, true).timeout.connect(voice.queue_free)


## One of the dungeon's own sounds, from a place in this space.
func say(title: StringName, at: Vector3, volume: float = 0.0, pitch: float = 1.0,
		from: float = 0.0) -> AudioStreamPlayer3D:
	return knock(Sounds.clip(title), at, volume, pitch, from)


## A sound that goes on and on, heard [param reach] metres off.
func drone(title: StringName, at: Vector3, volume: float, reach: float,
		holder: Node3D = self) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = Sounds.loop(title)
	voice.bus = &"Ambience"
	voice.volume_db = volume
	voice.unit_size = 7.0
	voice.max_distance = reach
	voice.position = at
	holder.add_child(voice)
	voice.play()
	return voice


func knock(stream: AudioStream, at: Vector3, volume: float = 0.0, pitch: float = 1.0,
		from: float = 0.0) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.volume_db = volume
	voice.pitch_scale = pitch
	voice.unit_size = 12.0
	# Close to, no louder than asked: the engine would lift them all to the same.
	voice.max_db = minf(volume, 6.0)
	voice.bus = &"MooringCavern"
	voice.position = at
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	# The sound used in place of a recording may be over before that.
	var over: bool = stream != null and from >= stream.get_length()
	voice.play(0.0 if over else from)
	return voice


## White water thrown up where something heavy went in, gone in half a second.
func crown(at: Vector3, size: float) -> void:
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.95
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 48
	cone.rings = 4
	cone.cap_top = false
	cone.cap_bottom = false
	var water: ShaderMaterial = ShaderMaterial.new()
	water.shader = CROWN
	cone.material = water
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.mesh = cone
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	var rise: Callable = func(age: float) -> void:
		var tall: float = maxf(0.8 * size * sin(PI * (0.14 + 0.82 * age)), 0.05)
		var wide: float = size * lerpf(0.55, 0.95, 1.0 - pow(1.0 - age, 2.0))
		sheet.scale = Vector3(wide, tall, wide)
		sheet.position = at + Vector3.UP * (tall * 0.5 - 0.04)
		water.set_shader_parameter(&"spent", age)
	rise.call(0.0)
	var leap: Tween = sheet.create_tween()
	leap.tween_method(rise, 0.0, 1.0, 0.6)
	leap.tween_callback(sheet.queue_free)


## Drops and a ring where something goes into the water. Whoever calls it makes the sound.
func splash(at: Vector3, size: float) -> void:
	WaterSplash.make(self, to_global(at), size)
	for part: Node in get_child(-1).get_children():
		if part is AudioStreamPlayer3D:
			part.queue_free()
		elif part is CPUParticles3D:
			# Seen from close by, so soft dabs of spray instead of hard beads.
			var spray: CPUParticles3D = part as CPUParticles3D
			var dab: QuadMesh = QuadMesh.new()
			dab.size = Vector2(0.026, 0.085) * (0.75 + 0.35 * size)
			var paint: ShaderMaterial = ShaderMaterial.new()
			paint.shader = SPRAY
			dab.material = paint
			spray.mesh = dab
			spray.particle_flag_align_y = true
			spray.amount = int(40 + 50 * size)
			spray.scale_amount_min = 0.2
			spray.scale_amount_max = 1.15
		elif part is MeshInstance3D:
			# The same ring, painted for black water. The splash itself runs it out.
			var foam: ShaderMaterial = (part as MeshInstance3D).material_override as ShaderMaterial
			foam.shader = FOAM
			foam.set_shader_parameter(&"brush",
					(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))


## The height of the water a place in the world is in.
func water_top(world: Vector3) -> float:
	var at: Vector3 = pool_frame.affine_inverse() * to_local(world + Vector3.UP * 0.5)
	for pool: AABB in pools:
		if pool.has_point(at):
			at.y = pool.end.y
			return to_global(pool_frame * at).y
	return world.y


## Whether somebody whose feet are at [param world] is in deep water here.
func is_in_water(world: Vector3) -> bool:
	var at: Vector3 = pool_frame.affine_inverse() * to_local(world + Vector3.UP * 0.5)
	return pools.any(func(pool: AABB) -> bool: return pool.has_point(at))
