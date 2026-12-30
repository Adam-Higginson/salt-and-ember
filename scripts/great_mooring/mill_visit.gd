extends "res://scripts/great_mooring/cistern/chamber.gd"

const Wheel = preload("res://scripts/great_mooring/wheel.gd")
const HALL: PackedScene = preload("res://scenes/prototype/great_mooring/rooms/02_mill_hall.tscn")
const LOFT: Vector3 = Vector3(11.4, 5.5, 8.4)
const SIGNAL: Vector3 = Vector3(11.8, 5.5, 5.1)
const QUAY: Vector3 = Vector3(6.75, 0, 11.69)
const HOOK: Vector3 = LOFT + Vector3.UP * 2.4
const ENTRY_ZOOM: float = 5.16
const ENTRY_PITCH: float = 4.75

var _framed: bool = false
var _old_view: Vector3
var _old_lens: float
var _fires: Node3D
var _gates: Array[Vector3] = []


func build() -> void:
	var hall: Node3D = HALL.instantiate() as Node3D
	hall.get_node(^"Masonry").set(&"open_entrance", linked_entrance)
	hall.get_node(^"Walkway").set(&"open_entrance", linked_entrance)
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
	lamp(Vector3(0.74, 1.55, 16.94), Color("ffb553"), 3.6, 1.2)
	if _solo():
		look = HOOK
	var wheel: Wheel = hall.get_node("GreatWaterwheel") as Wheel
	wheel.restored_preview = done("restored") or (done("sluices") and done("balance"))
	if done("sluices"):
		_feed_wheel(wheel)
	if done("restored"):
		lamp(Vector3(0, 3.5, 24), Color("ffe0a0"), 11, 6)


func _feed_wheel(wheel: Wheel) -> void:
	# Keep the stream on the outside of the rim as the buckets pass through it.
	var stream: Color = Color("128e96")
	block(Vector3(-10.4, 15.76, -1.5), Vector3(22, 0.24, 2.74), stream)
	for i: int in 10:
		var offset: float = (i - 4.5) * 0.27
		var lip: Vector3 = Vector3(0.53, 15.75, -1.5 + offset)
		var angle: float = 0.31 + 0.025 * sin(i * 2.8)
		var contact: Vector3 = wheel.transform * Vector3(
				10.35 * sin(angle), 10.35 * cos(angle), offset - 0.42)
		var last: Vector3 = lip
		for j: int in range(1, 7):
			var t: float = j / 6.0
			var flow: Vector3 = lip.lerp(contact, t)
			flow.y = lerpf(lip.y, contact.y, t * t)
			span(last, flow, 0.31, 0.16, stream)
			last = flow


func _exit_tree() -> void:
	release_view()


func release_view() -> void:
	if not _framed or not is_instance_valid(player):
		return
	var rig: CameraRig = player.camera_rig
	if not is_instance_valid(rig):
		return
	_framed = false
	rig._own_fov = _old_lens
	rig.height = _old_view.y
	if is_equal_approx(rig.zoom, ENTRY_ZOOM):
		rig.zoom = _old_view.z
	if is_equal_approx(rig.pitch, deg_to_rad(ENTRY_PITCH)):
		rig.pitch = _old_view.x


func arrived() -> void:
	# Let the player orbit immediately. Only frame the first approach from the falls.
	if previous in [0, 1] and not done("restored") and not _solo():
		var rig: CameraRig = player.camera_rig
		_old_view = Vector3(rig.pitch, rig.height, rig.zoom)
		_framed = true
		_old_lens = rig._own_fov
		rig._own_fov = 62.5
		rig.height = 2.24
		rig.pitch = deg_to_rad(ENTRY_PITCH)
		rig.zoom = ENTRY_ZOOM
	announce()


func announce() -> void:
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
	if not linked_entrance and use(_gates[0], "Behind the waterfall", 3.0):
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
		if not fit(MODEL_RAIL, edge + Vector3.UP * 0.5, Vector3(5.0, 1.14, 0.22),
				Basis(Vector3.UP, PI / 2.0)):
			span(edge + Vector3(0, 1, -2.5), edge + Vector3(0, 1, 2.5), 0.15, 0.15, OAK)
			for dz: float in [-2.4, 0, 2.4]:
				block(edge + Vector3(0, 0.5, dz), Vector3(0.18, 1.2, 0.18), END)
			span(edge + Vector3(0, 0.52, -2.5), edge + Vector3(0, 0.52, 2.5), 0.1, 0.1, END)
			span(edge + Vector3(0, -0.48, -2.45), edge + Vector3(0, -0.48, 2.45), 0.3, 0.36, OAK)
			for dz: float in [-2.32, 2.32]:
				block(edge + Vector3(0, 0.96, dz), Vector3(0.22, 0.09, 0.24), IRON)
		fit(MODEL_SPOKE, edge + Vector3.DOWN * 0.37, Vector3(0.29, 5.2, 0.4),
				Basis(Vector3.RIGHT, PI / 2.0))
		barrier(edge + Vector3.UP, Vector3(0.12, 2, 5))
		block(edge + Vector3(0, 5, -2.4), Vector3(0.24, 10, 0.24), IRON)
	barrier(Vector3(11.7, 6.5, 4.23), Vector3(4.6, 2, 0.16))
	forged_ring(HOOK, 0.82, Vector3.BACK)
	block(HOOK + Vector3.UP * 1.35, Vector3(0.16, 1.45, 0.16), IRON)
	var jib: Vector3 = HOOK + Vector3.UP * 2
	if not fit(MODEL_SPOKE, jib, Vector3(0.42, 5.2, 0.46), Basis(Vector3.BACK, PI / 2.0)):
		block(jib, Vector3(5, 0.38, 0.4), OAK)
	for side: float in [-1, 1]:
		var anchor: Vector3 = jib + Vector3(side * 2.2, 0, 0)
		fit(MODEL_SPOKE, anchor + Vector3(0, 0, -1.96), Vector3(0.32, 4.1, 0.36),
				Basis(Vector3.RIGHT, PI / 2.0))
		drum(anchor + Vector3.UP * 3.8, 0.048, 7.6, IRON)
	drum(SIGNAL + Vector3.UP * 0.55, 0.44, 1.1, END)
	forged_ring(SIGNAL + Vector3.UP * 1.16, 0.71, Vector3.UP)
	_fires = Node3D.new()
	add_child(_fires)
	_fires.visible = done("beacons")
	for i: int in 3:
		var post: Vector3 = SIGNAL + Vector3(i * 1.4 - 1.4, 0, -0.76)
		block(post + Vector3.UP * 0.9, Vector3(0.28, 1.8, 0.28), IRON)
		forged_ring(post + Vector3.UP * 2.2, 0.55, Vector3.BACK)
		piece(Vector3(0.43, 0.56, 0.43), GLOW, post + Vector3.UP * 2.2, _fires)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.position = SIGNAL + Vector3.UP * 2.8
	glow.omni_range = 10
	glow.light_color = GLOW
	glow.light_energy = 6
	_fires.add_child(glow)
	lamp(HOOK, Color("ffe0af"), 8, 0.95)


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
