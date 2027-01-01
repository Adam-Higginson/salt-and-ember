extends "res://scripts/great_mooring/spaces/space.gd"
## Mill Hall and the well under it: one tall room round one wheel. It stands half
## turned, so the entrance is at local +Z. Heights are above the walkway.
##
## Positions on the machinery are given on the wheel: along its face (towards the
## sluices), up, and along its axle.

const Takes = preload("res://scripts/night/night_recordings.gd")
const CHAIN_GROANS: String = "res://assets/third_party/elevenlabs/opening/chain_groan.ogg"
const CHAIN_KNOCKS: AudioStream = preload("res://assets/audio/ship/hull_creak_3.ogg")
const HALL: PackedScene = preload("res://scenes/prototype/great_mooring/rooms/02_mill_hall.tscn")
const SKY: Shader = preload("res://shaders/great_mooring/sky_hole.gdshader")
const Wheel = preload("res://scripts/great_mooring/wheel.gd")
const Hoist = preload("res://scripts/great_mooring/spaces/hoist.gd")
const Deck = preload("res://scripts/great_mooring/walkway.gd")
const Timber = preload("res://scripts/great_mooring/spaces/bridge_timber.gd")
const WHEEL_YAW: float = -0.57
const WHEEL: Vector3 = Vector3(-0.82, 3.66, 0.67)
const LOW: float = -7.0
## Waist deep, so whoever wades there and the camera behind them stay out of the water.
const BED: float = -8.2
const POOL_TOP: float = -7.35
const FLOODED: float = -2.3
## Which way each door lies, from the middle.
const SLUICE_WAY: float = PI / 4
const EAST_WAY: float = -1.8283
const PIER_WAY: float = -1.0610
const HOIST_WAY: float = 1.8138
const CULVERT_WAY: float = -1.6325
const STAIR_WAY: float = -2.1164

## The cradle's arm turns on the wheel's axle, beside it. Turns are from its lowest.
const ARM: float = 8.0
const HANG: float = 0.85
const LANE: float = 4.1
const PACE: float = 0.55
## Clem's ring is met for the first time on the move, so there is longer to see it.
const HIGH_PAUSE: float = 5.0
const LOW_STOP: float = 0.26
## How far the stair's bars go up.
const STAIR_RISE: float = 2.9
const HIGH_STOP: float = 4.0
const PAUSE: float = 4.5
## How long the wheel is looked at before the gate it hauls begins to move.
const GATE_WAITS: float = 3.0
## Where the ring that ends the ride hangs, over the walkway, and where it sets you down.
const RING_WAY: float = 0.62
const RING_HIGH: float = 3.0
## Where Clem waits beside it: on the side you go on from.
const WAITS: float = 0.33
## The brass plate that holds the stair's bars up, by the gap in the rail, and how far short of
## it Clem stops to show you.
const PLATE_WAY: float = STAIR_WAY
const PLATE_OUT: float = 14.05
const BESIDE: float = PLATE_WAY + 0.27
## How far ahead of you Clem runs, in radians, and how long the two of you have first, if you
## stay for it.
const LEADS: float = 0.5
const REUNION: float = 1.5
## How fast the bars come down when nobody stands there.
const DROPS: float = 5.5
## The well has been under water for longer than anybody remembers.
const PAVING: Color = Color("333c4a")
## Where the wheel is looked at from when it starts, on the wheel.
const WHEEL_SHOT: Vector3 = Vector3(8.6, 3.4, 15.6)
## Where the spill off the flume meets the wheel.
const RIM: float = 7.7
const POOL: Vector2 = Vector2(11.5, 6.3)
## Where the lanterns hang over the walkway, in the order they catch: from the hoist round
## to the way out.
const LANTERNS: Array[float] = [2.2, 1.35, 0.95, 0.42, -0.42, -0.8, -1.4, -2.6]
## The lamps that never went out, and the boards they light.
const POOLS: Array[float] = [2.75, 1.6, 0.4, -0.45, -2.85]
# Width, height and depth of each course under a pier, from its head down.
const COURSES: Array[Vector3] = [Vector3(6.2, 0.7, 4.9), Vector3(4.9, 0.5, 3.6), Vector3(3.6, 0.55, 2.7),
		Vector3(3.1, 0.8, 2.3), Vector3(3.15, 0.8, 2.35), Vector3(3.2, 0.8, 2.4), Vector3(3.7, 0.7, 2.8),
		Vector3(4.2, 0.8, 3.2)]

## What is left of the bridge comes down through the culvert and into the wheel: from in
## among the buckets to the stone it is braced on, both on the wheel, and where it floats after.
const JAM_IN: Vector3 = Vector3(-5.0, -5.0, 0.9)
const JAM_OUT: Vector3 = Vector3(-12.1, -5.75, 2.9)
const AFLOAT: Vector3 = Vector3(-7.9, POOL_TOP + 0.02, 4.35)
## How often the current heaves at the wheel, and how far round the cradle hangs meanwhile.
const HEAVES: float = 2.3
const HELD_AT: float = 5.55

var _chain_links: Array[Node3D] = []
var hoist: Node3D
var _wheel: Wheel
var _pool: Sea
var _east: StaticBody3D
var _stair_bars: StaticBody3D
var _rail: StaticBody3D
var _grating: StaticBody3D
var _stream: Node3D
var _cradle: Node3D
var _cradle_ring: GoldRing
var _arm: Node3D
var _walk_ring: GoldRing
var _sunk: MeshInstance3D
# How far the stair's bars are up, in metres, and whether anybody has them.
var _raised: float = 0.0
var _is_held: bool = false
var _has_shown: bool = false
# Clem has been called to the plate.
var _called: bool = false
var _reunion: float = 0.0
var _met_at: Vector3 = Vector3.ZERO
var _voice: Speaker
var _turned: float = 0.0
var _rest: float = 0.0
# Whoever is on the cradle rode it here, and has yet to step off.
var _has_ridden: bool = false
var _clem_way: float = 0.0
# What Clem last called down about.
var _signalled: String = ""
var _clem_goal: float = INF
var _was_culvert: bool = false
var _gallery: OmniLight3D
var _gate_light: OmniLight3D
var _groans: AudioStreamPlayer3D
var _flume: AudioStreamPlayer3D
var _is_lit: bool = false
## Each light that wakes with the wheel: how bright before, and after.
var _sleepers: Dictionary[Node, Vector2] = {}
var _shaft: ShaderMaterial
var _jam: Timber
var _jam_light: OmniLight3D
var _is_jammed: bool = false
var _heave: float = 0.0


func build() -> void:
	chill = 0.55
	var hall: Node3D = HALL.instantiate() as Node3D
	add_child(hall)
	_wheel = hall.get_node(^"GreatWaterwheel") as Wheel
	# None of these is a lamp that anyone can see, so none may shine back off the wet floor.
	for light: Node in hall.find_children("*", "Light3D", true, false):
		(light as Light3D).light_specular = 0.08
	_pool = hall.get_node(^"Masonry/MillPool") as Sea
	_gallery = hall.get_node(^"GalleryLight") as OmniLight3D
	_gallery.light_color = Color("a79fc6")
	_sleepers = {_gallery: Vector2(0.8, 1.6), hall.get_node(^"WheelFill"): Vector2(1.0, 3.6),
			hall.get_node(^"Daylight"): Vector2(38, 49), hall.get_node(^"Rim"): Vector2(3, 8)}
	_shaft = (hall.get_node(^"Shaft") as MeshInstance3D).get_active_material(0) as ShaderMaterial
	var under: OmniLight3D = hall.get_node(^"Pool") as OmniLight3D
	under.light_color = Color("3f9aa8")
	under.light_energy = 2.4
	under.light_specular = 0.0
	vaulted("to_sluices", Vector3.FORWARD, 3, 1, -2, true, 0.95)
	ring_wall(22.0, -3.8, 14.3, 1.6, 48, STONE, [
		Vector4(0, 2.6, 0, 5.4), Vector4(SLUICE_WAY, 2.0, 0, 4.4),
		Vector4(EAST_WAY, 2.0, 0, 4.4), Vector4(PIER_WAY, 1.6, 0, 3.9)])
	# Real stones on its face, as high as anybody can see from the walkway.
	for i: int in 48:
		var way: float = TAU * (i + 0.5) / 48
		var free: bool = true
		for gap: Vector2 in [Vector2(0, 2.6), Vector2(SLUICE_WAY, 2.0), Vector2(EAST_WAY, 2.0), Vector2(PIER_WAY, 1.6)]:
			free = free and absf(angle_difference(way, gap.x)) * 21.0 > gap.y + 1.3
		if free:
			courses(on_walk(way + PI / 48, 21.0), on_walk(way - PI / 48, 21.0), 5.2, [], 0.0, i % 4)
	# An arch on every way out of the hall.
	for way: Vector3 in [Vector3(0, 2.6, 5.7), Vector3(SLUICE_WAY, 2.0, 4.8), Vector3(EAST_WAY, 2.0, 4.8),
			Vector3(PIER_WAY, 1.6, 4.3)]:
		rib(on_walk(way.x, 21.05), way.y, way.z, Basis(Vector3.UP, way.x + PI))
		# The square hole behind it, filled in above the arch's shoulders.
		for side: float in [-1.0, 1.0]:
			block(on_walk(way.x, 21.4) + on_walk(way.x + PI * 0.5 * side, way.y * 0.86) + Vector3.UP * (way.z - 0.75),
					Vector3(way.y * 0.44, 1.7, 0.3), DARK, Basis(Vector3.UP, way.x))
	rib(Vector3(0, 0, 22.95), 2.6, 5.4, Basis.IDENTITY, true)
	for side: float in [-1.0, 1.0]:
		courses(Vector3(side * 4.55, 0, 24.7 - side * 1.7), Vector3(side * 4.55, 0, 24.7 + side * 1.7), 4.4)
	# The ground round the well, and the hole the hoist comes up through.
	ring_wall(19.2, -4.0, -3.5, 5.6, 48, DARK, [Vector4(HOIST_WAY, 1.8, -4.0, -3.5)])
	ring_wall(16.95, BED - 0.5, -3.7, 0.6, 48, DARK, [
		# The bare ends of it stop behind the piers at the stair, out of the camera's way.
		Vector4(CULVERT_WAY, 1.6, LOW, -4.0), Vector4(STAIR_WAY, 2.1, LOW, -4.0)])
	_roof()
	_well_floor()
	_footings()
	_gallery_pools()
	_doors()
	_cradle_works()
	_clems_ring()
	_chain_tail()
	block(Vector3(0, -0.25, 25.25), Vector3(9.4, 0.46, 4.5), STONE, Basis.IDENTITY, true)


## From the wheel's own directions to this space's.
static func on_wheel(at: Vector3) -> Vector3:
	return Vector3(WHEEL.x, 0, WHEEL.z) + Basis(Vector3.UP, WHEEL_YAW) * at


static func off_wheel(at: Vector3) -> Vector3:
	return Basis(Vector3.UP, -WHEEL_YAW) * (at - Vector3(WHEEL.x, 0, WHEEL.z))


static func on_walk(way: float, radius: float = Deck.RADIUS) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, way) * radius


# The mill was built into a cave: rock closes over the gallery, broken where the
# daylight comes in, and stands behind the timbers all round the well.
func _roof() -> void:
	var rock: Cave = Cave.new()
	rock.turned([Vector2(21.6, 10.6), Vector2(21.0, 13.2), Vector2(18.0, 15.4), Vector2(11, 16.6),
			Vector2(0.4, 17.0)], 2.3, [], Vector3(9.4, 6.6, 2.1))
	var well: Cave = Cave.new()
	well.turned([Vector2(16.55, LOW - 0.1), Vector2(16.6, -5.0), Vector2(17.2, -3.9)], 0.75, [
			Vector4(CULVERT_WAY, 1.6, LOW - 0.2, -4.0), Vector4(STAIR_WAY, 1.35, LOW - 0.2, -4.0),
			Vector4(HOIST_WAY, 1.8, LOW - 0.2, -3.4)])
	# The way down to the black stair: an arch that has slipped, and a pier over the squared
	# end of the wall either side of it.
	var sill: Vector3 = on_walk(STAIR_WAY, 16.55) + Vector3.UP * LOW
	var across: Basis = Basis(Vector3.UP, STAIR_WAY + PI)
	rib(sill, 1.35, 3.9, across, true)
	for side: float in [-1.0, 1.0]:
		pillar(sill + across.x * side * 2.25 + across.z * 0.05, 4.3, 1.1, across, 0.9)
	hew(well, 0.45, 0.8)
	# Bedrock under the masonry between the doors, no higher than the walkway: angle, and how
	# much of it. It is kept dark, or it is the first thing anybody looks at.
	var bed: Cave = Cave.new()
	bed.dim = 0.55
	for spot: Vector2 in [Vector2(0.39, 2.6), Vector2(1.28, 3.6), Vector2(2.4, 4.4),
			Vector2(3.0, 3.0), Vector2(-2.5, 4.6), Vector2(-1.44, 2.8), Vector2(-0.5, 4.0)]:
		for i: int in 3:
			var up: float = spot.y * [0.3, 0.42, 0.2][i]
			var way: float = spot.x + 0.13 * (i - 1)
			var at: Vector3 = on_walk(way, 18.7 + 0.3 * sin(i * 2.0 + spot.x))
			bed.boulder(at + Vector3.UP * (up * 0.45 - 2.2), Vector3(1.9 + 0.3 * sin(i * 1.7 + spot.x),
					up * 0.55 + 1.6, 0.95), way + 0.15 * sin(i * 3.3 + spot.x),
					Vector2(0.06, 0.1) * sin(i * 2.7 + spot.x))
	hew(bed, 0.4, 0.8)
	# Great shoulders of it hanging over the hall.
	for i: int in 11:
		var way: float = 1.2 + i * 0.52
		rock.boulder(on_walk(way, 15.6 + 1.6 * sin(i * 2.1)) + Vector3.UP * (15.5 + 0.4 * sin(i * 1.3)),
				Vector3(4.2 + sin(i * 1.7), 1.5 + 0.5 * sin(i * 2.9), 2.8), way + 0.3 * sin(i * 4.0))
	# Broken blocks of it let into the roof, or one this high is a cloudy sky. None where
	# the flume comes in.
	for i: int in 16:
		var way: float = 1.35 + i * 0.36
		var out: float = 13.6 + 2.6 * sin(i * 2.3)
		var long: float = 2.6 + 0.9 * sin(i * 3.7)
		rock.boulder(on_walk(way, out) + Vector3.UP * (17.4 - long * 0.4),
				Vector3(1.5 + 0.4 * sin(i * 1.9), long, 1.2), way * 2.0, Vector2(0.12, 0.1) * sin(i * 5.1))
	rock.dim = 0.24
	hew(rock, 0.3, 0.8)
	for spot: Vector3 in [Vector3(0.47, 12.2, 3.6), Vector3(-0.62, 12.4, 4.4), Vector3(2.35, 12.3, 4.0),
			Vector3(-2.4, 12.2, 3.4), Vector3(1.45, 12.3, 3.0), Vector3(-1.5, 12.2, 3.2)]:
		var lie: Basis = Basis(Vector3.UP, spot.x + PI)
		for i: int in 3:
			moss(on_walk(spot.x + 0.07 * (i - 1), 17.6) + Vector3.UP * (spot.y + 0.3 * (i % 2)),
					1.6 - 0.3 * absi(i - 1), spot.z * (1.0 - 0.35 * absi(i - 1)), lie)
	# Springs find their way out over the rocks.
	for i: int in 2:
		var way: float = [-0.56, 2.46][i]
		var trickle: Waterfall = Waterfall.new()
		trickle.position = on_walk(way, 17.7) + Vector3.UP * 5.9
		trickle.rotation.y = way + PI
		add_child(trickle)
		trickle.build([Vector2(0, -0.5), Vector2(0, 0), Vector2(0, 0.5)], 0.0, 8.0, 0.32, 40 + i)
	# The wheel is what the hall is for: warm, where all else is cool.
	var sun: SpotLight3D = SpotLight3D.new()
	sun.position = Vector3(9.0, 11.5, 11.0)
	sun.light_color = Color("ffb877")
	_sleepers[sun] = Vector2(11, 16)
	sun.spot_range = 24.0
	sun.spot_angle = 33.0
	sun.light_specular = 0.2
	add_child(sun)
	sun.look_at_from_position(to_global(sun.position), to_global(WHEEL + Vector3.UP * 1.5))
	# Cold light behind it, so that its rim and spokes stand out black from the entrance.
	var behind: OmniLight3D = lamp(WHEEL + Vector3(-7.0, 3.0, -7.0), Color("6f9be0"), 17, 4.6)
	behind.light_specular = 0.2
	behind.light_volumetric_fog_energy = 3.0
	_roof_light(Vector3(9.4, 17.6, 6.6), Vector3(-5.0, -2.0, 2.4), 0.42)
	# Nothing above the crack but sky.
	_open_sky(Vector3(9.4, 18.4, 6.6), 13.0)
	# And beyond it more rock, for anybody who looks past the edges from high on the wheel.
	drum(Vector3(0, 19.2, 0), 25.0, 0.1, EARTH)


func _well_floor() -> void:
	var axes: Basis = Basis(Vector3.UP, WHEEL_YAW)
	# A round floor in strips along the wheel, round the pool under it. The strips
	# end inside the round wall, clear of the passages beyond.
	var centre: Vector3 = off_wheel(Vector3.ZERO)
	var deep: float = (17.0 - POOL.y) / 5.0
	for i: int in range(-5, 6):
		if i == 0:
			continue
		var from: float = signf(i) * (POOL.y + deep * (absi(i) - 1))
		var to: float = signf(i) * (POOL.y + deep * absi(i))
		var edge: float = minf(absf(from - centre.z), absf(to - centre.z))
		var reach: float = sqrt(maxf(0.0, 17.0 * 17.0 - edge * edge))
		block(on_wheel(Vector3(centre.x, LOW - 0.9, (from + to) * 0.5)),
				Vector3(reach * 2, 1.8, deep), PAVING, axes, true)
	for side: float in [-1.0, 1.0]:
		var out: float = centre.x + side * 16.2
		block(on_wheel(Vector3((side * POOL.x + out) * 0.5, LOW - 0.9, 0)),
				Vector3(absf(out - side * POOL.x), 1.8, POOL.y * 2), PAVING, axes, true)
	block(on_wheel(Vector3(0, BED - 0.25, 0)), Vector3(POOL.x * 2, 0.5, POOL.y * 2), DARK, axes, true)
	# A worn sill under the stair's gate, over the ragged ends of the strips.
	block(on_walk(STAIR_WAY, 16.75) + Vector3.UP * (LOW - 0.21), Vector3(3.1, 0.5, 2.1), PAVING,
			Basis(Vector3.UP, STAIR_WAY))
	# The way up out of the water, by the black stair.
	flight(on_wheel(Vector3(-11.6, LOW, 0)), on_wheel(Vector3(-8.2, BED, 0)), 5.0)
	var frame: AABB = AABB(Vector3(-POOL.x, BED - 0.4, -POOL.y),
			Vector3(POOL.x * 2, POOL_TOP - BED + 0.4, POOL.y * 2))
	pools = [frame]
	pool_frame = Transform3D(axes, on_wheel(Vector3.ZERO))
	lamp(on_wheel(Vector3(-9, -3.4, 8.5)), Color("8fa9b8"), 15, 2.2)
	lamp(on_wheel(Vector3(5, -3.4, -8.5)), Color("8fa9b8"), 15, 1.6)
	for side: float in [-1.0, 1.0]:
		_lamp(on_walk(STAIR_WAY + side * 0.14, 16.2) + Vector3.UP * (LOW + 2.4), 8)


# The piers that carry the axle were built on two stumps of the bedrock, which only show
# once the water is gone. They keep clear of the cradle as it swings by.
func _footings() -> void:
	var axes: Basis = Basis(Vector3.UP, WHEEL_YAW)
	var has_stone: bool = ResourceLoader.exists(MODEL_WALL)
	for side: float in [-1.0, 1.0]:
		var middle: Vector3 = Vector3(0, 0, side * 7.0)
		# Courses of the same stone: a wide head that carries the whole of the pier, a shaft
		# narrow enough to shoot past at the ring on the cradle, and a stepped foot in the pool.
		var y: float = -1.95
		for row: int in COURSES.size():
			var course: Vector3 = COURSES[row]
			y -= course.y * 0.5
			var count: int = 3 - row % 2
			for i: int in count if row < 3 or not has_stone else 0:
				var wide: float = course.x / count
				var nudge: float = 0.03 * sin(row * 3.1 + i * 1.7 + side)
				var at: Vector3 = on_wheel(middle + Vector3((i + 0.5) * wide - course.x * 0.5, y, nudge))
				var stone: Vector3 = Vector3(wide - 0.03, course.y - 0.03, course.z + nudge)
				if not has_stone:
					block(at, stone, STONE, axes)
					continue
				# A worn face on each side of it, and a flag underneath.
				for face: float in [-1.0, 1.0]:
					fit(MODEL_SLAB, at + axes.z * face * (stone.z * 0.5 - 0.15), Vector3(stone.x, 0.3, stone.y),
							axes * Basis(Vector3.UP, 0.0 if face > 0 else PI) * Basis(Vector3.RIGHT, PI / 2))
				if i == 0 or i == count - 1:
					var end: float = -1.0 if i == 0 else 1.0
					fit(MODEL_SLAB, at + axes.x * end * (stone.x * 0.5 - 0.15), Vector3(stone.z, 0.3, stone.y),
							axes * Basis(Vector3.UP, end * PI / 2) * Basis(Vector3.RIGHT, PI / 2))
			block(on_wheel(middle + Vector3.UP * y),
					Vector3(course.x - 0.12, course.y, course.z - 0.12), DARK, axes)
			# As solid as it looks, or the camera goes inside it.
			if y < -2.0:
				barrier(on_wheel(middle + Vector3.UP * y), course, axes)
			y -= course.y * 0.5
		# The shaft and the foot are big stones, laid round all four faces: middle, height, size.
		for part: Array in [[-4.9, 2.42, Vector2(3.16, 2.36)], [-6.85, 1.5, Vector2(3.95, 3.0)]] if has_stone else []:
			var at: float = part[0]
			var tall: float = part[1]
			var broad: Vector2 = part[2]
			for turn: int in 4:
				var facing: Basis = Basis(Vector3.UP, turn * PI / 2)
				var wide: float = broad.x if turn % 2 == 0 else broad.y
				var out: float = (broad.y if turn % 2 == 0 else broad.x) * 0.5 - 0.12
				fit(MODEL_WALL, on_wheel(middle + facing.z * out + Vector3.UP * at), Vector3(wide, tall, 0.3),
						axes * facing * Basis(Vector3.BACK, PI * (turn % 2)))
		for face: float in [-1.0, 1.0]:
			moss(on_wheel(middle + Vector3(0.4 * face, -2.55, face * 2.5)), 1.7, 0.8,
					axes * Basis(Vector3.UP, 0.0 if face > 0 else PI))
	# Fallen rock at the corners of the pool, where a square edge would show. None at the first
	# corner: the culvert comes out there, and it would turn people into the water.
	var fallen: Cave = Cave.new()
	for i: int in range(1, 4):
		var corner: Vector3 = Vector3(POOL.x * (1 if i % 2 else -1), LOW, POOL.y * (1 if i < 2 else -1))
		for j: int in 3:
			var big: float = [0.95, 0.6, 0.42][j]
			var off: Vector3 = Vector3(signf(corner.x) * (0.5 - j * 1.15), 0, signf(corner.z) * 0.6)
			fallen.boulder(on_wheel(corner + off) + Vector3.UP * big * 0.25,
					Vector3(big * 1.2, big * 0.8, big), i * 1.9 + j * 2.3,
					Vector2(0.2 * sin(i * 3.1 + j), 0.22 * sin(i + j * 2.7)))
		barrier(on_wheel(corner + Vector3(signf(corner.x) * 0.5, 0.4, signf(corner.z) * 0.6)),
				Vector3(1.9, 1.2, 1.6), axes)
	fallen.dim = 0.55
	hew(fallen, 0.2, 0.9)


func _doors() -> void:
	_east = _door_bars(EAST_WAY, 22.0, 0, 4.0, 4.4)
	_gate_light = lamp(on_walk(EAST_WAY, 19.6) + Vector3.UP * 3.4, Color("ffbf78"), 7, 0.0)
	_grating = _door_bars(PIER_WAY, 22.0, 0, 3.2, 3.9)
	_stair_bars = _door_bars(STAIR_WAY, 16.8, LOW, 2.7, 3.0)
	# Chains that say which gate the wheel hauls, and which the plate does.
	var above: Vector3 = on_walk(EAST_WAY, 21.0) + Vector3.UP * 5.4
	links(on_walk(EAST_WAY, 21.0) + Vector3.UP * 4.4, above)
	links(above, WHEEL + Vector3.UP * 1.2, 0.5)
	var hatch: Vector3 = on_walk(STAIR_WAY, 16.3) + Vector3.UP * -4.0
	var over: Vector3 = on_walk(STAIR_WAY, 16.3) + Vector3.UP * 0.5
	links(hatch, over)
	links(over, on_walk(PLATE_WAY, PLATE_OUT + 0.9) + Vector3.UP * 0.07)
	_sunk = plate(on_walk(PLATE_WAY, PLATE_OUT), Basis(Vector3.UP, PLATE_WAY))
	# The one gate in the walkway's inner rail.
	var a: Vector3 = on_walk(TAU * Deck.GATE / Deck.COUNT, Deck.RADIUS - Deck.HALF)
	var b: Vector3 = on_walk(TAU * (Deck.GATE + 1) / Deck.COUNT, Deck.RADIUS - Deck.HALF)
	_rail = StaticBody3D.new()
	_rail.transform = Transform3D(Basis.looking_at(b - a), (a + b) * 0.5)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.14, 2, a.distance_to(b))
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	shape.position.y = 1.0
	_rail.add_child(shape)
	for h: float in [0.4, 0.95]:
		chunk(_rail, Vector3.UP * h, Vector3(0.1, 0.1, a.distance_to(b)), GOLD)
	add_child(_rail)


func _door_bars(way: float, radius: float, low: float, wide: float, tall: float) -> StaticBody3D:
	return bars(on_walk(way, radius) + Vector3.UP * low, Basis(Vector3.UP, way), wide, tall)


func _cradle_works() -> void:
	_arm = Node3D.new()
	_arm.transform = Transform3D(Basis(Vector3.UP, WHEEL_YAW), WHEEL)
	add_child(_arm)
	for a: float in [LANE - 1.0, LANE + 0.95]:
		# Its paint thins it away by itself where it comes right up against the lens.
		chunk(_arm, Vector3(0, -3.0, a), Vector3(0.34, 11.0, 0.24), OAK.darkened(0.45))
		for y: float in [-8.46, -5.2, -0.4, 2.3]:
			chunk(_arm, Vector3(0, y, a), Vector3(0.39, 0.22, 0.29), IRON)
	# The weight that balances the rider: an iron drum with brass hoops.
	drum(Vector3(0, 2.7, LANE), 0.8, 1.5, IRON, Vector3.BACK, _arm)
	for hoop: float in [-0.55, 0.55]:
		drum(Vector3(0, 2.7, LANE + hoop), 0.84, 0.14, GOLD, Vector3.BACK, _arm)
	drum(Vector3(0, -ARM, LANE), 0.09, 2.5, IRON, Vector3.BACK, _arm)
	# A ring on a short iron strap, always hanging straight down as the wheel goes round.
	_cradle = Node3D.new()
	_cradle.basis = Basis(Vector3.UP, WHEEL_YAW)
	add_child(_cradle)
	_fade(piece(Vector3(0.14, HANG - GoldRing.RADIUS + 0.24, 0.3), IRON,
			Vector3(0, (HANG + GoldRing.RADIUS - 0.14) / 2, 0), _cradle), 1.5)
	drum(Vector3(0, HANG, 0), 0.17, 0.5, GOLD, Vector3.BACK, _cradle)
	_cradle_ring = GoldRing.make(Vector3.ZERO, Vector3.ZERO, Vector3.LEFT, 5.0) as GoldRing
	_cradle_ring.hangs = true
	_cradle_ring.travels = true
	_cradle.add_child(_cradle_ring)
	_fade(_cradle_ring.get_node(^"Band") as GeometryInstance3D, 2.2)
	# The one warm thing down here, and it is where to go.
	var glow: OmniLight3D = OmniLight3D.new()
	glow.position = Vector3(0, -0.3, 0)
	glow.light_color = Color("ffc27a")
	glow.light_energy = 1.4
	glow.omni_range = 5.5
	glow.light_specular = 0.12
	_cradle.add_child(glow)
	_place_cradle()


# Fades out of the way when the camera comes up behind the rider.
func _fade(view: GeometryInstance3D, nearest: float) -> void:
	view.visibility_range_begin = nearest
	view.visibility_range_begin_margin = 0.12
	view.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


# Nothing above the crack but the evening, and broken rock round it.
func _open_sky(at: Vector3, wide: float) -> void:
	var sky: ShaderMaterial = ShaderMaterial.new()
	sky.shader = SKY
	sky.set_shader_parameter(&"noise", (Finish.surface(OAK) as ShaderMaterial).get_shader_parameter(&"brush"))
	sky.set_shader_parameter(&"core", Color("fff1cf"))
	sky.set_shader_parameter(&"rim", Color("e9c79a"))
	sky.set_shader_parameter(&"lip", Color("3a3330"))
	sky.set_shader_parameter(&"energy", 1.0)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * wide
	quad.material = sky
	var hole: MeshInstance3D = MeshInstance3D.new()
	hole.mesh = quad
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), at)
	add_child(hole)


# It hangs cold until somebody is on their way up to it, or a long shot from the well's floor
# would do instead of the wheel.
func _clems_ring() -> void:
	var at: Vector3 = on_walk(RING_WAY, 13.7) + Vector3.UP * RING_HIGH
	var toward: Vector3 = (on_wheel(Vector3(ARM * 0.75, 0, LANE)) - at).slide(Vector3.UP).normalized()
	_walk_ring = GoldRing.make(at, on_walk(RING_WAY, 14.2), toward, 5.0) as GoldRing
	add_child(_walk_ring)
	span(at + Vector3.UP * 0.6, at + Vector3.UP * 11.0, 0.1, 0.1, IRON)
	drum(at + Vector3.UP * 0.66, 0.16, 0.34, IRON, toward)
	_lamp(on_walk(RING_WAY - 0.15, 15.0) + Vector3.UP * 2.3, 7, 1.0)


## Whether the great chain is in the picture, no further off than [param from] metres.
func sees_chain(from: float) -> bool:
	var view: Camera3D = get_viewport().get_camera_3d()
	if view == null:
		return false
	for link: Node3D in _chain_links:
		if view.is_position_in_frustum(link.global_position) \
				and view.global_position.distance_to(link.global_position) < from:
			return true
	return false


## Something down below has hold of the far end of it, for a moment.
func tug_chain() -> void:
	var axis: Vector3 = (inside(Map.CHAIN_END) - inside(Map.CHAIN_TOP)).normalized()
	for i: int in _chain_links.size():
		var link: Node3D = _chain_links[i]
		var lay: Vector3 = link.position
		var pull: Tween = link.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		# The low end goes first, and it runs up through the roof.
		pull.tween_interval(0.05 * (_chain_links.size() - 1 - i))
		pull.tween_property(link, "position", lay + axis * 0.34, 0.16).set_trans(Tween.TRANS_QUAD)
		pull.tween_interval(0.7)
		pull.tween_property(link, "position", lay, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not _chain_links.is_empty():
		knock(Takes.clip(CHAIN_GROANS, CHAIN_KNOCKS), _chain_links[-1].position, -3.0, 0.8)
	player.camera_rig.shake(0.03, axis)


func _chain_tail() -> void:
	var had: int = get_child_count()
	var from: Vector3 = inside(Map.CHAIN_TOP)
	var to: Vector3 = inside(Map.CHAIN_END)
	var axis: Vector3 = (to - from).normalized()
	var pitch: float = 3.9 * 0.82
	var turn: Basis = Basis(Quaternion(Vector3.UP, axis))
	for i: int in ceili(from.distance_to(to) / pitch):
		var at: Vector3 = from + axis * pitch * i
		if at.y > 16.5 or Vector2(at.x, at.z).length() > 23.5:
			continue
		var axes: Basis = turn * Basis(Vector3.UP, 0.44 + (PI / 2 if i % 2 else 0.0))
		if not fit(MODEL_LINK, at, Vector3(2.62, 4.73, 0.85), axes):
			for side: float in [-1.0, 1.0]:
				block(at + axes.x * side * 0.9, Vector3(0.5, 4.0, 0.5), IRON, axes)
				block(at + axes.y * side * 1.85, Vector3(2.2, 0.5, 0.5), IRON, axes)
	for i: int in range(had, get_child_count()):
		if get_child(i) is MeshInstance3D or not get_child(i) is CollisionObject3D and get_child(i) is Node3D:
			_chain_links.append(get_child(i) as Node3D)


func restore() -> void:
	_wheel.restored_preview = done("sluices")
	_wake_lights(1.0 if done("sluices") else 0.0)
	_walk_ring.set_lit(false)
	_was_culvert = done("culvert")
	if done("sluices"):
		slide_gate(_east, 4.2, 0.0)
		_gate_light.light_energy = 1.6
		_feed_wheel()
		_drained()
	else:
		_cradle_ring.set_lit(false)
	if is_stuck():
		_set_jammed(true)
	elif done("freed"):
		_wreck()
		_float_wreck()
	if done("chain"):
		_light_up(0.0)
	if done("loft"):
		_open_rail(0.0)
		_raised = 0.0 if done("stair") else STAIR_RISE
		_is_held = _raised > 0.0
		_stair_bars.position.y = LOW + _raised
	if not is_together() and done("culvert"):
		_clem_way = BESIDE if done("met") and not done("loft") else _station()
		_clem_goal = _clem_way
		stand_clem(to_global(_stand(_clem_way)), to_global(on_wheel(Vector3(0, LOW, 0))))


# The chain holds, and the hall is awake for good: its lanterns catch one after another,
# [param apart] seconds between them, and the gallery turns from dusk to evening.
func _light_up(apart: float) -> void:
	_is_lit = true
	for i: int in LANTERNS.size():
		if apart > 0.0:
			get_tree().create_timer(0.4 + i * apart, false, true).timeout.connect(
					_hang_lantern.bind(LANTERNS[i], 0.8))
		else:
			_hang_lantern(LANTERNS[i], 0.0)
	var warm: Tween = create_tween().set_parallel()
	var time: float = maxf(0.01, apart * LANTERNS.size())
	# Cooler and weaker than they are, or there is no shade left between them.
	warm.tween_property(_gallery, "light_color", Color("8d93c4"), time)
	warm.tween_property(_gallery, "light_energy", 1.2, time)


# Somebody kept a few of the gallery's lamps going all this time. They light the boards by them.
func _gallery_pools() -> void:
	for way: float in POOLS:
		var post: Vector3 = on_walk(way, Deck.RADIUS + Deck.HALF - 0.14)
		var at: Vector3 = on_walk(way, Deck.RADIUS + Deck.HALF - 0.62) + Vector3.UP * 1.85
		block(post + Vector3.UP * 1.4, Vector3(0.17, 2.8, 0.17), OAK, Basis(Vector3.UP, way))
		span(post + Vector3.UP * 2.68, at + Vector3.UP * 0.83, 0.07, 0.07, IRON)
		span(at + Vector3.UP * 0.83, at + Vector3.UP * 0.5, 0.03, 0.03, IRON)
		_lamp(at, 5.2, 0.95)
	# On the well floor, under the ring that comes round.
	lamp(inside(Vector3(2.4, 0.4, 78.6)), Color("ffb868"), 7.5, 4.0).light_specular = 0.0


func _hang_lantern(way: float, seconds: float) -> void:
	var at: Vector3 = on_walk(way) + Vector3.UP * 4.3
	_lamp(at, 7.5, 1.2)
	var light: OmniLight3D = get_child(get_child_count() - 1) as OmniLight3D
	light.light_energy *= 1.2
	span(at + Vector3.UP * 0.6, at + Vector3.UP * 8.5, 0.05, 0.05, IRON)
	if seconds > 0.0:
		var full: float = light.light_energy
		light.light_energy = 0.0
		create_tween().tween_property(light, "light_energy", full, seconds) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Whether the twins are side by side, or could be.
func is_together() -> bool:
	return not done("parted") or done("clem_back")


# Dimmer than the island's own falls, which stand in daylight.
func _spill(way: PackedVector2Array, from: float, to: float, half_width: float) -> Waterfall:
	var fall: Waterfall = Waterfall.new()
	_stream.add_child(fall)
	fall.build(way, from, from - to, half_width, 71)
	var curtains: GeometryInstance3D = fall.get_node(^"Curtains") as GeometryInstance3D
	var dim: ShaderMaterial = curtains.material_override.duplicate() as ShaderMaterial
	var looks: Dictionary[StringName, Variant] = {&"white_colour": Color(0.48, 0.6, 0.68),
			&"shade_colour": Color(0.11, 0.26, 0.34), &"own_light": 0.03, &"through_light": 0.25,
			&"tearing": 0.8}
	for key: StringName in looks:
		dim.set_shader_parameter(key, looks[key])
	curtains.material_override = dim
	# Its mist too: the lamps are close, and white spray under them burns out.
	var mist: GeometryInstance3D = fall.get_node(^"Mist") as GeometryInstance3D
	var damp: ShaderMaterial = mist.material_override.duplicate() as ShaderMaterial
	damp.set_shader_parameter(&"colour", Color(0.30, 0.40, 0.48))
	damp.set_shader_parameter(&"own_light", 0.02)
	damp.set_shader_parameter(&"boil", 0.4)
	mist.material_override = damp
	return fall


# 0 is asleep and 1 awake.
func _wake_lights(share: float) -> void:
	for one: Node in _sleepers:
		var range_of: Vector2 = _sleepers[one]
		(one as Light3D).light_energy = lerpf(range_of.x, range_of.y, share)
	if _shaft:
		_shaft.set_shader_parameter(&"energy", lerpf(0.24, 0.36, share))


## The tank is full: water down the flume, and the whole hall wakes.
func start() -> void:
	_feed_wheel()
	_wheel.restored_preview = true
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT) \
			.tween_method(_wake_lights, 0.0, 1.0, 6.0)
	# It waits to be looked at. Leaving before it moves loses nothing: a saved game opens it.
	get_tree().create_timer(GATE_WAITS, false, true).timeout.connect(haul_gate.bind(_east, 4.2, 6.0))
	create_tween().tween_property(_gate_light, "light_energy", 3.2, 1.0).set_delay(GATE_WAITS - 0.4)
	# The axle takes the weight, and the first water comes down the flume.
	knock(preload("res://assets/audio/ship/hull_creak_3.ogg"), WHEEL, 6.0, 0.6)
	say(&"maw_bursts", on_wheel(Vector3(2, 10, 0)), 2.0, 0.7)
	var draining: AudioStreamPlayer3D = drone(&"channel", Vector3(0, FLOODED, 6), 0.0, 60.0)
	draining.pitch_scale = 0.7
	var hush: Tween = create_tween()
	hush.tween_property(draining, "volume_db", -40.0, 2.5).set_delay(9.0)
	hush.tween_callback(draining.queue_free)
	var sink: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sink.tween_property(_pool, "position:y", POOL_TOP, 11.0)
	sink.tween_callback(_drained)


# The pool that never drains, trimmed to the space under the wheel.
func _drained() -> void:
	var water: PlaneMesh = (_pool.mesh as PlaneMesh).duplicate() as PlaneMesh
	water.size = POOL * 2
	water.subdivide_width = 120
	water.subdivide_depth = 66
	_pool.mesh = water
	# A still black pool in the dark, no longer a flood.
	var still: ShaderMaterial = _pool.material_override as ShaderMaterial
	var looks: Dictionary[StringName, Variant] = {&"deep_color": Color("03111a"),
			&"crest_color": Color("071f28"), &"clear_tint": Color("12363c"), &"edge_foam": 0.08,
			# Small broken ripples, for somebody up to the chest in it.
			&"paint_waves": 0.6, &"paint_wave_length": 1.3, &"detail_scale": 0.16,
			&"reflection_bands": 4.0, &"fresnel_power": 3.2,
			&"edge_foam_width": 0.15, &"crest_foam_from": 1.0, &"glimmer": 0.1,
			&"detail_strength": 0.55, &"lamp_streaks": 0.9, &"sky_reflection": Color("173540"),
			&"night_glow": 0.05}
	for key: StringName in looks:
		still.set_shader_parameter(key, looks[key])
	for swell: WaveLayer in _pool.settings.layers:
		swell.amplitude *= 0.14
	_pool.transform = Transform3D(Basis(Vector3.UP, WHEEL_YAW),
			Vector3(WHEEL.x, POOL_TOP, WHEEL.z))


func _feed_wheel() -> void:
	var from: Vector3 = Vector3(16.4, 13.9, 16.1)
	var to: Vector3 = Vector3(5.1, 13.3, 4.6)
	_stream = Node3D.new()
	add_child(_stream)
	var turning: AudioStreamPlayer3D = drone(&"wheel_turns", on_wheel(Vector3(0, 2.0, 0)), -24.0,
			60.0, _stream)
	create_tween().tween_property(turning, "volume_db", 0.0 if done("chain") else 7.0, 1.5)
	_groans = turning
	_flume = drone(&"channel", to, 4.0 if done("chain") else -5.0, 40.0, _stream)
	var flat: MeshInstance3D = chunk(_stream, (from + to) * 0.5,
			Vector3(2.2, 0.16, from.distance_to(to)), Color("17778d"))
	flat.basis = Basis.looking_at((to - from).normalized())
	# What the buckets don't catch bursts on the rim, and a thinner fall goes on down.
	var over: PackedVector2Array = []
	# Slantwise, or from the walkway it is a sheet of card seen from its edge.
	for step: Vector2 in [Vector2(10.2, 0.2), Vector2(9.8, 0.7), Vector2(9.4, 1.2)]:
		var at: Vector3 = on_wheel(Vector3(step.x, 0, step.y))
		over.append(Vector2(at.x, at.z))
	# One sheet from top to bottom: only the spray of the short one shows, off the rim.
	(_spill(over, 13.2, RIM, 0.7).get_node(^"Curtains") as Node3D).hide()
	_spill(over, 13.2, POOL_TOP, 0.6)
	# Off the end of the flume in a torn sheet.
	var on: Vector3 = (to - from).slide(Vector3.UP).normalized()
	var off: PackedVector2Array = []
	for i: int in 3:
		var edge: Vector3 = to + on * (i * 0.3 - 0.1)
		off.append(Vector2(edge.x, edge.z))
	_spill(off, to.y + 0.08, to.y - 2.2, 1.05)


func _place_cradle() -> void:
	var angle: float = -PI / 2 - _turned
	_cradle.position = on_wheel(Vector3(ARM * cos(angle),
			WHEEL.y + ARM * sin(angle) - HANG, LANE))
	_arm.basis = Basis(Vector3.UP, WHEEL_YAW) * Basis(Vector3.BACK, -_turned)


func is_aboard() -> bool:
	return launcher != null and launcher.hangs_from() == _cradle_ring


func run(delta: float) -> void:
	if _groans and done("chain"):
		# Water over timber on the way home, where it was timber over water.
		_groans.volume_db = move_toward(_groans.volume_db, -2.0, delta * 6.0)
		_flume.volume_db = move_toward(_flume.volume_db, 4.0, delta * 6.0)
	# As the hoist brings them up into it.
	if done("chain") and not _is_lit and here().y > -3.0:
		_light_up(0.3)
	# The hall wakes as the player comes out into it, so nobody misses it.
	if done("sluices") and _stream == null and _is_in_hall():
		start()
		# Three quarters on, so that it is plainly a wheel, with the water landing on it.
		if look.at_work(player, to_global(on_wheel(WHEEL_SHOT)), to_global(WHEEL + Vector3.UP * 0.8), 6.4):
			look.then(GATE_WAITS - 0.2, to_global(on_walk(EAST_WAY + 0.2, 12.5) + Vector3.UP * 3.0),
					to_global(on_walk(EAST_WAY, 21.0) + Vector3.UP * 2.0))
	if is_stuck() != _is_jammed:
		_set_jammed(is_stuck())
	if _is_jammed:
		_strain(delta)
	elif done("sluices"):
		_turn_cradle(delta * _wheel.pace)
	_walk_ring.set_lit(is_aboard() and _turned > 1.2)
	_work_bars(delta)
	if is_together() or not done("culvert"):
		return
	if not _was_culvert:
		_was_culvert = true
		_come_from_pier()
	if not done("met") and _is_on_walkway():
		_meet()
	_reunion = maxf(0.0, _reunion - delta)
	if _reunion > 0.0 and here().distance_to(_met_at) > 0.25:
		_reunion = 0.0
	if not (hoist as Hoist).has_clem and _reunion <= 0.0 and (not _called or done("loft")):
		_keep_pace()


## Whether the bridge's timber has the wheel fast. Anybody who has been up to Clem got it
## out, or did it before there was any.
func is_stuck() -> bool:
	return done("sluices") and done("parted") and not done("freed") and not done("loft")


func _set_jammed(stuck: bool) -> void:
	_is_jammed = stuck
	if not stuck:
		return
	_wheel.restored_preview = false
	_cradle_ring.set_lit(false)
	_turned = HELD_AT
	_place_cradle()
	_wreck()
	_jam.wedge(JAM_IN.distance_to(JAM_OUT) * 0.5 + 0.1, 3.0)
	_jam.loose.pulled.connect(_come_free)
	_jam.loose.tugged.connect(func() -> void:
		knock(preload("res://assets/audio/ship/hull_creak_3.ogg"), on_wheel(JAM_OUT), 4.0, 1.2))
	# Warm on the timber and the buckets it has caught, so that it is plain what is wrong.
	_jam_light = lamp(on_wheel(Vector3(-7.6, -3.0, 4.6)), Color("ffbf78"), 9.0, 3.2)
	_jam_light.light_specular = 0.0


# The longest of the bridge's timbers, pointing out of the wheel.
func _wreck() -> void:
	_jam = Timber.new()
	_jam.lay(self, on_wheel(JAM_IN), on_wheel(JAM_OUT))
	_jam.lash(JAM_IN.distance_to(JAM_OUT) * 0.5 - 0.35)
	# The stone it is braced on.
	block(on_wheel(Vector3(-11.75, LOW + 0.42, 2.8)), Vector3(0.85, 0.95, 1.5), STONE,
			Basis(Vector3.UP, WHEEL_YAW + 0.12), true)


func _strain(delta: float) -> void:
	var before: float = _heave
	_heave += delta
	if _heave >= HEAVES:
		_heave = 0.0
	_wheel.shudder(_heave)
	if _groans:
		_groans.volume_db = -30.0
	_jam.rotation.z = 0.03 * exp(-4.0 * _heave) * sin(_heave * 19.0)
	if before > _heave and here().y < 3.0 and _is_in_hall():
		knock(preload("res://assets/audio/ship/hull_creak_3.ogg"), on_wheel(JAM_IN), 3.0,
				randf_range(0.55, 0.7))
		splash(on_wheel(Vector3(-6.4, POOL_TOP, 1.0)), 0.8)


# Out it comes, end over end, and the whole weight of water takes hold.
func _come_free(_towards: Vector3) -> void:
	mark("freed")
	_is_jammed = false
	say(&"beam_cracks", on_wheel(JAM_IN), 5.0, 1.1)
	create_tween().tween_property(_jam_light, "light_energy", 1.2, 3.0)
	var goal: Transform3D = _afloat()
	var fly: Tween = _jam.come_out(_jam.basis.z.normalized() * 1.7 + Vector3.UP * 0.9, goal)
	fly.tween_callback(splash.bind(goal.origin, 1.5))
	_wheel.restored_preview = true
	_wheel.let_go()
	knock(preload("res://assets/audio/ship/hull_creak_3.ogg"), WHEEL, 6.0, 0.5)
	say(&"maw_bursts", on_wheel(Vector3(-5, POOL_TOP, 0)), 1.0, 0.75)
	if _groans:
		create_tween().tween_property(_groans, "volume_db", 7.0, 3.0)


func _afloat() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, WHEEL_YAW + PI / 2 - 0.3), on_wheel(AFLOAT))


func _float_wreck() -> void:
	_jam.transform = _afloat()


func _is_in_hall() -> bool:
	var at: Vector3 = here()
	return Vector2(at.x, at.z).length() < 20.6 and at.y > -8.0


func _turn_cradle(delta: float) -> void:
	# It rests at the bottom, for a hook on its way, and above Clem for whoever rode it there.
	# From the first moment of aiming until they land, so a late shot is a good one.
	var hauling: bool = launcher != null and (launcher.is_aiming() or launcher.state in [
			Grapple.State.OUT, Grapple.State.TAUT, Grapple.State.PULLING])
	if _rest > 0.0:
		_cradle_ring.set_lit(true)
		if not hauling:
			_rest -= delta
			# Off as soon as somebody climbs on, but whoever rode it down gets time to step off.
			if not is_aboard():
				_has_ridden = false
			elif not _has_ridden and _turned < 3.0:
				_rest = minf(_rest, 1.0)
		return
	_cradle_ring.set_lit(false)
	var before: float = _turned
	# With nobody to carry it is lighter, and comes round again sooner.
	_turned += delta * PACE * (1.0 if is_aboard() else 1.45)
	if before < LOW_STOP and _turned >= LOW_STOP:
		_turned = LOW_STOP
		_rest = PAUSE
		_has_ridden = is_aboard()
	elif is_aboard() and before < HIGH_STOP and _turned >= HIGH_STOP:
		_turned = HIGH_STOP
		_rest = HIGH_PAUSE
	if _turned >= TAU:
		_turned -= TAU
	_place_cradle()


# Out of the pier's passage on to the walkway, and the grating drops behind.
func _come_from_pier() -> void:
	slide_gate(_grating, 3.7, 0.5)
	_clem_way = _station()
	_clem_goal = _clem_way
	var way: PackedVector3Array = [Vector3(24.6, 6, 73.0), Vector3(22.4, 6, 72),
			Vector3(17.6, 6, 72), to_global(on_walk(PIER_WAY, 17.5))]
	way.append_array(_round_walk(PIER_WAY, _clem_way))
	send_clem(way, 4.6)
	get_tree().create_timer(9.0, false, true).timeout.connect(slide_gate.bind(_grating, 0.0, 0.8))


# Where on the walkway Clem ought to be to help.
func _station() -> float:
	if done("stair"):
		return HOIST_WAY
	if done("loft"):
		return PLATE_WAY
	if done("met"):
		return _lead()
	if is_instance_valid(_cradle) and is_aboard():
		return lerpf(CULVERT_WAY - 0.3, WAITS, clampf((_turned - 0.6) / 3.4, 0.0, 1.0))
	if here().y > 3.0:
		return WAITS
	return CULVERT_WAY - 0.3


# Ahead of you round the walkway and never back, as far as the plate.
func _lead() -> float:
	if not _is_on_walkway():
		return BESIDE
	return minf(_clem_way, clampf(atan2(here().x, here().z) - LEADS, BESIDE, WAITS))


# Where on the walkway's width Clem stands: in the middle, or over on the plate.
func _stand(way: float) -> Vector3:
	return on_walk(way, PLATE_OUT if way == PLATE_WAY else Deck.RADIUS)


func _is_on_walkway() -> bool:
	var at: Vector3 = here()
	return at.y > -0.5 and at.y < 1.0 and absf(Vector2(at.x, at.z).length() - Deck.RADIUS) < 2.6 \
			and player.is_on_floor()


# The end of the ride, and of being on your own. For now.
func _meet() -> void:
	mark("met")
	_reunion = REUNION
	_met_at = here()
	(clem.get_node(^"Walker") as GroundWalker).stop()
	clem_got_there(player.global_position)
	hail(player.global_position)
	_speak("You rode the wheel?!")


func _speak(words: String) -> void:
	if _voice == null:
		_voice = Speaker.new()
		_voice.position = Vector3.UP * 1.5
		clem.add_child(_voice)
	_voice.say_now(words)


# Shares the walkway with nobody, so the way round is always the open side: past
# the entrance.
func _round_walk(from: float, to: float) -> PackedVector3Array:
	var points: PackedVector3Array = []
	var count: int = maxi(1, ceili(absf(to - from) / 0.2))
	for i: int in range(1, count + 1):
		points.append(to_global(on_walk(lerpf(from, to, float(i) / count))))
	return points


func _keep_pace() -> void:
	var walker: GroundWalker = clem.get_node(^"Walker") as GroundWalker
	if walker.is_walking and _clem_goal == _clem_way:
		return
	if clem_got_there(_clem_view()):
		return
	var flat: Vector3 = to_local(clem.global_position)
	var at: float = atan2(flat.x, flat.z)
	var goal: float = _station()
	if absf(goal - _clem_way) < 0.16:
		if not walker.is_walking:
			_signal()
		return
	_clem_way = goal
	_clem_goal = INF
	# Quicker than you when they are showing you the way, so that they stay in front.
	send_clem(_round_walk(at, goal), 7.0 if done("met") and not done("loft") else 5.0)


# Once for each thing they have to show you, from up there: that they are here, and the gate.
func _signal() -> void:
	var about: String = "stair" if done("loft") else "plate" if done("met") and _clem_way == BESIDE else "well"
	var at: Vector3 = here()
	# Not while they are still on the way in, or it is called to nobody.
	if _signalled != about and at.y < 3.0 and Vector2(at.x, at.z).length() < 16.0:
		_signalled = about
		hail(_clem_view())
	elif not (clem.get_node(^"Animator") as CrewAnimator).is_directed():
		clem.face_towards(_clem_view())


func _clem_view() -> Vector3:
	if done("loft") and not done("stair"):
		return to_global(on_walk(STAIR_WAY, 17.0) + Vector3.UP * LOW)
	if done("met") and not done("stair") and _clem_way == BESIDE:
		return to_global(on_walk(PLATE_WAY, PLATE_OUT))
	return player.global_position


func tick(_delta: float) -> void:
	follow = is_together()
	if not done("met") or done("loft"):
		return
	var at: Vector3 = on_walk(PLATE_WAY, PLATE_OUT)
	if _called and _clem_has_it():
		mark("loft")
		_clem_way = PLATE_WAY
		_clem_goal = PLATE_WAY
		_speak("Go on, I've got it. I'll come round and find you!")
		_open_rail(1.1)
	elif _is_on_plate() and not _called and use(at, "Call Clem"):
		_called = true
		# At a run from across the hall, so you aren't kept standing there.
		var far: bool = clem.global_position.distance_to(player.global_position) > 5.0
		send_clem([to_global(_room_for_two(at))], 7.0 if far else 4.6)


# On the plate beside you: across its middle from wherever you stand, or the side Clem comes
# from if you have the middle.
func _room_for_two(plate_at: Vector3) -> Vector3:
	var away: Vector3 = (plate_at - here()).slide(Vector3.UP)
	if away.length() < 0.35:
		away = (to_local(clem.global_position) - plate_at).slide(Vector3.UP)
	var room: Vector3 = here() + away.normalized() * 0.72
	return Vector3(room.x, plate_at.y, room.z)


# Clem stops short of anybody in the way, and near enough is on the plate.
func _clem_has_it() -> bool:
	var walker: GroundWalker = clem.get_node(^"Walker") as GroundWalker
	if walker.is_waiting and clem.global_position.distance_to(
			to_global(on_walk(PLATE_WAY, PLATE_OUT))) < 1.3:
		walker.stop()
	return clem_got_there(to_global(on_walk(STAIR_WAY, 17.0) + Vector3.UP * LOW))


func _is_on_plate() -> bool:
	return _is_on_walkway() and here().distance_to(on_walk(PLATE_WAY, PLATE_OUT)) < 1.05


# Up while there is weight on the plate, and down again when there isn't. Once you are well
# down the stair Clem steps off, and comes to find you another way.
func _work_bars(delta: float) -> void:
	var held: bool = not done("stair") if done("loft") else done("met") and _is_on_plate()
	weigh(_sunk, on_walk(PLATE_WAY, PLATE_OUT), held)
	if held != _is_held:
		_is_held = held
		say(&"stone_plate", on_walk(PLATE_WAY, PLATE_OUT), -1.0, 1.0 if held else 0.85)
		if held and not done("loft"):
			say(&"gate_rises", _stair_bars.position, 5.0, 0.95, 0.4)
			if not _has_shown:
				_has_shown = look.at_work(player, to_global(on_walk(STAIR_WAY + 0.1, 10.5) + Vector3.UP * -4.0),
						to_global(on_walk(STAIR_WAY, 17.0) + Vector3.UP * (LOW + 2.2)), 3.0)
	var goal: float = STAIR_RISE if held else 0.0
	if _raised == goal:
		return
	_raised = move_toward(_raised, goal, delta * (STAIR_RISE / GATE_TIME if held else DROPS))
	_stair_bars.position.y = LOW + _raised
	if _raised == goal:
		knock(preload("res://assets/audio/ship/door_knock_2.ogg"), _stair_bars.position,
				-4.0 if done("stair") else 4.0, 0.5)


# The one gate in the walkway's inner rail, over the deep water.
func _open_rail(seconds: float) -> void:
	slide_gate(_rail, -1.15, seconds)
	(_rail.get_child(0) as CollisionShape3D).set_deferred(&"disabled", true)
