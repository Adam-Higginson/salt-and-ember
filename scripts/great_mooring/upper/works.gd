extends "res://scripts/great_mooring/room.gd"
## Upper mill rooms share a service passage and a brake operated by the other twin.

const WATER: Color = Color("128e96")
const DOOR: Vector3 = Vector3(0, 0, -10.6)
const HALL: Vector3 = Vector3(0, 0, 10.6)
const SPLASH: Color = Color("86dae3")

var _gate: MeshInstance3D
var _walking: bool = false


func workshop() -> void:
	shell()
	block(Vector3.DOWN * 0.26, Vector3(22, 0.5, 24), DARK, Basis.IDENTITY, true)
	for i: int in 48:
		block(Vector3(0, -0.04, (i - 23.5) * 0.5), Vector3(22, 0.08, 0.478), OAK)
	for s: float in [-1.0, 1.0]:
		portal(s * 11.0)
		for i: int in 6:
			var beam: Vector3 = Vector3(s * 9.85, 0, i * 4 - 10)
			block(beam + Vector3.UP * 4, Vector3(0.6, 8, 0.6), END)
			span(beam + Vector3.UP * 4.3, beam + Vector3(-s * 2.9, 7.2, 0), 0.42, 0.42, OAK)
		for lane: float in [-1.0, 1.0]:
			block(Vector3(s * 4, 0, lane * 8.1), Vector3(0.08, 0.02, 7.5), BOARD)
	_gate = piece(DOOR + Vector3(0, 2, -0.82), Vector3(3.7, 4, 0.55), IRON)
	if both():
		_gate.position.y = 6
	if previous == 5:
		spawn.z = -8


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
	if use(HALL, "Mill Hall", 2.55):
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
	if both():
		create_tween().tween_property(_gate, "position:y", 6.0, 1.2)
		say("The wheel is turning! The bridge passage is open.")
	elif key == "balance":
		say("The catch holds. Back to Mill Hall to get the water running.")
	else:
		say("Water is flowing. The counterweights in the other wing are still stuck.")
