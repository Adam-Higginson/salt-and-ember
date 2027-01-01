extends "res://scripts/great_mooring/spaces/space.gd"
## The bridge that parts the twins, and the pool below it, where the Chainkeeper has the clawshot.

const CHEST: PackedScene = preload("res://scenes/prototype/props/treasure_chest.tscn")
const TOOL: HandTool = preload("res://data/tools/chain_launchers.tres")
const CHEST_FLAG: StringName = &"home_opened_mooring_chest"
const OWNED: StringName = &"has_chain_launchers"
const HEAD: Vector3 = Vector3(25.25, 6, 85.5)
const TAIL: Vector3 = Vector3(25.25, 6, 75.5)
const PIER: Vector3 = Vector3(25.4, 6, 74.4)
## Made for this drop alone by tools/anim/plunge_clips.py.
const LONG_FALL: StringName = &"Bridge_Fall"
const FALL_CLIP: String = "res://assets/placeholder/anims/fall/Bridge_Fall.glb"
const STAMP: Vector3 = Vector3(27.4, 6, 73.6)
const LIT_DOOR: Vector3 = Vector3(22.6, 6, 72)
const LEDGE: Vector3 = Vector3(23.4, -1, 84)
## What came down across the ring: from the ledge to the wall it leans on, and where it floats.
const Timber = preload("res://scripts/great_mooring/spaces/bridge_timber.gd")
const LEANS_FROM: Vector3 = Vector3(24.75, -1.0, 85.6)
const LEANS_TO: Vector3 = Vector3(23.5, 4.3, 82.5)
const AFLOAT: Vector3 = Vector3(27.4, SURFACE + 0.02, 79.6)
const SURFACE: float = -3.05
const KEEPER: PackedScene = preload("res://scenes/prototype/creatures/chainkeeper.tscn")
## Said once he is beaten. A save from before he was here has the clawshot already.
const BEATEN: String = "keeper"
const KEEPS: Vector3 = Vector3(31.85, -2.6, 88.98)
## Where you face him from, out of his reach: after losing to him, and after loading.
const FACING_HIM: Vector3 = Vector3(33.25, -2.58, 84.15)
const CHEST_AT: Vector3 = Vector3(33.6, -2.6, 90.4)
const BANK_LIGHT: float = 3.4
## How long you have on the bank before he comes at you.
const NOTICES: float = 0.8
const BELL: AudioStream = preload("res://assets/audio/intro/impactBell_heavy_001.ogg")
## How long the bridge takes to reach the water, ahead of whoever was on it.
const FALLS_IN: float = 1.0
## How long the fright stays on their face: to the water, and a breath after.
const FRIGHT: float = 1.9
## Waist deep, so that neither the player nor the camera goes under.
const BED: float = -3.95
const BLACK_WATER: Shader = preload("res://shaders/great_mooring/black_water.gdshader")
## How black the rock goes under the bridge, and once somebody is down there and has to see.
const DROWNED: float = 0.78
const POOL_LIGHT: float = 2.6
const BELOW: float = 0.1
const SKY: Shader = preload("res://shaders/great_mooring/sky_hole.gdshader")
const FIND_HALO: Shader = preload("res://shaders/great_mooring/find_halo.gdshader")
const ROPE: Color = Color("a98a5c")
const HEMP: Shader = preload("res://shaders/great_mooring/hemp.gdshader")
## How high the hand ropes are tied, and how far they hang in the middle.
const TIED: float = 1.02
const SAG: float = 0.34

var chest: TreasureChest
## Whoever has the chest, until he is beaten.
var keeper: Chainkeeper
var _noticing: float = 0.0
var _pool_sound: AudioStreamPlayer3D
var _falls_sound: AudioStreamPlayer3D
# Ticks spent falling since the bridge went, or -1 when nobody is falling with it.
var _aloft: int = -1
# What still hangs from both ends once the bridge has gone.
var _wreck: Node3D
var _planks: Array[StaticBody3D] = []
# The two hand ropes, each in two halves that hang from the posts, and the cords that tie them down.
var _ropes: Array[Node3D] = []
var _cords: Array[Node3D] = []
var _worn: StandardMaterial3D
var _head_chain: StaticBody3D
var _gate: StaticBody3D
var _walls: MeshInstance3D
var _still: ShaderMaterial
var _pool_light: OmniLight3D
var _plate: MeshInstance3D
var _ring: Grip
## What lies across the gold ring, until it is pulled away.
var _timber: Timber
var _timber_light: OmniLight3D
var _stage: int = 0
# How long they have been on their feet since the fall, and whether Clem has called down.
var _ashore: float = 0.0
var _has_hailed: bool = false
var _has_cleared: bool = false
var _wait: float = 0.0


func build() -> void:
	chill = 0.7
	var rock: Cave = cave("crossing", "", false, true, [6.0, -1.0])
	rock.dim = 0.85
	# Floors that people cross are worn and even, not patched light and dark.
	rock.swept = true
	vaulted("to_crossing", Vector3.RIGHT, 3, 1, 1)
	vaulted("pier_way", Vector3.RIGHT, 4, 2, 0, false)
	vaulted("culvert", Vector3.RIGHT, 5, 1, 0, false)
	heap(Vector3(20.3, -1.0, 82.75), 1.4, 0.2)
	heap(Vector3(14.9, -1.0, 85.3), 1.2, 2.3)
	# The hall is round and these ways are square, so stone fills the wedges between.
	block(Vector3(18.0, 8.2, 91.5), Vector3(1.8, 6, 1.3), STONE, Basis.IDENTITY, true)
	block(Vector3(17.9, 5.75, 88.7), Vector3(2.0, 0.47, 5), STONE, Basis.IDENTITY, true)
	block(Vector3(17.9, 10.8, 88.7), Vector3(2.0, 0.7, 5.4), STONE)
	block(Vector3(15.3, 8.0, 69.8), Vector3(0.8, 5.4, 1.25), STONE, Basis.IDENTITY, true)
	crag(rock, Vector3(22, -4.9, 69), Vector3(37, BED, 93))
	# The near ledge juts out over the pool. The far one is a solid pier.
	crag(rock, Vector3(22, 5.4, 85.5), Vector3(28.5, 6, 93))
	crag(rock, Vector3(22, -4.4, 69), Vector3(29, 6, 75.5))
	for x: Vector2 in [Vector2(22, 24.1), Vector2(26.4, 28.5)]:
		_parapet(Vector3(x.x, 6, 85.6), Vector3(x.y, 6, 85.6))
	for x: Vector2 in [Vector2(22, 24.1), Vector2(26.4, 29)]:
		_parapet(Vector3(x.x, 6, 75.4), Vector3(x.y, 6, 75.4))
	_parapet(Vector3(28.4, 6, 85.5), Vector3(28.4, 6, 93))
	_parapet(Vector3(28.9, 6, 69), Vector3(28.9, 6, 75.5))
	_bridge()
	# The bank, and the slope up to it from deep water.
	crag(rock, Vector3(29.5, -4.4, 83), Vector3(37, -2.6, 93))
	_worn_flight(rock)
	crag(rock, Vector3(25, -4.4, 82), Vector3(29.5, -3.25, 87.5))
	crag(rock, Vector3(22, -4.4, 81.5), Vector3(25, -1, 86.5))
	_still_water()
	_strew(rock)
	_edges()
	_heaps()
	fallen(Vector3(36.2, -2.2, 92.1), 0.85, 0.5)
	fallen(Vector3(35.5, -2.4, 91.5), 0.5, 1.9)
	fallen(Vector3(30.4, -2.3, 92.3), 0.7, 2.6)
	_trickles(rock)
	_old_crossing()
	# Both ways in are ribbed like the passages behind them.
	rib(Vector3(22.35, 6, 88.9), 2.0, 5.2, Basis(Vector3.UP, PI / 2))
	rib(Vector3(22.35, 6, 72.0), 1.6, 4.7, Basis(Vector3.UP, PI / 2), true)
	rib(Vector3(22.35, -1, 84.0), 1.7, 3.6, Basis(Vector3.UP, PI / 2))
	# Built where people stood, and rock where they didn't.
	paving(Vector3(22.1, 6, 85.7), Vector3(28.3, 6, 92.7))
	paving(Vector3(22.1, 6, 69.4), Vector3(28.7, 6, 75.2))
	paving(Vector3(30.0, -2.6, 84.2), Vector3(36.6, -2.6, 92.6))
	courses(Vector3(28.4, 6, 92.8), Vector3(22.2, 6, 92.8), 3.2)
	courses(Vector3(22.2, 6, 69.2), Vector3(28.8, 6, 69.2), 3.2)
	courses(Vector3(36.8, -2.6, 92.8), Vector3(29.6, -2.6, 92.8), 3.6)
	courses(Vector3(36.8, -2.6, 83.6), Vector3(36.8, -2.6, 92.8), 3.6)
	# Not so wet that the runs down it smear the big face by the way in.
	hew(rock, 0.35, 0.22)
	_walls = get_child(-1) as MeshInstance3D
	# Green round the crack the daylight comes through, and where it falls.
	for i: int in 5:
		trail(rock, Vector3(33.0 + 1.9 * sin(i * 1.26), 16.4, 86.4 + 1.9 * cos(i * 1.26)),
				2.6 + 1.2 * sin(i * 1.7), 1.2)
	ferns([Vector4(28.0, 6, 92.3, 1.3), Vector4(22.7, 6, 92.3, 1.1), Vector4(28.2, 6, 69.8, 1.2),
			Vector4(30.6, -2.6, 91.6, 1.5), Vector4(36.0, -2.6, 90.8, 1.7), Vector4(35.9, -2.6, 88.0, 1.1),
			Vector4(31.6, -2.6, 92.4, 1.1), Vector4(22.6, -1, 86.0, 0.9)])
	pools = [AABB(Vector3(22, -4.6, 75.5), Vector3(15, SURFACE + 4.6, 17.5))]
	_gate = bars(Vector3(22.05, -1, 84), Basis(Vector3.UP, PI / 2), 3.4, 3.0)
	_ring = GoldRing.make(Vector3(23.5, 1.6, 84), LEDGE, Vector3.RIGHT, 5.0, true)
	add_child(_ring)
	_plate = plate(STAMP)
	# A chain over the wall ties the plate to the culvert's gate.
	links(STAMP + Vector3(0, 0.05, 0), Vector3(22.1, 6.05, 73.6))
	links(Vector3(22.1, 6.0, 75.4), Vector3(22.1, 2.2, 84), 0.25)
	chest = CHEST.instantiate() as TreasureChest
	chest.contents = TOOL
	chest.flag = CHEST_FLAG
	chest.afterglow = 0.25
	chest.position = CHEST_AT
	add_child(chest)
	if not done(BEATEN) and not done("launcher"):
		_hide_chest(true)
		keeper = KEEPER.instantiate() as Chainkeeper
		keeper.position = KEEPS
		keeper.add_to_group(CameraRig.LOOKED_PAST)
		keeper.beaten.connect(func(_quality: float) -> void:
			mark(BEATEN)
			(player.get_node(^"Duellist") as Duellist).hearts.refill())
		add_child(keeper)
	_roof_light(Vector3(33, 16.2, 86.5), Vector3(33.6, -2.4, 90.2), 0.36)
	var sky: ShaderMaterial = ShaderMaterial.new()
	sky.shader = SKY
	sky.set_shader_parameter(&"noise",
			(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	sky.set_shader_parameter(&"core", Color("fff0cf"))
	sky.set_shader_parameter(&"rim", Color("e0b27a"))
	sky.set_shader_parameter(&"lip", Color("3a3346"))
	var crack: QuadMesh = QuadMesh.new()
	crack.size = Vector2(2.4, 1.8)
	crack.material = sky
	var hole: MeshInstance3D = MeshInstance3D.new()
	hole.mesh = crack
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2),
			rock.surface(Vector3(33, 16.5, 86.5)) + Vector3.DOWN * 0.3)
	add_child(hole)
	var key: SpotLight3D = SpotLight3D.new()
	key.position = Vector3(33, 15.8, 86.5)
	add_child(key)
	key.look_at_from_position(key.position, Vector3(33.6, -2.6, 90.0), Vector3.RIGHT)
	key.light_color = Color("ffe3b0")
	key.light_energy = 44.0
	key.spot_range = 26
	key.spot_angle = 13
	key.light_volumetric_fog_energy = 2.0
	key.shadow_enabled = true
	# Dusk up here, and next to nothing over the water: it is a long way down.
	lamp(Vector3(30, 11.5, 82), Color("6a7cb0"), 22, 1.2)
	lamp(Vector3(33.4, 0.2, 89.8), Color("ffd08a"), 5.5, 3.6)
	# Over the near end of the bank, so that whoever fights there can find their own feet.
	lamp(Vector3(32.6, 0.9, 85.6), Color("ffc58c"), 6.5, BANK_LIGHT)
	lamp(Vector3(30, -1.5, 79), Color("5d88b2"), 13, POOL_LIGHT)
	_pool_light = get_child(-1) as OmniLight3D
	_deepen(1.0)
	# Behind the far side, so that it stands out from the dark, and one to walk towards.
	lamp(Vector3(30.6, 8, 71), Color("6a92e6"), 15, 5.0)
	# The falls light the cave they come down in.
	lamp(Vector3(35.0, 1.5, 80.8), Color("6fc3e0"), 11, 3.2)
	(get_child(-1) as OmniLight3D).light_volumetric_fog_energy = 3.0
	# Stood on the post at the bridge's end, and the other two hung from the rock.
	_lamp(Vector3(26.4, 7.62, 75.4), 7)
	_bracket(Vector3(22.95, 8.8, 74.75), Vector3(21.8, 9.1, 74.75))
	_bracket(Vector3(22.5, 8.8, 86.5), Vector3(21.6, 9.1, 86.5))
	_lamp(Vector3(22.95, 8.8, 74.75), 9)
	_lamp(Vector3(22.5, 8.8, 86.5), 9)
	_lamp(Vector3(17.3, 0.95, 82.95), 6)
	# The way on from the pool, warm where all else down there is cold.
	lamp(Vector3(21.5, 1.2, 81.5), Color("ffb45e"), 7.5, 3.4)
	_pool_sound = drone(&"lapping", Vector3(29, -2.0, 80), -5.0, 34.0)
	# Where the widest of the falls comes down.
	_falls_sound = drone(&"fall", Vector3(35.8, SURFACE + 0.6, 80.8), -1.0, 26.0)


# There was a stone bridge before the rope one. Three of its piers still stand in the pool,
# each broken off lower than the last, with the falls behind them.
func _old_crossing() -> void:
	for pier: Vector4 in [Vector4(31.6, 72.2, 12.6, 0.12), Vector4(34.6, 76.4, 9.8, -0.18),
			Vector4(36.3, 81.6, 6.6, 0.3)]:
		var foot: Vector3 = Vector3(pier.x, BED - 0.2, pier.y)
		var lies: Basis = Basis(Vector3.UP, pier.w + 0.7) * Basis(Vector3.BACK, 0.05 * signf(pier.w))
		pillar(foot, pier.z, 1.9, lies, 1.5)
		# What is left of the springing of its arch.
		fallen(foot + Vector3.UP * (pier.z + 0.25) + lies.x * 0.5, 0.75, pier.w * 9.0)
		moss(foot + Vector3.UP * (pier.z - 0.2) + lies.z * 0.76, 1.2, 1.6, lies)
	lamp(Vector3(34.5, 3.0, 73.5), Color("5f8fd8"), 11, 2.6)
	# A cold light behind their broken tops, and mist for them to stand out against.
	lamp(Vector3(33.4, 10.0, 70.6), Color("7fa6ea"), 12, 3.0)
	haze(Vector3(33.2, 4.0, 70.0), Vector2(8.0, 12.0), 0.45)


# The iron a lantern at [param at] hangs from, fixed at [param foot].
func _bracket(at: Vector3, foot: Vector3) -> void:
	var hook: Vector3 = at + Vector3.UP * 0.98
	var knee: Vector3 = Vector3(foot.x, hook.y + 0.06, foot.z)
	span(foot, knee, 0.07, 0.07, IRON)
	span(knee, hook + Vector3.UP * 0.06, 0.06, 0.06, IRON)
	span(hook + Vector3.UP * 0.06, hook + Vector3.DOWN * 0.06, 0.03, 0.03, IRON)


# Rock under the near ledge, where it has broken away, and lying about the pool.
func _strew(rock: Cave) -> void:
	var back: Transform3D = rock.into.affine_inverse()
	for i: int in 9:
		var deep: float = 0.7 + 0.6 * absf(sin(i * 1.9))
		rock.boulder(back * Vector3(22.6 + i * 0.72, 5.5 - deep * 0.8, 86.0 + sin(i * 2.6) * 0.3),
				Vector3(0.55, deep, 0.6), i * 1.3)
	for lump: Vector4 in [Vector4(36.2, -4.0, 77, 1.5), Vector4(35.4, -4.2, 74.5, 1.1),
			Vector4(30.2, -4.0, 76.4, 1.0)]:
		var at: Vector3 = Vector3(lump.x, lump.y, lump.z)
		_awash(at + Vector3.UP * lump.w * 0.12, lump.w * 0.95, lump.x)
		_awash(at + Vector3(0.3, 0.62, -0.2) * lump.w, lump.w * 0.68, lump.x * 2.3 + 1.0)
		barrier(at, Vector3.ONE * lump.w * 1.5)


# Broken stone that the water reaches: the same stone as [method fallen], and still dark with it.
func _awash(at: Vector3, big: float, turn: float) -> void:
	var lies: Basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.22 * sin(turn * 3.1)) \
			* Basis(Vector3.BACK, 0.2 * cos(turn * 1.7))
	var size: Vector3 = Vector3(big * 2.1, big * 1.05, big * 1.35)
	if fit(MODEL_SLAB, at, size, lies) == null:
		block(at, size, STONE, lies)


# Nothing here was cut with a ruler: broken rock along the ledges and the water's edge,
# all of it out of the way of whoever is walking.
func _edges() -> void:
	# The far pier is built, not hewn: courses down both its faces and into the water.
	for row: int in 3:
		var up: float = -2.9 + row * 3.15
		for i: int in 3:
			fit(MODEL_WALL, Vector3(23.35 + i * 2.35, up, 75.66 + 0.05 * sin(i * 2.1 + row)), Vector3(2.4, 3.2, 0.36),
					Basis(Vector3.BACK, PI * ((i + row) % 2)))
			fit(MODEL_WALL, Vector3(29.24 + 0.05 * sin(i * 1.7 + row), up, 74.6 - i * 2.35), Vector3(2.4, 3.2, 0.36),
					Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, PI * ((i + row + 1) % 2)))
	moss(Vector3(25.0, -3.3, 75.9), 1.8, 1.1, Basis.IDENTITY)
	moss(Vector3(28.0, 0.3, 75.9), 1.4, 1.1, Basis.IDENTITY)
	fallen(Vector3(24.7, -4.0, 75.6), 0.7, 0.5)
	fallen(Vector3(27.4, -4.0, 75.5), 0.55, 1.9)
	# From, to, how many, and how big.
	var lines: Array[Array] = [
		[Vector3(28.45, 5.3, 85.4), Vector3(28.5, 5.3, 92.6), 11, 0.6],
		[Vector3(26.7, 5.35, 75.4), Vector3(29.0, 5.35, 75.3), 5, 0.5],
		[Vector3(28.85, 5.3, 75.0), Vector3(28.85, 5.3, 69.6), 9, 0.65],
		[Vector3(29.25, -2.78, 92.6), Vector3(29.3, -2.78, 89.2), 4, 0.6],
		[Vector3(29.2, -2.8, 87.4), Vector3(29.3, -2.75, 83.4), 5, 0.5],
		[Vector3(36.7, -2.4, 84.4), Vector3(36.6, -2.4, 91.6), 5, 0.75],
		# The steps up to the grapple's ledge, seen from low down in the pool.
		[Vector3(25.4, -3.4, 82.0), Vector3(29.3, -3.4, 82.05), 6, 0.36],
		[Vector3(29.5, -2.85, 83.0), Vector3(29.45, -4.0, 79.2), 7, 0.38]]
	for line: Array in lines:
		var from: Vector3 = line[0]
		var to: Vector3 = line[1]
		var count: int = line[2]
		var big: float = line[3]
		for i: int in count:
			var at: Vector3 = from.lerp(to, i / float(count - 1))
			var size: float = big * (1.0 + 0.35 * sin(i * 2.9 + from.x))
			if i % 3 == 1 or from.y > 4.0 or from.x > 36.0:
				# What was built here lies among what was not.
				fallen(at + Vector3(0, 0.1, 0), size * 0.75, i * 1.7 + from.z)
				continue
			_awash(at + Vector3(0, 0.12 * sin(i * 3.7), 0), size * 0.8, i * 1.7 + from.z)


# The steps out of the water. Every tread is three slabs that have settled each their own way,
# over one smooth slope that is walked on.
func _worn_flight(rock: Cave) -> void:
	var top: Vector3 = Vector3(33.25, -2.6, 83.1)
	var foot: Vector3 = Vector3(33.25, BED, 78.9)
	var slope: Basis = Basis.looking_at((foot - top).normalized())
	barrier((top + foot) * 0.5 - slope.y * 0.2, Vector3(7.4, 0.4, top.distance_to(foot)), slope)
	var back: Transform3D = rock.into.affine_inverse()
	for i: int in 5:
		var from: Vector3 = top.lerp(foot, i / 5.0)
		var to: Vector3 = top.lerp(foot, (i + 1) / 5.0)
		var left: float = 29.4 - 0.25 * sin(i * 2.1)
		for part: int in 3:
			# Never the same joints one above the other.
			var right: float = 37.1 if part == 2 else 29.55 + 7.4 * (part + 1) / 3.0 + 0.55 * sin(i * 2.6 + part * 1.9)
			var sunk: float = 0.045 * sin(i * 3.1 + part * 2.3)
			var front: float = 0.22 * sin(i * 1.7 + part * 2.9)
			var high: float = (from.y + to.y) * 0.5 + sunk
			# One just awash shows only its rim, like a frame lying in the water.
			if absf(high - SURFACE) < 0.16:
				high = SURFACE + (0.14 if part == i % 3 else 0.09)
			rock.ledge(back * Vector3(left, high, from.z + 0.3),
					back * Vector3(right, BED - 0.3, to.z - 0.1 + front))
			# A worn slab lies on each, a little proud of the rock it was bedded in.
			var deep: float = from.z + 0.4 - to.z - front
			_air_dry(fit(MODEL_SLAB, Vector3((left + right) * 0.5, high - 0.04, from.z + 0.3 - deep * 0.5),
					Vector3(right - left - 0.05, 0.2, deep + 0.1), Basis(Vector3.UP, PI * ((i + part) % 2))))
			left = right - 0.03
		# The nosing has broken at the ends, where nobody treads.
		for end: Vector2 in [Vector2(29.6, 0.34), Vector2(36.8, 0.3)]:
			_awash(Vector3(end.x + 0.2 * sin(i * 2.7), to.y + 0.05, to.z + 0.05),
					end.y * 0.9 * (1.0 + 0.4 * sin(i * 4.1 + end.x)), i * 1.3)


# Fallen stones beside the steps, clear of whoever climbs them, and two heaps on the grapple's
# ledge: a big one with a small one against it, and a long bare gap between.
func _heaps() -> void:
	for heap: Array in [[Vector3(28.95, -3.1, 82.3), 0.62], [Vector3(29.05, -3.7, 81.2), 0.5],
			[Vector3(28.75, -3.9, 79.7), 0.68], [Vector3(29.2, -4.05, 78.8), 0.34],
			[Vector3(37.2, -3.2, 81.4), 0.4],
			[Vector3(24.85, -1.3, 82.05), 0.62], [Vector3(25.0, -1.22, 82.85), 0.27],
			[Vector3(24.95, -1.28, 86.0), 0.46], [Vector3(25.05, -1.2, 85.45), 0.2],
			[Vector3(22.7, -1.35, 81.5), 0.55],
			# Where the water meets the steps, sunk so that boots go over them.
			[Vector3(30.6, -3.5, 81.45), 0.4], [Vector3(31.35, -3.36, 81.2), 0.24],
			[Vector3(33.9, -3.42, 81.5), 0.3], [Vector3(35.6, -3.54, 81.25), 0.42],
			[Vector3(36.3, -3.37, 81.6), 0.26]]:
		var at: Vector3 = heap[0]
		var size: float = heap[1]
		var turn: float = at.x * 5.0 + at.z * 3.0
		if size >= 0.4:
			fallen(at, size * 0.85, turn)
			continue
		_awash(at, size * 0.85, turn)


# 1 while the bridge is up: nothing to be seen down there but where the water is.
func _deepen(share: float) -> void:
	_walls.set_instance_shader_parameter(&"drown", lerpf(BELOW, DROWNED, share))
	_pool_light.light_energy = POOL_LIGHT * lerpf(1.0, 0.3, share)


# Black water a long way down, and something faint and green under it.
func _still_water() -> void:
	var still: ShaderMaterial = ShaderMaterial.new()
	_still = still
	still.shader = BLACK_WATER
	still.set_shader_parameter(&"noise",
			(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	still.set_shader_parameter(&"deep", Color("04101c"))
	still.set_shader_parameter(&"glow", Color("095660"))
	still.set_shader_parameter(&"even", 1.0)
	still.set_shader_parameter(&"foam", 0.6)
	still.set_shader_parameter(&"crests", 0.25)
	still.set_shader_parameter(&"rough", 0.42)
	still.set_shader_parameter(&"shine", 0.35)
	still.set_shader_parameter(&"centre", Vector2(31, 80))
	still.set_shader_parameter(&"stir", 0.0)
	var top: PlaneMesh = PlaneMesh.new()
	top.size = Vector2(15, 17.5)
	top.material = still
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = top
	view.position = Vector3(29.5, SURFACE, 84.25)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


# The island leaks: thin falls out of clefts in the far walls, down into the dark. Each is a
# place on the wall, and how high the cleft is.
func _trickles(rock: Cave) -> void:
	var back: Transform3D = rock.into.affine_inverse()
	var places: Array[Vector3] = [Vector3(37, 12.4, 80.8), Vector3(37, 10.2, 77.6), Vector3(33, 11.4, 69)]
	for i: int in places.size():
		var side_on: bool = i < 2
		var out: Vector3 = Vector3.LEFT if side_on else Vector3.BACK
		var along: Vector3 = Vector3.BACK if side_on else Vector3.RIGHT
		var at: Vector3 = rock.surface(places[i] + out * 0.1)
		var wide: float = [0.88, 0.24, 0.3][i]
		for side: float in [-1.0, 1.0]:
			rock.boulder(back * (at + along * side * (wide + 0.42) + Vector3.UP * 0.1 * side),
					Vector3(0.5, 1.5 - 0.25 * side, 0.5), 0.5 * side + i, Vector2(0.1 * side, 0.12 * side))
		rock.boulder(back * (at + Vector3.UP * 1.5), Vector3(0.75, 0.6, 0.75), i * 1.1, Vector2(0.15, 0.1))
		# A spur of the wall that the cleft is in, all the way up, and what the water has left below.
		for j: int in 3:
			rock.boulder(back * (at - out * 0.55 + along * 0.35 * sin(j * 2.6 + i) + Vector3.UP * (2.6 + j * 1.9)),
					Vector3(1.5 + 0.3 * j, 1.7, 1.3), i + j * 0.7, Vector2(0.1, 0.12 * sin(j * 3.1)))
		for side: float in [-1.0, 1.0]:
			rock.boulder(back * (at - out * 0.5 + along * side * (wide + 0.95) + Vector3.DOWN * 2.2),
					Vector3(0.9, 2.6 + 0.5 * side, 0.9), side + i, Vector2(0.05, 0.08 * side))
		var trickle: Waterfall = Waterfall.new()
		add_child(trickle)
		var foot: Vector2 = Vector2(at.x, at.z)
		var way: Vector2 = Vector2(out.x, out.z)
		trickle.build([foot + way * 0.05, foot + way * 0.45, foot + way * 0.8], at.y + 0.7,
				at.y + 0.7 - SURFACE, wide, 60 + i)
		haze(Vector3(at.x, SURFACE + 0.7, at.z) + out * 0.7, Vector2(1.6 + wide * 3.0, 2.0), 0.1,
				Basis.looking_at(-out))


func _parapet(a: Vector3, b: Vector3) -> void:
	var axis: Vector3 = b - a
	var turned: Basis = Basis.looking_at(axis) * Basis(Vector3.UP, PI / 2.0)
	# The rails of the hall's walkway, in lengths short enough not to stretch them.
	var count: int = maxi(1, roundi(axis.length() / 2.2))
	for i: int in count:
		var from: Vector3 = a.lerp(b, float(i) / count)
		var to: Vector3 = a.lerp(b, float(i + 1) / count)
		if fit(MODEL_RAIL, (from + to) * 0.5 + Vector3.UP * 0.49,
				Vector3(from.distance_to(to) + 0.16, 1.11, 0.21), turned):
			continue
		span(from + Vector3.UP * 0.95, to + Vector3.UP * 0.95, 0.14, 0.12, OAK)
		span(from + Vector3.UP * 0.5, to + Vector3.UP * 0.5, 0.1, 0.1, OAK)
		for foot: Vector3 in [from, to]:
			span(foot - Vector3.UP * 0.1, foot + Vector3.UP * 1.12, 0.15, 0.15, END)
	barrier((a + b) * 0.5 + Vector3.UP, Vector3(0.14, 2, axis.length()),
			Basis.looking_at(axis.normalized()))


func _bridge() -> void:
	for i: int in 5:
		var plank: StaticBody3D = StaticBody3D.new()
		plank.set_meta(&"step_surface", "wood")
		plank.position = HEAD.lerp(TAIL, (i + 0.5) / 5.0)
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(2.3, 0.3, 2.02)
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = box
		shape.position.y = -0.15
		plank.add_child(shape)
		# It has been coming apart for years: no two boards lie level, and there are gaps
		# to see the water through. What you stand on is still flat.
		for j: int in 5:
			var odd: float = i * 5.0 + j
			var board: Vector3 = Vector3(0.03 * sin(odd * 3.3), -0.1 + 0.02 * sin(odd * 2.1), (j - 2) * 0.404)
			var size: Vector3 = Vector3(2.26 + 0.13 * sin(odd * 2.2), 0.13, 0.35 + 0.015 * sin(odd * 1.7))
			var lie: Basis = Basis.from_euler(Vector3(0.02 * sin(odd * 2.7),
					0.05 * sin(odd * 3.9 + 1.0) + PI * (j % 2), 0.02 * sin(odd * 2.1 + 0.6)))
			var view: Node3D = fit(MODEL_CROSS_PLANK, board, size, lie, plank)
			if view:
				_weather(view)
			else:
				chunk(plank, board, size, BOARD)
		for side: float in [-1.0, 1.0]:
			var rail: BoxShape3D = BoxShape3D.new()
			rail.size = Vector3(0.1, 1.8, 2.02)
			var guard: CollisionShape3D = CollisionShape3D.new()
			guard.shape = rail
			guard.position = Vector3(side * 1.12, 0.9, 0)
			plank.add_child(guard)
		add_child(plank)
		_planks.append(plank)
	# Stout posts at both ends, with the old rope still round them.
	for foot: Vector3 in [HEAD, TAIL]:
		for side: float in [-1.0, 1.0]:
			var post: Vector3 = foot + Vector3(side * 1.32, 0, 0.18 if foot == HEAD else -0.18)
			block(post + Vector3.UP * 0.62, Vector3(0.3, 1.35, 0.3), END)
			for turn: int in 4:
				drum(post + Vector3.UP * (0.9 + turn * 0.055), 0.22, 0.05, ROPE)
	for side: float in [-1.0, 1.0]:
		_hand_rope(HEAD + Vector3(side * 1.16, TIED, 0.05), Vector3.FORWARD)
		_hand_rope(TAIL + Vector3(side * 1.16, TIED, -0.05), Vector3.BACK)
	# What is left of it afterwards, for whoever looks up from the water.
	_wreck = Node3D.new()
	add_child(_wreck)
	for foot: Vector3 in [HEAD, TAIL]:
		var out: float = -0.25 if foot == HEAD else 0.25
		for side: float in [-1.0, 1.0]:
			var tie: Vector3 = foot + Vector3(side * 1.05, -0.05, out)
			links(tie, tie + Vector3(0.1 * side, -1.9 - 0.5 * side, 0), 0.0, _wreck)
		var hung: MeshInstance3D = chunk(_wreck, foot + Vector3(0.25, -1.15, out), Vector3(2.0, 0.1, 0.42), OAK)
		hung.rotation = Vector3(0.2, 0.05, 1.15 if foot == HEAD else -1.05)
	_wreck.hide()
	_head_chain = StaticBody3D.new()
	_head_chain.position = HEAD + Vector3(0, 0.8, 0.1)
	var bar: BoxShape3D = BoxShape3D.new()
	bar.size = Vector3(2.3, 1.6, 0.16)
	var stop: CollisionShape3D = CollisionShape3D.new()
	stop.shape = bar
	_head_chain.add_child(stop)
	add_child(_head_chain)
	links(Vector3(-1.15, 0.06, 0), Vector3(1.15, 0.06, 0), 0.1, _head_chain)


# Half of a hand rope, from its post at [param post] out to the middle of the bridge along
# [param way], with a cord down to the boards every metre.
func _hand_rope(post: Vector3, way: Vector3) -> void:
	var half_rope: Node3D = Node3D.new()
	half_rope.position = post
	add_child(half_rope)
	_ropes.append(half_rope)
	var long: float = HEAD.distance_to(TAIL) * 0.5 + 0.05
	var points: PackedVector3Array = []
	for i: int in 9:
		var t: float = i / 8.0
		points.append(way * long * t + Vector3.DOWN * SAG * (1.0 - (1.0 - t) * (1.0 - t)))
	for i: int in 8:
		_hemp(half_rope, points[i], points[i + 1], 0.032)
	for i: int in 5:
		var t: float = (i + 0.5) / 5.0
		var cord: Node3D = Node3D.new()
		cord.position = way * long * t + Vector3.DOWN * SAG * (1.0 - (1.0 - t) * (1.0 - t))
		half_rope.add_child(cord)
		_hemp(cord, Vector3.ZERO, Vector3(0, -TIED - cord.position.y - 0.06, 0), 0.016)
		drum(Vector3.ZERO, 0.05, 0.07, ROPE, way, cord)
		_cords.append(cord)


func _hemp(holder: Node3D, from: Vector3, to: Vector3, thick: float) -> void:
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = thick
	tube.bottom_radius = thick
	tube.height = 1.0
	tube.radial_segments = 8
	tube.rings = 1
	var twist: ShaderMaterial = ShaderMaterial.new()
	twist.shader = HEMP
	tube.material = twist
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = tube
	var axis: Vector3 = to - from
	view.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized()))
			* Basis.from_scale(Vector3(1, axis.length() + thick, 1)), (from + to) * 0.5)
	holder.add_child(view)


# The two halves drop against the rock and swing there. At once if [param seconds] is 0.
func _drop_ropes(seconds: float) -> void:
	for i: int in _ropes.size():
		var rope: Node3D = _ropes[i]
		var turn: float = (-1.0 if i % 2 == 0 else 1.0) * (1.42 + 0.06 * sin(i * 2.3))
		if seconds <= 0.0:
			_swing_rope(turn, i)
			continue
		var swing: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		swing.tween_interval(0.06 * i)
		swing.tween_method(_swing_rope.bind(i), 0.0, turn, seconds) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		for much: float in [0.86, 1.04, 0.97, 1.0]:
			swing.tween_method(_swing_rope.bind(i), rope.get_meta(&"last", turn), turn * much, 0.42) \
					.set_trans(Tween.TRANS_SINE)
			rope.set_meta(&"last", turn * much)


# The cords hang straight down whatever the rope does.
func _swing_rope(turn: float, which: int) -> void:
	_ropes[which].rotation.x = turn
	for i: int in 5:
		_cords[which * 5 + i].rotation.x = -turn


# Painted for a dry deck in daylight. This has hung over water for years.
func _weather(view: Node3D) -> void:
	for child: Node in view.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		if _worn == null:
			var bright: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
			if bright == null:
				return
			_worn = bright.duplicate() as StandardMaterial3D
			_worn.albedo_color = Color(0.86, 0.88, 0.82)
			_worn.roughness_texture = null
			_worn.roughness = 0.97
			_worn.metallic = 0.0
			_worn.metallic_specular = 0.08
		mesh.material_override = _worn


func restore() -> void:
	_stage = 0
	if done("parted"):
		_stage = 3
		for plank: StaticBody3D in _planks:
			plank.queue_free()
		_planks.clear()
		_drop_ropes(0.0)
		_deepen(0.0)
		_wreck.show()
		_head_chain.queue_free()
	if done("culvert"):
		_stage = 6
		slide_gate(_gate, 2.9, 0.0)
	if done("parted"):
		_lay_timber(done("culvert"))


func arrived() -> void:
	if not done("parted"):
		follow = false
	if done("parted") and not done("culvert"):
		stand_clem(PIER, player.global_position)


# The first thing to pull, over the first thing to ride. Until it is out the ring behind it can't
# be hooked, so that whoever aims there has hold of the timber instead.
func _lay_timber(is_out: bool) -> void:
	_timber = Timber.new()
	_timber.lay(self, LEANS_FROM, LEANS_TO)
	_timber.lash(0.0)
	if is_out:
		_timber.transform = _afloat()
		return
	(_ring as GoldRing).set_lit(false)
	_timber.wedge(0.0, 5.0)
	# Warm on the rope, which is where to look.
	_timber_light = lamp(_timber.position + Vector3(1.9, 0.5, 0.5), Color("ffbf78"), 5.0, 2.6)
	_timber_light.light_specular = 0.0
	_timber.loose.tugged.connect(func() -> void:
		knock(preload("res://assets/audio/ship/hull_creak_3.ogg"), _timber.position, 3.0, 1.25))
	_timber.loose.pulled.connect(_clear_ring)


func _clear_ring(towards: Vector3) -> void:
	say(&"beam_cracks", _timber.position, 3.0, 1.15)
	_splinters(_timber.position, 8)
	create_tween().tween_property(_timber_light, "light_energy", 0.0, 1.0)
	var fly: Tween = _timber.come_out(
			(towards - _timber.position).slide(Vector3.UP).normalized() * 1.5 + Vector3.UP * 0.5, _afloat())
	fly.tween_callback(splash.bind(AFLOAT, 1.4))
	fly.tween_callback((_ring as GoldRing).set_lit.bind(true))


func _afloat() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.7), AFLOAT)


## Whether Clem has gone ahead over the bridge, which hasn't fallen yet.
func is_clem_across() -> bool:
	return _stage in [1, 2, 7]


func tick(delta: float) -> void:
	_still.set_shader_parameter(&"wader", Vector2(player.global_position.x, player.global_position.z))
	_wait = maxf(0.0, _wait - delta)
	if not done("launcher") and Game.dialogue.is_set(OWNED):
		mark("launcher")
	# His tells are heard over the water, and so is his fall.
	var fighting: bool = is_instance_valid(keeper) \
			and (keeper.active or keeper.phase == &"collapse")
	_pool_sound.volume_db = move_toward(_pool_sound.volume_db, -12.0 if fighting else -5.0, 12.0 * delta)
	_falls_sound.volume_db = move_toward(_falls_sound.volume_db, -11.0 if fighting else -1.0, 14.0 * delta)
	match _stage:
		0:
			# Clem is first at the bridge, always: only they can drop its chain.
			if player.global_position.x > 21.0:
				follow = false
				_stage = 1
				send_clem([HEAD + Vector3(0, 0, 2.2), HEAD, TAIL, PIER], 5.0)
		1:
			if _head_chain and clem.global_position.z < 81.0:
				_head_chain.queue_free()
				_head_chain = null
			if clem_got_there(player.global_position):
				_stage = 2
		2:
			clem.face_towards(player.global_position)
			var at: Vector3 = player.global_position
			if at.y > 5.0 and at.z < 81.6 and at.z > 75.8:
				_stage = 7
				_wait = 0.35
				_crack()
		7:
			if _wait <= 0.0:
				_drop_bridge()
		3:
			_flail()
			_keep_the_bank(delta)
			if not clem_got_there(player.global_position) and not _bound:
				clem.face_towards(player.global_position)
			_clear_halo()
			if not _has_hailed and not _bound and not done("launcher") and player.global_position.y < 0.0 \
					and player.global_position.y > SURFACE \
					and player.is_on_floor() and player.controls_enabled:
				_ashore += delta
				if _ashore > 0.5:
					_hail_from_above()
			if player.global_position.y < 0.0:
				mark("parted")
			if done("launcher") and player.is_on_floor() \
					and player.global_position.distance_to(LEDGE) < 2.2 \
					and player.global_position.y > -1.3:
				_stage = 4
				send_clem([STAMP])
		4:
			if clem_got_there(LEDGE):
				_stage = 5
				_wait = 0.7
				# Up there out of sight, somebody has just stood on something.
				if look.at_work(player, STAMP + Vector3(3.4, 2.1, 4.2), STAMP + Vector3(-0.6, 0.5, -0.2), 3.4):
					look.then(1.3, Vector3(29.6, 1.6, 86.4), Vector3(22.4, 1.2, 83.4))
		5:
			_plate.position.y = move_toward(_plate.position.y, STAMP.y, 0.02)
			if _wait <= 0.0:
				_stage = 6
				haul_gate(_gate, 2.9)
				say(&"stone_plate", STAMP, 0.0, 0.9)
				mark("culvert")


# One board gives first: a moment to feel it going.
func _crack() -> void:
	say(&"beam_cracks", HEAD.lerp(TAIL, 0.5), 5.0)
	knock(preload("res://assets/audio/ship/hull_creak_3.ogg"), HEAD.lerp(TAIL, 0.5), 2.0, 1.1)
	player.camera_rig.shake(0.05, Vector3.DOWN)
	var board: StaticBody3D = _planks[_planks.size() / 2]
	create_tween().tween_property(board, "position:y", board.position.y - 0.1, 0.12)
	_splinters(board.position, 9)
	(clem.get_node(^"Animator") as CrewAnimator).direct(&"React_Flinch")
	# Learnt now, so the fall itself never waits for it.
	var body: CharacterModel = _body()
	if body:
		body.learn(LONG_FALL, FALL_CLIP)


func _splinter_paint() -> StandardMaterial3D:
	# The boards' own wood, where there is art for them.
	var brown: StandardMaterial3D = _worn.duplicate() as StandardMaterial3D if _worn \
			else StandardMaterial3D.new()
	brown.albedo_color = Color(0.95, 0.85, 0.75) if _worn else Color("7a553c")
	brown.roughness = 0.95
	brown.vertex_color_use_as_albedo = true
	# One that flies at the lens is a brown wall.
	brown.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	brown.distance_fade_min_distance = 1.8
	brown.distance_fade_max_distance = 3.0
	return brown


# Slivers of board, and the dust of years off the ropes.
func _splinters(at: Vector3, count: int) -> void:
	var sliver: BoxMesh = BoxMesh.new()
	sliver.size = Vector3(0.03, 0.15, 0.012)
	sliver.material = _splinter_paint()
	var shard: BoxMesh = BoxMesh.new()
	shard.size = Vector3(0.09, 0.26, 0.02)
	shard.material = sliver.material
	var puff: QuadMesh = QuadMesh.new()
	puff.size = Vector2(0.55, 0.55)
	var dust: ShaderMaterial = ShaderMaterial.new()
	dust.shader = SPRAY
	dust.set_shader_parameter(&"colour", Color(0.62, 0.5, 0.4, 0.16))
	puff.material = dust
	for made: Array in [[sliver, count, 1.1, 3.2, 9.8],
			[shard, int(count * 0.4), 1.2, 2.2, 9.8], [puff, int(count * 0.5), 1.3, 0.9, 0.7]]:
		var bits: CPUParticles3D = CPUParticles3D.new()
		bits.mesh = made[0]
		bits.amount = made[1]
		bits.lifetime = made[2]
		bits.initial_velocity_max = made[3]
		var pull: float = made[4]
		bits.initial_velocity_min = bits.initial_velocity_max * 0.4
		bits.gravity = Vector3.DOWN * pull
		bits.one_shot = true
		bits.explosiveness = 0.92
		bits.direction = Vector3.UP
		bits.spread = 75.0
		bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bits.emission_box_extents = Vector3(1.0, 0.05, 0.7)
		bits.particle_flag_align_y = true
		bits.scale_amount_min = 0.22
		bits.scale_amount_max = 1.5
		var ramp: Gradient = Gradient.new()
		ramp.set_color(1, Color(1, 1, 1, 0))
		bits.color_ramp = ramp
		bits.position = at + Vector3.UP * 0.1
		add_child(bits)
		bits.finished.connect(bits.queue_free)
		bits.emitting = true


func _body() -> CharacterModel:
	for child: Node in player.find_children("*", "CharacterModel", true, false):
		return child as CharacterModel
	return null


# Nine metres is a long way down: their whole body says so. It waits for the ordinary fall to
# begin, which would play over it.
func _flail() -> void:
	if _aloft < 0:
		return
	_aloft = _aloft + 1 if player.falling else 0
	if _aloft < 3:
		return
	_aloft = -1
	var body: CharacterModel = _body()
	if body and player.global_position.y > 2.0 and body.learn(LONG_FALL, FALL_CLIP):
		body.act(LONG_FALL, 0.0, 0.0, body.clip_length(LONG_FALL), CharacterModel.Pose.JUMP, 0.1)
		var face: ShapeFace = body.get_node_or_null(^"Face") as ShapeFace
		if face:
			face.set_mood(&"surprised", 1.0, 0.12)
			face.get_tree().create_timer(FRIGHT, false, true).timeout.connect(
					face.set_mood.bind(FaceMoods.AUTO, 1.0, 0.5))


# He comes at whoever is up on his bank, once they have heard from Clem. When he is gone to
# nothing, what he was keeping is there.
func _keep_the_bank(delta: float) -> void:
	if not is_instance_valid(keeper):
		if not chest.visible and player.controls_enabled:
			_show_chest()
		return
	var at: Vector3 = player.global_position
	if keeper.active or keeper.life <= 0 or not _has_hailed or not player.controls_enabled \
			or not player.is_on_floor() or at.y < -2.86 or at.x < 29.5 or at.z < 83.0:
		_noticing = 0.0
		return
	_noticing += delta
	if _noticing > NOTICES:
		keeper.begin(player)
		call_out()


func _hide_chest(hidden_now: bool) -> void:
	chest.visible = not hidden_now
	chest.locked = hidden_now
	(chest.get_node(^"Solid/Shape") as CollisionShape3D).set_deferred(&"disabled", hidden_now)


func _show_chest() -> void:
	# Nobody is left standing in it.
	var clear: Vector3 = (player.global_position - CHEST_AT).slide(Vector3.UP)
	if clear.length() < 1.3:
		player.knock_back((clear.normalized() if clear.length() > 0.05 else Vector3.FORWARD) * 4.0, 0.35)
	_hide_chest(false)
	chest.scale = Vector3.ONE * 0.02
	var grow: Tween = create_tween()
	grow.tween_property(chest, ^"scale", Vector3.ONE, 0.7).set_delay(0.45) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_callback(knock.bind(preload("res://assets/audio/ship/door_knock_2.ogg"), CHEST_AT, -4.0, 0.8))
	knock(BELL, CHEST_AT + Vector3.UP, -7.0, 1.5)
	get_tree().create_timer(0.45, false, true).timeout.connect(
			knock.bind(BELL, CHEST_AT + Vector3.UP, -5.0, 2.0))
	var bloom: OmniLight3D = lamp(CHEST_AT + Vector3.UP * 0.7, Color("ffc869"), 6.5, 0.0)
	var shine: Tween = create_tween()
	shine.tween_property(bloom, ^"light_energy", 7.0, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	shine.tween_property(bloom, ^"light_energy", 1.3, 1.6)
	_gold_motes(CHEST_AT + Vector3.UP * 0.35)
	look.at_work(player, CHEST_AT + Vector3(-1.5, 1.35, -3.5), CHEST_AT + Vector3(0, 0.45, 0), 2.6)


# A bright heart in a soft round glow.
func _spark() -> GradientTexture2D:
	var glow: Gradient = Gradient.new()
	glow.offsets = [0.0, 0.16, 0.34, 1.0]
	glow.colors = [Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)]
	var dot: GradientTexture2D = GradientTexture2D.new()
	dot.gradient = glow
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.width = 48
	dot.height = 48
	return dot


func _gold_motes(at: Vector3) -> void:
	var speck: QuadMesh = QuadMesh.new()
	speck.size = Vector2(0.11, 0.11)
	var gold: StandardMaterial3D = StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(2.6, 1.7, 0.6)
	gold.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gold.vertex_color_use_as_albedo = true
	gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gold.albedo_texture = _spark()
	speck.material = gold
	var motes: CPUParticles3D = CPUParticles3D.new()
	motes.mesh = speck
	motes.amount = 46
	motes.lifetime = 1.9
	motes.one_shot = true
	motes.explosiveness = 0.55
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.55
	motes.direction = Vector3.UP
	motes.spread = 60.0
	motes.gravity = Vector3.UP * 0.35
	motes.initial_velocity_min = 0.25
	motes.initial_velocity_max = 1.1
	motes.scale_amount_min = 0.3
	motes.scale_amount_max = 1.4
	var fade: Gradient = Gradient.new()
	fade.set_color(1, Color(1, 1, 1, 0))
	motes.color_ramp = fade
	motes.position = at
	add_child(motes)
	motes.finished.connect(motes.queue_free)
	motes.emitting = true


# Safe, and wanting you to know it: once you are out of the water, and can look.
func _hail_from_above() -> void:
	_has_hailed = true
	hail(player.global_position)
	look.at_work(player, clem.global_position + Vector3(0.9, 0.1, 3.0),
			clem.global_position + Vector3(0.1, 0.8, 0), 2.1)


# The square that the find's own light is drawn on showed in the mist.
func _clear_halo() -> void:
	if not chest.is_opened() or _has_cleared:
		return
	for node: Node in player.get_parent().find_children("Halo", "MeshInstance3D", true, false):
		var halo: MeshInstance3D = node as MeshInstance3D
		var light: ShaderMaterial = halo.get_active_material(0) as ShaderMaterial
		if light and light.shader != FIND_HALO:
			var clear: ShaderMaterial = light.duplicate() as ShaderMaterial
			clear.shader = FIND_HALO
			halo.material_override = clear
			_has_cleared = true


# To the broken end, to see where the other half went.
func _look_down() -> void:
	if _stage == 3 and not done("launcher"):
		send_clem([TAIL + Vector3(0, 0, -0.75)], 5.0)


func _drop_bridge() -> void:
	_stage = 3
	_aloft = 0
	_wreck.show()
	create_tween().tween_method(_deepen, 1.0, 0.0, FALLS_IN + 0.3)
	say(&"bridge_falls", HEAD.lerp(TAIL, 0.5), 5.0)
	player.camera_rig.shake(0.18, Vector3.DOWN)
	get_tree().create_timer(0.45, false, true).timeout.connect(_look_down)
	for i: int in _planks.size():
		var plank: StaticBody3D = _planks[i]
		_splinters(plank.position, 6)
		plank.collision_layer = 0
		var fall: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN)
		var late: float = absf(i - 2.0) * 0.07
		fall.tween_property(plank, "position:y", SURFACE - 1.2, FALLS_IN).set_delay(late)
		fall.tween_property(plank, "rotation", Vector3(0.7 * (i - 2), 0.3, 0.5 - 0.3 * i), FALLS_IN) \
				.set_delay(late)
		fall.tween_callback(splash.bind(Vector3(plank.position.x, SURFACE, plank.position.z), 1.3)) \
				.set_delay(late + FALLS_IN * 0.92)
		fall.chain().tween_callback(plank.queue_free)
	_planks.clear()
	_lay_timber(false)
	var lands: float = _timber.position.y
	_timber.position.y += 6.5
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN) \
			.tween_property(_timber, "position:y", lands, FALLS_IN)
	_drop_ropes(0.75)
