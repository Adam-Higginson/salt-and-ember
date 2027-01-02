extends "res://scripts/great_mooring/spaces/space.gd"
## The black stair, the Maw and the passage behind it. Its teeth are a portcullis.
## Bait draws a jet into the copper bowl, or two stone plugs come out of the spillways and
## drain the pressure holding the teeth down. They are too heavy to pull from the floor:
## hang from the gold ring while the Maw draws breath, and be quick. It spits at you there too.
##
## The nest is turned a quarter round on the map: its front is east, so here the
## Maw is at local -Z.

## The jet's own colour, so that danger never looks like a ring to hook.
const MAW_DRIBBLE: Shader = preload("res://shaders/great_mooring/maw_dribble.gdshader")
const MAW_TELL: Shader = preload("res://shaders/great_mooring/maw_tell.gdshader")
const WARNING: Color = Color("9fe8ff")
const MAW_JET: Shader = preload("res://shaders/great_mooring/maw_jet.gdshader")
const LONG_BACK: Shader = preload("res://shaders/great_mooring/long_back.gdshader")
const BLACK_WATER: Shader = preload("res://shaders/great_mooring/black_water.gdshader")
const NET: Vector3 = Vector3(-5, 0, 8)
const PAN: Vector3 = Vector3(-8, 0, 2)
## How a plug lies once it is out: on its side, with its ring to the room.
const LIES: Vector3 = Vector3(0.35, 0.5, 0.25)
## The mouths of the two spillways, and how far a plug comes before it falls out.
const HOOKS: Array[Vector3] = [Vector3(8.4, 3.1, -0.5), Vector3(4.9, 3.1, -0.5)]
const COMES_OUT: float = 1.5
const PLUG: Vector3 = Vector3(1.3, 1.3, 1.5)
## The one thing to hang from, on a pier clear of the rock so that the camera has room.
const RING: Vector3 = Vector3(8.15, 3.7, 5.6)
## How long after you take the ring before the Maw can turn on you.
const LETS_BE: float = 2.2
## Where the foot of the stair comes in, and the passage behind the teeth.
const WAY_IN: Vector3 = Vector3(4.5, 0, 11.6)
const WAY_OUT: Vector3 = Vector3(8.8, 0, -11.5)
## At the other end of the same passage, the way to the well (see swallow.gd).
const WAY_DOWN: Vector3 = Vector3(-4.0, 0, -11.5)
## How far the grille over the way out goes up.
const GRILLE_UP: float = 3.9
const SPOUT: Vector3 = Vector3(0, 4.4, -0.4)
const RADIUS: float = 1.95
## The middle of the broken anchor.
const ANCHOR: Vector3 = Vector3(11.2, -1.4, 102.2)
## How far over the camera tips on the black stair.
const LEAN: float = -0.66
## And where it settles in front of the Maw.
const LEVEL: float = -0.05
## What the face tips back on, and how far it goes: up and back in metres, and its tilt.
const JAW: Vector3 = Vector3(0, 4.0, -1.6)
const DRAWN: Vector3 = Vector3(0, 0.24, -0.3)
const TILT: float = -0.13
const GLARE: float = 9.0
const TELL: float = 1.6
const BURST: float = 0.4
const LIFT_TIME: float = 2.2
## How far the teeth jump when the first spillway opens.
const LOOSE: float = 0.45
## How loud an open spillway is.
const POURS: float = -4.0
## How long the shape takes to cross the foot of the stair.
const PASSES_IN: float = 1.7
## How far the bars at the foot of the stair go up.
const BARS_UP: float = 4.4

var _teeth: StaticBody3D
## Across the way in from the stair. They stand open until something has gone by.
var _bars: StaticBody3D
var _grille: StaticBody3D
## The stone face, hung so that it can draw back before it spits.
var _face: Node3D
var _glare: SpotLight3D
var _bait: Node3D
var _sluices: Array[Waterfall] = []
var _shot: int = -1
var _eyes: Array[MeshInstance3D] = []
var _tell: Node3D
var _filling: AudioStreamPlayer3D
var _beam: MeshInstance3D
var _jet: MeshInstance3D
var _pool: MeshInstance3D
var _spray: GPUParticles3D
var _danger: ShaderMaterial
var _impact: Vector3
var _cool: float = 1.1
var _warning: float = 0.0
var _splash: float = 0.0
var _ring: GoldRing
## What stops the two spillways.
var plugs: Array[HeavyBlock] = []
var _hangs: bool = false
# Something has gone by at the bottom of the stair.
var _has_passed: bool = false
# The water lying at the foot of the stair.
var _lying: MeshInstance3D
# It has breathed at whoever came in.
var _has_breathed: bool = false
# The two spillways' own noise, and how long it stays down for the teeth.
var _pours: Array[AudioStreamPlayer3D] = []
var _hush: float = 0.0
# The camera is looking down the stair for the player, until they turn it themselves.
var _leans: bool = false


func build() -> void:
	chill = 0.9
	var den: Cave = cave("nest", "", true, true, [-9.0])
	_den(den)
	den.square = 4.0
	den.dim = 0.85
	for door: Array in den.doors:
		var middle: Vector3 = door[0]
		var across: Vector3 = door[1]
		var wide: float = door[2]
		var tall: float = door[3]
		var inward: Vector3 = -Vector3(signf(middle.x), 0, 0) if absf(across.z) > 0.5 \
				else -Vector3(0, 0, signf(middle.z))
		rib(den.into * (middle - Vector3.UP * tall + inward * 0.15), wide + 0.1, tall * 2.0 + 0.9,
				den.into.basis * Basis.looking_at(-inward))
	hew(den, 0.25, 0.7)
	courses(Vector3(10.3, 0, 12.7), Vector3(-10.3, 0, 12.7), 4.4, [Vector3(WAY_IN.x, 0, 13)], 3.6)
	courses(Vector3(10.3, 0, 1.4), Vector3(10.3, 0, 12.7), 4.4)
	courses(Vector3(-10.3, 0, 12.7), Vector3(-10.3, 0, 1.4), 4.4)
	# What is left of the wall the Maw was let into.
	courses(Vector3(-10.4, -0.8, -2.0), Vector3(-3.9, -0.8, -2.0), 4.6)
	courses(Vector3(2.42, 0, -5.7), Vector3(2.42, 0, -2.6), 3.7)
	courses(Vector3(-2.42, 0, -2.6), Vector3(-2.42, 0, -5.7), 3.7)
	_throat()
	vaulted("root_way", Vector3.LEFT, 3, 1)
	# Beside the way out, where there was only bare rock.
	courses(Vector3(-6.4, 0, -12.75), Vector3(10.4, 0, -12.75), 3.9, [WAY_OUT, WAY_DOWN], 3.1, 2)
	_way_out_walls()
	_stair()
	_bars = bars(bars_at(), basis.inverse() * Basis(Vector3.UP, PI / 2), 4.4, 4.5)
	slide_gate(_bars, BARS_UP, 0.0)
	_grille = bars(inside(Vector3(-17.35, -9, 101.7)), basis.inverse() * Basis(Vector3.UP, PI / 2), 3.4, 4.0)
	_still_water()
	landing(Vector3(0, -0.5, 7), Vector3(21, 1, 12), STONE)
	landing(Vector3(0, -0.5, -5), Vector3(4.3, 1, 12), SLATE)
	landing(Vector3(2.5, -0.5, -11.5), Vector3(16, 1, 3), STONE)
	for s: float in [-1.0, 1.0]:
		barrier(Vector3(s * 2, 1, -5.7), Vector3(0.25, 2.0, 8.6))
		# The rock either side of the teeth. Nobody goes round.
		barrier(Vector3(s * 6.85, 5.5, -1.45), Vector3(7.3, 11, 0.5))
		var handrail: Vector3 = Vector3(s * 2, 0.5, -7.4)
		if not fit(MODEL_RAIL, handrail, Vector3(5.2, 1, 0.25), Basis(Vector3.UP, PI / 2)):
			for i: int in 3:
				var post: Vector3 = Vector3(s * 2, 0.49, -9.87 + i * 2.58)
				block(post, Vector3(0.25, 0.98, 0.25), SLATE)
			block(Vector3(s * 2, 0.82, -7.4), Vector3(0.14, 0.12, 5.2), END)
		_lamp(Vector3(9 * s, 2, 12.4), 7)
	# Its eyes light the floor in front of it, and the rock behind is barely there.
	var glare: SpotLight3D = SpotLight3D.new()
	_glare = glare
	add_child(glare)
	glare.position = Vector3(0, 6.2, 0.8)
	glare.basis = Basis.looking_at(Vector3(0, 0, 7.5) - glare.position)
	glare.light_color = Color("ffb35c")
	glare.light_energy = 9.0
	glare.spot_range = 15.0
	glare.spot_angle = 42.0
	glare.light_volumetric_fog_energy = 1.0
	glare.shadow_enabled = true
	lamp(Vector3(0, 8.5, 4.5), Color("5c7fc8"), 15, 1.9)
	lamp(Vector3(7, 4.5, 3.2), Color("a9b8d6"), 7, 1.5)
	lamp(WAY_OUT + Vector3(-1, 3, 0), Color("ffb76e"), 7, 1.4)
	# One seen through the teeth as they lift, and one at the way on.
	_lamp(Vector3(0.6, 2.1, -12.05), 7, 1.1)
	_lamp(WAY_OUT + Vector3(-1.6, 2.2, -0.9), 5)
	_feeding_bowl()
	_spillways()
	_maw()
	# What leaks through its teeth, and has its eyes in it.
	puddle(Vector3(0, 0.03, 1.5), Vector2(3.6, 2.7), Vector2(0, -1.5), 0.55)
	_pressure()
	for place: Vector4 in [Vector4(-9.2, 0, 11.8, 1.4), Vector4(-9.4, 0, 6.0, 1.1), Vector4(9.3, 0, 4.4, 1.2),
			Vector4(9.75, 0, 9.9, 0.75), Vector4(-6.4, 0, 12.6, 0.9)]:
		fern(Vector3(place.x, place.y, place.z), place.w)


func _still_water() -> void:
	var still: ShaderMaterial = ShaderMaterial.new()
	still.shader = BLACK_WATER
	still.set_shader_parameter(&"noise",
			(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	still.set_shader_parameter(&"deep", Color("04101c"))
	still.set_shader_parameter(&"glow", Color("0e7f8c"))
	var middle: Vector3 = to_global(Vector3(0, 0, -3)) if is_inside_tree() else Vector3(-7, 0, 110.5)
	still.set_shader_parameter(&"centre", Vector2(middle.x, middle.z))
	still.set_shader_parameter(&"stir", 0.0)
	still.set_shader_parameter(&"crests", 0.6)
	still.set_shader_parameter(&"rough", 0.28)
	still.set_shader_parameter(&"shine", 0.4)
	var top: PlaneMesh = PlaneMesh.new()
	top.size = Vector2(21, 26)
	top.material = still
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = top
	view.position.y = -0.37
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


# Facing whoever comes down, one arm in each wall.
func _anchor_lies() -> Basis:
	var towards: Vector3 = (inside(Vector3(0, 0, -1)) - inside(Vector3.ZERO)).normalized()
	return Basis(Vector3.UP.cross(towards), Vector3.UP, towards) \
			* Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.BACK, 0.3)


# Behind the teeth: two arches, with half the vault between them down on the floor.
func _throat() -> void:
	rib(Vector3(0, 0, -2.75), 2.0, 4.5, Basis.IDENTITY)
	rib(Vector3(0, 0, -5.75), 2.0, 4.7, Basis(Vector3.UP, PI), true)
	for leaf: Array in [[Vector3(1.75, 3.55, -4.25), 0.62], [Vector3(-1.75, 3.55, -4.25), -0.62]]:
		var at: Vector3 = leaf[0]
		var tip: float = leaf[1]
		# The right-hand one hangs lower: it is on its way down as well.
		if tip > 0.0:
			at += Vector3(0.2, -0.22, 0.3)
			tip += 0.16
		fit(MODEL_WALL, at, Vector3(2.6, 1.7, 0.4), Basis(Vector3.UP, -signf(at.x) * PI / 2) * Basis(Vector3.RIGHT, absf(tip)))
	for stone: Vector4 in [Vector4(1.72, 0.2, -4.9, 0.3), Vector4(-1.78, 0.17, -3.7, 0.26), Vector4(1.5, 0.12, -3.9, 0.17)]:
		fallen(Vector3(stone.x, stone.y, stone.z), stone.w, stone.z * 2.3)
	moss(Vector3(-1.5, 4.3, -4.4), 1.5, 2.1, Basis(Vector3.UP, PI / 2))
	moss(Vector3(1.9, 3.7, -5.2), 1.2, 1.5, Basis(Vector3.UP, -PI / 2))


# From the well's floor down to the nest, with something moving at the bottom.
func _stair() -> void:
	var rock: Cave = cave("stair", "wn", true, true, [-7.5, -6.0, -4.5, -3.0, -1.5, 0.0])
	crag(rock, Vector3(9.6, -1.4, 91), Vector3(12.8, -1, 93.5))
	hewn_flight(rock, inside(Vector3(11.2, -1, 93.5)), inside(Vector3(11.2, -9, 103.9)), 3.2)
	# Walls that meet the round wall of the well at its door.
	crag(rock, Vector3(9.1, -9.5, 93.0), Vector3(9.6, 2.2, 102.9))
	crag(rock, Vector3(9.1, -9.5, 102.9), Vector3(9.65, -8.2, 103.4))
	crag(rock, Vector3(9.1, -4.6, 102.9), Vector3(9.6, 2.2, 107.5))
	crag(rock, Vector3(11.2, -9.5, 90.5), Vector3(12.8, 2.2, 91))
	var back: Transform3D = rock.into.affine_inverse()
	rock.square = 3.5
	# Somebody built it once. Arch by arch it goes down, and arch by arch it has given way.
	var level: Basis = basis.inverse()
	for i: int in 3:
		var down: float = (i * 2.75 + 0.5) / 10.4
		var step: Vector3 = Vector3(11.2, -1, 93.5).lerp(Vector3(11.2, -9, 103.9), down)
		rib(inside(step + Vector3.DOWN * 0.3), 1.6, 4.0, level * Basis(Vector3.UP, PI * (i % 2)), i == 1)
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = step + Vector3(side * 1.92, -2.0, 1.35)
			var along: Vector3 = Vector3.BACK * 1.2 * side
			courses(inside(foot - along), inside(foot + along), 4.6 - 0.5 * i, [], 0.0, 1)
	# Cut stone down both sides, sinking with the steps.
	for i: int in 6:
		var share: float = (i + 0.5) / 6.0
		var step: Vector3 = Vector3(11.2, -1, 93.9).lerp(Vector3(11.2, -8.6, 103.4), share)
		for side: float in [-1.0, 1.0]:
			fit(MODEL_WALL, inside(step + Vector3(1.4 if side > 0.0 else -1.6, 0.75, 0)), Vector3(1.72, 3.3, 0.24),
					level * Basis(Vector3.UP, -side * PI / 2) * Basis(Vector3.BACK, PI * ((i + int(side)) % 2)))
	# The two sides of the doorway into the nest, where the rock was cut through.
	for side: float in [-1.0, 1.0]:
		fit(MODEL_WALL, inside(Vector3(9.4, -7.05, 105.42 - side * 2.0)), Vector3(0.95, 4.5, 0.16),
				level * Basis(Vector3.UP, 0.0 if side > 0.0 else PI))
	rock.dim = 0.3
	hew(rock, 0.2, 0.3)
	# What they moored it with before the chain: wedged where it fell, over your head.
	if fit(MODEL_ANCHOR, inside(ANCHOR), Vector3(4.3, 4.6, 1.15), _anchor_lies()):
		lamp(inside(ANCHOR + Vector3(-0.5, -1.0, -2.2)), Color("ffc68a"), 5.0, 0.8)
	# One small flame a long way down, and nothing else to walk to.
	_lamp(inside(Vector3(11.2, -5.9, 106.4)), 8.5, 1.3)
	links(inside(Vector3(11.2, -5.2, 106.4)), inside(Vector3(11.2, -3.6, 106.4)))
	paving(inside(Vector3(9.7, -9, 104.0)), inside(Vector3(12.75, -9, 107.4)))
	_lying = puddle(inside(Vector3(11.1, -8.96, 105.7)), Vector2(1.9, 1.6), Vector2(40, 40), 0.1)
	courses(inside(Vector3(12.7, -9, 107.35)), inside(Vector3(9.7, -9, 107.35)), 3.6)
	lamp(inside(Vector3(11.2, -3.6, 97.2)), Color("d09a74"), 6, 0.7)
	lamp(inside(Vector3(11.2, -6.4, 105.6)), VEIN, 7, 0.28)


# A long back goes by the one flame, out through the door to the nest, and nothing is
# there when you get down. It is only ever a shape: it has no body to meet, and it is gone
# before anybody running down can reach it.
func _go_by() -> void:
	_has_passed = true
	holds_breath = 1.5
	var shape: Node3D = Node3D.new()
	shape.name = "GoneBy"
	add_child(shape)
	var along: Vector3 = (inside(Vector3(0, 0, 0)) - inside(Vector3(1, 0, 0))).normalized()
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = _long_back()
	body.basis = Basis(-along, Vector3.UP, -along.cross(Vector3.UP))
	var hide: ShaderMaterial = ShaderMaterial.new()
	hide.shader = LONG_BACK
	body.material_override = hide
	body.extra_cull_margin = 1.0
	shape.add_child(body)
	shape.position = inside(Vector3(14.4, -8.0, 106.2))
	var voice: AudioStreamPlayer3D = drone(&"deep_tone", Vector3.ZERO, -30.0, 40.0, shape)
	voice.pitch_scale = 0.62
	var swell: Tween = voice.create_tween()
	swell.tween_property(voice, "volume_db", 2.0, 0.5)
	swell.tween_property(voice, "volume_db", -40.0, 1.1)
	# What it weighs, heard over the water: a drag of something heavy, and after it is gone.
	knock(preload("res://assets/audio/briar/fight/rumble_1.ogg"), inside(Vector3(11.2, -7.6, 104.0)), -1.0, 0.45)
	var glide: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	glide.tween_property(shape, "position", inside(Vector3(1.0, -8.3, 106.2)), PASSES_IN)
	glide.tween_callback(shape.queue_free)
	# The water at the foot of the stair goes after it, and doesn't come back.
	var draws: Tween = _lying.create_tween().set_parallel()
	draws.tween_property(_lying, "position", inside(Vector3(7.6, -8.99, 105.9)), 3.2) \
			.set_delay(PASSES_IN * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	draws.tween_property(_lying, "scale", Vector3(0.25, 1, 1.3), 3.2).set_delay(PASSES_IN * 0.6)
	draws.chain().tween_callback(_lying.hide)
	say(&"gullet_drinks_warn", inside(Vector3(9.6, -8.6, 105.9)), -14.0, 0.7)
	if not done("vault"):
		glide.tween_callback(_drop_bars)


## Where the bars stand, in this space's own metres.
func bars_at() -> Vector3:
	return inside(Vector3(9.35, -9, 105.5))


## What held the way out shut has let go of it.
func lift_grille() -> void:
	haul_gate(_grille, GRILLE_UP)


func lift_bars() -> void:
	haul_gate(_bars, BARS_UP)


# Behind it, whatever it was.
func _drop_bars() -> void:
	slide_gate(_bars, 0.0, 0.32)
	say(&"gate_rises", _bars.position, 2.0, 1.5, 0.4)
	get_tree().create_timer(0.32, false, true).timeout.connect(knock.bind(
			preload("res://assets/audio/combat/impactMetal_heavy_003.ogg"), bars_at(), 6.0, 0.5))


# One body from a blunt head, along x, to a tail that comes to nothing.
func _long_back() -> ArrayMesh:
	# How far along, how high its middle is, and how thick.
	var spine: Array[Vector3] = [Vector3(-1.3, 0.75, 0.02), Vector3(-0.7, 0.85, 0.62), Vector3(0.6, 1.0, 0.98),
			Vector3(2.0, 1.02, 1.0), Vector3(3.5, 0.8, 0.74), Vector3(5.0, 0.5, 0.42), Vector3(6.4, 0.3, 0.2),
			Vector3(7.8, 0.2, 0.01)]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = (spine.size() - 1) * 6
	var round_it: int = 18
	for i: int in steps + 1:
		var piece: int = mini(i / 6, spine.size() - 2)
		var here_on: Vector3 = spine[piece].cubic_interpolate(spine[piece + 1], spine[maxi(piece - 1, 0)],
				spine[mini(piece + 2, spine.size() - 1)], i / 6.0 - piece)
		# Low ridges, so that the light breaks along it.
		var thick: float = maxf(here_on.z, 0.01) * (1.0 + 0.035 * sin(here_on.x * 7.0))
		for j: int in round_it + 1:
			var turn: float = TAU * j / round_it
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(here_on.x, here_on.y + cos(turn) * thick, sin(turn) * thick * 0.6))
	var row: int = round_it + 1
	for i: int in steps:
		for j: int in round_it:
			var one: int = i * row + j
			for corner: int in [one, one + row, one + 1, one + 1, one + row, one + row + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()


# Rock bulging down over the Maw's brow, and heaped round the walls.
func _den(rock: Cave) -> void:
	var back: Transform3D = rock.into.affine_inverse()
	for i: int in 9:
		var across: float = (i - 4) * 2.5
		rock.boulder(back * Vector3(across, 10.2 + 0.4 * sin(i * 2.4), 1.0 + 0.9 * sin(i * 1.3)),
				Vector3(1.9, 1.3, 2.2), sin(i * 3.1) * 0.5)
	# The wall that the Maw is the mouth of. Its towers stand in front of it.
	var wall: Cave = Cave.new()
	wall.into = rock.into
	wall.dim = 0.7
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			var x: float = side * (4.7 + i * 2.5)
			var tall: float = 2.9 + 0.9 * sin(i * 2.3 + side * 1.4)
			wall.boulder(back * Vector3(x, tall - 0.6, -3.3), Vector3(1.8 + 0.5 * sin(i * 1.9 + side), tall, 1.0),
					0.25 * sin(i * 3.1), Vector2(0.1 * sin(i * 1.7), 0.08 * side))
			wall.boulder(back * Vector3(x - side * 0.6, 7.2, -3.1), Vector3(1.9, 3.1, 1.1),
					-0.3 * sin(i * 1.9), Vector2(0.15, 0.1 * sin(i * 2.9)))
		# Behind the head, from its jaw to the roof, clear of the way through.
		for i: int in 2:
			wall.boulder(back * Vector3(side * (1.2 + i * 2.2), 7.3, -3.5 + 0.2 * i), Vector3(1.6, 3.1, 1.1),
					0.2 * side, Vector2(0.05, 0.05 * side))
		# Over the backs of the gate's cheeks, right up to the rails of the way through.
		for i: int in 6:
			wall.boulder(back * Vector3(side * (3.35 + 0.1 * sin(i * 2.7)), 0.5 + 1.5 * (i % 3), -3.1 - 1.3 * (i / 3)),
					Vector3(0.8, 1.05, 0.95), 0.2 * sin(i * 3.1 + side),
					Vector2(0.2 * sin(i * 1.7), 0.1 * side))
	hew(wall, 0.3, 0.8)
	# Darker than the walls, or they are the brightest thing in the room.
	var heaps: Cave = Cave.new()
	heaps.into = rock.into
	heaps.dim = 0.6
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			heaps.boulder(back * Vector3(side * 10.2, 0.2, 3.4 + i * 2.6),
					Vector3(0.9, 0.9 + 0.4 * sin(i * 2.6 + side), 1.3), i * 1.4,
					Vector2(0.35 * sin(i * 2.2 + side), 0.3 * side))
	hew(heaps, 0.35, 0.8)


func restore() -> void:
	slide_gate(_grille, GRILLE_UP if done("nest") else 0.0, 0.0)
	if done("teeth"):
		_teeth.position.y = 4.2
		for eye: MeshInstance3D in _eyes:
			eye.hide()
	elif done("sluice0") or done("sluice1"):
		_teeth.position.y = LOOSE
	_ring.set_lit(not done("teeth"))
	if done("teeth"):
		_set_plugs()


func _feeding_bowl() -> void:
	if not fit(MODEL_PILLAR, NET + Vector3.UP * 0.44, Vector3(1.9, 1.13, 1.9)):
		taper(NET + Vector3.UP * 0.49, 0.87, 0.94, 1.04, SLATE)
		hoop(NET + Vector3.UP, 0.89, 0.09, LICHEN)
		moss(NET + Vector3(0.24, 0.41, 0.92), 0.65, 0.38)
	if not fit(MODEL_BASKET, NET + Vector3.UP * 1.15, Vector3(1.4, 0.33, 1.08)):
		for s: float in [-1, 1]:
			for row: int in 4:
				var y: float = 1.05 + row * 0.075
				block(NET + Vector3(0, y, s * 0.48), Vector3(1.32, 0.066, 0.066), OAK)
				block(NET + Vector3(s * 0.63, y, 0), Vector3(0.066, 0.066, 0.96), BOARD)
			for i: int in 9:
				block(NET + Vector3(i * 0.15 - 0.6, 1.16, s * 0.5), Vector3(0.036, 0.31, 0.04), BOARD)
	if not fit(MODEL_BOWL, PAN + Vector3.UP * 0.237, Vector3(2.15, 0.51, 2.15)):
		taper(PAN + Vector3.UP * 0.12, 0.87, 0.74, 0.24, IRON)
		taper(PAN + Vector3.UP * 0.3, 1.02, 0.78, 0.22, PATINA)
		hoop(PAN + Vector3.UP * 0.46, 1.074, 0.14, GOLD)
		drum(PAN + Vector3.UP * 0.413, 0.928, 0.008, END)
	lamp(PAN + Vector3.UP * 2, GLOW, 7, 2.8)
	lamp(NET + Vector3.UP * 2.4, Color("ffd9a0"), 4, 1.6)
	# One brass pipe connects the pressure bowl to the portcullis.
	span(PAN, PAN + Vector3.FORWARD * 3, 0.18, 0.18, OLD_BRASS)
	span(PAN + Vector3.FORWARD * 3, Vector3(-2.1, 0, -0.42), 0.18, 0.18, OLD_BRASS)
	_bait = Node3D.new()
	add_child(_bait)
	# Tipped up towards the way in, so that it reads as fish from there.
	_bait.position = NET + Vector3.UP * 1.4
	_bait.rotation.x = 0.35
	if not fit(MODEL_FISH, Vector3.ZERO, Vector3(1.22, 0.25, 0.89), Basis.IDENTITY, _bait):
		for i: int in 3:
			var fish: Vector3 = Vector3(0, 0, (i - 1) * 0.35)
			var sprat: MeshInstance3D = taper(fish, 0.043, 0.13, 0.63, LICHEN, _bait)
			sprat.rotation.z = PI * 0.5
			var tail: MeshInstance3D = taper(fish + Vector3.LEFT * 0.4, 0.16, 0.03, 0.19, SLATE, _bait)
			tail.rotation.z = PI * 0.5
			drum(fish + Vector3.RIGHT * 0.32, 0.118, 0.16, STONE, Vector3.RIGHT, _bait)
			drum(fish + Vector3(0.32, 0.104, 0), 0.031, 0.045, IRON, Vector3.UP, _bait)
	if done("fed"):
		_bait.position = PAN + Vector3.UP * 0.62
		_bait.rotation = Vector3.ZERO
	elif done("fish"):
		_bait.hide()


func _spillways() -> void:
	_shaft(RING + Vector3(0.95, 0.7, 0), Vector3(1.3, 9.0, 1.5), DARK)
	barrier(RING + Vector3(0.95, 0.7, 0), Vector3(1.3, 9.0, 1.5))
	# Coursed on the side that you hang against.
	for i: int in 3:
		fit(MODEL_WALL, Vector3(RING.x + 0.27, 0.6 + 3.1 * i, RING.z), Vector3(1.5, 3.12, 0.16),
				Basis(Vector3.UP, -PI / 2) * Basis(Vector3.BACK, PI * (i % 2)))
		# And at both ends, where one stone would be drawn out over the whole depth of it.
		for end: float in [0.0, PI]:
			fit(MODEL_WALL, Vector3(RING.x + 0.95, 0.6 + 3.1 * i, RING.z + 0.76 * cos(end)), Vector3(1.46, 3.12, 0.16),
					Basis(Vector3.UP, end) * Basis(Vector3.BACK, PI * ((i + 1) % 2)))
	_ring = GoldRing.make(RING, RING * Vector3(1, 0, 1) + Vector3.LEFT, Vector3.LEFT, 4.0, true)
	_ring.hangs = true
	add_child(_ring)
	for part: Node in _ring.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).visibility_range_begin = 1.3
	for i: int in 2:
		var hook: Vector3 = HOOKS[i]
		_shaft(hook + Vector3(0, 1.4, -1.0), Vector3(1.45, 10, 1.5), DARK)
		# The mouth it stops: an arch over it, with its foot in the water.
		rib(Vector3(hook.x, -0.6, hook.z - 0.35), 0.95, 5.2, Basis.IDENTITY)
		# The hole itself, seen once it is out. No rim to it: a rim would look like a ring to hook.
		for ringed: Array in [[0.76, 0.225, STONE.darkened(0.25)], [0.62, 0.235, DARK.darkened(0.1)],
				[0.54, 0.245, DARK.darkened(0.55)], [0.43, 0.255, Color("070b10")]]:
			var broad: float = ringed[0]
			var out: float = ringed[1]
			var tint: Color = ringed[2]
			drum(hook + Vector3(0, (0.76 - broad) * 0.35, out), broad, 0.04, tint, Vector3.BACK)
		_plug(i)
		var water: Waterfall = Waterfall.new()
		water.position = hook + Vector3(0, 0.3, -0.1)
		add_child(water)
		water.build([Vector2(0, -0.2), Vector2(0, 0.1), Vector2(0, 0.75)], 0.0, 3.5, 0.98, 21 + i)
		# It lands hard: more of what it throws up, and further out.
		for part: Node in water.get_children():
			if "Mist" in part.name:
				var more: Node3D = part.duplicate() as Node3D
				more.scale = Vector3(1.35, 2.1, 2.2)
				water.add_child(more)
				more.position.y += 3.5 * 1.1
				break
		var swirl: Node = _churn(hook)
		swirl.reparent.call_deferred(water)
		water.visible = done("sluice%d" % i)
		_sluices.append(water)
		if water.visible:
			_pour(i)


# White water on the flags where a spillway comes down, running out along the foot of the gate.
func _churn(hook: Vector3) -> Node:
	puddle(Vector3(hook.x - 1.0, 0.035, hook.z + 1.7), Vector2(2.9, 1.9), Vector2(1.0, -1.1), 0.95)
	return get_child(-1)


# Cut stone up to the arch of the way out and round the corner from it, and what is left
# of a higher course over the lantern.
func _way_out_walls() -> void:
	fit(MODEL_WALL, Vector3(5.9, 2.2, -12.7), Vector3(2.4, 4.4, 0.5), Basis.IDENTITY)
	barrier(Vector3(5.9, 2.2, -12.7), Vector3(2.4, 4.4, 0.5))
	courses(Vector3(10.75, -0.8, -12.4), Vector3(10.75, -0.8, -4.2), 5.0, [], 0.0, 1)
	fit(MODEL_WALL, Vector3(8.8, 5.35, -12.35), Vector3(4.2, 2.1, 0.6), Basis.IDENTITY)
	for i: int in 5:
		if i in [0, 3]:
			continue
		var tall: float = 4.1 - 0.5 * (i % 3)
		fit(MODEL_WALL, Vector3(-5.0 + 2.8 * i, 2.4 + tall * 0.5, -12.52), Vector3(2.86, tall, 0.5),
				Basis(Vector3.BACK, PI * (i % 2)))


# A stone bung with a ring in it. Out, it lies on the floor where it fell.
func _plug(i: int) -> void:
	var plug: HeavyBlock = HeavyBlock.new()
	plug.name = "Plug%d" % i
	var seat: Vector3 = HOOKS[i] + Vector3(0, 0, -0.1)
	plug.stops = [seat, seat + Vector3.BACK * COMES_OUT]
	plug.grooves = [Vector2i(0, 1)]
	plug.pace = 3.0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = PLUG
	shape.shape = box
	plug.add_child(shape)
	add_child(plug)
	var view: Node3D = Node3D.new()
	view.name = "View"
	plug.add_child(view)
	if fit(MODEL_PLUG, Vector3.ZERO, PLUG, Basis.IDENTITY, view) == null:
		drum(Vector3.ZERO, 0.62, 1.5, STONE, Vector3.BACK, view)
		hoop(Vector3.BACK * 0.7, 0.68, 0.16, IRON, Vector3.BACK, view)
	hoop(Vector3.BACK * 0.84, 0.46, 0.17, GoldRing.COMES, Vector3.BACK, view)
	plug.rings = [Transform3D(Basis.IDENTITY, Vector3.BACK * 0.84)]
	var shine: OmniLight3D = lamp(HOOKS[i] + Vector3(0, 0.3, 2.0), GoldRing.COMES_GLOW, 2.6, 1.5)
	shine.reparent.call_deferred(plug)
	plug.refused.connect(_shudder.bind(plug, view))
	plug.started.connect(_scrape.bind(plug))
	plugs.append(plug)
	if done("sluice%d" % i):
		_lay(plug)
		plug.position = plug.stops[0]
		plug.rotation = LIES


# From here on it is a stone on the floor, and nobody drags it anywhere.
func _lay(plug: HeavyBlock) -> void:
	plug.grooves.clear()
	plug.stops = [Vector3(plug.stops[-1].x, PLUG.y * 0.5, plug.stops[-1].z + 0.5)]
	plug.at_stop = 0
	plug.set_physics_process(false)


# Nothing more to pull.
func _set_plugs() -> void:
	for plug: HeavyBlock in plugs:
		plug.grooves.clear()


func _shudder(plug: HeavyBlock, view: Node3D) -> void:
	knock(preload("res://assets/audio/combat/impactMetal_heavy_003.ogg"), plug.position, 2.0, 0.55)
	var gives: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for share: float in [0.07, -0.02, 0.0]:
		gives.tween_property(view, "position:z", share, 0.07)


# A spillway that is open is heard, whether it was opened just now or before a save.
func _pour(i: int) -> void:
	_pours.append(drone(&"channel", HOOKS[i], POURS, 26.0, _sluices[i]))


# The water drops back while the Maw fills, and while the teeth come up, or it hides them both.
func _settle_pours(delta: float) -> void:
	_hush = maxf(0.0, _hush - delta)
	var goal: float = POURS - (22.0 if _hush > 0.0 else 10.0 if _warning > 0.0 else 0.0)
	for voice: AudioStreamPlayer3D in _pours:
		voice.volume_db = move_toward(voice.volume_db, goal, (80.0 if goal < voice.volume_db else 14.0) * delta)


# The first time through the door the air goes still, and it breathes out.
func _breathes() -> void:
	_has_breathed = true
	holds_breath = 1.4
	get_tree().create_timer(0.35, false, true).timeout.connect(knock.bind(
			preload("res://assets/audio/grave/breath_out.ogg"), SPOUT, 6.0, 0.6))


func _maw() -> void:
	# Anglerfish-shaped stone pressure housing, pierced by an inspection tunnel.
	_face = Node3D.new()
	_face.position = JAW
	add_child(_face)
	var mask: Node3D = prop(MODEL_MAW, Vector3(0, 5.98, -0.38) - JAW, Vector3(4, 8.7, 10.65),
			-PI / 2, _face)
	var ridge: Color = Color("4b5a69")
	if not mask:
		relief(Vector3(0, 0, -0.66), [Vector2(-3.54, 4.05), Vector2(-3.83, 6.57),
			Vector2(-2.25, 7.35), Vector2(-0.6, 7.0), Vector2(2.33, 7.52),
			Vector2(4.28, 8.47), Vector2(3.39, 5.24), Vector2(3.08, 4.02),
			Vector2(0.4, 3.97)], 3.9, SLATE)
	relief(Vector3(0, 0, -0.43), [Vector2(-2.65, 3.78), Vector2(-2.31, 4.19),
		Vector2(0, 4.27), Vector2(2.25, 4.19), Vector2(2.54, 3.75), Vector2(0, 3.89)], 2, DARK)
	drum(SPOUT - JAW, 0.48, 1.4, IRON, Vector3.BACK, _face)
	# Broken teeth round it, and no ring: a ring here would look like one to hook.
	for i: int in 9:
		var round_it: Vector3 = Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 9)
		var tooth: MeshInstance3D = chunk(_face, SPOUT - JAW + Vector3.BACK * 0.74 + round_it * 0.44,
				Vector3(0.17, 0.2 + 0.05 * sin(i * 2.3), 0.24), IRON)
		tooth.basis = Basis(Vector3.BACK, i * TAU / 9 - PI / 2)
	drum(SPOUT - JAW + Vector3.BACK * 0.72, 0.35, 0.04, Color("11161c"), Vector3.BACK, _face)
	for s: float in [-1, 1]:
		var cheek: MeshInstance3D = relief(Vector3(0, 0, -0.55), [Vector2(s * 2.13, -1), Vector2(s * 2.1, 3.48),
			Vector2(s * 2.36, 4.16), Vector2(s * 3.51, 5.52), Vector2(s * 3.15, 2.6),
			Vector2(s * 3.66, 1.32), Vector2(s * 3.9, -1)], 3.9, Color("343c47"))
		cheek.material_override = Cave.material()
		cheek.set_instance_shader_parameter(&"dim", 0.6)
		cheek.set_instance_shader_parameter(&"growth", 0.2)
		cheek.set_instance_shader_parameter(&"damp", 0.8)
		# Faced with the same cut stone as the walls, on the side you walk past and in front.
		fit(MODEL_WALL, Vector3(s * 2.12, 1.45, -1.7), Vector3(2.4, 4.0, 0.24), Basis(Vector3.UP, -s * PI / 2))
		fit(MODEL_WALL, Vector3(s * 2.1, 1.45, -3.7), Vector3(2.1, 4.1, 0.3),
				Basis(Vector3.UP, -s * PI / 2) * Basis(Vector3.BACK, PI))
		for i: int in 5:
			fit(MODEL_SLAB, Vector3(s * 2.3, -0.1 + 0.8 * i, -0.5), Vector3(0.54, 0.16, 0.78),
					Basis(Vector3.UP, 0.04 * sin(i * 2.3)) * Basis(Vector3.RIGHT, PI / 2))
		var eye: Vector3 = Vector3(1.87 * s, 5.54, -0.47)
		if mask:
			eye = Vector3(1.8 * s, 5.53, -0.25)
		else:
			drum(eye, 0.93, 0.52, Color("121d24"), Vector3.BACK)
			hoop(eye + Vector3.BACK * 0.18, 1.12, 0.28, DARK, Vector3.BACK)
			hoop(eye + Vector3.BACK * 0.27, 0.95, 0.16, PATINA, Vector3.BACK)
			for i: int in 8:
				var angle: float = i * PI * 0.25
				var stud: Vector3 = Vector3(cos(angle), sin(angle), 0) * 0.87
				block(eye + stud + Vector3.BACK * 0.35, Vector3.ONE * 0.07, GOLD)
		# An eye and not an iron hoop: dark glass fills it, right to the lid.
		drum(eye - JAW + Vector3.BACK * 0.22, 0.86, 0.06, Color("1a4a52"), Vector3.BACK, _face)
		var pupil: MeshInstance3D = relief(eye + Vector3.BACK * 0.31, [Vector2(0, 0.67),
			Vector2(0.13, 0.31), Vector2(0.14, -0.21), Vector2(0, -0.67),
			Vector2(-0.14, -0.21), Vector2(-0.13, 0.31)], 0.14, GLOW)
		_eyes.append(pupil)
		remove_child(pupil)
		_face.add_child(pupil)
		pupil.position -= JAW
	if not mask:
		# Overlapping fins rise from the left cheek and continue across the brow.
		for i: int in 5:
			var blade: MeshInstance3D = relief(Vector3(-2.98, 2.28 + 0.74 * i, -0.89),
					[Vector2(0, -0.65), Vector2(-0.79, 0.31), Vector2(-1.64, 0.78),
					Vector2(-2.56, 1.01), Vector2(-1.64, 1.32), Vector2(-0.71, 1.07),
					Vector2(0.4, 0.31)], 2.75, ridge if i % 2 == 0 else SLATE)
			blade.scale = Vector3.ONE * (0.64 + 0.14 * i)
		for i: int in 4:
			relief(Vector3(-1.83 + 1.37 * i, 6.85, -1.47),
					[Vector2(-0.46, -0.53), Vector2(-0.84, 0.73), Vector2(-1.73, 1.63),
					Vector2(-0.74, 1.44), Vector2(0.94, 0.04), Vector2(0.83, -0.48)], 2.54, DARK)
		moss(Vector3(-0.64, 7.1, -0.58), 1.8, 0.48)
	# Cold, and from the water below it, so that the eyes are the one warm thing in the face.
	lamp(Vector3(0, 6.3, 2.6), Color("7ba6d8"), 9, 1.3)
	lamp(Vector3(0, 0.9, 2.4), Color("39b7c4"), 8, 3.0)
	(get_child(-1) as OmniLight3D).light_specular = 0.15
	_teeth = StaticBody3D.new()
	add_child(_teeth)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.4, 4.3, 1.2)
	var shell: CollisionShape3D = CollisionShape3D.new()
	shell.shape = box
	shell.position = Vector3(0, 2, -1.45)
	_teeth.add_child(shell)
	var mouth: Vector3 = Vector3(0, 2, -1.45)
	if not fit(MODEL_GRILLE, mouth, Vector3(4.34, 4, 0.62), Basis.IDENTITY, _teeth):
		for i: int in range(-3, 4):
			var x: float = i * 0.62
			var tooth: Vector3 = Vector3(x, 2.02 + 0.05 * sin(i * 4.5), -1.45)
			taper(tooth, 0.29, 0.055, 3.98, Color("645b51"), _teeth)
			taper(tooth + Vector3.UP * 1.63, 0.31, 0.265, 0.68, SLATE, _teeth)
	_flanks()


func _flanks() -> void:
	# Shattered stone slopes curl behind the sockets. Leave both spillways clear.
	for s: float in [-1, 1]:
		# The way on to the roots goes round behind the right-hand rocks.
		for j: int in (5 if s < 0 else 3):
			var centre: Vector3 = Vector3((4.4 + j * 1.18) * s, 0, -2.75 - j * 0.52)
			var height: float = (3.84 - j * 0.41) if s < 0 else 2.17 + 0.38 * sin(j * 4.13)
			var rock: Vector3 = centre + Vector3(0, (height - 1) * 0.5, -2)
			var turn: Basis = Basis(Vector3.UP, PI * (j % 2))
			if not fit(MODEL_BASALT, rock, Vector3(3.2, height + 1, 4.3), turn):
				relief(centre, [Vector2(-1.1, -1), Vector2(-0.9, height * 0.81),
						Vector2(0.17, height), Vector2(0.79, height * 0.91),
						Vector2(1.1, 0.35), Vector2(1.17, -1)], 4.7, SLATE if j % 2 != 0 else DARK)
				if j % 2 == 0:
					moss(centre + Vector3(0.2, height - 0.1, 0.04), 1, 0.67)
		var cheek: Vector3 = Vector3(s * 2.96, 1.42, -1.14)
		if not fit(MODEL_PILLAR, cheek, Vector3(1.72, 4.25, 1.8)):
			for j: int in 5:
				var x: float = (2.36 + j * 0.09) * s
				var h: float = 0.4 + absf(sin(j * 4.13 + s)) * 1.23
				block(Vector3(x + 0.025 * s, h * 0.5, -0.528), Vector3(0.085, h, 0.041), LICHEN,
						Basis(Vector3.BACK, s * 0.12))
			moss(Vector3(s * 2.77, 1.98, -0.5), 0.55, 0.33)
		for j: int in 4:
			var anchor: Vector3 = Vector3(11.5 * s, 0, 8.2 - j * 5.85)
			var turn: Basis = Basis(Vector3.BACK, -0.055 * s)
			_shaft(anchor, Vector3(1.46, 29, 2.15), SLATE, turn)
			block(anchor + Vector3.UP * 3.91, Vector3(1.95, 0.37, 2.5), DARK, turn)
			lamp(anchor + Vector3(-s * 1.5, 2.8, 0), VEIN, 6.1, 0.55)


func _shaft(at: Vector3, size: Vector3, tint: Color, turn: Basis = Basis.IDENTITY) -> void:
	if not ResourceLoader.exists(MODEL_WALL):
		block(at, size, tint, turn)
		return
	# The towers are mostly drowned. Start the first course just below the water.
	var start: float = maxf(at.y - size.y * 0.5, -1)
	pillar(at + turn.y * (start - at.y), at.y + size.y * 0.5 - start, size.x, turn, size.z)


func _pressure() -> void:
	_filling = AudioStreamPlayer3D.new()
	_filling.position = SPOUT
	_filling.unit_size = 12.0
	_filling.bus = &"MooringCavern"
	_filling.volume_db = 5.0
	_filling.max_db = 6.0
	add_child(_filling)
	_tell = Node3D.new()
	add_child(_tell)
	# It fills from the middle, and when it is full the water comes.
	_danger = ShaderMaterial.new()
	_danger.shader = MAW_TELL
	_danger.set_shader_parameter(&"noise",
			(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2.ONE * RADIUS * 2.3
	_shape(_tell, sheet, _danger)
	var thread: CylinderMesh = CylinderMesh.new()
	thread.top_radius = 0.34
	thread.bottom_radius = 0.16
	thread.cap_top = false
	thread.cap_bottom = false
	thread.height = 1.0
	var faint: ShaderMaterial = ShaderMaterial.new()
	faint.shader = MAW_DRIBBLE
	faint.set_shader_parameter(&"noise",
			(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	_beam = _shape(self, thread, faint)
	var rope: CylinderMesh = CylinderMesh.new()
	rope.bottom_radius = 0.18
	rope.top_radius = 0.42
	rope.height = 1.0
	rope.cap_top = false
	rope.cap_bottom = false
	_jet = _shape(self, rope, _water(false))
	var flat: PlaneMesh = PlaneMesh.new()
	flat.size = Vector2(RADIUS * 2.2, RADIUS * 2.2)
	_pool = _shape(self, flat, _water(true))
	_spray = _droplets()
	add_child(_spray)
	_tell.hide()
	_beam.hide()
	_jet.hide()
	_pool.hide()


func _shape(holder: Node3D, mesh: Mesh, look: Material) -> MeshInstance3D:
	var one: MeshInstance3D = MeshInstance3D.new()
	one.mesh = mesh
	one.material_override = look
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(one)
	return one


func _glass(alpha: float) -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(WARNING, alpha)
	return look


func _water(foam: bool) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = MAW_JET
	look.set_shader_parameter(&"noise",
			(Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	look.set_shader_parameter(&"foam", foam)
	return look


# One burst of soft drops where the water lands.
func _droplets() -> GPUParticles3D:
	var burst: GPUParticles3D = GPUParticles3D.new()
	burst.amount = 90
	burst.lifetime = 0.55
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.emitting = false
	burst.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	var way: ParticleProcessMaterial = ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.5
	way.direction = Vector3.UP
	way.spread = 62.0
	way.initial_velocity_min = 2.5
	way.initial_velocity_max = 6.0
	way.gravity = Vector3(0, -12, 0)
	way.scale_min = 0.4
	way.scale_max = 1.1
	var dying: GradientTexture1D = GradientTexture1D.new()
	dying.gradient = Gradient.new()
	dying.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	way.color_ramp = dying
	burst.process_material = way
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var soft: GradientTexture2D = GradientTexture2D.new()
	soft.gradient = fade
	soft.width = 32
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var look: StandardMaterial3D = _glass(0.8)
	look.albedo_color = Color(0.85, 0.95, 1.0, 0.8)
	look.albedo_texture = soft
	look.vertex_color_use_as_albedo = true
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.2
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var drop: QuadMesh = QuadMesh.new()
	drop.size = Vector2(0.12, 0.12)
	drop.material = look
	burst.draw_pass_1 = drop
	return burst


func arrived() -> void:
	if done("fed") and not done("teeth"):
		_aim(PAN)


# Down here without having seen it go by: they are down already.
func run(_delta: float) -> void:
	if not _has_passed and not done("vault") and player.global_position.y < -7.0 \
			and _bars.position.y > bars_at().y + 1.0:
		slide_gate(_bars, 0.0, 0.0)


func tick(delta: float) -> void:
	if done("loft") and here().y < 5.5:
		mark("stair")
	follow = done("clem_back")
	var at: Vector3 = player.global_position
	_look_down(at, delta)
	_settle_pours(delta)
	if not done("teeth"):
		_watch_plugs()
		face_work(to_global(_next_plug()), delta, 0.06)
	if not _has_passed and not done("teeth") and at.y < -1.5 and at.z > 91.9 and at.z < 95.5:
		_go_by()
	var in_nest: bool = here().y < 4.0 and here().z < 12.9
	if not _has_breathed and not done("teeth") and in_nest and at.x < 9.4:
		_breathes()
	if (done("teeth") or not in_nest and _warning <= 0.0) and _splash <= 0.0:
		return
	# The last of the water still has to fall once the teeth are up.
	_pulse(delta)
	if done("teeth"):
		return
	if done("fed") or player.is_stumbling():
		return
	if not done("fish") and use(NET, "Take"):
		mark("fish")
		_bait.hide()
	if done("fish") and use(PAN, "Put down"):
		_bait.position = PAN + Vector3.UP * 0.62
		_bait.rotation = Vector3.ZERO
		_bait.show()
		mark("fed")
		_aim(PAN)


# The nearest one still in, or the Maw itself.
func _next_plug() -> Vector3:
	for i: int in 2:
		if not done("sluice%d" % i):
			return HOOKS[i]
	return SPOUT


# So steep a stair hides its own steps from a level camera. Going down it, the view tips over
# to show them and the lamp at the bottom, and it comes up again through the door.
func _look_down(at: Vector3, delta: float) -> void:
	var rig: CameraRig = player.camera_rig
	var on_stair: bool = at.x > 9.6 and at.z > 92.6 and at.y > -8.7
	if on_stair and player.velocity.z > 0.5 and not rig.is_steered():
		_leans = true
	if rig.is_steered() or rig.held_shot() != null or at.y > -0.9 and not on_stair:
		_leans = false
	if not _leans:
		return
	if on_stair:
		rig.pitch = lerpf(rig.pitch, LEAN, 1.0 - exp(-3.5 * delta))
		return
	# Up to meet the Maw's eyes as they come through the door.
	var inside_door: bool = at.x < 9.6
	rig.pitch = lerpf(rig.pitch, LEVEL if inside_door else -0.35, 1.0 - exp(-7.0 * delta))
	_leans = not inside_door or rig.pitch < LEVEL - 0.01


## The hook has bitten. From the floor a plug only shudders, and it's you that goes.
func hooked(caught: HookCatch) -> void:
	if caught.kind != HookCatch.Kind.HEAVE and caught.heavy in plugs and not caught.heavy.grooves.is_empty():
		_shudder(caught.heavy, caught.heavy.get_node(^"View") as Node3D)


# Stone on stone, until it falls free.
func _scrape(plug: HeavyBlock) -> void:
	var voice: AudioStreamPlayer3D = say(&"stone_drags", plug.position, 2.0, 1.1)
	var hush: Tween = voice.create_tween()
	hush.tween_interval(0.7)
	hush.tween_property(voice, "volume_db", -50.0, 0.2)
	hush.tween_callback(voice.queue_free)


# Out comes a plug, with the water behind it.
func _watch_plugs() -> void:
	for i: int in 2:
		if done("sluice%d" % i) or _sluices[i].visible:
			continue
		if plugs[i].position.z > HOOKS[i].z + COMES_OUT * 0.6:
			_drop(plugs[i])
			_sluices[i].show()
			_sluices[i].scale.y = 0.02
			create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN) \
					.tween_property(_sluices[i], "scale:y", 1.0, 0.45)
			say(&"lever", HOOKS[i], -6.0, 0.8)
			_pour(i)
			mark("sluice%d" % i)
			_boil_late(_sluices[i])
			# Time for the other one, for somebody quick.
			_cool = maxf(_cool, 1.8)
			if _sluices[1 - i].visible:
				_clear()
			else:
				# Half the weight is off: the teeth jump, and stick.
				create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
						.tween_property(_teeth, "position:y", LOOSE, 0.45).set_delay(0.9)
				get_tree().create_timer(0.9, false, true).timeout.connect(_jump)


func _drop(plug: HeavyBlock) -> void:
	_lay(plug)
	var fall: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	fall.tween_property(plug, "position", plug.stops[0], 0.5).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_IN)
	fall.tween_property(plug, "rotation", LIES, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.chain().tween_callback(func() -> void:
		knock(preload("res://assets/audio/combat/impactMetal_heavy_001.ogg"), plug.position, 7.0, 0.5)
		say(&"stone_plate", plug.position, 4.0, 0.7)
		player.camera_rig.shake(0.1, Vector3.DOWN))


# A lurch, and it jams: the same iron as when they rise, cut off short.
func _jump() -> void:
	var lurch: AudioStreamPlayer3D = say(&"teeth_rise", SPOUT, 0.0, 1.5)
	var cut: Tween = lurch.create_tween()
	cut.tween_interval(0.42)
	cut.tween_callback(knock.bind(
			preload("res://assets/audio/combat/impactMetal_heavy_003.ogg"), SPOUT, 6.0, 0.6))
	cut.tween_property(lurch, "volume_db", -50.0, 0.15)
	cut.tween_callback(lurch.queue_free)


# The water boils where it lands, so not before it has landed.
func _boil_late(fall: Node3D) -> void:
	for title: String in ["Mist", "Drops"]:
		var foam: Node3D = fall.find_child(title, true, false) as Node3D
		if foam:
			foam.hide()
			create_tween().tween_callback(foam.show).set_delay(0.42)


func _aim(at: Vector3) -> void:
	_impact = Vector3(at.x, 0.12, at.z)
	var flat: Basis = Basis.IDENTITY
	if at.y > 0.8:
		# Somebody hanging: the mark is on the wall behind them.
		_impact = at + Vector3.UP * 0.9
		flat = Basis(Quaternion(Vector3.UP, (SPOUT - _impact).normalized()))
	_tell.transform = Transform3D(flat, _impact)
	_pool.basis = flat
	_tell.show()
	_warning = TELL
	_splash = 0
	_pool.hide()
	_jet.hide()
	for line: MeshInstance3D in [_beam, _jet]:
		line.position = SPOUT.lerp(_impact, 0.5)
		# A cylinder stands along Y: turn that to point from the spout to the floor.
		line.basis = Basis.looking_at(_impact - SPOUT, Vector3.UP) * Basis(Vector3.RIGHT, -PI / 2)
		line.scale.y = SPOUT.distance_to(_impact)
	_beam.show()
	_fill(0.0)
	_filling.stream = Sounds.clip(&"maw_fills")
	# Not from the very start, which is too faint to hear over the water.
	_filling.pitch_scale = (_filling.stream.get_length() - 0.5) / TELL
	_filling.play(0.5)


func _pulse(delta: float) -> void:
	if _splash > 0:
		_splash = maxf(0, _splash - delta)
		var gone: float = 1.0 - _splash / BURST
		_pool.basis = _pool.basis.orthonormalized().scaled(Vector3.ONE * lerpf(0.55, 1.0, sqrt(gone)))
		_fade(_pool, 1.0 - gone * gone)
		_fade(_jet, 1.0 - gone * gone * gone)
		if _splash == 0:
			_pool.hide()
			_jet.hide()
		return
	if done("teeth"):
		return
	if _warning > 0:
		_warning = maxf(0, _warning - delta)
		_fill(1.0 - _warning / TELL)
		if _warning == 0:
			_blast()
		return
	_cool = maxf(0, _cool - delta)
	var heard: bool = done("fish") or done("sluice1") or done("sluice0")
	# It waits for a hook to finish: nobody can dodge on the end of a chain. Hanging is
	# another matter, and long enough to do something with it.
	var hangs: bool = launcher.state == Grapple.State.HANGING
	if hangs and not _hangs:
		_cool = maxf(_cool, LETS_BE)
	_hangs = hangs or launcher.state in [Grapple.State.OUT, Grapple.State.HEAVING, Grapple.State.BACK] \
			and _hangs
	if _cool == 0 and (player.controls_enabled or hangs) and (here().z < 6.5 or heard or hangs):
		_aim(here())


func _fill(share: float) -> void:
	_danger.set_shader_parameter(&"share", share)
	# Slowly at first, and held for the last of it.
	_draw_back(smoothstep(0.0, 0.88, share))


# How far back the face has drawn: 1 is about to spit, and below 0 is flung forward.
func _draw_back(much: float) -> void:
	_face.position = JAW + DRAWN * much
	_face.rotation.x = TILT * much
	for eye: MeshInstance3D in _eyes:
		eye.scale.y = lerpf(1.0, 0.45, clampf(much, 0.0, 1.0))
	_glare.light_energy = GLARE * lerpf(1.0, 1.9, clampf(much, 0.0, 1.0))


func _fade(water: MeshInstance3D, strength: float) -> void:
	(water.material_override as ShaderMaterial).set_shader_parameter(&"strength", strength)


func _blast() -> void:
	_filling.stop()
	var spits: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	spits.tween_method(_draw_back, 1.0, -0.7, 0.05)
	spits.tween_method(_draw_back, -0.7, 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	say(&"maw_bursts", _impact, 6.0, randf_range(0.92, 1.06))
	_tell.hide()
	_beam.hide()
	_jet.show()
	_pool.position = _impact + Vector3.UP * 0.03
	_pool.show()
	_fade(_pool, 1.0)
	_fade(_jet, 1.0)
	_spray.position = _impact
	_spray.restart()
	_splash = BURST
	_cool = 1.05 if done("sluice0") or done("sluice1") else 1.85
	var hanging: bool = launcher.state == Grapple.State.HANGING
	if here().distance_to(_impact) <= RADIUS and (player.controls_enabled or hanging):
		if hanging:
			launcher.release(0.0)
		player.camera_rig.shake(0.09, Vector3.UP)
		HookLauncher.rumble(0.7, 0.8, 0.2)
		player.knock_back(global_basis * Vector3.BACK * 10.0, 0.24)
		knock(preload("res://assets/audio/combat/impactPunch_medium_001.ogg"), here() + Vector3.UP, 2.0, 0.85)
		knock(preload("res://assets/audio/combat/clothBelt2.ogg"), here() + Vector3.UP, 0.0, 0.9)
	if done("fed"):
		_clear()


func _clear() -> void:
	_filling.stop()
	if _warning > 0.0:
		create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
				.tween_method(_draw_back, smoothstep(0.0, 0.88, 1.0 - _warning / TELL), 0.0, 0.5)
		# Or the spillways would stay hushed for it.
		_warning = 0.0
	mark("teeth")
	_tell.hide()
	_beam.hide()
	for eye: MeshInstance3D in _eyes:
		var shuts: Tween = create_tween()
		shuts.tween_property(eye, "scale:x", 0.02, 0.45).set_trans(Tween.TRANS_QUAD)
		shuts.tween_callback(eye.hide)
	_ring.set_lit(false)
	_set_plugs()
	var opening: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
			.set_trans(Tween.TRANS_SINE)
	# They give, stick, and then come: and drop back a little on to the pawl.
	var rests: float = _teeth.position.y
	opening.tween_property(_teeth, "position:y", rests + 0.12, 0.12)
	opening.tween_interval(0.2)
	opening.tween_property(_teeth, "position:y", 4.3, LIFT_TIME - 0.5)
	opening.tween_property(_teeth, "position:y", 4.2, 0.18)
	_hush = LIFT_TIME + 0.7
	holds_breath = LIFT_TIME + 0.5
	var grinds: AudioStreamPlayer3D = say(&"teeth_rise", SPOUT, 8.0)
	# It lets up as they top out, so that the pawl has a gap to drop into.
	var eases: Tween = grinds.create_tween()
	eases.tween_interval(LIFT_TIME - 0.8)
	eases.tween_property(grinds, "volume_db", -22.0, 0.3)
	# Home on the pawl, and the rock takes the weight.
	get_tree().create_timer(LIFT_TIME, false, true).timeout.connect(
			say.bind(&"stone_plate", SPOUT, 5.0, 0.7))
	get_tree().create_timer(LIFT_TIME, false, true).timeout.connect(knock.bind(
			preload("res://assets/audio/combat/impactMetal_heavy_001.ogg"), SPOUT, 9.0, 0.5))
