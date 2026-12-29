extends "res://scripts/great_mooring/cistern/chamber.gd"

const Wheel = preload("res://scripts/great_mooring/wheel.gd")
const HALL: PackedScene = preload("res://scenes/prototype/great_mooring/rooms/02_mill_hall.tscn")
const LOFT: Vector3 = Vector3(11.4, 5.5, 8.4)
const SIGNAL: Vector3 = Vector3(11.8, 5.5, 5.1)
const QUAY: Vector3 = Vector3(6.75, 0, 11.69)
const HOOK: Vector3 = LOFT + Vector3.UP * 2.4
var _fires: Node3D
var _gates: Array[Vector3] = []


func build() -> void:
	var hall: Node3D = HALL.instantiate() as Node3D
	add_child(hall)
	for gate: String in ["From01", "To03", "To04", "LiftC"]:
		var marker: Node3D = hall.get_node("Connections/" + gate) as Node3D
		_gates.append(marker.position)
	if previous in [3, 4]:
		spawn = _gates[previous - 2].normalized() * 15.9
	elif done("restored") or previous == 9:
		spawn = _gates[3].normalized() * 16.4
	else:
		spawn = Vector3(0.04, 0, 17.6)
	spawn.y = 0.04
	_gallery()
	if _solo():
		look = HOOK
	var wheel: Wheel = hall.get_node("GreatWaterwheel") as Wheel
	wheel.restored_preview = done("restored") or (done("sluices") and done("balance"))
	if done("sluices"):
		var stream: Color = Color("128e96")
		block(Vector3(-10.4, 15, -1.5), Vector3(22, 0.28, 2.74), stream)
		for i: int in 9:
			var point: Vector3 = Vector3(0.68, 14, -2.7 + 0.3 * i)
			block(point, Vector3(0.28, 2.2, 0.3), stream)
			span(point + Vector3.DOWN, point + Vector3(6.6, -6, 4), 0.17, 0.23, stream)
	if done("restored"):
		lamp(Vector3(0, 3.5, 24), Color("ffe0a0"), 11, 6)


func arrived() -> void:
	if _solo():
		equip()
		say("The old signal lamps look out over the lake.", 5.0)
		return
	if done("restored"):
		say("The wheel is turning. Follow the water back outside.", 6.0)
	elif done("sluices") and done("balance"):
		say("Go through either workshop. The glowing door at the back leads to the bridge.")
	elif previous == 3 and done("sluices"):
		say("The water is flowing. The weights still hold the wheel.")
	elif previous == 4 and done("balance"):
		say("The wheel is free. The channels are dry.")


func tick(_delta: float) -> void:
	if _solo():
		_visit_loft()
		return
	if use(_gates[0], "Behind the waterfall", 3.0):
		go(1)
	if done("restored"):
		return
	if use(_gates[1], "Sluice gates", 3.7):
		go(3)
	if use(_gates[2], "Counterweights", 3.7):
		go(4)
	if use(_gates[3], "Inspect lift", 2.3):
		say("The lift is locked from below.")


func _solo() -> bool:
	return done("separated") and done("hoist") and not done("restored")


func _gallery() -> void:
	# An unreachable silhouette on the first visit. From the lift the ring
	# lines up with the view and the wheel can be seen through the balustrade.
	block(Vector3(11.7, 5.29, 6.7), Vector3(4.6, 0.42, 5), BOARD, Basis.IDENTITY, true)
	for side: float in [-1, 1]:
		var edge: Vector3 = Vector3(11.7 + side * 2.23, 5.5, 6.7)
		span(edge + Vector3(0, 1, -2.5), edge + Vector3(0, 1, 2.5), 0.15, 0.15, OAK)
		for dz: float in [-2.4, 0, 2.4]:
			block(edge + Vector3(0, 0.5, dz), Vector3(0.18, 1.2, 0.18), END)
		span(edge + Vector3(0, 0.52, -2.5), edge + Vector3(0, 0.52, 2.5), 0.1, 0.1, END)
		span(edge + Vector3(0, -0.48, -2.45), edge + Vector3(0, -0.48, 2.45), 0.3, 0.36, OAK)
		for dz: float in [-2.32, 2.32]:
			block(edge + Vector3(0, 0.96, dz), Vector3(0.22, 0.09, 0.24), IRON)
		barrier(edge + Vector3.UP, Vector3(0.12, 2, 5))
		block(edge + Vector3(0, 5, -2.4), Vector3(0.24, 10, 0.24), IRON)
	barrier(Vector3(11.7, 6.5, 4.23), Vector3(4.6, 2, 0.16))
	ring(HOOK, 0.82, Vector3.BACK)
	block(HOOK + Vector3.UP * 1.35, Vector3(0.16, 1.45, 0.16), IRON)
	block(HOOK + Vector3.UP * 2, Vector3(5, 0.38, 0.4), OAK)
	drum(SIGNAL + Vector3.UP * 0.55, 0.44, 1.1, END)
	ring(SIGNAL + Vector3.UP * 1.16, 0.71, Vector3.UP)
	_fires = Node3D.new()
	add_child(_fires)
	_fires.visible = done("beacons")
	for i: int in 3:
		var post: Vector3 = SIGNAL + Vector3(i * 1.4 - 1.4, 0, -0.76)
		block(post + Vector3.UP * 0.9, Vector3(0.28, 1.8, 0.28), IRON)
		ring(post + Vector3.UP * 2.2, 0.55, Vector3.BACK)
		piece(Vector3(0.43, 0.56, 0.43), GLOW, post + Vector3.UP * 2.2, _fires)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.position = SIGNAL + Vector3.UP * 2.8
	glow.omni_range = 10
	glow.light_color = GLOW
	glow.light_energy = 6
	_fires.add_child(glow)
	lamp(HOOK, Color("ffe0af"), 8, 3)


func _visit_loft() -> void:
	if rescue(-2.0) or claw.is_busy():
		return
	if player.global_position.y > 4.5:
		if use(SIGNAL, "Light the lake beacons" if not done("beacons") else "Check beacons", 1.85):
			_fires.show()
			mark("beacons")
			say("Three amber lights mark the safe channel through the lake.", 5)
		if use(LOFT, "Lower yourself to the walkway", 1.8):
			player.reset_motion()
			player.global_position = QUAY + Vector3.UP * 0.05
			player.camera_rig.look_along(_gates[3] - QUAY)
			player.reset_physics_interpolation()
		return
	if use(_gates[3], "Ride down to the great wheel", 2.5):
		go(9)
	elif near(QUAY, 5.0) and (alignment(HOOK) > 0.8 or near(spawn, 1.8)):
		if sight(HOOK, "Hook the signal gallery"):
			fire(HOOK, LOFT)
	elif not near(QUAY, 5.0):
		for gate: Vector3 in _gates:
			if use(gate, "Check the gate", 3.8):
				say("The bridge is down. The lift still runs to the wheel.")
