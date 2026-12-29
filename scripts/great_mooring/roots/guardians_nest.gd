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
	grotto(15, 15, -2.3)
	block(Vector3(0, -0.5, 7), Vector3(21, 1, 12), STONE, Basis.IDENTITY, true)
	block(Vector3(0, -0.5, -5), Vector3(4.3, 1, 12), BOARD, Basis.IDENTITY, true)
	block(Vector3(0, -0.5, -12), Vector3(11, 1, 4), STONE, Basis.IDENTITY, true)
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * 2, 0.5, -6), Vector3(0.25, 1.0, 8), END, Basis.IDENTITY, true)
		_lamp(Vector3(9 * s, 2, 7), 10)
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
	drum(NET + Vector3.UP * 0.52, 0.85, 1.1, END)
	ring(PAN + Vector3.UP * 0.45, 1, Vector3.UP)
	drum(PAN, 0.92, 0.8, IRON)
	lamp(PAN + Vector3.UP * 2, GLOW, 7, 2)
	# One brass pipe connects the pressure bowl to the portcullis.
	span(PAN, PAN + Vector3.FORWARD * 3, 0.18, 0.18, GOLD)
	span(PAN + Vector3.FORWARD * 3, Vector3(0, 0, -1), 0.18, 0.18, GOLD)
	_bait = Node3D.new()
	add_child(_bait)
	_bait.position = NET + Vector3.UP * 1.24
	for i: int in 3:
		var fish: Vector3 = Vector3(0, 0, (i - 1) * 0.35)
		chunk(_bait, fish, Vector3(0.8, 0.23, 0.28), VEIN)
		chunk(_bait, fish + Vector3.LEFT * 0.5, Vector3(0.2, 0.4, 0.08), VEIN)
	if done("fed"):
		_bait.position = PAN + Vector3.UP * 0.62
	elif done("fish"):
		_bait.hide()


func _spillways() -> void:
	for i: int in 2:
		var handle: Vector3 = Vector3(9 - 5 * i, 3, -1.7)
		block(handle + Vector3.UP * 1.5, Vector3(1.7, 7, 1.5), DARK)
		ring(handle + Vector3.BACK, 0.65, Vector3.BACK)
		block(RINGS[i], Vector3(1.8, 0.07, 1.8), GOLD)
		lamp(handle + Vector3.BACK * 2, VEIN)
		var water: MeshInstance3D = chunk(self, handle + Vector3.DOWN * 2.3,
				Vector3(1.65, 5.1, 1.6), VEIN)
		water.visible = done("sluice%d" % i)
		_sluices.append(water)


func _maw() -> void:
	# Anglerfish-shaped stone pressure housing, pierced by an inspection tunnel.
	var patina: Color = Color("326365")
	var bone: Color = Color("e5d9bc")
	block(Vector3(0, 5.25, -2.5), Vector3(7.2, 2.4, 3.8), patina)
	block(Vector3(0, 6.8, -3.1), Vector3(5.5, 1.3, 3.4), patina)
	block(Vector3(0, 3.95, -1.5), Vector3(5, 0.56, 2), END)
	drum(SPOUT, 0.48, 1.4, IRON, Vector3.BACK)
	ring(SPOUT + Vector3.BACK * 0.7, 0.52, Vector3.BACK)
	for side: float in [-1, 1]:
		block(Vector3(side * 2.88, 1.2, -2.35), Vector3(1.7, 5.8, 3.3), patina)
		var eye: Vector3 = Vector3(2.02 * side, 5.5, -0.45)
		drum(eye, 0.84, 0.5, IRON, Vector3.BACK)
		ring(eye + Vector3.BACK * 0.25, 0.87, Vector3.BACK)
		_eyes.append(chunk(self, eye + Vector3.BACK * 0.29, Vector3(0.38, 1.2, 0.1), GLOW))
		for i: int in 3:
			var gill: Vector3 = Vector3(3.45 * side, 4.6 + i * 0.68, -2.5)
			span(gill, gill + Vector3(side * (1.5 + i * 0.65), 0.7 + i * 0.35, 0),
					0.35, 0.45, patina)
			block(Vector3(2.88 * side, i + 1.1, -0.61), Vector3(1, 0.28, 0.27), GOLD)
	lamp(Vector3(0, 6.3, 2), COLD, 11, 4.2)
	_teeth = StaticBody3D.new()
	add_child(_teeth)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.4, 4.3, 1.2)
	var shell: CollisionShape3D = CollisionShape3D.new()
	shell.shape = box
	shell.position = Vector3(0, 2, -1.45)
	_teeth.add_child(shell)
	for i: int in range(-3, 4):
		var x: float = i * 0.62
		chunk(_teeth, Vector3(x, 2.45, -1.45), Vector3(0.48, 3.0, 0.51), bone)
		chunk(_teeth, Vector3(x, 0.65, -1.45), Vector3(0.27, 1.0, 0.37), bone)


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
		say("The eyes follow the sprats. There’s a dish by the water.")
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
