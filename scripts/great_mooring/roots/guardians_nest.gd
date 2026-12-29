extends "res://scripts/great_mooring/roots/grotto.gd"
## The Maw. Its teeth are a portcullis. Bait draws a jet into the copper bowl,
## or two side channels can drain the pressure holding the teeth down.

const NET: Vector3 = Vector3(-5, 0, 8)
const PAN: Vector3 = Vector3(-8, 0, 2)
const DOOR: Vector3 = Vector3(0, 0, -11)
const RINGS: Array[Vector3] = [Vector3(8, 0, 2), Vector3(4, 0, 6)]
const SPOUT: Vector3 = Vector3(0, 4.4, -0.4)
const RADIUS: float = 1.95
const TELL: float = 1.6
const BURST: float = 0.4
const LIFT_TIME: float = 1.05

var _teeth: StaticBody3D
var _bait: Node3D
var _sluices: Array[MeshInstance3D] = []
var _shot: int = -1
var _eyes: Array[MeshInstance3D] = []
var _tell: Node3D
var _beam: MeshInstance3D
var _jet: MeshInstance3D
var _pool: MeshInstance3D
var _impact: Vector3
var _cool: float = 1.1
var _warning: float = 0.0
var _splash: float = 0.0
var _tripped: bool = false


func build() -> void:
	follow = false
	grotto(15, 15, -0.37)
	landing(Vector3(0, -0.5, 7), Vector3(21, 1, 12), STONE)
	landing(Vector3(0, -0.5, -5), Vector3(4.3, 1, 12), SLATE)
	landing(Vector3(0, -0.5, -12), Vector3(11, 1, 4), STONE)
	for s: float in [-1.0, 1.0]:
		barrier(Vector3(s * 2, 0.5, -6), Vector3(0.25, 1.0, 8))
		var handrail: Vector3 = Vector3(s * 2, 0.5, -6)
		if not fit(MODEL_RAIL, handrail, Vector3(8, 1, 0.25), Basis(Vector3.UP, PI / 2)):
			for i: int in 4:
				var post: Vector3 = Vector3(s * 2, 0.49, -9.87 + i * 2.58)
				block(post, Vector3(0.25, 0.98, 0.25), SLATE)
				block(post + Vector3.UP * 0.44, Vector3(0.27, 0.09, 0.27), PATINA)
			block(Vector3(s * 2, 0.82, -6), Vector3(0.14, 0.12, 8), END)
		for i: int in 9:
			block(Vector3(s * 2, 0.045, -9.5 + i * 1.22), Vector3(0.25, 0.1, 1.2), STONE)
		pile(Vector3(9 * s, 0.75, 7), Vector3(0.33, 1.55, 0.33))
		_lamp(Vector3(9 * s, 2, 7), 7)
	lamp(Vector3(0, 3.8, 5.8), Color("ffb76e"), 9, 3.2)
	arch(DOOR)
	_feeding_bowl()
	_spillways()
	_maw()
	_pressure()
	if done("guardian"):
		_teeth.position.y = 4.2
		_teeth.collision_layer = 0
		for eye: MeshInstance3D in _eyes:
			eye.hide()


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
	lamp(PAN + Vector3.UP * 2, GLOW, 7, 2)
	# One brass pipe connects the pressure bowl to the portcullis.
	span(PAN, PAN + Vector3.FORWARD * 3, 0.18, 0.18, GOLD)
	span(PAN + Vector3.FORWARD * 3, Vector3(0, 0, -1), 0.18, 0.18, GOLD)
	_bait = Node3D.new()
	add_child(_bait)
	_bait.position = NET + Vector3.UP * 1.24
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
	elif done("fish"):
		_bait.hide()


func _spillways() -> void:
	for i: int in 2:
		var handle: Vector3 = Vector3(9 - 5 * i, 3, -1.7)
		_shaft(handle + Vector3.UP * 1.5, Vector3(1.45, 10, 1.5), DARK)
		block(handle + Vector3(0, 0.53, 0.9), Vector3(0.43, 0.74, 0.28), PATINA)
		block(handle + Vector3(0, 0.59, 1.06), Vector3(0.23, 0.23, 0.14), GOLD)
		hoop(handle + Vector3.BACK * 1.12, 0.65, 0.152, GOLD, Vector3.BACK)
		block(RINGS[i], Vector3(1.86, 0.064, 1.86), IRON)
		# The low side of the casting must clear the iron backing all around.
		var plate: Vector3 = RINGS[i] + Vector3.UP * 0.072
		if not fit(MODEL_PLATE, plate, Vector3(1.8, 0.09, 1.8)):
			block(RINGS[i], Vector3(1.8, 0.076, 1.8), GOLD)
			for sx: float in [-0.75, 0.75]:
				for sz: float in [-0.75, 0.75]:
					drum(RINGS[i] + Vector3(sx, 0.04, sz), 0.075, 0.03, PATINA)
		lamp(handle + Vector3.BACK * 2, Color("f6bc78"), 6, 1.9)
		var water: MeshInstance3D = chunk(self, handle + Vector3.DOWN * 2.3,
				Vector3(1.65, 5.1, 1.6), COLD)
		water.visible = done("sluice%d" % i)
		_sluices.append(water)


func _maw() -> void:
	# Anglerfish-shaped stone pressure housing, pierced by an inspection tunnel.
	var mask: Node3D = prop(MODEL_MAW, Vector3(0, 5.98, -0.38), Vector3(4, 8.7, 10.65),
			-PI / 2)
	var ridge: Color = Color("4b5a69")
	if not mask:
		relief(Vector3(0, 0, -0.66), [Vector2(-3.54, 4.05), Vector2(-3.83, 6.57),
			Vector2(-2.25, 7.35), Vector2(-0.6, 7.0), Vector2(2.33, 7.52),
			Vector2(4.28, 8.47), Vector2(3.39, 5.24), Vector2(3.08, 4.02),
			Vector2(0.4, 3.97)], 3.9, SLATE)
	relief(Vector3(0, 0, -0.43), [Vector2(-2.65, 3.78), Vector2(-2.31, 4.19),
		Vector2(0, 4.27), Vector2(2.25, 4.19), Vector2(2.54, 3.75), Vector2(0, 3.89)], 2, ridge)
	drum(SPOUT, 0.48, 1.4, IRON, Vector3.BACK)
	hoop(SPOUT + Vector3.BACK * 0.7, 0.52, 0.16, GOLD, Vector3.BACK)
	drum(SPOUT + Vector3.BACK * 0.72, 0.35, 0.04, Color("11161c"), Vector3.BACK)
	for s: float in [-1, 1]:
		relief(Vector3(0, 0, -0.55), [Vector2(s * 2.13, -1), Vector2(s * 2.1, 3.48),
			Vector2(s * 2.36, 4.16), Vector2(s * 3.51, 5.52), Vector2(s * 3.15, 2.6),
			Vector2(s * 3.66, 1.32), Vector2(s * 3.9, -1)], 3.9, ridge)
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
		var pupil: MeshInstance3D = relief(eye + Vector3.BACK * 0.31, [Vector2(0, 0.67),
			Vector2(0.13, 0.31), Vector2(0.14, -0.21), Vector2(0, -0.67),
			Vector2(-0.14, -0.21), Vector2(-0.13, 0.31)], 0.14, GLOW)
		_eyes.append(pupil)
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
	lamp(Vector3(0, 6.3, 2), Color("ffc486"), 11, 2.1)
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
		for j: int in 5:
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
			lamp(anchor + Vector3(-s * 1.5, 2.8, 0), VEIN, 6.1, 1.62)


func _shaft(at: Vector3, size: Vector3, tint: Color, turn: Basis = Basis.IDENTITY) -> void:
	if not ResourceLoader.exists(MODEL_WALL):
		block(at, size, tint, turn)
		return
	# The towers are mostly drowned. Start the first course just below the water.
	var bottom: float = at.y - size.y * 0.5
	var start: float = maxf(bottom, -1)
	var height: float = at.y + size.y * 0.5 - start
	var courses: int = ceili(height / 3.25)
	var pitch: float = height / courses
	var axis: Basis = turn * Basis(Vector3.BACK, PI / 2)
	for i: int in courses:
		var offset: float = start + (i + 0.5) * pitch - at.y
		fit(MODEL_WALL, at + turn.y * offset, Vector3(pitch + 0.08, size.x, size.z), axis)


func _pressure() -> void:
	_tell = Node3D.new()
	add_child(_tell)
	for i: int in 16:
		var axes: Basis = Basis(Vector3.UP, i * TAU / 16.0)
		var stripe: MeshInstance3D = chunk(_tell, axes.z * RADIUS, Vector3(0.6, 0.1, 0.19), GLOW)
		stripe.basis = axes
	_beam = chunk(self, SPOUT, Vector3(0.055, 0.055, 1), GLOW)
	_jet = chunk(self, SPOUT, Vector3(0.6, 0.6, 1), COLD)
	_pool = chunk(self, PAN, Vector3.ONE, COLD)
	_tell.hide()
	_beam.hide()
	_jet.hide()
	_pool.hide()


func arrived() -> void:
	if not done("guardian"):
		if done("clawshot"):
			equip()
			claw.bit.connect(_unseal)
		if done("fed"):
			_aim(PAN)
		elif done("fish"):
			say("You still have the sprats. The empty dish is streaked with scales.", 5)
		else:
			say("Something stirs behind the stone jaws. Mind the spray.", 5)


func tick(delta: float) -> void:
	if rescue(-1.1):
		return
	_pulse(delta)
	if done("guardian"):
		if use(DOOR, "Follow the sound of the chain", 2.8):
			go(13)
		return
	if done("fed") or player.is_stumbling():
		return
	if not done("fish") and use(NET, "Take a handful of sprats"):
		mark("fish")
		_bait.hide()
		say("The eyes follow the sprats. ThereÃ¢â‚¬â„¢s a dish by the water.")
	if use(PAN, "Bait the feeding dish" if done("fish") else "Inspect the dish"):
		if done("fish"):
			_bait.position = PAN + Vector3.UP * 0.62
			_bait.show()
			mark("fed")
			_aim(PAN)
			say("The dish is in its sights. Stand clear!", TELL)
		else:
			say("The dish is full of fish bones.")
	if claw == null or claw.state != Grapple.State.READY:
		return
	var shot: int = _spillway_target()
	if shot >= 0:
		var hook: Vector3 = Vector3(9 - 5 * shot, 3, -0.7)
		if sight(hook, "Hook the spillway") and fire(hook):
			_shot = shot


func _spillway_target() -> int:
	var best: float = 0.92
	var target: int = -1
	for i: int in 2:
		if _sluices[i].visible:
			continue
		if near(RINGS[i], 2.15):
			return i
		# Beyond the brass pads the shot is free. Stay clear of the stone cheek.
		if player.position.x < 1.0:
			continue
		var hook: Vector3 = Vector3(9 - 5 * i, 3, -0.7)
		if player.position.distance_to(hook) > 10.5:
			continue
		var score: float = alignment(hook)
		if score > best:
			best = score
			target = i
	return target


func _aim(at: Vector3) -> void:
	_impact = Vector3(at.x, 0.12, at.z)
	_tell.position = _impact
	_tell.show()
	_warning = TELL
	_splash = 0
	_pool.hide()
	_jet.hide()
	for line: MeshInstance3D in [_beam, _jet]:
		line.position = SPOUT.lerp(_impact, 0.5)
		line.basis = Basis.looking_at(_impact - SPOUT, Vector3.UP)
		line.scale.z = SPOUT.distance_to(_impact)
	_beam.show()


func _pulse(delta: float) -> void:
	if _splash > 0:
		_splash = maxf(0, _splash - delta)
		_pool.scale = Vector3(3.2, 0.7, 3.2) * maxf(0.01, _splash / BURST)
		if _splash == 0:
			_pool.hide()
			_jet.hide()
		return
	if done("guardian"):
		return
	if _warning > 0:
		_warning = maxf(0, _warning - delta)
		_tell.rotation.y += delta * 1.4
		_tell.scale.y = 1.0 + 4.0 * (1.0 - _warning / TELL)
		if _warning == 0:
			_blast()
		return
	_cool = maxf(0, _cool - delta)
	var heard: bool = done("fish") or done("sluice1") or done("sluice0")
	if _cool == 0 and (player.position.z < 6.5 or heard):
		_aim(player.position)
		if not _tripped:
			_tripped = true
			say("The bright circle marks the next blast. Move!", TELL)


func _blast() -> void:
	_tell.hide()
	_beam.hide()
	_jet.show()
	_pool.position = _impact
	_pool.show()
	_splash = BURST
	_cool = 1.05 if done("sluice0") or done("sluice1") else 1.85
	if player.position.distance_to(_impact) <= RADIUS:
		player.camera_rig.shake(0.09, Vector3.UP)
		player.knock_back(Vector3.BACK * 10.0, 0.24)
	if done("fed"):
		_clear()


func _unseal(_caught: HookCatch) -> void:
	if _shot < 0 or done("guardian") or done("fed"):
		return
	_sluices[_shot].show()
	mark("sluice%d" % _shot)
	if _sluices[1 - _shot].visible:
		_clear()
	else:
		say("The jets come faster. The second spillway is still shut.")
	_shot = -1


func _clear() -> void:
	mark("guardian")
	_tell.hide()
	_beam.hide()
	for eye: MeshInstance3D in _eyes:
		eye.hide()
	var opening: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	opening.tween_property(_teeth, "position:y", 4.2, LIFT_TIME)
	say("The pressure falls. The teeth draw back.")
