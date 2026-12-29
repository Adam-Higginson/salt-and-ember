extends "res://scripts/great_mooring/roots/grotto.gd"
## The crab blocks the only intact causeway. Distract it or wash it off the crossing.

const NET: Vector3 = Vector3(-5, 0, 8)
const PAN: Vector3 = Vector3(-8, 0, 2)
const DOOR: Vector3 = Vector3(0, 0, -11)
const RINGS: Array[Vector3] = [Vector3(8, 0, 2), Vector3(4, 0, 6)]

var _guardian: Node3D
var _barricade: StaticBody3D
var _bait: Node3D
var _sluices: Array[MeshInstance3D] = []
var _escape: float = 0.0
var _shot: int = -1


func build() -> void:
	follow = false
	grotto(15, 15, -2.3)
	block(Vector3(0, -0.5, 7), Vector3(21, 1, 12), STONE, Basis.IDENTITY, true)
	block(Vector3(0, -0.5, -5), Vector3(4.3, 1, 12), BOARD, Basis.IDENTITY, true)
	block(Vector3(0, -0.5, -12), Vector3(11, 1, 4), STONE, Basis.IDENTITY, true)
	for s: float in [-1.0, 1.0]:
		block(Vector3(6.4 * s, -3.0, -2), Vector3(8.3, 1, 5.95), DARK)
		block(Vector3(s * 2, 0.5, -6), Vector3(0.25, 1.0, 8), END, Basis.IDENTITY, true)
		_lamp(Vector3(9 * s, 2, 7), 10)
	arch(DOOR)
	drum(NET + Vector3.UP * 0.52, 0.85, 1.1, END)
	ring(PAN + Vector3.UP * 0.45, 1, Vector3.UP)
	drum(PAN, 0.92, 0.8, IRON)
	lamp(PAN + Vector3.UP * 2, GLOW, 7, 2)
	_bait = Node3D.new()
	add_child(_bait)
	_bait.position = NET + Vector3.UP * 1.24
	for i: int in 3:
		var fish: Vector3 = Vector3(0, 0, (i - 1) * 0.35)
		chunk(_bait, fish, Vector3(0.8, 0.23, 0.28), VEIN)
		chunk(_bait, fish + Vector3.LEFT * 0.5, Vector3(0.2, 0.4, 0.08), VEIN)
	for i: int in 2:
		var handle: Vector3 = Vector3(9 - 5 * i, 3, -1.7)
		block(handle + Vector3.UP * 1.5, Vector3(1.7, 7, 1.5), DARK)
		ring(handle + Vector3.BACK, 0.65, Vector3.BACK)
		block(RINGS[i], Vector3(1.8, 0.07, 1.8), GOLD)
		lamp(handle + Vector3.BACK * 2, VEIN)
		var water: MeshInstance3D = chunk(self, handle + Vector3.DOWN * 1.55,
				Vector3(1.65, 3.05, 1.6), VEIN)
		water.visible = done("sluice%d" % i)
		_sluices.append(water)
	_make_crab()
	if done("guardian"):
		_guardian.position.x = -7
		_barricade.collision_layer = 0
		if done("fed"):
			_bait.position = PAN + Vector3.UP * 0.62
	elif done("fish"):
		_bait.hide()


func arrived() -> void:
	if not done("guardian"):
		if done("clawshot"):
			equip()
			claw.bit.connect(_unseal)
		say("The crab watches the fish basket. Two spillways hang above its nest.", 5)


func tick(delta: float) -> void:
	if player.position.y < -1.1:
		player.position = spawn
		player.reset_motion()
	if _escape > 0:
		_escape = maxf(0, _escape - delta)
		_guardian.position.x = -7 * smoothstep(0.0, 1.0, 1.0 - _escape / 1.6)
		if _escape == 0:
			_barricade.collision_layer = 0
		return
	if done("guardian"):
		if use(DOOR, "Follow the sound of the chain", 2.8):
			go(13)
		return
	if not done("fish") and use(NET, "Take a handful of sprats"):
		mark("fish")
		_bait.hide()
		say("The crab turns towards the scent. Find somewhere to lay the fish.")
	if use(PAN, "Bait the feeding dish" if done("fish") else "Inspect the dish"):
		if done("fish"):
			_bait.position = PAN + Vector3.UP * 0.62
			_bait.show()
			mark("fed")
			_clear()
		else:
			say("The dish is full of fish bones.")
	if claw != null and claw.state == Grapple.State.READY:
		for i: int in 2:
			if not _sluices[i].visible and use(RINGS[i], "Hook the spillway"):
				if fire(Vector3(9 - 5 * i, 3, -0.7)):
					_shot = i


func _unseal(_caught: HookCatch) -> void:
	if _shot < 0 or done("guardian"):
		return
	_sluices[_shot].show()
	mark("sluice%d" % _shot)
	if _sluices[1 - _shot].visible:
		_clear()
	else:
		say("A trickle. The other spillway is still shut.")
	_shot = -1


func _clear() -> void:
	_escape = 1.6
	mark("guardian")
	say("The crossing is clear.")


func _make_crab() -> void:
	_barricade = StaticBody3D.new()
	add_child(_barricade)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.4, 4.3, 3)
	var shell: CollisionShape3D = CollisionShape3D.new()
	shell.shape = box
	shell.position = Vector3(0, 2, -1)
	_barricade.add_child(shell)
	_guardian = Node3D.new()
	add_child(_guardian)
	_guardian.position = Vector3(0, 0, -1.2)
	var rust: Color = Color("ca5530")
	chunk(_guardian, Vector3.UP * 1.4, Vector3(3.3, 1.6, 2.8), rust)
	chunk(_guardian, Vector3(0, 2.3, -0.5), Vector3(3, 1.5, 2.4), END)
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			var leg: Vector3 = Vector3(side * 2, 0.7, i - 1)
			chunk(_guardian, leg, Vector3(1.8, 0.42, 0.46), rust).rotation.z = -side
		chunk(_guardian, Vector3(side * 2, 1.3, 1.6), Vector3(1.4, 1, 1.3), rust)
		chunk(_guardian, Vector3(side * 0.8, 2.25, 1.3), Vector3(0.35, 1, 0.4), IRON)
		chunk(_guardian, Vector3(side * 0.8, 2.75, 1.4), Vector3.ONE * 0.4, GOLD)
	lamp(Vector3(0, 5, 2), GLOW, 11, 3)
