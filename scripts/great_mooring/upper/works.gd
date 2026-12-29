extends "res://scripts/great_mooring/room.gd"
## Upper mill rooms share a service passage and a brake operated by the other twin.

const WATER: Color = Color("128e96")
const DOOR: Vector3 = Vector3(0, 0, -10.6)
const HALL: Vector3 = Vector3(0, 0, 10.6)
const SPLASH: Color = Color("86dae3")

var _threshold: MeshInstance3D
var _gate: MeshInstance3D
var _walking: bool = false
var _passage: Vector3
var _shutter: MeshInstance3D
var _bolts: Dictionary[String, MeshInstance3D] = {}


func workshop() -> void:
	shell()
	block(Vector3.DOWN * 0.26, Vector3(22, 0.5, 24), DARK, Basis.IDENTITY, true)
	for i: int in 48:
		block(Vector3(0, -0.04, (i - 23.5) * 0.5), Vector3(22, 0.08, 0.478), OAK)
	for s: float in [-1.0, 1.0]:
		portal(s * 11.0)
		for i: int in 6:
			var beam: Vector3 = Vector3(s * 9.85, 0, i * 4 - 10)
			if (room_id == 3 and s > 0 or room_id == 4 and s < 0) and absf(beam.z) < 3:
				continue
			block(beam + Vector3.UP * 4, Vector3(0.6, 8, 0.6), END)
			span(beam + Vector3.UP * 4.3, beam + Vector3(-s * 2.9, 7.2, 0), 0.42, 0.42, OAK)
		for lane: float in [-1.0, 1.0]:
			block(Vector3(s * 4, 0, lane * 8.1), Vector3(0.08, 0.02, 7.5), BOARD)
	_threshold = piece(DOOR + Vector3(0, 1.95, -1.13), Vector3(3.6, 3.9, 0.18), GLOW)
	_threshold.visible = both()
	_gate = piece(DOOR + Vector3(0, 2, -0.82), Vector3(3.7, 4, 0.55), IRON)
	for key: String in ["sluices", "balance"]:
		var side: float = -1.0 if key == "sluices" else 1.0
		var x: float = side * (3.1 if done(key) else 1.45)
		var bolt: Vector3 = DOOR + Vector3(x, 2.8 if side > 0 else 1.6, -0.13)
		_bolts[key] = piece(bolt, Vector3(2.6, 0.35, 0.2), GOLD if side > 0 else SPLASH)
	if both():
		_gate.position.y = 6
	_service_walk()
	if previous == 5:
		spawn.z = -8


## Both approaches climb to the same landing. This keeps the aisle open
## all the way to the bridge even when the side shutter is still down.
func _service_walk() -> void:
	var side: float = 1.0 if room_id == 3 else -1.0
	var crown: Vector3 = Vector3(8.65 * side, 2, 0)
	_passage = crown + Vector3.RIGHT * side * 1.58
	block(crown + Vector3.DOWN, Vector3(3.35, 2, 3.6), END, Basis.IDENTITY, true)
	block(crown, Vector3(3.35, 0.05, 3.6), BOARD)
	for end: float in [-1.0, 1.0]:
		var high: Vector3 = crown + Vector3.BACK * end * 1.8
		var low: Vector3 = high + Vector3(0, -2.05, end * 5.7)
		var slope: Basis = Basis(Vector3.RIGHT, end * atan2(2.05, 5.7))
		var length: float = high.distance_to(low)
		var centre: Vector3 = high.lerp(low, 0.5)
		# A single smooth collider under the treads avoids catching a foot on each board.
		barrier(centre - slope.y * 1.2, Vector3(3.35, 2.4, length), slope)
		for i: int in 14:
			var tread: Vector3 = high.lerp(low, (i + 0.5) / 14.0)
			block(tread - slope.y * 0.085, Vector3(3.35, 0.17, length / 14.0 - 0.01), BOARD, slope)
			var depth: float = maxf(tread.y - 0.14, 0.05)
			block(Vector3(tread.x, depth / 2, tread.z), Vector3(3.3, depth, 0.41), END)
		var edge: Vector3 = Vector3.RIGHT * side * 1.5
		span(high + edge + Vector3.UP, low + edge + Vector3.UP, 0.14, 0.14, END)
		for fraction: float in [0.0, 0.5, 1.0]:
			block(high.lerp(low, fraction) + edge + Vector3.UP * 0.5, Vector3(0.2, 1.1, 0.2), END)
		var jamb: Vector3 = _passage + Vector3.BACK * end * 1.75
		block(jamb + Vector3.UP * 1.9, Vector3(0.6, 4.0, 0.46), END)
		_lamp(jamb + Vector3(-side * 0.5, 2.35, 0), 6)
		_lamp(low + edge + Vector3.UP * 1.3, 5)
	# The door is an interaction. Stop the orbit camera inside the frame.
	barrier(_passage + Vector3.UP * 2.0, Vector3(0.7, 5.0, 4.15))
	block(_passage + Vector3.UP * 3.9, Vector3(0.6, 0.56, 4.15), OAK)
	block(_passage + Vector3(side * 0.29, 1.8, 0), Vector3(0.14, 3.6, 3.1), Color("14232d"))
	_shutter = piece(_passage + Vector3.UP * 1.8, Vector3(0.17, 3.6, 3.1), IRON)
	if done("sluices") or done("balance"):
		_shutter.position.y += 3.8
	if previous == 7 - room_id:
		spawn = crown + Vector3.UP * 0.05
		look = Vector3(8.65 * side, 0, 7.5)


func shell() -> void:
	for side: float in [-1.0, 1.0]:
		block(Vector3(11.4 * side, 0, 0), Vector3(1, 28, 25), DARK, Basis.IDENTITY, true)
		block(Vector3(0, 0, 12.4 * side), Vector3(22, 28, 1), DARK, Basis.IDENTITY, true)
		for i: int in 5:
			block(Vector3(side * 10.8, 2, i * 5 - 10), Vector3(0.6, 13, 1.7), STONE)
	for z: int in range(-10, 11, 4):
		block(Vector3(0, 7.5, z), Vector3(22, 0.6, 0.6), END)
	block(Vector3.UP * 10, Vector3(24, 1, 26), DARK)
	lamp(Vector3(0, 6, 2), Color("a7d9ff"), 23.0, 3.6)


func portal(z: float) -> void:
	var facing: float = -signf(z)
	for s: float in [-1.0, 1.0]:
		var post: Vector3 = Vector3(s * 2.18, 0, z)
		block(post + Vector3.UP * 2.25, Vector3(0.66, 4.5, 0.6), END)
		_lamp(post + Vector3(0, 2.4, facing * 0.55), 7.5)
		span(post + Vector3.UP * 3, post + Vector3(-s * 1.3, 4.4, 0), 0.27, 0.28, BOARD)
	block(Vector3(0, 4.5, z), Vector3(5.6, 0.46, 0.75), OAK)
	block(Vector3(0, 2.1, z - facing * 0.8), Vector3(3.85, 4.3, 0.14), Color("131b26"))
	for i: int in 4:
		block(Vector3(0, 0, z + facing * i * 0.6), Vector3(3.78, 0.06, 0.55), BOARD)


func piece(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	var finish: StandardMaterial3D = StandardMaterial3D.new()
	finish.albedo_color = tint
	if tint == WATER or tint == GLOW:
		finish.emission_enabled = true
		finish.emission = tint
	shape.material = finish
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = shape
	view.position = at
	add_child(view)
	return view


func send_clem(point: Vector3) -> void:
	follow = false
	var walker: GroundWalker = clem.get_node(^"Walker") as GroundWalker
	walker.stop()
	walker.speed = 4.5
	walker.walk_via(PackedVector3Array([point]), Vector3.FORWARD)
	(clem.get_node(^"Animator") as CrewAnimator).direct(&"Jog_Fwd", &"loop")
	_walking = true


func check_clem() -> void:
	if _walking and not (clem.get_node(^"Walker") as GroundWalker).is_walking:
		(clem.get_node(^"Animator") as CrewAnimator).release_pose()
		_walking = false


func both() -> bool:
	return done("sluices") and done("balance")


func exits() -> void:
	var open: bool = done("balance") or done("sluices")
	var destination: String = "Counterweights" if room_id == 3 else "Sluice gates"
	if use(_passage, destination if open else "Examine shutter", 2.15):
		if open:
			go(7 - room_id)
		else:
			say("The shutter is connected to the mechanism below.")
	elif use(HALL, "Mill Hall", 2.55):
		go(2)
	elif use(DOOR, "Bridge" if both() else "Inspect bolts", 2.55):
		if both():
			go(5)
		elif not done("balance") and not done("sluices"):
			say("Two bolts. One bears a wave, the other a pair of scales.")
		elif not done("balance"):
			say("Still bolted on the counterweight side.")
		else:
			say("Still bolted on the sluice side.")


func release_bolt(key: String) -> void:
	mark(key)
	follow = true
	var end_x: float = 3.1 if key == "balance" else -3.1
	create_tween().tween_property(_bolts[key], "position:x", end_x, 0.38)
	if not both():
		create_tween().tween_property(_shutter, "position:y", 7.6, 1.1)
	if both():
		_threshold.show()
		create_tween().tween_property(_gate, "position:y", 6.0, 1.2)
		if room_id == 3:
			say("The bridge door is glowing behind the streams. Go around either end.", 6)
		else:
			say("The bridge door is glowing beyond the weights.", 6)
	elif key == "balance":
		say("The catch holds. The ramp on the left leads to the sluices.")
	else:
		say("The water is running. The ramp on the right leads to the weights.")
