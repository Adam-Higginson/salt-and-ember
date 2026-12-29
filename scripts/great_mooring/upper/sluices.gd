extends "res://scripts/great_mooring/upper/works.gd"
## Three linked gates. Each handwheel swaps its own catch and each neighbour's.
## With the brake held there is no timer. Turning twice always undoes a mistake.

const BRAKE: Vector3 = Vector3(0, 0, 3.3)
# Keep the recessed brass face above its fixed iron surround when pressed.
const PRESSED_Y: float = -0.026
const LINK: Array[int] = [3, 7, 6]
const FULL: int = 7

var _boards: ShaderMaterial
var _entry_zoom: float
var _entry_view: Vector3
var _flow: int = 2
var _shutters: Array[MeshInstance3D] = []
var _falls: Array[MeshInstance3D] = []
var _wheels: Array[MeshInstance3D] = []
var _brake: MeshInstance3D
var _held: bool = false


func build() -> void:
	workshop()
	# Leave enough space behind the twins for the camera to clear the entrance lintel.
	if previous in [0, 2]:
		spawn.z = 5.88
	for side: float in [-1.0, 1.0]:
		_lamp(Vector3(side * 9.42, 2.65, 5.85), 7.0)
		lamp(Vector3(side * 5.6, 1.68, -2.1), Color("ffac59"), 7.4, 0.75)
	if done("sluices"):
		_flow = FULL
		_held = true
	_brake = piece(BRAKE, Vector3(2.5, 0.14, 1.7), GOLD)
	if _held:
		_brake.position.y = PRESSED_Y
	if fit(MODEL_PLATE, Vector3.ZERO, Vector3(2.5, 0.14, 1.7), Basis.IDENTITY, _brake):
		_brake.mesh = null
	else:
		for s: float in [-1.0, 1.0]:
			fix_to(_brake, Vector3(0.97 * s, 0.072, 0), Vector3(0.11, 0.025, 1.4), IRON)
			for z: float in [-0.75, 0.75]:
				fix_to(_brake, Vector3(1.14 * s, 0.076, z), Vector3(0.067, 0.03, 0.067), END)
	block(BRAKE + Vector3.DOWN * 0.025, Vector3(2.61, 0.064, 1.81), IRON)
	_headworks()
	for i: int in 3:
		var hub: Vector3 = _hub(i)
		_wheels.append(handwheel(hub + Vector3.BACK * 0.24, 0.49, MODEL_SLUICE_STAND))
		_gate_bay(hub.x)
		for side: float in [-1.0, 1.0]:
			var linked: float = hub.x + side * 3.85
			if absf(linked) < 5.0:
				span(hub + Vector3.UP * 0.25, Vector3(linked, 3.35, -2.84), 0.031, 0.031, GOLD)
		span(hub, Vector3(hub.x, 3.35, -2.84), 0.036, 0.036, GOLD)
		lamp(Vector3(hub.x, 3.3, -0.5), SPLASH, 5, 0.82)
	_sync(false)


func _dampen(mesh: MeshInstance3D, path: String) -> void:
	if path != MODEL_DECK:
		super._dampen(mesh, path)
		return
	if not _boards:
		var oak: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
		if not oak:
			return
		var paint: ShaderMaterial = Finish.surface(BOARD) as ShaderMaterial
		_boards = ShaderMaterial.new()
		_boards.shader = preload("res://shaders/great_mooring/sluice_deck.gdshader")
		_boards.set_shader_parameter(&"paint", oak.albedo_texture)
		_boards.set_shader_parameter(&"relief", oak.normal_texture)
		_boards.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
	mesh.material_override = _boards


func _headworks() -> void:
	block(Vector3(0, 5.33, -3.97), Vector3(11.52, 0.25, 2.48), END)
	block(Vector3(0, 0.115, -3.9), Vector3(11.56, 0.25, 2.65), WATER)
	# Back the inlets with a dark wet stone race, including the gaps beside the sheet.
	fit(MODEL_WALL, Vector3(0, 2.5, -4.92), Vector3(11.4, 5.2, 0.45))
	barrier(Vector3(0, 3.1, -3.9), Vector3(11, 6.2, 2.75))
	for i: int in 12:
		var edge: Vector3 = Vector3(i - 5.5, 0.121, -2.55)
		if not fit(MODEL_SLAB, edge, Vector3(1, 0.27, 0.32)):
			block(edge, Vector3(0.99, 0.27, 0.28), STONE)
		if i % 3 == 0:
			moss(edge + Vector3(0, 0.13, 0.14), 0.67, 0.24)
	for side: float in [-1.0, 1.0]:
		var outer: Vector3 = Vector3(side * 5.54, 0, -3.86)
		timber(outer, outer + Vector3.UP * 6.16, 0.58, 0.62, OAK)
		footing(outer, 0.72)
		_lamp(outer + Vector3(side * 0.21, 2.63, 1.44), 7.1, 0.78)
		timber(outer + Vector3.UP * 3.6, outer + Vector3(-side * 1.55, 5.15, 0), 0.19, 0.24, OAK)
		block(outer + Vector3(0, 5.92, 0.35), Vector3(0.74, 0.52, 0.18), IRON)
		block(outer + Vector3(0, 5.92, 0.46), Vector3.ONE * 0.13, GOLD)
		for lane: float in [1.925, 5.775]:
			var upright: Vector3 = Vector3(side * lane, 0, -3.1)
			var mid: Vector3 = upright + Vector3.UP * 2.6
			if not fit(MODEL_OAK, mid, Vector3(0.5, 5.2, 0.54)):
				block(upright + Vector3.UP * 2.6, Vector3(0.43, 5.2, 0.5), END)
				block(upright + Vector3(0, 2.73, 0.25), Vector3(0.29, 4.63, 0.065), OAK)
			footing(upright, 0.56)
			if lane < 2.0:
				_lamp(upright + Vector3(0, 2.61, 0.42), 2.95, 0.5)
			block(upright + Vector3(0, 5.04, 0.6), Vector3.ONE * 0.21, IRON)
			block(upright + Vector3(0, 5.04, 0.72), Vector3.ONE * 0.098, GOLD)
	if not fit(MODEL_SLUICE_HEADER, Vector3(0, 5.92, -3.85), Vector3(13.4, 0.54, 0.59)):
		timber(Vector3(-6.7, 5.92, -3.85), Vector3(6.7, 5.92, -3.85), 0.52, 0.59, OAK)
	if not fit(MODEL_SLUICE_HEADER, Vector3(0, 5.04, -2.76), Vector3(12.72, 0.48, 0.4)):
		timber(Vector3(-6.36, 5.04, -2.76), Vector3(6.36, 5.04, -2.76), 0.48, 0.4, OAK)


func _gate_bay(x: float) -> void:
	var fall: MeshInstance3D = piece(Vector3(x, 2.28, -4.02),
			Vector3(3.03, 4.28, 0.48), Color("57c8df"))
	var sheet: ShaderMaterial = ShaderMaterial.new()
	sheet.shader = preload("res://shaders/great_mooring/sluice_sheet.gdshader")
	var paint: ShaderMaterial = Finish.surface(BOARD) as ShaderMaterial
	sheet.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
	fall.material_override = sheet
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_falls.append(fall)
	# The fan of foam follows the opening, growing with its parent sheet.
	var fan: MeshInstance3D = MeshInstance3D.new()
	var surface: PlaneMesh = PlaneMesh.new()
	surface.size = Vector2(3.35, 1.26)
	fan.mesh = surface
	fan.position = Vector3(0, -2.018, 0.77)
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var froth: ShaderMaterial = sheet.duplicate() as ShaderMaterial
	froth.set_shader_parameter(&"pool", true)
	fan.material_override = froth
	fall.add_child(fan)
	var gate: MeshInstance3D = piece(Vector3(x, 4.05, -3.01),
			Vector3(2.78, 1.26, 0.18), Color("807560"))
	var canvas: ShaderMaterial = ShaderMaterial.new()
	canvas.shader = preload("res://shaders/great_mooring/sluice_apron.gdshader")
	canvas.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
	gate.material_override = canvas
	_shutters.append(gate)
	# The lower oak boards go up behind the lintel when the sluice opens.
	# Keep the roller and its collapsing apron separate from the timber leaf.
	var offset: Vector3 = Vector3(0, -2.23, -0.23)
	var size: Vector3 = Vector3(3.23, 3.26, 0.28)
	if not fit(MODEL_SLUICE_LEAF, offset, size, Basis.IDENTITY, gate) and not fit(
			MODEL_GATE, offset, size, Basis.IDENTITY, gate):
		for i: int in 8:
			fix_to(gate, Vector3(0, -0.835 - 0.406 * i, -0.23), Vector3(3.23, 0.4, 0.2), END)
		for side: float in [-1.0, 1.0]:
			fix_to(gate, Vector3(side * 1.44, -2.23, -0.105), Vector3(0.13, 3.26, 0.1), IRON)
	if not fit(MODEL_SLUICE_ROLLER, Vector3(x, 4.64, -3.01), Vector3(3.12, 0.29, 0.3)):
		for side: float in [-1.0, 1.0]:
			drum(Vector3(x + side * 1.36, 4.64, -3.01), 0.155, 0.17, IRON, Vector3.RIGHT)
		drum(Vector3(x, 4.64, -3.01), 0.119, 3.01, GOLD, Vector3.RIGHT)
	# The fixed guide holds the cable junction even with the shutter raised.
	drum(Vector3(x, 4.08, -2.85), 0.026, 1.46, IRON)
	block(Vector3(x, 3.35, -2.85), Vector3(0.33, 0.29, 0.12), GOLD)
	drum(Vector3(x, 3.35, -2.76), 0.094, 0.1, IRON, Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		block(Vector3(x + side * 1.61, 2.44, -3.36), Vector3(0.16, 4.68, 0.44), IRON)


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
	if is_equal_approx(rig.pitch, deg_to_rad(-5.0)):
		rig.pitch = _entry_view.x


func arrived() -> void:
	if previous in [0, 2]:
		var rig: CameraRig = player.camera_rig
		_entry_view = Vector3(rig.pitch, rig.height, rig._own_fov)
		_entry_zoom = rig.zoom
		rig.zoom = 5.24
		rig.height = 1.65
		rig.pitch = deg_to_rad(-5.0)
		rig._own_fov = 55.0
	if not done("sluices"):
		say("Get all three streams running. Someone needs to hold the brass brake.", 5)


func tick(_delta: float) -> void:
	exits()
	check_clem()
	if done("sluices"):
		return
	if follow and use(BRAKE, "Ask Clem to hold the brake"):
		send_clem(BRAKE)
	if not follow and not _held and clem.global_position.distance_to(BRAKE) < 0.5:
		_held = true
		create_tween().tween_property(_brake, "position:y", PRESSED_Y, 0.18)
		say("The wheels are free. Each cable leads to a gate.")
	for i: int in 3:
		if use(_hub(i) + Vector3.DOWN, "Turn linked gates", 2.35):
			if not _held:
				say("Locked. Clem could stand on the brass brake.")
				return
			_flow ^= LINK[i]
			_sync(true)
			if _flow == FULL:
				release_bolt("sluices")
			return


func _hub(i: int) -> Vector3:
	return Vector3(3.85 * (i - 1), 1.0, -1.9)


func _sync(animate: bool) -> void:
	for i: int in 3:
		var flowing: bool = bool(_flow & (1 << i))
		var height: float = 4.85 if flowing else 4.05
		var length: float = 0.14 if flowing else 1.0
		var amount: float = 1.0 if flowing else 0.001
		var angle: float = PI * 0.5 if flowing else 0.0
		if animate:
			var motor: Tween = create_tween().set_parallel()
			motor.tween_property(_shutters[i], "position:y", height, 0.35)
			motor.tween_property(_shutters[i], "scale:y", length, 0.35)
			motor.tween_property(_falls[i], "scale:x", amount, 0.35)
			motor.tween_property(_wheels[i], "rotation:z", angle, 0.35)
		else:
			_shutters[i].position.y = height
			_shutters[i].scale.y = length
			_falls[i].scale.x = amount
			_wheels[i].rotation.z = angle
