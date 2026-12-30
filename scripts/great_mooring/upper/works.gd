extends "res://scripts/great_mooring/room.gd"
## Upper mill rooms share a service passage and a brake operated by the other twin.

const WATER: Color = Color("128e96")
const DOOR: Vector3 = Vector3(0, 0, -10.6)
const HALL: Vector3 = Vector3(0, 0, 10.6)
const SPLASH: Color = Color("86dae3")

var _deck_finishes: Dictionary[String, ShaderMaterial] = {}
var _entry_pitch: float
var _entry_zoom: float
var _entry_view: Vector3
var _threshold: MeshInstance3D
var _gate: MeshInstance3D
var _walking: bool = false
var _passage: Vector3
var _shutter: MeshInstance3D
var _bolts: Dictionary[String, MeshInstance3D] = {}


func _exit_tree() -> void:
	if _entry_view.z == 0.0 or not is_instance_valid(player):
		return
	var rig: CameraRig = player.camera_rig
	if not is_instance_valid(rig):
		return
	if is_equal_approx(rig.zoom, 5.24):
		rig.zoom = _entry_zoom
	rig.height = _entry_view.y
	rig._own_fov = _entry_view.z
	if is_equal_approx(rig.pitch, _entry_pitch):
		rig.pitch = _entry_view.x


func frame_workshop() -> void:
	if previous in [0, 2] or room_id == 5:
		var rig: CameraRig = player.camera_rig
		_entry_view = Vector3(rig.pitch, rig.height, rig._own_fov)
		_entry_zoom = rig.zoom
		rig.zoom = 5.24
		rig.height = 1.65 if room_id == 3 else 1.96
		_entry_pitch = deg_to_rad(-11.0 if room_id == 5 else -5.0)
		rig.pitch = _entry_pitch
		rig._own_fov = 55.0 if room_id == 3 else 51.0
		if room_id == 5:
			rig._own_fov = 54.0


func _dampen(mesh: MeshInstance3D, path: String) -> void:
	if path not in [MODEL_DECK, MODEL_CROSS_PLANK]:
		super._dampen(mesh, path)
		return
	if not _deck_finishes.has(path):
		var oak: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
		if not oak:
			return
		var paint: ShaderMaterial = Finish.surface(BOARD) as ShaderMaterial
		var finish: ShaderMaterial = ShaderMaterial.new()
		finish.shader = preload("res://shaders/great_mooring/sluice_deck.gdshader")
		finish.set_shader_parameter(&"plank", 1.0 if path == MODEL_CROSS_PLANK else 0.0)
		finish.set_shader_parameter(&"crossing", 1.0 if room_id == 5 else 0.0)
		finish.set_shader_parameter(&"spill", 1.0 if room_id == 3 else 0.0)
		finish.set_shader_parameter(&"paint", oak.albedo_texture)
		finish.set_shader_parameter(&"relief", oak.normal_texture)
		finish.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
		_deck_finishes[path] = finish
	mesh.material_override = _deck_finishes[path]


## Beams run along the upright timber's local Y axis.
func timber(a: Vector3, b: Vector3, width: float, depth: float, tint: Color) -> void:
	var axes: Basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	if not fit(MODEL_SPOKE, a.lerp(b, 0.5), Vector3(width, a.distance_to(b), depth), axes):
		span(a, b, width, depth, tint)


## Keep the collider continuous under the joins and the original top height.
func floorboards(centre: Vector3, width: float, length: float, rows: int) -> bool:
	var size: Vector3 = Vector3(width / 4.0, 0.12, length / rows)
	for row: int in rows:
		var count: int = 5 if room_id in [3, 4] and row % 2 == 1 else 4
		size.x = width / count
		for col: int in count:
			var x: float = (col + 0.5) * size.x - width * 0.5
			var z: float = (row + 0.5) * size.z - length * 0.5
			var turn: Basis = Basis(Vector3.UP, PI if (row + col) % 2 else 0.0)
			if not fit(MODEL_DECK, centre + Vector3(x, -0.06, z), size, turn):
				return false
	return true


func workshop() -> void:
	shell()
	# The fitted boards are bevelled. Keep the backing below their lowest point.
	barrier(Vector3.DOWN * 0.26, Vector3(22, 0.5, 24))
	block(Vector3.DOWN * 0.38, Vector3(22, 0.5, 24), END)
	if not floorboards(Vector3.ZERO, 22, 24, 8):
		for i: int in 48:
			block(Vector3(0, -0.04, (i - 23.5) * 0.5), Vector3(22, 0.08, 0.49), BOARD)
	for s: float in [-1.0, 1.0]:
		portal(s * 11.0)
		for i: int in 6:
			var beam: Vector3 = Vector3(s * 9.85, 0, i * 4 - 10)
			if (room_id == 3 and s > 0 or room_id == 4 and s < 0) and absf(beam.z) < 3:
				continue
			if not prop(MODEL_OAK, beam + Vector3.UP * 4, Vector3(4.4, 8, 4.4)):
				block(beam + Vector3.UP * 4, Vector3(0.6, 8, 0.6), OAK)
			footing(beam, 0.69)
			for y: float in [4.3, 7.48]:
				block(beam + Vector3.UP * y, Vector3(0.67, 0.32, 0.68), IRON)
				block(beam + Vector3(-s * 0.35, y, 0), Vector3.ONE * 0.11, GOLD)
			for cut: float in [-1.0, 1.0]:
				var at: Vector3 = beam + Vector3(-s * 0.04, 7.53, cut * 0.36)
				block(at, Vector3.ONE * 0.14, GOLD, Basis(Vector3.BACK, PI * 0.25))
			if beam.z < 7:
				var wall: Basis = Basis(Vector3.UP, -s * PI * 0.5)
				moss(beam + Vector3(-s * 0.34, 0.54, 0), 0.56, 0.48, wall)
				moss(beam + Vector3(-s * 0.34, 4.42, 0), 0.42, 0.54, wall)
			timber(beam + Vector3.UP * 4.3, beam + Vector3(-s * 2.9, 7.2, 0), 0.42, 0.42, OAK)
		for lane: float in [-1.0, 1.0]:
			block(Vector3(s * 4, 0, lane * 8.1), Vector3(0.08, 0.02, 7.5), BOARD)
	_threshold = piece(DOOR + Vector3(0, 1.95, -1.13), Vector3(3.6, 3.9, 0.18), GLOW)
	_threshold.visible = both()
	_gate = piece(DOOR + Vector3(0, 2, -0.82), Vector3(3.7, 4, 0.55), IRON)
	if fit(MODEL_GATE, Vector3.ZERO, Vector3(3.7, 4, 0.55), Basis.IDENTITY, _gate):
		_gate.mesh = null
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
	barrier(crown + Vector3.DOWN, Vector3(3.35, 2, 3.6))
	block(crown + Vector3.DOWN * 1.07, Vector3(3.35, 1.86, 3.6), STONE)
	if not fit(MODEL_DECK, crown - Vector3.UP * 0.055, Vector3(3.35, 0.16, 3.6)):
		block(crown, Vector3(3.35, 0.05, 3.6), BOARD)
	fit(MODEL_WALL, crown + Vector3(-1.6 * side, -1.09, 0), Vector3(3.62, 1.87, 0.21),
			Basis(Vector3.UP, -side * PI / 2))
	for end: float in [-1.0, 1.0]:
		var high: Vector3 = crown + Vector3.BACK * end * 1.8
		var low: Vector3 = high + Vector3(0, -2.05, end * 5.7)
		var slope: Basis = Basis(Vector3.RIGHT, end * atan2(2.05, 5.7))
		var length: float = high.distance_to(low)
		var centre: Vector3 = high.lerp(low, 0.5)
		# A single smooth collider under the treads avoids catching a foot on each board.
		barrier(centre - slope.y * 1.2, Vector3(3.35, 2.4, length), slope)
		var deck_size: Vector3 = Vector3(3.35, 0.17, length)
		var clad: Node3D = fit(MODEL_DECK, centre - slope.y * 0.085, deck_size, slope)
		for i: int in 14:
			var tread: Vector3 = high.lerp(low, (i + 0.5) / 14.0)
			if not clad:
				var size: Vector3 = Vector3(3.35, 0.17, length / 14.0 - 0.01)
				block(tread - slope.y * 0.085, size, BOARD, slope)
			var depth: float = maxf(tread.y - 0.18, 0.01)
			block(Vector3(tread.x, depth / 2, tread.z), Vector3(3.3, depth, 0.41), STONE)
		var edge: Vector3 = Vector3.RIGHT * side * 1.5
		var kerb: Vector3 = -edge + slope.y * 0.08
		var face: Basis = slope * Basis(Vector3.UP, -side * PI / 2)
		var fascia: Vector3 = centre - edge - slope.y * 1.22 - Vector3.RIGHT * side * 0.13
		for section: int in 3:
			var panel: Vector3 = fascia + slope.z * (section - 1) * length / 3.0
			fit(MODEL_WALL, panel, Vector3(length / 3.0, 2.14, 0.22), face)
		if not fit(MODEL_SPOKE, centre + kerb, Vector3(0.27, length, 0.17),
				slope * Basis(Vector3.RIGHT, PI / 2)):
			span(high + kerb, low + kerb, 0.27, 0.17, STONE)
		# Posts stay plumb while the two rails follow the incline.
		for fraction: float in [0.0, 0.5, 1.0]:
			var foot: Vector3 = high.lerp(low, fraction) + edge
			timber(foot, foot + Vector3.UP * 1.14, 0.17, 0.17, OAK)
		for h: float in [0.33, 1.01]:
			var offset: Vector3 = edge + Vector3.UP * h
			timber(high + offset, low + offset, 0.13, 0.12, OAK)
		var top: Vector3 = high - edge + Vector3.UP
		var guard: Vector3 = top - Vector3.BACK * end * 0.92 - Vector3.UP * 0.45
		if not fit(MODEL_RAIL, guard, Vector3(1.84, 1.06, 0.15), Basis(Vector3.UP, PI / 2)):
			span(top, top - Vector3.BACK * end * 1.84, 0.13, 0.11, OAK)
			block(top + Vector3.DOWN * 0.45, Vector3(0.15, 1.06, 0.15), END)
		var jamb: Vector3 = _passage + Vector3.BACK * end * 1.75
		timber(jamb, jamb + Vector3.UP * 4, 0.6, 0.46, END)
		_lamp(jamb + Vector3(-side * 0.5, 2.35, 0), 6)
		_lamp(low + edge + Vector3.UP * 1.3, 5)
	# The door is an interaction. Stop the orbit camera inside the frame.
	barrier(_passage + Vector3.UP * 2.0, Vector3(0.7, 5.0, 4.15))
	var cap: Vector3 = _passage + Vector3.UP * 3.9
	timber(cap + Vector3.FORWARD * 2.08, cap + Vector3.BACK * 2.08, 0.6, 0.56, OAK)
	block(_passage + Vector3(side * 0.29, 1.8, 0), Vector3(0.14, 3.6, 3.1), Color("0d1a18"))
	_shutter = piece(_passage + Vector3.UP * 1.8, Vector3(0.17, 3.6, 3.1), IRON)
	var across: Basis = Basis(Vector3.UP, -side * PI / 2)
	if fit(MODEL_GATE, Vector3.ZERO, Vector3(3.1, 3.6, 0.17), across, _shutter):
		_shutter.mesh = null
	else:
		for h: float in [-1.51, 0.0, 1.51]:
			fix_to(_shutter, Vector3(-side * 0.094, h, 0), Vector3(0.09, 0.21, 3.14), END)
			for z: float in [-1.32, 1.32]:
				fix_to(_shutter, Vector3(-side * 0.15, h, z), Vector3.ONE * 0.09, GOLD)
	if done("sluices") or done("balance"):
		_shutter.position.y += 3.8
	if previous == 7 - room_id:
		spawn = crown + Vector3.UP * 0.05
		look = Vector3(8.65 * side, 0, 7.5)


func shell() -> void:
	for side: float in [-1.0, 1.0]:
		block(Vector3(11.4 * side, 0, 0), Vector3(1, 28, 25), DARK, Basis.IDENTITY, true)
		block(Vector3(0, 0, 12.4 * side), Vector3(22, 28, 1), DARK, Basis.IDENTITY, true)
		# Wall panels stop behind the jambs so the recessed openings stay dark.
		for x: float in [-1.0, 1.0]:
			var wall_at: Vector3 = Vector3(x * 6.54, 4.2, side * 11.9)
			var across: Basis = Basis(Vector3.UP, PI if side > 0 else 0.0)
			fit(MODEL_WALL, wall_at, Vector3(8.9, 8.6, 0.65), across)
		var above: Vector3 = Vector3(0, 6.51, side * 11.9)
		fit(MODEL_WALL, above, Vector3(4.25, 4.16, 0.66), Basis(Vector3.UP, PI if side > 0 else 0.0))
		for i: int in 3:
			var wall_at: Vector3 = Vector3(side * 10.91, 4.2, (i - 1) * 8.0)
			fit(MODEL_WALL, wall_at, Vector3(8.1, 8.6, 0.64), Basis(Vector3.UP, -side * PI / 2))
		for i: int in 5:
			block(Vector3(side * 10.8, 2, i * 5 - 10), Vector3(0.6, 13, 1.7), STONE)
	if room_id != 5:
		for z: int in range(-10, 11, 4):
			timber(Vector3(-11, 7.5, z), Vector3(11, 7.5, z), 0.6, 0.6, END)
	block(Vector3.UP * 10, Vector3(24, 1, 26), DARK)
	lamp(Vector3(0, 6, 2), Color("a7d9ff"), 23.0, 3.6)


func portal(z: float) -> void:
	var facing: float = -signf(z)
	for s: float in [-1.0, 1.0]:
		var post: Vector3 = Vector3(s * 2.18, 0, z)
		if not fit(MODEL_OAK, post + Vector3.UP * 2.25, Vector3(0.66, 4.5, 0.6)):
			block(post + Vector3.UP * 2.25, Vector3(0.66, 4.5, 0.6), END)
		_lamp(post + Vector3(0, 2.4, facing * 0.55), 7.5)
		timber(post + Vector3.UP * 3, post + Vector3(-s * 1.3, 4.4, 0), 0.27, 0.28, BOARD)
	timber(Vector3(-2.8, 4.5, z), Vector3(2.8, 4.5, z), 0.46, 0.75, OAK)
	if linked_entrance:
		return
	block(Vector3(0, 2.1, z - facing * 0.8), Vector3(3.85, 4.3, 0.14), Color("0c1615"))
	if fit(MODEL_DECK, Vector3(0, -0.04, z + facing * 0.9), Vector3(3.78, 0.14, 2.35)):
		return
	for i: int in 4:
		block(Vector3(0, 0, z + facing * i * 0.6), Vector3(3.78, 0.06, 0.55), BOARD)


func piece(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	shape.material = coating(tint)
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


func footing(at: Vector3, width: float) -> void:
	block(at + Vector3.UP * 0.28, Vector3(width, 0.56, width), STONE)
	block(at + Vector3.UP * 0.54, Vector3(width + 0.025, 0.08, width + 0.025), IRON)
	block(at + Vector3(0, 0.295, width * 0.5), Vector3.ONE * 0.088, GOLD)


## Details on moving parts inherit the puzzle animation from their parent.
func fix_to(holder: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var detail: MeshInstance3D = piece(at, size, tint)
	detail.reparent(holder, false)
	return detail


func handwheel(hub: Vector3, radius: float, pedestal: String = "") -> MeshInstance3D:
	var foot: Vector3 = hub - Vector3(0, 1, 0.34)
	if pedestal.is_empty() or not fit(pedestal, foot + Vector3.UP * 0.58, Vector3(0.61, 1.16, 0.55)):
		drum(foot + Vector3.UP * 0.44, 0.23, 0.88, END)
		drum(foot + Vector3.UP * 0.08, 0.32, 0.16, IRON)
		drum(foot + Vector3.UP * 0.18, 0.29, 0.055, GOLD)
		drum(foot + Vector3.UP * 0.82, 0.26, 0.12, IRON)
	drum(hub - Vector3.BACK * 0.24, 0.155, 0.62, IRON, Vector3.BACK)
	drum(hub + Vector3.BACK * 0.066, 0.13, 0.1, GOLD, Vector3.BACK)
	drum(hub + Vector3.BACK * 0.128, 0.082, 0.037, IRON, Vector3.BACK)
	var handle: MeshInstance3D = MeshInstance3D.new()
	handle.position = hub
	if prop(MODEL_VALVE, Vector3.ZERO, Vector3.ONE * radius * 2, -PI / 2, handle):
		add_child(handle)
		return handle
	handle.free()
	var hoop: TorusMesh = TorusMesh.new()
	hoop.outer_radius = radius
	hoop.inner_radius = radius - 0.102
	hoop.rings = 32
	hoop.ring_segments = 10
	hoop.material = Finish.surface(GOLD, false)
	var rim: MeshInstance3D = MeshInstance3D.new()
	rim.mesh = hoop
	rim.position = hub
	rim.rotation.x = PI * 0.5
	add_child(rim)
	var spoke: MeshInstance3D = piece(hub, Vector3(radius * 1.91, 0.075, 0.08), GOLD)
	fix_to(spoke, Vector3.ZERO, Vector3(0.075, radius * 1.91, 0.08), GOLD)
	fix_to(spoke, Vector3(radius - 0.05, 0, 0.067), Vector3(0.095, 0.095, 0.16), END)
	return spoke
