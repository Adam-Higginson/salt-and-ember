extends "res://scripts/great_mooring/spaces/space.gd"
## Lift the brass collar until the two jaws can hold it. The chain has no end in sight.
##
## The rock, the lights and the camera are in 13_chain_chamber.tscn, to be moved
## by hand. This script makes what the puzzle moves, and wakes the room.

## Arches of the gallery that have fallen, and the lamps beside them that stay out.
const FALLEN: Array[String] = ["RightArch3", "LeftArch2", "LeftArch5"]
const UNLIT: Array[String] = ["Lamp3", "Lamp9", "Lamp12", "Lamp16"]
const Voice = preload("res://scripts/great_mooring/roots/chain_voice.gd")
const Hoist = preload("res://scripts/great_mooring/spaces/hoist.gd")
const OLD_IRON: Shader = preload("res://shaders/great_mooring/old_iron.gdshader")
## Clem holds the right lever. The left one is over the gap.
const LEFT: Vector3 = Vector3(-10.7, 0, 3)
const RIGHT: Vector3 = Vector3(3.5, 0, 3)
const WINCH: Vector3 = Vector3(0, 0, 2.8)
## The gap in the floor, and the rings that carry you over it and back.
const GAP: Vector2 = Vector2(-9, -4)
const STEPS: int = 3
## The last of them is for Clem, while you pull.
const YOURS: int = STEPS - 1
## Where Clem may wait beside it, and for how long they try to get there.
const CLEM_WAITS: Array[Vector3] = [Vector3(1.5, 0, 3.9), Vector3(1.9, 0, 1.5)]
const TRIES_FOR: float = 5.0
## The ring on each jaw, from its middle, as if it were the right-hand one.
const EYE: Vector3 = Vector3(-1.75, 0.0, 3.55)
## How high the capstan stands, for a child to push at chest height.
const CAPSTAN: float = 1.1
## The carved drum, as tall as puts the bars at its head, and how it is turned under them. It
## has a socket to spare.
const DRUM: Vector3 = Vector3(1.12, 1.4, 1.12)
const SOCKETS: float = PI / 6
## Where the chain hangs, and how much bigger it is than the forged pattern. Any bigger, and
## what fits in one look is the long side of a link, which could be a tree.
const CHAIN: Vector3 = Vector3(0, 0, -8)
const LINK: float = 1.3
const PITCH: float = 3.9 * LINK
## How far one turn of the windlass lifts it.
const RISE: float = 1.2
const GRIP: float = 2.6
const JAW: float = 1.45
## How far the lips of the jaws stand from the middle of the chain, before JAW.
const BITE: float = 1.22
const OPEN: float = 9.0
const SHUT: float = 5.1
const DEPTH: float = 17.0
## Beats after the jaws meet, in seconds: the hush, then the answer from below.
const SUNBEAM: Shader = preload("res://shaders/great_mooring/sunbeam.gdshader")
const HUSH: float = 1.5
const LAMP_GAP: float = 0.24
## Where Clem waits by the hoist to be followed home, and how often they call, in seconds.
const HOME_SPOT: Vector3 = Vector3(6.9, 0, 1.2)
const CALLS: float = 11.0
## How warm the links stay once the light has gone up them.
const WARMED: float = 0.75

var _chain: Node3D
var _jaws: Array[HeavyBlock] = []
var _eyes: Array[OmniLight3D] = []
var _bands: Array[MeshInstance3D] = []
## Whether both have met and what follows has begun.
var _met: bool = false
var _height: int = 0
var _turn: Tween
## Clem has the right lever: 1 on the way, 2 holding it.
var _clem_hold: int = 0
var _clem_tries: float = 0.0
## The first look up the chain comes once, on walking in. A save made here has had it.
var has_looked: bool = false
var _capstan: Node3D
var _far_stone: BaseMaterial3D
var _turning: bool = false
var _queued_turn: bool = false
# The last notch the chain has started on.
var _hauled: int = 0
var _teeth: Array[MeshInstance3D] = []
var _winch_parts: Array[GeometryInstance3D] = []
var _winch_gone: float = 0.0
var _split_link: MeshInstance3D
## Every link, from the bottom up, to be warmed as the island answers.
var _links: Array[MeshInstance3D] = []
## The way Clem comes down.
var hoist: Hoist
# The capstan has just slipped, and the hands are still on it.
var _needs_two: bool = false
var _split_fallback: Node3D
var _voice: Voice
## Every lantern in the room, cold until the chain answers.
var _lamps: Array[OmniLight3D] = []
var _lanterns: Dictionary[OmniLight3D, Node3D] = {}
var _tilt: Tween
# Clem has run ahead to the hoist, and calls from there until the player comes.
var _beckons: bool = false
var _since_call: float = 0.0
var _awake: bool = false

var _sun: ShaderMaterial
var _dim_rock: BaseMaterial3D

@onready var _shaft: SpotLight3D = $Light/Shaft
@onready var _spill: OmniLight3D = $Light/Spill
@onready var _warmth: OmniLight3D = $Light/Warmth
@onready var _hum: ChainHum = $Hum
@onready var _view: Camera3D = $Shots/Arrival
@onready var _answer: Camera3D = $Shots/Answer
@onready var _grit: GPUParticles3D = $Effects/Grit
@onready var _water: MeshInstance3D = $Water
@onready var _shaft_full: float = _shaft.light_energy
@onready var _spill_full: float = _spill.light_energy
@onready var _warmth_full: float = _warmth.light_energy
@onready var _key: SpotLight3D = $Light/ChainKey
@onready var _key_full: float = _key.light_energy
@onready var _rim: SpotLight3D = $Light/ChainRim
@onready var _rim_full: float = _rim.light_energy


func _ready() -> void:
	super._ready()
	_voice = Voice.new()
	_voice.position = CHAIN + Vector3.UP * GRIP
	add_child(_voice)
	# The shader works in the world, so its rings have to be told where the chain is.
	var foot: Vector3 = to_global(CHAIN)
	(_water.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(
			&"centre", Vector2(foot.x, foot.z))
	_stir(0.25)
	_warmth.light_energy = 0.0
	_dim_shaft()


func restore() -> void:
	if not done("chain"):
		return
	_height = STEPS
	_hauled = STEPS
	_chain.position.y = _height * RISE
	for light: MeshInstance3D in _teeth:
		light.show()
	_seat_jaws(false)
	_wake(false)


func _process(_delta: float) -> void:
	# The iron shivers with the hum, just enough to see.
	var shiver: float = _hum.shake * 0.02
	var now: float = Time.get_ticks_msec() * 0.001
	_chain.position.x = CHAIN.x + sin(now * 41.0) * shiver
	_chain.position.z = CHAIN.z + sin(now * 33.0 + 1.0) * shiver
	_clear_the_view()


func build() -> void:
	chill = 0.9
	_floor()
	_parapet()
	barrier(Vector3(-12.4, 5, DEPTH * 0.5), Vector3(1, 12, DEPTH + 1))
	# The root passage comes in at the end of the right wall.
	barrier(Vector3(12.4, 5, 6.7), Vector3(1, 12, 14.4))
	barrier(Vector3(0, 5, DEPTH + 0.4), Vector3(26, 12, 1))
	# Low enough to fire over.
	barrier(Vector3(0, 0.1, -0.4), Vector3(26, 2.2, 0.3))
	for i: int in 2:
		var side: float = -1 if i == 0 else 1
		var runner: HeavyBlock = _runner(side)
		var jaw: Node3D = Node3D.new()
		runner.add_child(jaw)
		jaw.name = "Art"
		jaw.scale = Vector3.ONE * JAW
		_jaw_casting(jaw, side)
		# A cold edge along the teeth, so the open mouth reads across the water.
		var edge: OmniLight3D = OmniLight3D.new()
		edge.light_color = Color("a9cbe6")
		edge.light_energy = 1.5
		edge.omni_range = 5.5
		edge.position = Vector3(-side * 3.4, 1.7, 2.4)
		jaw.add_child(edge)
		# What light there is up there is warm, and lies along the top of it.
		var over: OmniLight3D = OmniLight3D.new()
		over.light_color = Color("ffb878")
		over.light_energy = 1.7
		over.omni_range = 6.0
		over.position = Vector3(side * 1.2, 3.4, 1.0)
		jaw.add_child(over)
		_jaws.append(runner)
		_lamp_post(LEFT if i == 0 else RIGHT, side)
	_jaws[0].pair = _jaws[1]
	_jaws[1].pair = _jaws[0]
	_windlass()
	_shaft_rock()
	_doorway()
	_roof_break()
	_make_chain()
	for place: Node in $Lamps.get_children():
		if String(place.name) in UNLIT:
			continue
		# No two burn alike.
		var big: float = 3.7 * (1.0 + 0.22 * sin(_lamps.size() * 2.3))
		_lamp((place as Node3D).position, 10, big)
	_broken_arches()


# Three of the gallery's arches have come down, and nobody has lit the lamps by them since.
func _broken_arches() -> void:
	for arch_name: String in FALLEN:
		var arch_view: Node3D = get_node_or_null("Gallery/" + arch_name) as Node3D
		if arch_view == null or not ResourceLoader.exists(MODEL_WALL):
			continue
		arch_view.hide()
		var axes: Basis = arch_view.transform.basis.orthonormalized()
		var foot: Vector3 = arch_view.position + Vector3.DOWN * 4.1
		var turn: float = foot.x
		for side: float in [-1.0, 1.0]:
			var tall: float = 5.4 if side * sin(turn) > 0.0 else 2.5
			fit(MODEL_WALL, foot + axes.x * side * 1.55 + Vector3.UP * tall * 0.5, Vector3(1.2, tall, 1.5), axes)
		fit(MODEL_SLAB, foot + axes.x * 0.2 + Vector3.UP * 0.75, Vector3(2.6, 0.9, 1.3),
				axes * Basis(Vector3.BACK, 0.42 * signf(sin(turn))))


# The hoist's shaft goes on up as a pillar of rock, so its top stays a surprise.
func _shaft_rock() -> void:
	_beams()
	var rock: Cave = Cave.new()
	rock.square = 3.0
	rock.sharp = 5.0
	rock.into = Transform3D(Basis.IDENTITY, Vector3(10, 0, 2))
	# Back in the shadow, or it is looked at before the chain is.
	rock.dim = 0.13
	lamp(Vector3(5.0, 8.5, 7.0), Color("5f7fc8"), 9.0, 1.5)
	# From the top down, so that it is the outside of it which is rock.
	rock.turned(PackedVector2Array([Vector2(5.0, 26), Vector2(4.2, 15), Vector2(3.6, 8),
			Vector2(3.4, 5.9), Vector2(2.6, 5.3)]), 0.5)
	add_child(rock.finish(0.55, 0.45))
	# Split columns hang round it like the walls', each broken off at its own height.
	# They start high in the dark, where nobody sees that they are cut off flat.
	for course: int in [2]:
		var count: int = 11 + 2 * course
		for i: int in count:
			var way: float = TAU * (i + 0.5 * course) / count + 0.12 * sin(i * 3.7 + course)
			var high: float = 9.6 + 1.4 * sin(i * 2.3 + course * 1.9)
			var low: float = 5.0 + course * 6.0 + 1.1 * absf(sin(i * 1.7 + course * 2.6))
			var out: float = 4.2 + 0.45 * course + 0.3 * sin(i * 4.1 + course)
			var column: Node3D = fit(MODEL_BASALT, Vector3(10, low + high * 0.5, 2)
					+ Vector3.BACK.rotated(Vector3.UP, way) * out,
					Vector3(2.3, high, 1.7 + 0.3 * sin(i * 2.9)),
					Basis(Vector3.UP, way) * Basis(Vector3.RIGHT, 0.1))
			if column:
				_shade(column)
	# Cut stone round the shaft, course over course, with the lowest of it half gone.
	for row: int in 5:
		for i: int in 8:
			if row == 0 and i % 3 == 1:
				continue
			var way: float = TAU * (i + 0.5 * (row % 2)) / 8 + 0.2
			var axes: Basis = Basis(Vector3.UP, way)
			var out: float = 3.62 + 0.2 * row + 0.07 * sin(i * 3.1 + row * 1.7)
			_far_back(fit(MODEL_WALL, Vector3(10, 7.6 + 2.95 * row, 2) + axes.z * out,
					Vector3(3.15 + 0.16 * row, 3.05, 0.6), axes * Basis(Vector3.BACK, PI * ((i + row) % 2))))
	# Roots find their way down it, no two the same length.
	for i: int in 4:
		var way: float = [-2.5, -1.5, -0.7, 0.5][i]
		var lie: Basis = Basis(Vector3.UP, way + PI)
		var long: float = [3.6, 1.8, 2.9, 1.5][i]
		moss(Vector3(10, 5.6 + 0.4 * i, 2) + Vector3.BACK.rotated(Vector3.UP, way) * 4.6,
				1.9 - 0.2 * i, long, lie)


# Darker than it is painted: it hangs in front of the chain, which is what to look at.
func _far_back(stones: Node3D) -> void:
	if stones == null:
		return
	for child: Node in stones.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		if _far_stone == null and mesh.get_active_material(0) is BaseMaterial3D:
			_far_stone = mesh.get_active_material(0).duplicate() as BaseMaterial3D
			_far_stone.albedo_color = Color(0.4, 0.42, 0.56)
		mesh.material_override = _far_stone


# The way in, seen from in here: the same cut stone as the passage behind it.
func _doorway() -> void:
	var faces: Basis = Basis(Vector3.UP, -PI / 2)
	for part: Array in [[Vector3(11.8, 5.4, 15.5), Vector3(5.2, 4.0, 0.4)], [Vector3(11.85, 8.8, 15.3), Vector3(4.8, 3.0, 0.4)]]:
		var at: Vector3 = part[0]
		var size: Vector3 = part[1]
		fit(MODEL_WALL, at, size, faces)
	for z: float in [13.6, 17.5]:
		pillar(Vector3(11.95, 0, z), 4.5, 0.95, faces, 0.6)
	for i: int in 3:
		fit(MODEL_WALL, Vector3(12.9, 1.7 + 3.35 * i, 13.0), Vector3(2.4, 3.4, 0.4), Basis(Vector3.UP, PI))
	moss(Vector3(11.55, 7.5, 14.4), 1.8, 2.6, faces)
	# Coursed on from the arch along the back wall, till it gives out into bare rock.
	courses(Vector3(12.0, 0, DEPTH - 0.35), Vector3(6.6, 0, DEPTH - 0.35), 4.6)
	rubble(Vector3(5.6, 0, DEPTH - 0.8), 1.7, 0.6)


# The hole in the roof goes through something: broken rock round it, and roots.
func _roof_break() -> void:
	var rock: Cave = Cave.new()
	rock.square = 3.0
	rock.sharp = 5.0
	var hole: Transform3D = ($Light/Hole as Node3D).transform.orthonormalized()
	for i: int in 13:
		var way: float = TAU * i / 13.0 + 0.2 * sin(i * 3.1)
		var out: Vector3 = Vector3(cos(way) * 5.3, sin(way) * 4.4, 0) * (1.0 + 0.1 * sin(i * 2.3))
		rock.boulder(hole * (out + Vector3.BACK * 0.6 * sin(i * 1.7)),
				Vector3(1.7 + 0.4 * sin(i * 4.1), 1.1 + 0.4 * sin(i * 1.3), 1.5), way)
	add_child(rock.finish(0.7, 0.4))
	# The day on the broken edge, or the sky looks cut out and stuck on.
	lamp(hole * Vector3(0, -0.4, 2.2), Color("ffc48a"), 8.5, 3.2)
	for i: int in 3:
		var at: Vector3 = hole * [Vector3(-3.4, 2.4, 1.2), Vector3(-1.4, 4.5, 1.4), Vector3(4.4, 2.2, 1.0)][i]
		var long: float = [5.5, 3.4, 4.6][i]
		moss(at, 2.6, long, Basis(Vector3.UP, 0.4 * (i - 1)))


# Old paving, each stone settled its own way over one flat collision plane.
func _floor() -> void:
	var near_side: float = 12.0 - GAP.y
	barrier(Vector3(12.0 - near_side * 0.5, -0.6, DEPTH * 0.5), Vector3(near_side, 1.2, DEPTH))
	var far_side: float = GAP.x + 12.0
	barrier(Vector3(far_side * 0.5 - 12.0, -0.6, DEPTH * 0.5), Vector3(far_side, 1.2, DEPTH))
	_drop()
	# Silt in the joints, so they are worn seams and not black lines.
	# Both run on under the foot of the cliff, which comes and goes.
	for silt: Vector2 in [Vector2(-15.5, GAP.x - 0.2), Vector2(GAP.y + 0.2, 14.0)]:
		block(Vector3((silt.x + silt.y) * 0.5, -0.13, DEPTH * 0.5 + 0.9),
				Vector3(silt.y - silt.x, 0.16, DEPTH + 1.8), Color("38323f"))
	# What is under the chain shows on the links nearest to it.
	lamp(CHAIN + Vector3(1.6, -1.2, 2.6), Color("35c9cf"), 7.0, 2.4)
	var row: int = 0
	var z: float = 0.0
	while z < DEPTH + 1.4:
		var deep: float = 1.45 + 0.35 * sin(row * 4.1)
		var x: float = -12.0 - 1.1 * (row % 2)
		var col: int = 0
		if not fit(MODEL_SLAB, Vector3(x - 1.15, -0.1, z + deep * 0.5),
				Vector3(2.25, 0.2, deep - 0.05), Basis(Vector3.UP, PI * (row % 2))):
			block(Vector3(x - 1.15, -0.1, z + deep * 0.5),
					Vector3(2.25, 0.2, deep - 0.05), STONE)
		while x < 12.0:
			var wide: float = 2.15 + 0.55 * sin(row * 2.7 + col * 3.9)
			var turn: Basis = Basis(Vector3.UP, 0.022 * sin(row * 7.0 + col * 5.0)
					+ PI * ((row + col) % 2))
			var sunk: float = 0.03 * absf(sin(row * 3.3 + col * 8.1))
			# Stones at the gap are cut short, some a little shorter than others.
			var worn: float = 0.16 * absf(sin(row * 5.3))
			for side: Vector2 in [Vector2(-14, GAP.x + worn), Vector2(GAP.y - worn, 14)]:
				var from: float = maxf(x, side.x)
				var length: float = minf(x + wide, side.y) - from
				var middle: Vector3 = Vector3(from + length * 0.5, -0.1, z + deep * 0.5)
				if length > 0.2 and not fit(MODEL_SLAB, middle + Vector3.UP * (0.01 - sunk),
						Vector3(length - 0.05, 0.2, deep - 0.05), turn):
					block(middle, Vector3(length - 0.05, 0.2, deep - 0.05), STONE)
			x += wide
			col += 1
		z += deep
		row += 1


# The gap goes down a long way, with the light of the deep at the bottom of it.
func _drop() -> void:
	for i: int in 7:
		var z: float = 1.0 + i * 2.6
		for edge: float in [GAP.x, GAP.y]:
			var out: float = -1.0 if edge == GAP.x else 1.0
			var high: float = 10.0 + 1.6 * sin(i * 2.9 + edge)
			var rock: Vector3 = Vector3(edge + out * (0.86 - 0.12 * sin(i * 4.7)), -0.2 - high * 0.5, z)
			if not fit(MODEL_BASALT, rock, Vector3(1.9, high, 3.0),
					Basis(Vector3.UP, PI * (i % 2))):
				block(rock, Vector3(1.8, high, 2.7), SLATE if i % 2 == 0 else DARK)
	block(Vector3((GAP.x + GAP.y) * 0.5, -6.2, DEPTH + 0.6), Vector3(7, 12, 1), DARK)
	for z: float in [1.5, 7.0, 12.5]:
		lamp(Vector3((GAP.x + GAP.y) * 0.5, -5.0, z), Color("2fc4cf"), 8.0, 3.4)
	haze(Vector3((GAP.x + GAP.y) * 0.5, -5.6, 8.0), Vector2(5.4, 18), 0.8,
			Basis(Vector3.RIGHT, -PI * 0.5))


# A low broken kerb, so nothing hides the drop or the foot of the chain.
func _parapet() -> void:
	for i: int in 13:
		var x: float = -11.0 + i * 1.84
		if x + 0.9 > GAP.x and x - 0.9 < GAP.y:
			continue
		var height: float = 0.5 - 0.16 * absf(sin(i * 2.3))
		var at: Vector3 = Vector3(x, height * 0.5, 0.05 + 0.06 * sin(i * 5.1))
		var turn: Basis = Basis(Vector3.UP, 0.07 * sin(i * 3.7))
		if not fit(MODEL_SLAB, at, Vector3(1.8, height, 0.62), turn):
			block(at, Vector3(1.8, height, 0.62), DARK, turn)


# What each jaw runs on, with the ring that a hook takes it by.
func _runner(side: float) -> HeavyBlock:
	var block_of_it: HeavyBlock = HeavyBlock.new()
	block_of_it.name = "Jaw%s" % ("Left" if side < 0 else "Right")
	block_of_it.stops = [Vector3(OPEN * side, GRIP, CHAIN.z), Vector3(SHUT * side, GRIP, CHAIN.z)]
	block_of_it.pace = 1.9
	var eye: Vector3 = EYE * Vector3(side, 1, 1)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2.4, 2.4, 0.5)
	shape.shape = box
	shape.position = eye
	block_of_it.add_child(shape)
	add_child(block_of_it)
	drum(eye + Vector3(0, 0.62, -0.16), 0.2, 0.3, IRON, Vector3.BACK, block_of_it)
	block_of_it.rings = [Transform3D(Basis.IDENTITY, eye)]
	_bands.append(hoop(eye, 0.62, 0.17, GoldRing.COLD, Vector3.BACK, block_of_it))
	var light: OmniLight3D = lamp(block_of_it.position + eye + Vector3.BACK * 0.8, GoldRing.COMES_GLOW, 4.5, 2.2)
	light.reparent.call_deferred(block_of_it)
	light.hide()
	_eyes.append(light)
	block_of_it.refused.connect(_rattle.bind(block_of_it))
	return block_of_it


# A green ring is one that will come. Until the collar is up they are cold iron.
func _free_jaws(free: bool) -> void:
	for i: int in 2:
		_jaws[i].grooves.clear()
		if free:
			_jaws[i].grooves.append(Vector2i(0, 1))
		_eyes[i].visible = free
		_bands[i].material_override = Finish.surface(GoldRing.COMES if free else GoldRing.COLD, false)


func _lamp_post(at: Vector3, side: float) -> void:
	pile(at + Vector3(side * 0.9, 0.61, -2), Vector3(0.29, 1.23, 0.29))
	_lamp(at + Vector3(side * 0.9, 1.64, -2), 8)


func _windlass() -> void:
	var first: int = get_child_count()
	_capstan = Node3D.new()
	add_child(_capstan)
	_capstan.position = WINCH + Vector3.UP * CAPSTAN
	if not fit(MODEL_CAPSTAN, Vector3.UP * (DRUM.y * 0.5 - CAPSTAN), DRUM,
			Basis(Vector3.UP, SOCKETS), _capstan):
		_plain_drum()
	for i: int in 6:
		var spoke: Vector3 = Vector3.BACK.rotated(Vector3.UP, PI * i / 3)
		var axes: Basis = Basis(Vector3.UP, PI * i / 3) * Basis(Vector3.RIGHT, PI / 2)
		if not fit(MODEL_SPOKE, spoke * 0.46, Vector3(0.11, 0.92, 0.14), axes, _capstan):
			var arm: Node3D = chunk(_capstan, spoke * 0.46, Vector3(0.11, 0.14, 0.92), END)
			arm.rotation.y = PI * i / 3
		# Where it goes into the head.
		var collar: Node3D = chunk(_capstan, spoke * 0.45, Vector3(0.23, 0.24, 0.1), PATINA)
		collar.rotation.y = PI * i / 3
		# A handle hangs from the end of each, slim enough for small hands to close round.
		var end: Vector3 = spoke * HandsOn.OUT
		drum(end, 0.07, 0.16, PATINA, Vector3.UP, _capstan)
		drum(end + Vector3.DOWN * 0.19, HandsOn.GRIP, 0.34, PATINA, Vector3.UP, _capstan)
		drum(end + Vector3.DOWN * 0.36, 0.03, 0.03, PATINA, Vector3.UP, _capstan)
	# The first thing to do here, so the first thing to see: the rings across the water are bright.
	lamp(WINCH + Vector3(0.9, 2.3, 1.3), Color("ffc07a"), 3.6, 2.6)
	# Out of the way when the camera swings through it behind whoever is leaving.
	for part: Node in get_children().slice(first):
		_thin(part)
	# The turns it has made show in a small iron frame.
	_thin(chunk(self, Vector3(-0.16 + (STEPS - 1) * 0.08, 0.73, 3.255), Vector3(STEPS * 0.16 + 0.06, 0.18, 0.05), IRON))
	for i: int in STEPS:
		var light: MeshInstance3D = chunk(self, Vector3(-0.16 + i * 0.16, 0.73, 3.29),
				Vector3(0.09, 0.09, 0.05), GLOW)
		light.hide()
		_thin(light)
		_teeth.append(light)


func _plain_drum() -> void:
	if not fit(MODEL_BARREL, WINCH + Vector3.UP * CAPSTAN * 0.5, Vector3(0.95, CAPSTAN, 0.95)):
		drum(WINCH + Vector3.UP * CAPSTAN * 0.5, 0.45, CAPSTAN, END)
	for y: float in [0.11, CAPSTAN - 0.21]:
		drum(WINCH + Vector3.UP * y, 0.49, 0.14, PATINA)
	hoop(WINCH + Vector3.UP * CAPSTAN, 0.66, 0.1, PATINA)
	drum(WINCH + Vector3.UP * (CAPSTAN + 0.11), 0.16, 0.18, PATINA)


func _thin(part: Node) -> void:
	var views: Array[Node] = part.find_children("*", "GeometryInstance3D", true, false)
	views.append(part)
	for one: Node in views:
		var view: GeometryInstance3D = one as GeometryInstance3D
		if view:
			_winch_parts.append(view)


# All of it together, by whichever part is nearest: one part gone and the rest left standing
# looks broken.
func _clear_the_view() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera or _winch_parts.is_empty():
		return
	var near: float = INF
	for view: GeometryInstance3D in _winch_parts:
		near = minf(near, view.global_position.distance_to(camera.global_position))
	# There or not there. Half gone, it looks like a mistake.
	var gone: float = 1.0 if near < (1.7 if _winch_gone > 0.0 else 1.45) else 0.0
	# Never right away while somebody pushes it, or they push at nothing.
	if hands_of(player).is_busy():
		gone = minf(gone, 0.4)
	if is_equal_approx(gone, _winch_gone):
		return
	_winch_gone = move_toward(_winch_gone, gone, 0.12)
	for view: GeometryInstance3D in _winch_parts:
		view.transparency = _winch_gone
	# The lit marks shine through a fade, so they go at its start.
	for light: MeshInstance3D in _teeth:
		light.layers = 0 if _winch_gone > 0.4 else 1


func arrived() -> void:
	_beckons = false
	if _clem_hold > 0 and not done("chain") and not hands_of(clem).is_busy():
		# Clem came away with the player, so the lever has to be taken again.
		_clem_hold = 0
		_free_jaws(false)
	if has_looked or done("clem_back"):
		return
	has_looked = true
	# Low, so the chain stands over the player from the first step.
	player.camera_rig.pitch = deg_to_rad(3.0)
	_look_up()


## The first sight of the chain. They stand and look, and any fresh press or push
## gives the camera straight back.
func _look_up() -> void:
	var settled: Vector3 = _view.rotation
	_view.rotation.x = settled.x + deg_to_rad(29.0)
	if not look.hold(player, _view, 4.2, true):
		_view.rotation = settled
		return
	_voice.stir()
	_tilt = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tilt.tween_interval(0.5)
	_tilt.tween_property(_view, "rotation:x", settled.x, 2.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tilt.tween_interval(0.25)
	_tilt.tween_callback(_show_task)


# Down to where it hangs: slack, its collar in the water, and the jaws open on both sides.
func _show_task() -> void:
	if not look.is_on():
		_end_look()
		return
	_end_look()
	look.at_work(player, to_global(Vector3(-1, 4.4, 6.5)), to_global(Vector3(0, 2.4, -8)), 2.8)


func _end_look() -> void:
	if _tilt:
		_tilt.kill()
		_tilt = null
	look.finish()


## Steps back while the lanterns climb, with the same way out as the arrival.
func _look_round(seconds: float) -> void:
	if not look.is_on():
		return
	if _tilt:
		_tilt.kill()
	_tilt = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tilt.tween_property(_answer, "rotation:x", _answer.rotation.x + deg_to_rad(11.0), seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tilt.tween_interval(0.5)
	_tilt.tween_callback(_show_both)


## The breath held between the jaws and the answer.
func is_hushed() -> bool:
	return _voice.is_hushed


func tick(delta: float) -> void:
	_sun.set_shader_parameter(&"flash", _shaft.light_energy / _shaft_full)
	if _tilt and not look.is_on():
		_end_look()
	# Clem keeps to the near side: the gap is the player's to cross.
	_call_home(delta)
	follow = done("clem_back") and _clem_hold == 0 and here().x > GAP.y and not _beckons
	if not Input.is_action_pressed(&"interact") or not near(WINCH):
		_turning = false
	if not near(WINCH):
		_queued_turn = false
	if done("chain"):
		if not _met:
			_watch_them_come(delta)
		if not _met and _is_home():
			_met = true
			_seat_jaws(true)
		return
	if _height < YOURS:
		_wind()
		if _needs_two and not hands_of(player).is_busy():
			_needs_two = false
			if hoist and not hoist.is_wanted:
				hoist.show_clem()
		return
	if _clem_hold == 0 and not _is_hauling():
		_clem_hold = 1
		_clem_tries = TRIES_FOR
		var free: int = 0 if here().distance_to(CLEM_WAITS[0]) > 1.7 else 1
		send_clem([to_global(CLEM_WAITS[free])], 4.2)
	elif _clem_hold == 1 and _is_clem_there(delta):
		_clem_hold = 2
		_free_jaws(true)
		_show_hold()
	if _jaws[0].is_moving():
		# Kept from the pull itself, so leaving in the middle of it loses nothing.
		mark("chain")
		_voice.close_jaws()
		player.face_towards(to_global(CHAIN))
		_clem_turns()


# Round behind whoever is pulling, with a jaw on either hand and the chain between.
func _watch_them_come(delta: float) -> void:
	var rig: CameraRig = player.camera_rig
	if rig.is_steered():
		return
	var share: float = 1.0 - exp(-5.0 * delta)
	rig.yaw = lerp_angle(rig.yaw, CameraRig.yaw_along(to_global(CHAIN) - player.global_position), share)
	rig.pitch = lerpf(rig.pitch, 0.02, share)


# There, or as near as somebody standing in the way allows.
func _is_clem_there(delta: float) -> bool:
	_clem_tries -= delta
	if clem_got_there(to_global(WINCH)):
		return true
	if _clem_tries > 0.0:
		return false
	stand_clem(clem.global_position, to_global(WINCH))
	return true


# The jaws have met and the collar is up to them, with nobody still on a hook.
func _is_home() -> bool:
	return not _jaws[0].is_moving() and not _jaws[1].is_moving() and not launcher.is_busy() \
			and _chain.position.y >= STEPS * RISE - 0.01


# The last notch, with the other twin's hands on it.
func _clem_turns() -> void:
	_next_notch()
	if not hands_of(clem).turn(_capstan, _haul, _click, func() -> bool: return false):
		_turn_alone()


# Clem has the capstan, and that leaves the jaws.
func _show_hold() -> void:
	call_out()
	if look.at_work(player, to_global(WINCH + Vector3(3.6, 1.5, 3.4)), to_global(WINCH + Vector3(0.5, 0.8, 0.4)), 4.2):
		look.then(1.7, to_global(Vector3(0, 3.4, 5.6)), to_global(Vector3(0, 2.3, CHAIN.z)))


# Both of them and what they have woken: Clem close to, and you across the gap with the lantern.
func _show_both() -> void:
	get_tree().create_timer(1.9, false, true).timeout.connect(_run_ahead)
	if not look.is_on():
		_end_look()
		return
	_end_look()
	if not hands_of(clem).is_busy():
		hail(player.global_position)
	var from: Vector3 = RIGHT + Vector3(1.4, 1.35, 2.5)
	if look.at_work(player, to_global(from), to_global(from + Vector3(-7.6, 1.0, -6.4)), 5.6):
		look.then(2.3, to_global(HOME_SPOT + Vector3(-3.4, 1.7, 4.0)), to_global(HOME_SPOT + Vector3(1.0, 1.1, 0)))


# It's done, and Clem is off to the hoist: this way home.
func _run_ahead() -> void:
	if _is_player_ahead() or hands_of(clem).is_busy():
		return
	_beckons = true
	_since_call = 0.0
	send_clem([to_global(HOME_SPOT)], 4.4)


# Somebody is on the hoist already, or has gone on without waiting.
func _is_player_ahead() -> bool:
	return clem.global_position.distance_to(player.global_position) < 3.0 \
			or to_global(HOME_SPOT).distance_to(player.global_position) < 4.0


func _call_home(delta: float) -> void:
	if not _beckons:
		return
	if to_global(HOME_SPOT).distance_to(player.global_position) < 4.0:
		_beckons = false
		_bound = false
		companion.join()
	elif clem_got_there(player.global_position):
		hail(player.global_position)
	elif not _bound:
		_since_call += delta
		if _since_call > CALLS:
			_since_call = 0.0
			hail(player.global_position)


# The jaws won't come until the collar is up and Clem has the capstan.
func _rattle(jaw: HeavyBlock) -> void:
	knock(Grapple.MISS_SOUND, jaw.position, 1.0, 0.7)
	var gives: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for share: float in [0.07, -0.02, 0.0]:
		gives.tween_property(jaw.get_node(^"Art"), "position:x", -signf(jaw.position.x) * share, 0.07)


func _wind() -> void:
	if hands_of(player).is_busy():
		# Hands are on it already, and another press asks for another turn.
		if done("clem_back") and near(WINCH):
			prompt = "Turn"
			_queued_turn = _queued_turn or _pressed
		return
	var tapped: bool = use(WINCH, "Turn")
	if tapped and not done("clem_back"):
		# Too heavy for one.
		_needs_two = true
		if hands_of(player).slip(_capstan, knock.bind(Grapple.MISS_SOUND, WINCH, -4.0, 0.8)):
			return
		var slip: Tween = create_tween()
		slip.tween_property(_capstan, "rotation:y", 0.12, 0.16)
		slip.tween_property(_capstan, "rotation:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE)
		knock(Grapple.MISS_SOUND, WINCH, -4.0, 0.8)
		return
	if _turn and _turn.is_running():
		if tapped and _turn.get_total_elapsed_time() >= 0.45:
			_queued_turn = true
		return
	if not tapped and not _turning and not _queued_turn:
		return
	_next_notch()
	if hands_of(player).turn(_capstan, _haul, _click, _turns_again):
		return
	_turn_alone()


# With no hands on it.
func _turn_alone() -> void:
	_start_haul()
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_turn.tween_property(_chain, "position:y", _height * RISE, 0.55)
	_turn.tween_property(_capstan, "rotation:y", _height * PI / 3, 0.55)
	_turn.chain().tween_callback(_click)


func _is_hauling() -> bool:
	return _turn and _turn.is_running() or hands_of(player).is_busy()


func _next_notch() -> void:
	_queued_turn = false
	_height += 1
	_turning = _height < YOURS


# Asked at the end of each notch, with the hands still on the post.
func _turns_again() -> bool:
	if _height >= YOURS or not _queued_turn and not _turning:
		return false
	_next_notch()
	return true


# The chain comes up with the capstan, [param share] of the way through this notch.
func _haul(share: float) -> void:
	if _hauled < _height:
		_start_haul()
	_chain.position.y = (_height - 1 + share) * RISE


func _start_haul() -> void:
	_hauled = _height
	_voice.haul(_height)
	_loosen()
	# On its own, so the slower light never holds up the next turn or the levers.
	var brighten: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	brighten.tween_property(_shaft, "light_energy", _shaft_at(_height), 0.9)
	brighten.tween_property(_spill, "light_energy", _spill_full * _share(_height), 0.9)


# The sun's own path from the hole in the roof to the landing, in three slants.
func _beams() -> void:
	_sun = ShaderMaterial.new()
	_sun.shader = SUNBEAM
	_sun.set_shader_parameter(&"colour", Color(1.0, 0.74, 0.44))
	_sun.set_shader_parameter(&"energy", 0.34)
	_sun.set_shader_parameter(&"fade", 1.5)
	_sun.set_shader_parameter(&"soft", 8.0)
	var hole: Vector3 = ($Light/Hole as Node3D).position
	for i: int in 3:
		var foot: Vector3 = [Vector3(3.5, -1, -5.5), Vector3(0, -1, -8), Vector3(7, -1, -9)][i]
		var tube: CylinderMesh = CylinderMesh.new()
		tube.top_radius = 1.5
		tube.bottom_radius = 3.1 - 0.6 * i
		tube.height = hole.distance_to(foot)
		tube.cap_top = false
		tube.cap_bottom = false
		tube.radial_segments = 32
		tube.material = _sun
		var ray: MeshInstance3D = MeshInstance3D.new()
		ray.mesh = tube
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ray)
		ray.transform = Transform3D(Basis(Quaternion(Vector3.UP, (hole - foot).normalized())),
				(hole + foot) / 2.0)


# This rock was painted for daylight. Down here it's in shadow.
func _shade(rock: Node3D) -> void:
	for child: Node in rock.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		if not _dim_rock:
			var paint: BaseMaterial3D = mesh.get_active_material(0) as BaseMaterial3D
			if not paint:
				return
			_dim_rock = paint.duplicate() as BaseMaterial3D
			_dim_rock.albedo_color = Color(0.95, 0.84, 0.88)
			_dim_rock.roughness = 0.95
			_dim_rock.metallic_specular = 0.25
		mesh.material_override = _dim_rock


func _click() -> void:
	_teeth[_height - 1].show()
	_voice.catch_tooth(to_global(WINCH + Vector3.UP * CAPSTAN))
	player.camera_rig.shake(0.025 + 0.012 * _height, Vector3.UP)


# Rust and grit shaken off the links as they take the load.
func _loosen() -> void:
	_grit.restart()


func _share(turns: int) -> float:
	return 0.28 + 0.72 * float(turns) / STEPS


func _shaft_at(turns: int) -> float:
	return _shaft_full * _share(turns)


func _dim_shaft() -> void:
	_shaft.light_energy = _shaft_at(0)
	_spill.light_energy = _spill_full * _share(0)
	_key.light_energy = _key_full * 0.38
	_rim.light_energy = _rim_full * 0.6


func _seat_jaws(animate: bool) -> void:
	for i: int in 2:
		_jaws[i].at_stop = 1
		_jaws[i].position = _jaws[i].stops[1]
	_free_jaws(false)
	_met = true
	if not animate:
		return
	# From the pull itself, so the jaws, the hush and the lanterns are one held sight.
	if look.hold(player, _answer, HUSH + _wake_time() + 1.2):
		# Long enough that nobody walks out before the first lanterns catch.
		look.keep(HUSH + 2.5)
	var tug: Tween = create_tween()
	tug.tween_callback(_jaw_contact)
	tug.tween_interval(HUSH)
	tug.tween_callback(_pull_from_below)
	tug.tween_property(_chain, "position:y", STEPS * RISE, 0.7).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	tug.tween_interval(0.35)
	tug.tween_callback(_wake.bind(true))


func _wake_time() -> float:
	return 1.6 + LAMP_GAP * _lamps.size()


func _jaw_contact() -> void:
	_voice.slam()
	_loosen()
	player.camera_rig.shake(0.09, Vector3.UP)


func _pull_from_below() -> void:
	_chain.position.y -= 0.34
	_voice.answer()
	_loosen()
	_set_split(0.0)
	create_tween().tween_method(_set_split, 0.0, 1.0, 0.8)
	create_tween().tween_method(_stir, 0.25, 1.0, 1.2)
	player.camera_rig.shake(0.2, Vector3.UP)
	_look_round(_wake_time())


## The hum from the summit, and the lanterns catching from the levers upwards.
func _wake(animate: bool) -> void:
	if _awake:
		return
	_awake = true
	_hum.start_humming()
	# It stays down here with the chain: the rooms above are lighter for its waking.
	_hum.max_distance = 26.0
	_voice.settle()
	_shaft.light_energy = _shaft_full
	_spill.light_energy = _spill_full
	if not animate:
		_set_split(1.0)
		_stir(1.0)
		_warmth.light_energy = _warmth_full
		_key.light_energy = _key_full
		_rim.light_energy = _rim_full
		for link: MeshInstance3D in _links:
			_warm(WARMED, link)
		for light: OmniLight3D in _lamps:
			_kindle(light, 1.0)
		return
	_clem_hold = 0
	var order: Array[OmniLight3D] = _lamps.duplicate()
	order.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.position.y < b.position.y)
	var rising: Tween = create_tween()
	rising.tween_interval(0.5)
	for light: OmniLight3D in order:
		rising.tween_callback(_catch_lamp.bind(light))
		rising.tween_interval(LAMP_GAP + 0.08 * sin(light.position.x * 5.1 + light.position.y * 2.7))
	# The warmth climbs the chain as the lanterns climb the walls.
	for i: int in _links.size():
		var climb: Tween = create_tween()
		climb.tween_interval(maxf(0.0, (i - 4) * 0.42))
		climb.tween_method(_warm.bind(_links[i]), 0.0, 1.5, 0.7).set_trans(Tween.TRANS_SINE)
		climb.tween_method(_warm.bind(_links[i]), 1.5, WARMED, 1.6).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(_key, "light_energy", _key_full, 2.5)
	create_tween().tween_property(_rim, "light_energy", _rim_full, 2.5)
	create_tween().tween_property(_warmth, "light_energy", _warmth_full,
			0.5 + LAMP_GAP * order.size()).set_trans(Tween.TRANS_SINE)


func _catch_lamp(light: OmniLight3D) -> void:
	_voice.catch_flame(light.global_position)
	# Flares past its settled glow, the way a wick does.
	var flare: Tween = create_tween()
	flare.tween_method(func(amount: float) -> void: _kindle(light, amount), 0.0, 1.5, 0.16)
	flare.tween_method(func(amount: float) -> void: _kindle(light, amount), 1.5, 1.0, 0.5)


func _kindle(light: OmniLight3D, amount: float) -> void:
	light.light_energy = 3.6 * amount
	burn_lantern(_lanterns[light], amount)


# Every lantern here starts cold, the lift's included. See _wake.
func _lamp(at: Vector3, reach: float, size: float = 0.9) -> void:
	super._lamp(at, reach, size)
	var light: OmniLight3D = get_child(-1) as OmniLight3D
	light.light_volumetric_fog_energy = 0.4
	_lamps.append(light)
	_lanterns[light] = get_child(-2) as Node3D
	_kindle(light, 0.0)


func _warm(amount: float, link: MeshInstance3D) -> void:
	link.set_instance_shader_parameter(&"glow", amount)


func _set_split(amount: float) -> void:
	if _split_link:
		_split_link.set_instance_shader_parameter(&"split", amount)
	if _split_fallback:
		_split_fallback.visible = amount > 0.0


# How hard the rings run out over the water.
func _stir(amount: float) -> void:
	var water: ShaderMaterial = _water.mesh.surface_get_material(0) as ShaderMaterial
	water.set_shader_parameter(&"stir", amount)


func _make_chain() -> void:
	_chain = Node3D.new()
	add_child(_chain)
	_chain.position = CHAIN
	var rust: ShaderMaterial = null
	var iron: ArrayMesh
	for i: int in range(-5, 13):
		var link: Node3D = Node3D.new()
		_chain.add_child(link)
		link.scale = Vector3.ONE * LINK
		# The forged mesh has thicker crowns than the fallback. At 5.77 m the
		# crossing inner faces touch at the same 3.9 m pitch in both orientations.
		var forged: Node3D = fit(MODEL_LINK, Vector3.ZERO, Vector3(3.2, 5.77, 1.03),
				Basis.IDENTITY, link)
		if forged:
			for child: Node in forged.find_children("*", "MeshInstance3D", true, false):
				var mesh: MeshInstance3D = child as MeshInstance3D
				if not rust:
					rust = _rusted(mesh)
				mesh.material_override = rust
				_links.append(mesh)
				mesh.set_instance_shader_parameter(&"seed", i * 0.317)
				if i == 1:
					_split_link = mesh
		else:
			if not iron:
				iron = _forged_link()
			var fallback: MeshInstance3D = MeshInstance3D.new()
			fallback.mesh = iron
			link.add_child(fallback)
		link.position.y = GRIP - STEPS * RISE + i * PITCH
		# Both ways round show their holes to anyone coming in.
		link.rotation.y = deg_to_rad(28.0) - (PI / 2 if i % 2 != 0 else 0.0)
		if i == 0:
			var centre: float = 1.08 if forged else 1.2
			var radius: float = 0.64 if forged else 0.53
			_collar(link, centre + radius)
		elif i == 1 and not forged:
			_split_fallback = Node3D.new()
			link.add_child(_split_fallback)
			_split_fallback.hide()
			chunk(_split_fallback, Vector3(1.2, 0.2, 0.4), Vector3(0.8, 0.1, 0.09), GLOW)


# One brass band round both sides of the link, riveted, to sit in the jaws.
func _collar(link: Node3D, reach: float) -> void:
	# Open in the middle: an outside, an inside, and a rolled lip over each edge.
	for inside: bool in [false, true]:
		var band: CylinderMesh = CylinderMesh.new()
		band.radial_segments = 48
		band.top_radius = reach - (0.13 if inside else 0.0)
		band.bottom_radius = band.top_radius
		band.height = 0.5
		band.cap_top = false
		band.cap_bottom = false
		band.flip_faces = inside
		# Dull: bright gold is what the hook takes hold of.
		band.material = Finish.surface(PATINA, false)
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = band
		link.add_child(view)
	for y: float in [-0.25, 0.25]:
		hoop(Vector3.UP * y, reach + 0.05, 0.23, PATINA, Vector3.UP, link)
	for i: int in 16:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0)
		drum(out * reach, 0.065, 0.09, PATINA, out, link)


# Dry and warm underfoot. The shared slabs are lacquered for the wet rooms.
func _dampen(mesh: MeshInstance3D, path: String) -> void:
	super._dampen(mesh, path)
	if _wet_surfaces.has(path):
		_wet_surfaces[path].albedo_color = Color(0.86, 0.68, 0.66)
		_wet_surfaces[path].roughness = 0.93
		_wet_surfaces[path].metallic_specular = 0.2
		_wet_surfaces[path].normal_scale = 0.4


# The shared masonry is painted blue for the flooded rooms. This rock is violet.
func fit(path: String, at: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY,
		parent: Node3D = self) -> Node3D:
	var model: Node3D = super.fit(path, at, size, axes, parent)
	if model and path == MODEL_ARCH:
		for child: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = child as MeshInstance3D
			var plain: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
			if plain:
				plain = plain.duplicate() as StandardMaterial3D
				plain.albedo_color = Color(1.05, 0.83, 0.74)
				plain.roughness = 0.93
				mesh.material_override = plain
	return model


func _rusted(mesh: MeshInstance3D) -> ShaderMaterial:
	var plain: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
	var rust: ShaderMaterial = ShaderMaterial.new()
	rust.shader = OLD_IRON
	rust.set_shader_parameter(&"eaten", 0.26)
	rust.set_shader_parameter(&"rough", 0.62)
	if plain:
		rust.set_shader_parameter(&"albedo_texture", plain.albedo_texture)
		rust.set_shader_parameter(&"normal_texture", plain.normal_texture)
	var paint: ShaderMaterial = Finish.surface(STONE) as ShaderMaterial
	rust.set_shader_parameter(&"brush", paint.get_shader_parameter(&"brush"))
	return rust


## Sweep one round bar around two semicircles. The gap between their centres
## leaves 3.9 m inside the link, the pitch of the hanging chain.
func _forged_link() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(Finish.surface(IRON, false))
	var steps: int = 18
	var sides: int = 16
	var count: int = 2 * (steps + 1)
	for i: int in count:
		var upper: bool = i <= steps
		var angle: float = PI * (i % (steps + 1)) / steps + (0.0 if upper else PI)
		var outward: Vector3 = Vector3(cos(angle), sin(angle), 0)
		var centre: Vector3 = outward * 1.2 + Vector3.UP * (1.15 if upper else -1.15)
		for j: int in sides:
			var theta: float = TAU * j / sides
			var normal: Vector3 = outward * cos(theta) + Vector3.BACK * sin(theta)
			tool.set_normal(normal)
			tool.add_vertex(centre + normal * 0.4)
	for i: int in count:
		var next: int = (i + 1) % count
		for j: int in sides:
			var k: int = (j + 1) % sides
			for n: int in [i * sides + j, i * sides + k, next * sides + j,
					next * sides + j, i * sides + k, next * sides + k]:
				tool.add_index(n)
	return tool.commit()


# A lip over the collar and one under it, curved to go round it, with three teeth
# in each. Shut, the two heads hold the band as two hands would.
func _bite(jaw: Node3D, side: float) -> void:
	var plan: Node3D = Node3D.new()
	plan.rotation.x = PI / 2
	jaw.add_child(plan)
	var middle: float = -side * SHUT / JAW
	# The casting's own flaking iron, darker than the arms so the chain between them is what shines.
	var iron: ShaderMaterial = ShaderMaterial.new()
	iron.shader = OLD_IRON
	iron.set_shader_parameter(&"brush",
			(Finish.surface(STONE) as ShaderMaterial).get_shader_parameter(&"brush"))
	iron.set_shader_parameter(&"wear", 0.42)
	iron.set_shader_parameter(&"rust", Color(0.2, 0.15, 0.135))
	iron.set_shader_parameter(&"rough", 0.9)
	var edging: ShaderMaterial = iron.duplicate() as ShaderMaterial
	edging.set_shader_parameter(&"wear", 0.1)
	iron.set_shader_parameter(&"eaten", 0.5)
	for y: float in [0.85, -0.33]:
		var outline: Array[Vector2] = [Vector2(-side * 0.9, 2.2)]
		for i: int in 9:
			var way: float = deg_to_rad(58.0 - 14.5 * i)
			outline.append(Vector2(middle + side * BITE * cos(way), BITE * sin(way)))
		outline.append(Vector2(-side * 0.9, -2.2))
		relief(Vector3(0, 0, -y), outline, 0.52, IRON, plan).material_override = iron
		# A darker lip above and below the edges that are seen, with rivets between.
		var lip: Array[Vector2] = []
		for point: Vector2 in outline:
			lip.append(point + (point - Vector2(-side * 0.3, 0)).normalized() * 0.05)
		for rim: float in [-0.21, 0.21]:
			relief(Vector3(0, 0, -y - rim), lip, 0.11, IRON, plan).material_override = edging
		for end: Array in [[outline[0], outline[1], 1.0], [outline[-1], outline[-2], -1.0]]:
			var from: Vector2 = end[0]
			var to: Vector2 = end[1]
			var way: float = end[2]
			var out: Vector2 = (to - from).orthogonal().normalized()
			out *= signf(out.y) * way
			for i: int in 4:
				var at: Vector2 = from.lerp(to, 0.14 + 0.24 * i) + out * 0.04
				drum(Vector3(at.x, y, at.y), 0.085, 0.12, IRON, Vector3(out.x, 0, out.y), jaw)
		for i: int in 3:
			var out: Vector3 = Vector3(side, 0, 0).rotated(Vector3.UP, 0.62 * (i - 1))
			var tooth: CylinderMesh = CylinderMesh.new()
			tooth.radial_segments = 6
			tooth.top_radius = 0.06
			tooth.bottom_radius = 0.2
			tooth.height = 0.7
			tooth.material = Finish.surface(PATINA, false)
			var view: MeshInstance3D = MeshInstance3D.new()
			view.mesh = tooth
			view.transform = Transform3D(Basis(Quaternion(Vector3.UP, -out)),
					Vector3(middle, y - 0.26, 0) + out * BITE)
			jaw.add_child(view)


func _jaw_casting(jaw: Node3D, side: float) -> void:
	# Preserve the two brass sight lines and the inner contact plane in either skin.
	var extent: Vector3 = Vector3(6.6, 2.44, 4.52)
	var centre: Vector3 = Vector3.RIGHT * side * 1.3
	var facing: Basis = Basis.IDENTITY.scaled(Vector3(side, 1, 1))
	if fit(MODEL_JAW, centre, extent, facing, jaw):
		for child: Node in jaw.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = child as MeshInstance3D
			var rust: ShaderMaterial = _rusted(mesh)
			rust.set_shader_parameter(&"eaten", 0.55)
			mesh.material_override = rust
		# The sight line, a brass bar bolted on through a boss at either end.
		var line: Vector3 = centre + Vector3(-side * 0.7, 0, 2.2)
		drum(line, 0.09, 2.4, PATINA, Vector3.RIGHT, jaw)
		for end: float in [-1.2, 1.2]:
			drum(line + Vector3(end, 0, 0), 0.17, 0.22, PATINA, Vector3.RIGHT, jaw)
			drum(line + Vector3(end, 0, 0.12), 0.09, 0.14, IRON, Vector3.BACK, jaw)
		_bite(jaw, side)
		return
	chunk(jaw, Vector3.ZERO, Vector3(4, 1, 2), IRON)
	relief(Vector3(0, 0, 2.27), [Vector2(side * 4.6, -1.22), Vector2(side * 0.1, -1.22),
			Vector2(-side * 0.72, -0.88), Vector2(-side * 2, -0.74),
			Vector2(-side * 2, 0.79), Vector2(-side * 0.78, 0.98),
			Vector2(-side * 0.18, 1.22), Vector2(side * 4.6, 1.22)], 4.52, DARK, jaw)
	chunk(jaw, Vector3(side * 1.3, 0, 2.28), Vector3(6.6, 0.28, 0.12), GOLD)
	chunk(jaw, Vector3(-side * 2, 0, 0), Vector3(0.066, 0.28, 4.6), GOLD)
	for offset: float in [0.79, 3.81]:
		chunk(jaw, Vector3(offset * side, 0, 2.35), Vector3(0.49, 2.4, 0.26), IRON)
		for y: float in [-0.82, 0.0, 0.82]:
			drum(Vector3(offset * side, y, 2.51), 0.128, 0.16, PATINA, Vector3.BACK, jaw)
