extends "res://scripts/great_mooring/cistern/chamber.gd"
## A level cradle, suspended like a ferris wheel cabin. The ratchet catches
## in two positions so first-time players have time to line up both shots.

const Wheel = preload("res://scenes/prototype/great_mooring/mechanisms/great_waterwheel.tscn")
const BOARDING: Vector3 = Vector3(-16, 0, 10)
const LANDING: Vector3 = Vector3(16, 0, 10)
const EXIT: Vector3 = Vector3(16, 0, 4)
const WORKSHOP: Vector3 = Vector3(-16, 0, 16)
const BALCONY: Vector3 = Vector3(0, 5.5, 15.7)
const HOIST: Vector3 = Vector3(0, 5.5, 18.4)
const RADIUS: float = 9.0

var _cradle: AnimatableBody3D
var _return_hook: Node3D
var _rotor: Node3D
var _arm: Node3D
var _travel: float = 0.0
var _released: bool = false
var _spills: Array[CPUParticles3D] = []
var _foam: Array[MeshInstance3D] = []


func build() -> void:
	spawn = Vector3(-16, 0.05, 14)
	look = Vector3(0, 2, 4)
	if previous == 2 and done("hoist"):
		spawn = BALCONY + Vector3.UP * 0.05
		look = LANDING
	elif previous == 10:
		spawn = Vector3(16, 0.05, 7)
		look = BALCONY
	vault(24, 23, 18)
	block(Vector3.DOWN * 4.98, Vector3(47.2, 0.18, 44), DEEP)
	block(Vector3(0, -4.88, 0), Vector3(15.2, 0.13, 5.9), Color("86dae3"))
	var wheel: Node3D = Wheel.instantiate()
	add_child(wheel)
	_rotor = wheel.get_node("Rotor") as Node3D
	for side: float in [-1, 1]:
		deck(Vector3(16.6 * side, 0, 10.1), 5.8, 13.2, true)
		_foundation(side)
	door(EXIT)
	door(WORKSHOP, PI)
	door(HOIST, PI)
	deck(BALCONY + Vector3.BACK, 11, 5.5, true)
	ring(BALCONY + Vector3.UP * 2.4, 0.88, Vector3.BACK)
	_rib(BALCONY + Vector3(-3.9, 4.5, 0), BALCONY + Vector3(3.9, 4.5, 0), 0.26, 0.3, END)
	fit(MODEL_PULLEY, BALCONY + Vector3.UP * 3.82, Vector3(0.81, 1.43, 0.53))
	for side: float in [-1, 1]:
		var ledge: Vector3 = BALCONY + Vector3.RIGHT * side * 3.8
		var bank: Vector3 = Vector3(side * 16, 0.025, 13.6)
		_brass_strip(ledge, 1.9, 1.3)
		_brass_strip(bank, 1.9, 1.3)
		_rib(ledge, ledge + Vector3.UP * 11, 0.24, 0.24, END)
		_lamp(ledge + Vector3.UP * 3, 8)
	_return_hook = Node3D.new()
	add_child(_return_hook)
	_return_hook.hide()
	ring(BOARDING + Vector3.UP * 2.4, 0.85, Vector3.RIGHT, _return_hook)
	fit(MODEL_PULLEY, BOARDING + Vector3.UP * 3.95, Vector3(0.89, 1.53, 0.56),
			Basis(Vector3.UP, PI / 2), _return_hook)
	_brass_strip(BOARDING, 1.5, 3)
	_brass_strip(LANDING, 1.5, 3)
	ring(LANDING + Vector3.UP * 2.4, 0.85, Vector3.LEFT)
	_rib(LANDING + Vector3.UP * 2.6, LANDING + Vector3.UP * 6, 0.27, 0.27, END)
	fit(MODEL_PULLEY, LANDING + Vector3.UP * 3.95, Vector3(0.89, 1.53, 0.56),
			Basis(Vector3.UP, -PI / 2))
	_cradle = float_deck(Vector3(-RADIUS, 0, 10), Vector3(4, 0.66, 3.8))
	for side: float in [-1, 1]:
		var hanger: Vector3 = Vector3(0, 1.35, side * 1.75)
		if not fit(MODEL_SPOKE, hanger, Vector3(0.22, 2.7, 0.22), Basis.IDENTITY, _cradle):
			piece(Vector3(0.2, 2.7, 0.2), IRON, hanger, _cradle)
	# Leave the ring's centre clear of the suspension beam.
	piece(Vector3(0.29, 0.17, 3.7), GOLD, Vector3(0, 3.16, 0), _cradle)
	ring(Vector3(0, 2.45, 0), 0.78, Vector3.RIGHT, _cradle)
	_ironwork()
	_arm = Node3D.new()
	add_child(_arm)
	_arm.position = Vector3(-RADIUS, 2.7, 6)
	if not fit(MODEL_SPOKE, Vector3.ZERO, Vector3(0.33, 8, 0.33),
			Basis(Vector3.RIGHT, PI / 2), _arm):
		piece(Vector3(0.3, 0.3, 8), IRON, Vector3.ZERO, _arm)
	# The axle and the cradle's suspension pin turn about the same centre.
	wheel.position.y = 2.7
	_spillways()
	lamp(Vector3(0, 11, 9), COLD, 19, 5)


func arrived() -> void:
	equip()
	if previous == 10:
		_released = true
		_travel = PI
		_turn()


func tick(delta: float) -> void:
	# The return catch is only usable from the gallery. Keep it out of the
	# camera on the way from the workshop to the cradle.
	_return_hook.visible = player.position.z > 13.5 and player.position.y > 5.0
	if rescue(-3.5):
		_released = false
		_travel = 0.0
		_turn()
		return
	if use(WORKSHOP, "Return to the workshop", 1.65):
		go(8)
	if use(HOIST, "Ride the service hoist to Mill Hall"):
		mark("hoist")
		go(2)
	if use(EXIT, "Enter the flooded vault"):
		go(10)
	var pos: Vector3 = player.position
	if pos.y > 5.0 and pos.z > 13.5:
		_from_balcony(pos)
		return
	if absf(pos.x) >= 13.65 and player.is_on_floor():
		var high: Vector3 = BALCONY + Vector3.UP * 2.4
		if pos.x > 0 or done("hoist"):
			var strip: Vector3 = Vector3(signf(pos.x) * 16, 0, 13.6)
			if near(strip, 1.65) or alignment(high) > 0.92:
				if sight(high, "Hook the high gallery"):
					fire(high, BALCONY)
				return
		if pos.x < 0 and not _released:
			var hook: Vector3 = _cradle.position + Vector3.UP * 2.45
			if near(BOARDING, 3.0) or alignment(hook) > 0.83:
				if sight(hook, "Hook the wheel cradle"):
					fire(hook, _cradle.position)
		return
	if not _released:
		if player.is_on_floor() and use(_cradle.position, "Release the wheel brake", 2.7):
			_released = true
	elif _travel < PI:
		_travel = minf(_travel + delta * 0.44, PI)
		_turn()
	elif near(_cradle.position, 2.75):
		var hook: Vector3 = LANDING + Vector3.UP * 2.4
		if sight(hook, "Hook the far landing"):
			fire(hook, LANDING)


func _from_balcony(pos: Vector3) -> void:
	var east: Vector3 = LANDING + Vector3.UP * 2.4
	var west: Vector3 = BOARDING + Vector3.UP * 2.4
	var to_workshop: bool = pos.x < -2.4 or (pos.x < 2.4 and alignment(west) > alignment(east))
	if to_workshop:
		if sight(west, "Hook back to the workshop side"):
			_travel = 0.0
			_released = false
			_turn()
			fire(west, BOARDING)
	elif sight(east, "Hook across to the vault side"):
		fire(east, LANDING)


func _turn() -> void:
	_rotor.rotation.z = -_travel
	var foot: Vector3 = Vector3(-cos(_travel) * RADIUS, sin(_travel) * RADIUS, 10)
	_cradle.position = foot
	_arm.position = foot + Vector3(0, 2.7, -4)
	_follow_buckets()


func _brass_strip(at: Vector3, width: float, depth: float) -> void:
	block(at, Vector3(width, 0.061, depth), GOLD)
	block(at + Vector3.UP * 0.024, Vector3(width - 0.21, 0.03, depth - 0.21), Color("a8743e"))
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var stud: Vector3 = Vector3((width - 0.13) * side, 0.036, (depth - 0.13) * end) * 0.5
			block(at + stud + Vector3.UP * 0.02, Vector3(0.054, 0.025, 0.054), IRON)


func _ironwork() -> void:
	for side: float in [-1.0, 1.0]:
		var pin: Vector3 = Vector3(0, 2.7, side * 1.75)
		piece(Vector3(0.21, 0.51, 0.21), IRON, pin + Vector3.UP * 0.23, _cradle)
		if not fit(MODEL_HUB, pin, Vector3(0.54, 0.54, 0.39), Basis(Vector3.UP, PI / 2), _cradle):
			piece(Vector3(0.42, 0.34, 0.28), IRON, pin, _cradle)
		drum(pin, 0.111, 0.48, GOLD, Vector3.RIGHT, _cradle)
		for x: float in [-1.0, 1.0]:
			var at: Vector3 = Vector3(x * 1.76, -0.32, 1.74 * side)
			piece(Vector3(0.32, 0.72, 0.45), IRON, at, _cradle)
			for h: float in [-0.22, 0.22]:
				piece(Vector3.ONE * 0.069, GOLD, at + Vector3(0, h, side * 0.24), _cradle)
		piece(Vector3(3.54, 0.097, 0.13), END, Vector3(0, 0.012, 1.78 * side), _cradle)
		for x: float in [-1.0, 1.0]:
			var cleat: Vector3 = Vector3(x * 2.01, -0.32, side * 1.74)
			piece(Vector3(0.11, 0.71, 0.33), IRON, cleat, _cradle)
			for h: float in [-0.21, 0.21]:
				piece(Vector3.ONE * 0.078, GOLD, cleat + Vector3(x * 0.069, h, 0), _cradle)


func _foundation(side: float) -> void:
	var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
	haze(Vector3(side * 6.84, -4.0, 3.3), Vector2(16, 7), 0.32, turn)
	var wall: Vector3 = Vector3(side * 9.1, 0, 16.7)
	block(wall + Vector3.UP * 1.4, Vector3(7.35, 18, 2.8), DARK)
	if not ResourceLoader.exists(MODEL_WALL):
		for j: int in 15:
			var y: float = 0.89 * j - 4.9
			var columns: int = 5 + j % 2
			var span_x: float = 7.35 / columns
			for k: int in columns:
				var x: float = (k + 0.5) * span_x - 3.675
				var ledge: float = -1.45 - 0.057 * sin(k * 0.34 + j)
				var stone: Vector3 = wall + Vector3(x, y, ledge)
				block(stone, Vector3(span_x - 0.025, 0.864, 0.29), STONE if (k + j) % 4 == 0 else DARK)
				if (k * 11 + j * 7) % 13 == 0:
					var lip: Vector3 = stone + Vector3(0, 0.42, -0.14)
					moss(lip, 0.91 + 0.42 * sin(j), 0.86, Basis(Vector3.UP, PI))
	else:
		for j: int in 4:
			var front: Vector3 = wall + Vector3(0, 4.0 * j - 3.55, -1.49)
			fit(MODEL_WALL, front, Vector3(7.35, 4.03, 0.43), Basis(Vector3.UP, PI))
		fit(MODEL_ROOT, wall + Vector3(0, 4.65, -1.78), Vector3(6.25, 2.6, 0.89))
		fit(MODEL_FERN, wall + Vector3(side * 2.25, 4.33, -1.82), Vector3(1.37, 1.3, 1.28))
		fit(MODEL_FERN, wall + Vector3(side * 2.66, -0.93, -1.7), Vector3(0.93, 0.98, 0.83))
	var beam: Vector3 = Vector3(side * 13.94, 0, 14.82)
	if not fit(MODEL_OAK, beam - Vector3.UP, Vector3(0.65, 12, 0.65)):
		block(beam - Vector3.UP, Vector3(0.59, 12, 0.61), OAK)
		for h: float in [0.23, 3.87, 4.93]:
			var band: Vector3 = beam + Vector3.UP * h
			block(band, Vector3(0.64, 0.25, 0.66), IRON)
			block(band + Vector3.RIGHT * side * 0.32, Vector3.ONE * 0.102, GOLD)
	_lamp(beam + Vector3(side * 0.53, 1.79, 0), 5.6)
	var platform: Vector3 = beam + Vector3(-2.49 * side, 5.23, 0.83)
	if not fit(MODEL_DECK, platform, Vector3(5.88, 0.52, 3.67)):
		block(platform, Vector3(5.88, 0.52, 3.67), OAK)
	_rib(beam + Vector3.UP * 3.35, beam + Vector3(0, 5.03, -1.0), 0.24, 0.22, END)
	if not fit(MODEL_RAIL, beam + Vector3(-2.26 * side, 6.07, -0.91),
			Vector3(5.33, 1.21, 0.23), Basis(Vector3.UP, PI)):
		for i: int in 4:
			var bollard: Vector3 = beam + Vector3(side * (0.27 - 1.73 * i), 6.07, -0.91)
			block(bollard, Vector3(0.22, 1.21, 0.21), OAK)
			block(bollard + Vector3.UP * 0.6, Vector3(0.25, 0.12, 0.27), IRON)
		for h: float in [5.93, 6.42]:
			block(beam + Vector3(-2.26 * side, h, -0.91), Vector3(5.33, 0.11, 0.13), OAK)
	var edge: Vector3 = Vector3(side * 13.72, -0.32, 10.1)
	block(edge, Vector3(0.19, 0.65, 13.22), END)
	block(edge + Vector3.UP * 0.32, Vector3(0.15, 0.052, 13.15), GOLD)
	for z: float in [-6.14, -0.6, 5.7]:
		var support: Vector3 = edge + Vector3(0.07 * side, 0, z)
		_rib(support + Vector3.DOWN * 7.55, support + Vector3.UP * 0.15, 0.46, 0.46, END)
		_rib(support + Vector3.DOWN * 2, support + Vector3(2 * side, -0.3, 0), 0.34, 0.39, OAK)
		moss(support + Vector3(-0.23 * side, -0.34, 0), 0.58, 1.03, Basis(Vector3.UP, -side * PI / 2))
	for i: int in 6:
		var post: Vector3 = Vector3(side * 20.35, 0, i * 6.0 - 16)
		block(post + Vector3.UP * 4.7, Vector3(0.79, 26.8, 0.73), END)
		for y: float in [0.51, 4.57, 8.63]:
			block(post + Vector3.UP * y, Vector3(0.88, 0.66, 0.85), IRON)
			block(post + Vector3(0, y, 3.0), Vector3(0.56, 0.44, 6), OAK)


func _spillways() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Short strands spill over each lip and hit the following bucket.
	var water: StandardMaterial3D = StandardMaterial3D.new()
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.albedo_color = Color("608b9e")
	var streak: SphereMesh = SphereMesh.new()
	streak.radius = 0.012
	streak.height = 0.49
	streak.radial_segments = 5
	streak.rings = 2
	streak.material = water
	var splash: ArrayMesh = _foam_strip()
	for i: int in 32:
		var froth: MeshInstance3D = MeshInstance3D.new()
		froth.mesh = splash
		froth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		froth.rotation.z = TAU * i / 32.0
		froth.scale.z = -1 if i % 2 else 1
		_rotor.add_child(froth)
		_foam.append(froth)
		var jet: CPUParticles3D = CPUParticles3D.new()
		jet.amount = 66
		jet.mesh = streak
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.local_coords = false
		jet.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		jet.emission_box_extents = Vector3(0.067, 0.037, 1.78)
		jet.direction = Vector3.DOWN
		jet.initial_velocity_min = 0.65
		jet.initial_velocity_max = 1.47
		jet.scale_amount_min = 0.27
		jet.scale_amount_max = 1.14
		jet.gravity = Vector3.DOWN * 10
		jet.spread = 14
		jet.lifetime = 0.56
		jet.preprocess = 0.56
		jet.emitting = false
		_spills.append(jet)
		add_child(jet)
	_follow_buckets()


func _follow_buckets() -> void:
	for i: int in _spills.size():
		var axis: Basis = Basis(Vector3.BACK, TAU * i / _spills.size() - _travel)
		var jet: CPUParticles3D = _spills[i]
		jet.position = Vector3.UP * 2.7 + axis * Vector3(0.16, 10.44, 0)
		var wet: bool = jet.position.x < -5.2 and jet.position.y > -4.8
		_foam[i].visible = wet
		if jet.emitting != wet:
			jet.emitting = wet


func _foam_strip() -> ArrayMesh:
	# Frayed whitewater on the upward face of each wet paddle.
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.cull_mode = BaseMaterial3D.CULL_DISABLED
	coat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coat.vertex_color_use_as_albedo = true
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(coat)
	for j: int in 5:
		for i: int in 44:
			for offset: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT,
					Vector2i.RIGHT, Vector2i.UP, Vector2i(1, -1)]:
				var col: int = i + offset.x
				var row: int = j - offset.y
				var z: float = col * 0.08 - 1.76
				var spray: float = absf(sin(col * 53.06 + row * 4.63))
				var rise: float = pow(spray, 10) * 0.068
				var radius: float = 9.39 + row * 0.23 + 0.04 * sin(col * 7.27)
				var tint: Color = Color("0b2c3b").lerp(Color("508b96"), spray * spray * 0.82)
				tint.a = 0.58 if row < 5 else 0.15
				tool.set_color(tint)
				tool.add_vertex(Vector3(0.13 + (radius - 9.79) * 0.23 + rise, radius, z))
	return tool.commit()
