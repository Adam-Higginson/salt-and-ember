extends "res://scripts/great_mooring/upper/works.gd"
## The far pier remains intact under Clem. Only the span in between gives way.

const FAR_PIER: Vector3 = Vector3(0.6, 0, -8.2)

var _hemp: ShaderMaterial
var _boards: Array[MeshInstance3D] = []
var _deck: StaticBody3D
var _broken: bool = false
var _clear: bool = false
var _strained: bool = false
var _drop_time: float = 0.0
var _press: MeshInstance3D
var _brake: StaticBody3D


func build() -> void:
	shell()
	spawn.z = 7.85
	portal(11)
	portal(-11)
	block(Vector3.DOWN * 5.8, Vector3(22, 0.4, 24), WATER)
	lamp(Vector3(0, -3.2, 0), SPLASH, 15.0, 4.2)
	for side: float in [-1.0, 1.0]:
		barrier(Vector3(0, -3, side * 9.1), Vector3(22, 6, 6.2))
		block(Vector3(0, -3.06, side * 9.1), Vector3(22, 5.88, 6.2), STONE)
		_pier(side)
		_cascade(side)
		barrier(Vector3(6.48 * side, 1, 0), Vector3(9.18, 8, 12.3))
	_safety_bar()
	_deck = StaticBody3D.new()
	var surface: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4, 0.3, 12.2)
	surface.shape = box
	surface.position.y = -0.15
	_deck.add_child(surface)
	add_child(_deck)
	for i: int in 24:
		var z: float = (i - 11.5) * 0.5
		var plank: MeshInstance3D = piece(Vector3(0, -0.12, z),
				Vector3(4.0 + sin(i) * 0.14, 0.24, 0.453), Color("543635") if i % 3 else END)
		# Each plank and its lashing fall from a separate pivot.
		var across: Basis = Basis(Vector3.BACK, PI * (0.5 if i % 2 else -0.5))
		var size: Vector3 = Vector3(0.24, 4.0 + sin(i) * 0.14, 0.453)
		var turn: Basis = Basis(Vector3.UP, PI if i % 2 else 0.0)
		var board: Vector3 = Vector3(size.y, size.x, 0.492)
		if fit(MODEL_CROSS_PLANK, Vector3.ZERO, board, turn, plank) or fit(
				MODEL_SPOKE, Vector3.ZERO, size, across, plank):
			plank.mesh = null
		_boards.append(plank)
		if i % 4 == 0:
			for side: float in [-1.0, 1.0]:
				_lashing(plank, i, side)


func _pier(side: float) -> void:
	if not floorboards(Vector3(0, 0.016, side * 9.12), 21.6, 6.24, 2):
		for i: int in 13:
			var at: Vector3 = Vector3(0, -0.042, side * (6.24 + i * 0.48))
			block(at, Vector3(21.6, 0.117, 0.465), Color("4b3435"))
	var face: Basis = Basis(Vector3.UP, PI if side > 0.0 else 0.0)
	for i: int in 4:
		var pier: Vector3 = Vector3((i - 1.5) * 5.5, -3.08, side * 6.06)
		fit(MODEL_WALL, pier, Vector3(5.52, 5.94, 0.48), face)
	for x: float in [-1.0, 1.0]:
		var lamp_foot: Vector3 = Vector3(x * 1.96, 0, side * 6.15)
		var base: Vector3 = lamp_foot + Vector3.UP * 0.66
		var size: Vector3 = Vector3(0.47, 1.34, 0.47)
		if not fit(MODEL_CROSS_POST, base, size) and not fit(MODEL_OAK, base, size):
			block(lamp_foot + Vector3.UP * 0.64, Vector3(0.41, 1.28, 0.41), OAK)
			for h: float in [0.13, 1.23]:
				var cap: Vector3 = lamp_foot + Vector3.UP * h
				block(cap, Vector3(0.48, 0.23, 0.48), IRON)
				for edge: float in [-1, 1]:
					block(cap + Vector3(0, 0, edge * 0.25), Vector3.ONE * 0.068, GOLD)
		_lamp(lamp_foot + Vector3.UP * 1.59, 6.0, 0.97)
		var rail: Vector3 = lamp_foot + Vector3(2.3 * x, 0.51, 0)
		if fit(MODEL_RAIL, rail, Vector3(4.4, 1.05, 0.24), face):
			fit(MODEL_RAIL, rail + Vector3.RIGHT * x * 4.32, Vector3(4.4, 1.05, 0.24), face)
			fit(MODEL_FERN, rail + Vector3(0, -0.33, side * 0.22), Vector3(0.73, 0.57, 0.47))
		else:
			for h: float in [0.39, 0.89]:
				block(Vector3(x * 6.38, h, side * 6.15), Vector3(8.73, 0.13, 0.13), OAK)
			for i: int in 4:
				var post: Vector3 = lamp_foot + Vector3.RIGHT * x * (0.51 + 2.24 * i)
				block(post + Vector3.UP * 0.52, Vector3(0.21, 1.05, 0.24), END)
				block(post + Vector3.UP * 0.064, Vector3(0.27, 0.14, 0.31), IRON)
				for h: float in [0.39, 0.89]:
					block(post + Vector3(0, h, 0.12), Vector3.ONE * 0.056, IRON)
				moss(post - Vector3.BACK * side * 0.16, 0.47, 0.76, face)
				moss(post + Vector3(0, 0.17, side * 0.16), 0.39, 0.18)
		var wall: Vector3 = Vector3(x * 4.11, 4.31, side * 11.83)
		fit(MODEL_MOSS, wall + face.z * 0.42, Vector3(1.7, 0.85, 0.46), face)
		fit(MODEL_MOSS, Vector3(x * 5.38, -0.25, side * 5.83), Vector3(2.84, 1.1, 0.65), face)
		fit(MODEL_MOSS, lamp_foot + Vector3(x * 0.32, 0.02, side * 0.13),
				Vector3(0.74, 0.32, 0.62), face)
		var shoe: Vector3 = Vector3(x * 4.9, 6.4, side * 10.0)
		timber(shoe, shoe + Vector3(0, -1.46, side * 1.86), 0.4, 0.44, OAK)
		block(shoe, Vector3(0.51, 0.54, 0.83), IRON)
	var lintel: Vector3 = Vector3(0, 6.4, side * 10.0)
	if not fit(MODEL_SLUICE_HEADER, lintel, Vector3(17.2, 0.67, 0.81)):
		timber(lintel + Vector3.LEFT * 8.6, lintel + Vector3.RIGHT * 8.6, 0.43, 0.64, END)
	fit(MODEL_SLUICE_HEADER, lintel - Vector3.UP * 0.65, Vector3(16.3, 0.49, 0.7))
	if side < 0:
		lamp(FAR_PIER + Vector3(0, 2.2, 0.96), Color("ffcf73"), 5.5, 3.25)
		lamp(Vector3(1.25, 2.05, -2.4), Color("ffb763"), 6.9, 1.6)
		lamp(Vector3(-2.6, 2.6, 1.3), Color("99cddd"), 7.8, 1.55)
		lamp(Vector3(2.2, 6.1, -8.3), Color("ffc879"), 8.5, 2.1)


func _lashing(plank: MeshInstance3D, i: int, side: float) -> void:
	# Each knot carries the full handrail to the next upright when its board falls.
	var x: float = side * 1.86
	var h: float = 1.32 - sin(i * PI / 24.0) * 0.43
	var next: float = 1.32 - sin((i + 4) * PI / 24.0) * 0.43
	var start: Vector3 = Vector3(x, h, -0.25)
	var end: Vector3 = Vector3(x, next, 1.75)
	_rope(plank, start, end, 0.043)
	_rope(plank, start, Vector3(x, 0.12, -0.155), 0.026)
	_rope(plank, start - Vector3.BACK * 0.072, start + Vector3.BACK * 0.072, 0.072)
	fix_to(plank, Vector3(x, 0.125, -0.14), Vector3(0.143, 0.05, 0.13), IRON)


func _rope(plank: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	if not _hemp:
		_hemp = ShaderMaterial.new()
		_hemp.shader = preload("res://shaders/great_mooring/hemp.gdshader")
	var rope: CylinderMesh = CylinderMesh.new()
	rope.radial_segments = 10
	rope.height = 1.0
	rope.bottom_radius = radius
	rope.top_radius = radius
	rope.material = _hemp
	var strand: MeshInstance3D = MeshInstance3D.new()
	strand.mesh = rope
	var axis: Vector3 = b - a
	strand.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	strand.scale.y = axis.length() + 0.008
	strand.position = a.lerp(b, 0.5)
	plank.add_child(strand)


func _cascade(side: float) -> void:
	var falls: QuadMesh = QuadMesh.new()
	falls.size = Vector2(14.8, 17.0)
	falls.subdivide_width = 76
	falls.subdivide_depth = 46
	var veil: ShaderMaterial = ShaderMaterial.new()
	veil.shader = preload("res://shaders/great_mooring/crossing_falls.gdshader")
	veil.set_shader_parameter(&"side", side)
	var paint: ShaderMaterial = Finish.surface(STONE) as ShaderMaterial
	veil.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
	falls.material = veil
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = falls
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.position = Vector3(8.64 * side, 2.3, 0)
	view.rotation.y = -side * PI / 2
	view.extra_cull_margin = 2.4
	add_child(view)
	for i: int in 4:
		var plume: QuadMesh = QuadMesh.new()
		plume.size = Vector2(5.2, 5.2 + sin(i * 4.7 + side))
		var spray: ShaderMaterial = ShaderMaterial.new()
		spray.shader = preload("res://shaders/great_mooring/crossing_spray.gdshader")
		spray.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
		plume.material = spray
		var mist: MeshInstance3D = MeshInstance3D.new()
		mist.mesh = plume
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.position = Vector3(side * (6.1 + 0.29 * sin(i)), -1.7, i * 3.25 - 4.86)
		mist.rotation.y = -side * 1.12
		add_child(mist)
	var turn: Basis = Basis(Vector3.UP, -side * PI * 0.42)
	haze(Vector3(6.3 * side, -1.39, 0), Vector2(14, 9), 0.56, turn)
	block(Vector3(6.86 * side, -5.37, 0), Vector3(4.3, 0.55, 12), SPLASH)
	if DisplayServer.get_name() == "headless":
		return
	var jet: CPUParticles3D = CPUParticles3D.new()
	var bead: SphereMesh = SphereMesh.new()
	bead.radius = 0.016
	bead.height = 0.044
	bead.radial_segments = 6
	bead.rings = 3
	var sheen: StandardMaterial3D = StandardMaterial3D.new()
	sheen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheen.albedo_color = Color("c1e8ed")
	bead.material = sheen
	jet.mesh = bead
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	jet.emission_box_extents = Vector3(0.46, 0.31, 5.89)
	jet.position = Vector3(6.51 * side, -5.08, 0)
	jet.direction = Vector3(-side * 0.39, 1, 0)
	jet.gravity = Vector3.DOWN * 10.0
	jet.initial_velocity_min = 4.7
	jet.initial_velocity_max = 10.8
	jet.spread = 26
	jet.amount = 640
	jet.lifetime = 1.69
	jet.preprocess = jet.lifetime
	add_child(jet)


func _safety_bar() -> void:
	_brake = StaticBody3D.new()
	add_child(_brake)
	var bar: MeshInstance3D = piece(Vector3(0, 0.94, 6.32), Vector3(4, 0.2, 0.26), GOLD)
	bar.reparent(_brake, false)
	var across: Basis = Basis(Vector3.BACK, PI * 0.5)
	if fit(MODEL_SPOKE, Vector3.ZERO, Vector3(0.2, 4, 0.26), across, bar):
		bar.mesh = null
	var surface: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4, 3, 0.25)
	surface.position = Vector3(0, 1.5, 6.32)
	surface.shape = box
	_brake.add_child(surface)
	_press = piece(FAR_PIER, Vector3(2.4, 0.14, 1.6), GOLD)
	if fit(MODEL_PLATE, Vector3.ZERO, Vector3(2.4, 0.14, 1.6), Basis.IDENTITY, _press):
		_press.mesh = null
	else:
		for side: float in [-1.0, 1.0]:
			block(FAR_PIER + Vector3.RIGHT * side * 0.94, Vector3(0.09, 0.16, 1.5), IRON)


func arrived() -> void:
	frame_workshop()
	# Clem starts just over the threshold and steps on the far brake for us.
	clem.global_position = Vector3(-0.6, 0, 5.55)
	clem.reset_physics_interpolation()
	send_clem(FAR_PIER)


func tick(delta: float) -> void:
	check_clem()
	if _broken:
		_drop_time += delta
		# A jump from the breaking span can reach a lip or snag the rail.
		if player.global_position.y < -4 or _drop_time > 1.6:
			mark("separated")
			go(6)
		return
	if not _clear and clem.global_position.z < -7.45:
		_clear = true
		create_tween().tween_property(_press, "position:y", -0.014, 0.2)
		_brake.collision_layer = 0
		_brake.collision_mask = 0
		create_tween().tween_property(_brake, "position:y", -1.3, 0.3)
	if not _clear:
		return
	if not _walking:
		clem.face_towards(player.global_position)
	if not _strained and player.global_position.z < 4.5:
		_strained = true
		player.camera_rig.shake(0.06, Vector3.RIGHT)
		# Tilt the loose boards between knots so the tensioned rope stays continuous.
		for i: int in [7, 11, 15]:
			create_tween().tween_property(_boards[i], "rotation:z", 0.09, 0.2)
	if player.global_position.z < 1.15:
		_break_span()
	elif use(HALL, "Back to the waterworks", 2.4):
		go(4 if previous == 4 else 3)


func _break_span() -> void:
	_broken = true
	player.camera_rig.shake(0.16, Vector3.UP)
	_deck.collision_layer = 0
	_deck.collision_mask = 0
	for plank: MeshInstance3D in _boards:
		var delay: float = absf(plank.position.z) * 0.045
		var twist: float = sin(plank.position.z * 4.31 + 0.72)
		var drift: float = cos(plank.position.z * 2.78)
		var tumble: Tween = create_tween().set_parallel()
		tumble.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tumble.tween_property(plank, "position:y", -6.1, 0.65).set_delay(delay)
		tumble.tween_property(plank, "rotation:z", twist * 1.62, 0.62).set_delay(delay)
		tumble.tween_property(plank, "rotation:x", drift * 1.14, 0.54).set_delay(delay)
		tumble.tween_property(plank, "position:x", drift * 0.72, 0.64).set_delay(delay)
