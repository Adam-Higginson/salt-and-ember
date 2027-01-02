extends "res://scripts/great_mooring/spaces/space.gd"
## Two spillways and two locked wheels. Standing on the brass plate frees them, so
## one twin stands while the other turns. The right wheel moves both spillways.

const PLATE: Vector3 = Vector3(0, 6, 1.2)
const WHEELS: Array[Vector3] = [Vector3(-3, 6, -3.6), Vector3(3, 6, -3.6)]
## A shut gate, and how loud an open one pours.
const QUIET: float = -60.0
const POUR: float = 2.0
const SPILL: Array[Vector3] = [Vector3(-5.4, 6, -6.6), Vector3(5.4, 6, -6.6)]
const TRAVEL: float = 1.7
## How far over the floor a shut gate hangs, and the lip the water comes over behind it.
const GATE: float = 4.4
const LIP: float = 4.0
## The water in a channel, over the floor.
const STREAM: float = 0.06
## Where the channel begins and ends, from its gate.
const CHANNEL: Vector2 = Vector2(-1.1, 13.9)
## Where a pawl rests on its wheel's rim, over the wheel's foot, and how far up it lifts.
const PAWL: float = 1.42
const LIFTS: float = 0.65
const GRIND: AudioStream = preload("res://assets/audio/ship/hull_creak_3.ogg")
const THUD: AudioStream = preload("res://assets/audio/ship/door_knock_2.ogg")
const LATCH: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_001.ogg")
const GURGLE: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
const FLAGS: Color = Color("3a4250")
const PLANK: Color = Color("4a3a2e")

## Whether each spillway pours. The left starts shut.
var pouring: Array[bool] = [false, true]
var _leaves: Array[Node3D] = []
var _falls: Array[Waterfall] = []
var _rush: Array[AudioStreamPlayer3D] = []
var _hands: Array[Node3D] = []
var _rests: Array[float] = [0.0, 0.0]
var _pawls: Array[Node3D] = []
## Lit while the wheels are free: the strips in the floor, and a light over each wheel.
var _strip: StandardMaterial3D
var _signs: Array[OmniLight3D] = []
## The light in the spray at each fall's foot, and what still seeps by a shut gate.
var _sprays: Array[OmniLight3D] = []
var _weeps: Array[Node3D] = []
var _streams: Array[MeshInstance3D] = []
var _lips: Array[float] = []
var _sunk: MeshInstance3D
var _clem_on: bool = false
var _free: bool = false
var _turning: float = 0.0
## The wheel pressed again while one was still going round, or none.
var _queued: int = -1


func build() -> void:
	chill = 0.55
	var rock: Cave = cave("sluices")
	var back: Transform3D = rock.into.affine_inverse()
	for side: float in [-1.0, 1.0]:
		# The channels' banks, worn round by the water.
		for i: int in 11:
			rock.boulder(back * Vector3(side * 6.7, 6.0, -5.6 + i * 1.25),
					Vector3(0.42, 0.3 + 0.12 * sin(i * 2.9), 0.7), sin(i * 1.7) * 0.4)
		# Shoulders of it leaning over the stone that lines the water.
		for i: int in 5:
			rock.boulder(back * Vector3(side * 8.5, 10.9 + 0.5 * sin(i * 2.3), -4.6 + i * 2.6),
					Vector3(1.3, 1.9, 1.7), side * 0.15 * sin(i * 1.3), Vector2(0.15 * sin(i * 4.0), side * 0.25))
	rock.dim = 0.7
	rock.square = 4.0
	hew(rock, 0.4, 0.85)
	courses(Vector3(7.7, 6, -5.6), Vector3(7.7, 6, 7.2), 3.9)
	courses(Vector3(-7.7, 6, 7.2), Vector3(-7.7, 6, -5.6), 3.9)
	courses(Vector3(7.7, 6, 7.2), Vector3(-7.7, 6, 7.2), 3.9, [Vector3(0, 6, 7.2)], 3.1)
	_house()
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			fern(Vector3(side * (7.2 + 0.2 * sin(i * 2.0)), 6.0, -5.2 + i * 3.3 + side),
					1.3 + 0.5 * sin(i * 2.7))
	_sunk = plate(PLATE)
	lamp(Vector3(0, 11, -1), Color("5f70a0"), 17, 0.9)
	# The one light with shadows, so that whoever stands on the plate stands on the floor.
	var over: SpotLight3D = SpotLight3D.new()
	add_child(over)
	over.position = PLATE + Vector3(0, 6, 1.5)
	over.basis = Basis.looking_at(PLATE - over.position)
	over.light_color = GLOW
	over.light_energy = 3.0
	over.spot_range = 10.0
	over.spot_angle = 30.0
	over.shadow_enabled = true
	_strip = StandardMaterial3D.new()
	# Trodden dull: only the plate is bright.
	_strip.albedo_color = Color("4a3d2b")
	_strip.metallic = 0.6
	_strip.roughness = 0.6
	_strip.emission_enabled = true
	_strip.emission = GLOW
	_strip.emission_energy_multiplier = 0.0
	# The head tank stands over the back wall.
	block(Vector3(0, 13.2, -6.2), Vector3(15, 1.4, 2.6), END)
	for i: int in 2:
		var at: Vector3 = SPILL[i]
		# A wet stone bed, and the water that is only in it while the gate is up.
		block(at + Vector3(0, -0.02, 6.4), Vector3(1.9, 0.02, 15), DARK)
		_streams.append(chunk(self, at + Vector3(0, STREAM, (CHANNEL.x + CHANNEL.y) * 0.5),
				Vector3(1.9, 0.08, CHANNEL.y - CHANNEL.x), Color("0d394c")))
		for side: float in [-1.0, 1.0]:
			for j: int in 10:
				block(at + Vector3(side * 1.08, 0.04 + 0.03 * sin(j * 2.7 + i), 0.2 + j * 1.45),
						Vector3(0.36, 0.28, 1.38), FLAGS, Basis(Vector3.UP, 0.03 * sin(j * 3.3)))
		# It hangs from its lip, and [method _fall_to] lets it down when the gate shuts.
		var fall: Waterfall = Waterfall.new()
		fall.position = at + Vector3.UP * LIP
		add_child(fall)
		fall.build([Vector2(0, -0.5), Vector2(0, 0.1), Vector2(0, 0.9)], 0.0, LIP - 0.1, 1.05, 11 + i)
		_falls.append(fall)
		_lips.append(fall.position.y)
		_rush.append(drone(&"channel", at + Vector3.UP, QUIET, 34.0))
		_rush[i].pitch_scale = [0.95, 1.07][i]
		var leaf: Node3D = Node3D.new()
		leaf.position = at + Vector3(0, GATE, 0.35)
		add_child(leaf)
		if not fit(MODEL_SLUICE_LEAF, Vector3.ZERO, Vector3(2.7, 2.0, 0.4), Basis.IDENTITY, leaf):
			chunk(leaf, Vector3.ZERO, Vector3(2.7, 2.0, 0.4), OAK)
		# Strapped with iron, and hung by its two eyes.
		for up: float in [-0.62, 0.62]:
			chunk(leaf, Vector3(0, up, 0.22), Vector3(2.62, 0.16, 0.06), IRON)
			for rivet: float in [-1.1, -0.4, 0.4, 1.1]:
				drum(Vector3(rivet, up, 0.26), 0.05, 0.05, OLD_BRASS, Vector3.BACK, leaf)
		for side: float in [-0.9, 0.9]:
			chunk(leaf, Vector3(side, 1.05, 0.1), Vector3(0.16, 0.24, 0.16), IRON)
		_leaves.append(leaf)
		for side: float in [-1.0, 1.0]:
			block(at + Vector3(side * 1.5, 4.2, 0.1), Vector3(0.3, 8.4, 0.5), END)
			for up: float in [0.5, 2.6, 5.2]:
				block(at + Vector3(side * 1.5, up, 0.1), Vector3(0.36, 0.2, 0.56), IRON)
				for rivet: float in [-0.09, 0.09]:
					drum(at + Vector3(side * 1.5 + rivet, up, 0.385), 0.035, 0.04, OLD_BRASS, Vector3.BACK)
		# The mouth behind the gate, boarded up above it.
		block(at + Vector3(0, 4.6, -0.6), Vector3(2.7, 1.4, 0.9), DARK)
		block(at + Vector3(0, 1.9, -0.5), Vector3(2.8, 3.8, 0.5), DARK)
		for j: int in 3:
			var runs: float = [1.9, 0.9, 1.4][j]
			block(at + Vector3(-0.8 + j * 0.75, LIP - 0.4 - runs * 0.5, -0.24), Vector3(0.12 + j * 0.06, runs, 0.02), SLATE)
		block(at + Vector3(0, LIP - 0.2, -0.05), Vector3(2.8, 0.36, 0.7), END)
		block(at + Vector3(0, 5.9, -0.1), Vector3(2.7, 1.2, 0.2), PLANK)
		var spray: OmniLight3D = lamp(at + Vector3(0, 1.6, 1.4), Color("62cfe0"), 8.0, 4.2)
		# It is the spray that glows, not a lamp to be seen in the wet floor.
		spray.light_specular = 0.0
		_sprays.append(spray)
		# A thread that finds its way past it even when it is shut.
		var weep: Node3D = Node3D.new()
		weep.position = at + Vector3(0, GATE - 0.95, 0.5)
		add_child(weep)
		var x: float = 0.7 if i == 0 else -0.6
		weep.add_child(_drips(Vector3(x, 0, 0)))
		weep.add_child(_drips(Vector3(-x * 0.55, 0, 0.02)))
		_weeps.append(weep)
		_wheel(WHEELS[i])
		# A chain from each wheel to the gate it moves. The right one has two.
		var from: Vector3 = WHEELS[i] + Vector3(0, HandsOn.HUB, -0.3)
		var high: Vector3 = Vector3(from.x, 11.7, -5.2)
		_haul(from, high, at, leaf)
		if i == 1:
			_haul(from + Vector3.LEFT * 0.12, high + Vector3(-0.12, 0.25, 0), SPILL[0], _leaves[0])
	_lamp(Vector3(-1.9, 9.0, 7.1), 8)
	_lamp(Vector3(1.9, 9.0, 7.1), 8)
	_show(0.0)


# What gets past a shut gate: a drop at a time.
func _drips(at: Vector3) -> GPUParticles3D:
	var drips: GPUParticles3D = GPUParticles3D.new()
	drips.position = at
	drips.amount = 4
	drips.lifetime = sqrt(2.0 * (GATE - 1.05) / 9.8)
	drips.randomness = 0.8
	drips.visibility_aabb = AABB(Vector3(-0.5, -GATE, -0.5), Vector3(1, GATE + 0.5, 1))
	var way: ParticleProcessMaterial = ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(0.12, 0.0, 0.01)
	way.gravity = Vector3(0, -9.8, 0)
	way.scale_min = 0.6
	drips.process_material = way
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.albedo_color = Color("7fa3b4")
	look.roughness = 0.15
	var drop: SphereMesh = SphereMesh.new()
	drop.radius = 0.014
	drop.height = 0.085
	drop.radial_segments = 6
	drop.rings = 4
	drop.material = look
	drips.draw_pass_1 = drop
	return drips


# Up from a wheel, over two brass sheaves and down to a gate.
func _haul(from: Vector3, high: Vector3, at: Vector3, leaf: Node3D) -> void:
	var far: Vector3 = Vector3(at.x + 0.3 * (high.y - 11.7), high.y, high.z)
	links(from, high)
	links(high, far, 0.12)
	for corner: Vector3 in [high, far]:
		drum(corner, 0.22, 0.12, OLD_BRASS, Vector3.BACK)
	# Hung from the leaf and passing up over its wheel, so it goes with the gate.
	links(Vector3(far.x - at.x, 0.95, 0.1), Vector3(far.x - at.x, 2.6, -0.1), 0.0, leaf)


# The timber front of the head tank, wet flags in front of it and a lantern on each post.
func _house() -> void:
	block(Vector3(0, 5.965, 0.9), Vector3(8.2, 0.1, 13.0), FLAGS)
	for i: int in 13:
		var x: float = -3.6 + i * 0.6
		var tall: float = 6.1 + 0.12 * sin(i * 2.3)
		block(Vector3(x, 6.0 + tall * 0.5, -6.45 + 0.03 * sin(i * 4.1)), Vector3(0.56, tall, 0.12), PLANK)
	block(Vector3(0, 6.7, -6.2), Vector3(7.8, 1.4, 0.4), STONE)
	for y: float in [8.1, 9.4, 10.9]:
		block(Vector3(0, y, -6.33), Vector3(7.7, 0.2, 0.12), IRON)
	for i: int in 6:
		var runs: float = 0.5 + 0.7 * absf(sin(i * 2.7))
		var from: float = [8.0, 9.3, 10.8][i % 3]
		block(Vector3(-3.0 + i * 1.15, from - runs * 0.5, -6.375), Vector3(0.12 + 0.03 * (i % 4), runs, 0.02), DARK)
	block(Vector3(0, 12.45, -5.75), Vector3(15.4, 0.85, 0.8), PLANK)
	# Straps standing proud of it with rust run down from their bolts, the mark the water
	# left, and two boards that have split and been patched.
	for i: int in 4:
		var x: float = -2.7 + i * 1.8
		block(Vector3(x, 9.5, -6.3), Vector3(0.2, 5.0, 0.12), IRON)
		for j: int in 4:
			var bolt: Vector3 = Vector3(x, 7.6 + j * 1.25, -6.22)
			drum(bolt, 0.055, 0.06, OLD_BRASS, Vector3.BACK)
			var runs: float = 0.45 + 0.35 * absf(sin(i * 2.1 + j * 3.7))
			block(bolt + Vector3(0.02, -0.1 - runs * 0.5, -0.018), Vector3(0.05, runs, 0.012), Color("6b3a22"))
	block(Vector3(0, 7.62, -6.37), Vector3(7.7, 0.5, 0.03), DARK)
	for i: int in 2:
		var patch: Vector3 = [Vector3(-1.75, 9.9, -6.33), Vector3(1.85, 8.7, -6.33)][i]
		block(patch, Vector3(0.95, 0.26, 0.09), OAK, Basis(Vector3.BACK, 0.16 - 0.26 * i))
	# Somebody worked here: a coil of spare chain, and what they leant on the wall.
	for i: int in 3:
		hoop(Vector3(-3.0, 6.08 + i * 0.09, -5.1), 0.42 - 0.05 * i, 0.09, IRON)
	span(Vector3(3.1, 6.0, -5.2), Vector3(3.25, 8.0, -5.95), 0.07, 0.07, OAK)
	span(Vector3(2.8, 6.0, -5.25), Vector3(2.7, 7.7, -5.95), 0.06, 0.06, IRON)
	barrier(Vector3(0, 9, -6.45), Vector3(7.8, 6, 0.3))
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 3.9, 6.25, -5.95), Vector3(0.9, 0.5, 0.9), STONE, Basis.IDENTITY, true)
		moss(Vector3(side * 3.9, 6.55, -5.45), 0.8, 0.5)
		span(Vector3(side * 3.85, 10.0, -6.2), Vector3(side * 3.85, 10.0, -5.3), 0.09, 0.09, IRON)
		_lamp(Vector3(side * 3.85, 9.35, -5.35), 6)


func _wheel(at: Vector3) -> void:
	block(at + Vector3.UP * 0.37, Vector3(0.44, 0.74, 0.4), STONE, Basis.IDENTITY, true)
	block(at + Vector3(0, 0.08, -0.04), Vector3(0.62, 0.16, 0.54), SLATE)
	for y: float in [0.24, 0.66]:
		block(at + Vector3.UP * y, Vector3(0.47, 0.06, 0.42), IRON)
	var hand: Node3D = Node3D.new()
	hand.position = at + Vector3(0, HandsOn.HUB, 0.3)
	add_child(hand)
	# As thick as small hands can close round, and nothing on the rim to foul them.
	hoop(Vector3.ZERO, HandsOn.WIDE + HandsOn.GRIP, HandsOn.GRIP * 2.0, OLD_BRASS, Vector3.BACK, hand)
	for i: int in 3:
		var spoke: MeshInstance3D = chunk(hand, Vector3.ZERO,
				Vector3(HandsOn.WIDE * 2.0 - 0.02, 0.04, 0.03), IRON)
		spoke.rotation.z = PI * i / 3.0
	drum(Vector3.ZERO, 0.075, 0.09, GOLD, Vector3.BACK, hand)
	drum(at + Vector3(0, HandsOn.HUB, 0.2), 0.04, 0.2, IRON, Vector3.BACK)
	block(at + Vector3(0, 0.82, 0.05), Vector3(0.26, 0.3, 0.24), END)
	for side: float in [-1.0, 1.0]:
		block(at + Vector3(side * 0.1, 0.83, 0.05), Vector3(0.05, 0.33, 0.28), IRON)
		drum(at + Vector3(side * 0.1, 0.9, 0.195), 0.018, 0.02, OLD_BRASS, Vector3.BACK)
	drum(at + Vector3(0, 1.0, 0.0), 0.1, 0.07, OLD_BRASS, Vector3.BACK)
	_hands.append(hand)
	# The pawl that bites the wheel until the plate goes down.
	var pawl: Node3D = Node3D.new()
	pawl.position = at + Vector3(0, PAWL, 0.3)
	add_child(pawl)
	var tooth: MeshInstance3D = chunk(pawl, Vector3(0.05, -0.02, 0), Vector3(0.1, 0.46, 0.1), IRON)
	tooth.rotation.z = 0.35
	# The weight that brings it down: a round stone in two hoops, on a turned bar.
	drum(Vector3(0.06, 0.3, -0.02), 0.15, 0.28, STONE, Vector3.RIGHT, pawl)
	for x: float in [-0.04, 0.16]:
		drum(Vector3(x, 0.3, -0.02), 0.162, 0.035, OLD_BRASS, Vector3.RIGHT, pawl)
	for x: float in [-0.1, 0.22]:
		drum(Vector3(x, 0.3, -0.02), 0.05, 0.05, IRON, Vector3.RIGHT, pawl)
	drum(Vector3(0.06, 0.12, -0.02), 0.035, 0.12, IRON, Vector3.UP, pawl)
	drum(Vector3(0.22, 0.07, -0.02), 0.042, 0.5, IRON, Vector3.RIGHT, pawl)
	# It rides the post on a collar.
	drum(Vector3(0.45, 0.07, -0.06), 0.085, 0.15, OLD_BRASS, Vector3.UP, pawl)
	for y: float in [0.0, 0.14]:
		drum(Vector3(0.45, y, -0.06), 0.1, 0.025, IRON, Vector3.UP, pawl)
	# The post the pawl slides on.
	drum(at + Vector3(0.45, 1.05, 0.22), 0.04, 2.1, IRON, Vector3.UP)
	_pawls.append(pawl)
	# A brass strip in the floor from the plate to the wheel.
	var end: Vector3 = at + Vector3(0, 0.02, 0.3)
	var strip: BoxMesh = BoxMesh.new()
	strip.size = Vector3(0.07, 0.02, PLATE.distance_to(end))
	strip.material = _strip
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = strip
	view.transform = Transform3D(Basis.looking_at(end - PLATE), PLATE.lerp(end, 0.5) + Vector3.UP * 0.02)
	add_child(view)
	# It lies in a groove cut for it.
	for side: float in [-1.0, 1.0]:
		block(view.position + view.basis.x * side * 0.085, Vector3(0.1, 0.05, strip.size.z), DARK, view.basis)
	# Laid in lengths, with a worn joint between them.
	for share: float in [0.14, 0.37, 0.45, 0.78]:
		block(view.position + view.basis.z * (share - 0.5) * strip.size.z, Vector3(0.1, 0.05, 0.02 + 0.12 * share),
				IRON, view.basis)
	_signs.append(lamp(at + Vector3(0, 2.2, 0.9), GLOW, 3.5, 0.0))


func restore() -> void:
	if done("sluices"):
		pouring = [false, false]
		_show(0.0)


func arrived() -> void:
	_clem_on = false
	follow = true


func tick(delta: float) -> void:
	if done("sluices"):
		follow = true
		# Not on to the wheel while it is still going round.
		_turning = maxf(0.0, _turning - delta)
		_set_free(_turning > 0.0)
		return
	var standing: bool = Vector2(here().x - PLATE.x, here().z - PLATE.z).length() < 1.0
	if _clem_on:
		clem_got_there(to_global(Vector3(0, 6, -4)))
	var held: bool = _clem_on and not _bound
	weigh(_sunk, PLATE, standing or held)
	_set_free(standing or held)
	_turning = maxf(0.0, _turning - delta)
	if standing and not _clem_on and use(PLATE, "Call Clem"):
		_clem_on = true
		follow = false
		send_clem([to_global(PLATE + Vector3(-1.0, 0, 0.6)), to_global(PLATE)])
	for i: int in 2:
		var asked: bool = use(WHEELS[i] + Vector3.BACK * 0.6, "Turn", 1.9)
		if _turning > 0.0 or hands_of(player).is_busy():
			# A press late in the turn is kept for when it stops. An early one is a slip.
			if _free and _turning < 0.85 and (asked or _presses(i)):
				_queued = i
			continue
		if not asked and _queued != i:
			continue
		_queued = -1
		if _free:
			_turn(i)
		else:
			_rattle(i)


# With their hands on the wheel, [method use] doesn't hear them.
func _presses(i: int) -> bool:
	if not hands_of(player).is_busy() or not near(WHEELS[i] + Vector3.BACK * 0.6, 1.0):
		return false
	prompt = "Turn"
	return _pressed


func _set_free(free: bool) -> void:
	if free == _free:
		return
	_free = free
	for i: int in 2:
		create_tween().tween_property(_pawls[i], "position:y",
				WHEELS[i].y + PAWL + (LIFTS if free else 0.0), 0.18)
		create_tween().tween_property(_signs[i], "light_energy", 2.0 if free else 0.0, 0.2)
	create_tween().tween_property(_strip, "emission_energy_multiplier", 0.13 if free else 0.0, 0.2)
	say(&"stone_plate", PLATE, -1.0, 1.0 if free else 0.85)


func _rattle(i: int) -> void:
	_turning = 0.5
	var clunk: Callable = knock.bind(Grapple.MISS_SOUND, WHEELS[i], -4.0, 1.5)
	if not hands_of(player).stick(_hands[i], clunk):
		var shake: Tween = create_tween()
		for turn: float in [0.09, -0.07, 0.05, 0.0]:
			shake.tween_property(_hands[i], "rotation:z", _rests[i] + turn, 0.06)
		clunk.call()
	# They can see what it is that's holding it.
	if not _clem_on:
		clem.face_towards(to_global(PLATE))


func _turn(i: int) -> void:
	var from: float = _rests[i]
	_rests[i] = wrapf(from - PI, -PI, PI)
	pouring[0] = not pouring[0]
	if i == 1:
		pouring[1] = not pouring[1]
	# Counted from the press, so leaving half way round loses nothing.
	var takes: float = HandsOn.WHEEL_LANDS - HandsOn.WHEEL_GOES
	if hands_of(player).wheel_round(_hands[i], _spill.bind(i, takes)):
		_turning = HandsOn.WHEEL_LANDS + 0.4
	else:
		_turning = 1.3
		create_tween().tween_property(_hands[i], "rotation:z", from - PI, 1.1).from(from) \
				.set_trans(Tween.TRANS_SINE)
		_spill(i, 1.1)
	if not pouring[0] and not pouring[1]:
		_clem_on = false
		follow = true
		mark("sluices")


# The gates go with the wheel.
func _spill(i: int, seconds: float) -> void:
	say(&"valve", WHEELS[i], 3.0, 0.95 + 0.1 * i, 0.1)
	# The gates it moves grind in their frames.
	for gate: int in i + 1:
		knock(GRIND, SPILL[gate] + Vector3.UP * GATE, 0.0, 0.62 + 0.1 * gate)
	if not pouring[0] and not pouring[1]:
		get_tree().create_timer(seconds, false, true).timeout.connect(_shut_fast)
	_show(seconds)


# Both down on their sills at once, which no single gate sounds like, and the last of the
# water goes away under the floor.
func _shut_fast() -> void:
	for gate: int in 2:
		knock(THUD, SPILL[gate] + Vector3.UP, 6.0, 0.46 + 0.05 * gate)
	knock(LATCH, PLATE + Vector3.FORWARD * 5.0, 3.0, 0.7)
	knock(GURGLE, SPILL[0] + Vector3.BACK * 6.0, 2.0, 0.5)


func _show(seconds: float) -> void:
	for i: int in 2:
		var high: float = SPILL[i].y + GATE + (TRAVEL if pouring[i] else 0.0)
		var loud: float = POUR if pouring[i] else QUIET
		var thick: Vector3 = Vector3.ONE if pouring[i] else Vector3(1, 0.001, 1)
		var lit: float = 4.2 if pouring[i] else 0.3
		if seconds <= 0.0:
			_leaves[i].position.y = high
			_rush[i].volume_db = loud
			_fall_to(thick.y, i)
			_falls[i].visible = pouring[i]
			_weeps[i].visible = not pouring[i]
			_sprays[i].light_energy = lit
			_run_to(thick.y, i)
			_streams[i].visible = pouring[i]
			continue
		_falls[i].visible = pouring[i] or _falls[i].scale.y > 0.01
		_streams[i].visible = pouring[i] or _streams[i].scale.z > 0.01
		var slide: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		slide.tween_property(_leaves[i], "position:y", high, seconds)
		slide.tween_method(func(share: float) -> void: _rush[i].volume_db = linear_to_db(share),
				db_to_linear(_rush[i].volume_db), db_to_linear(loud), seconds)
		# It grows from the lip. Shutting the gate cuts it off at the lip, and the last of
		# it drops away.
		if pouring[i]:
			_falls[i].position.y = _lips[i]
			slide.tween_property(_falls[i], "scale", thick, seconds)
		else:
			slide.tween_method(_fall_to.bind(i), _falls[i].scale.y, 0.001, seconds)
		slide.tween_property(_sprays[i], "light_energy", lit, seconds)
		# The channel fills from the gate, and the last of its water runs off down it.
		_streams[i].position.y = SPILL[i].y + STREAM
		slide.tween_method(_run_to.bind(i), _streams[i].scale.z, thick.y, seconds * 0.6) \
				.set_delay(seconds * 0.5)
		slide.chain().tween_callback(func() -> void:
			_falls[i].visible = pouring[i]
			_streams[i].visible = pouring[i]
			_weeps[i].visible = not pouring[i])


# How much of a spillway's water is left, standing on the channel.
func _fall_to(share: float, i: int) -> void:
	_falls[i].scale.y = share
	_falls[i].position.y = _lips[i] + _falls[i].foot().y * (1.0 - share)


# How much of a channel has water in it: from the gate when it fills, to the far end
# when it drains.
func _run_to(share: float, i: int) -> void:
	var from: float = SPILL[i].z + CHANNEL.x
	var to: float = SPILL[i].z + CHANNEL.y
	var full: float = maxf(share, 0.001)
	_streams[i].scale.z = full
	_streams[i].position.z = from + (to - from) * full * 0.5 if pouring[i] \
			else to - (to - from) * full * 0.5
