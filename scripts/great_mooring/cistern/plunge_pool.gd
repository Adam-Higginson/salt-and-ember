extends "res://scripts/great_mooring/cistern/chamber.gd"
## An answer from the other bank, before the long stretch alone.

const Grotto = preload("res://scripts/great_mooring/grotto.gd")
const MillPool = preload("res://scripts/great_mooring/mill_pool.gd")
const ARCH: Vector3 = Vector3(4, 0, -10)
const BRAKE: Vector3 = Vector3(3.5, 4.55, -7.9)
const WATCH: Vector3 = Vector3(-3, 4.55, -7.9)
var _gate: Node3D
var _called: bool = false
var _view: Camera3D


func build() -> void:
	spawn = Vector3(-3, 0.05, 7)
	look = Vector3(3, 1, -8)
	if previous == 7:
		spawn = ARCH + Vector3(0, 0.05, 2)
		look = Vector3(-3, 0, 7)
	vault(10, 11)
	haze(Vector3(-6, 0.45, -5.5), Vector2(7, 3.2), 0.4)
	deck(Vector3(-3, 0, 5.5), 8, 10)
	deck(Vector3(0.5, 0, -1), 10, 3, true)
	deck(Vector3(4, 0, -6.5), 6, 8)
	if _wet_surfaces.has(MODEL_SLAB):
		_wet_surfaces[MODEL_SLAB].roughness = 0.39
	MillPool.build(self, true)
	_falls()
	_gallery()
	lamp(Vector3(1.6, 5.45, -5.5), Color("ffd397"), 7, 2.35)
	lamp(Vector3(5.2, 2.4, -8), Color("ffae62"), 8, 2.6)
	lamp(Vector3(-6.2, 0.75, -6.3), Color("8ddef4"), 5.6, 1.7)
	door(ARCH)
	block(ARCH + Vector3(0, 1.74, 0.168), Vector3(2.94, 3.48, 0.04), Color("090d0c"))
	_gate = Node3D.new()
	_gate.position = ARCH + Vector3.BACK * 0.35
	add_child(_gate)
	if not fit(MODEL_POOL_GATE, Vector3.UP * 1.75, Vector3(2.96, 3.5, 0.32),
			Basis.IDENTITY, _gate):
		for i: int in 7:
			piece(Vector3(0.16, 3.5, 0.22), IRON, Vector3((i - 3) * 0.42, 1.75, 0), _gate)
		for y: float in [0.17, 3.26]:
			piece(Vector3(2.98, 0.21, 0.29), IRON, Vector3(0, y, 0), _gate)
			for i: int in 7:
				piece(Vector3(0.069, 0.069, 0.04), GOLD, Vector3((i - 3) * 0.42, y, 0.16), _gate)
	if done("answered"):
		_gate.position.y = 3.6


func _falls() -> void:
	var cave: Grotto = Grotto.new(240)
	# The gallery splits the rock face. Leave the ledge clear for Clem.
	if fit(MODEL_POOL_CLIFF, Vector3(-4.25, 1.61, -9.85), Vector3(12.5, 5.2, 2.75)):
		fit(MODEL_POOL_CLIFF, Vector3(-0.4, 8.13, -10), Vector3(19.6, 7.48, 2.2))
		for side: float in [-1, 1]:
			for i: int in 2:
				var at: Vector3 = Vector3(9.66 * side, 4.8, -5.66 + 11.2 * i)
				fit(MODEL_POOL_CLIFF, at, Vector3(12, 12, 2.8), Basis(Vector3.UP, -side * PI / 2))
		fit(MODEL_MOSS, Vector3(-3.2, 3.69, -8.69), Vector3(1.28, 1.3, 0.69))
		fit(MODEL_MOSS, Vector3(-0.8, 9.25, -8.89), Vector3(2.4, 1.35, 0.65))
		fit(MODEL_FERN, Vector3(1.72, 0.46, -8.96), Vector3(1.53, 1.52, 1.65))
		fit(MODEL_FERN, Vector3(6.58, 0.21, -9.46), Vector3(0.89, 0.66, 0.84))
		fit(MODEL_POOL_CLIFF, Vector3(-6.53, 5.33, -8.39), Vector3(4.0, 3.32, 1.61))
		fit(MODEL_POOL_CLIFF, Vector3(-4.16, 6.15, -8.44), Vector3(1.38, 2.3, 1.91),
				Basis(Vector3.BACK, -0.38))
		fit(MODEL_MOSS, Vector3(-7.11, 6.24, -7.48), Vector3(0.72, 1.12, 0.78))
	else:
		_rock_backing(cave)
		cave.bake(self)
	_spillway()


func _rock_backing(cave: Grotto) -> void:
	for i: int in 8:
		var x: float = -9 + i * 1.39
		var tilt: Basis = Basis(Vector3.BACK, -0.17 + sin(i) * 0.12)
		cave.rock(Vector3(x, 4.2, -10.08), Vector3(2.61, 13, 2.32), DARK, tilt, 0.22)
		cave.rock(Vector3(x, 1.1, -9.78), Vector3(2.03, 5.91, 2.71),
				Color("253744"), tilt, 0.24)
		cave.rock(Vector3(x, 8.3, -9.84), Vector3(2.93, 5.53, 2.86), DARK, tilt)
	for i: int in 10:
		var at: Vector3 = Vector3(-9.12, 2.97, i * 2 - 9)
		cave.rock(at, Vector3(3.24, 12, 3.24), DARK, Basis.IDENTITY, 0.24)
		cave.rock(at + Vector3(0.05 if i < 2 else 1.23, -3.45, 0), Vector3(2.53, 1.47, 2.85), STONE)
		if i % 2 == 0 and i > 0:
			cave.fern(at + Vector3(1.64, -2.73, 0), 0.91)


func _spillway() -> void:
	var falls: QuadMesh = QuadMesh.new()
	falls.size = Vector2(1.97, 6.89)
	falls.subdivide_width = 54
	falls.subdivide_depth = 42
	_water(falls, preload("res://shaders/great_mooring/plunge.gdshader"),
			Vector3(-5.95, 3.06, -7.72))
	var wake: PlaneMesh = PlaneMesh.new()
	wake.size = Vector2(6.6, 5.4)
	_water(wake, preload("res://shaders/great_mooring/plunge_wake.gdshader"),
			Vector3(-5.95, -0.117, -7.11))
	for i: int in 4:
		var mist: QuadMesh = QuadMesh.new()
		mist.size = Vector2(1.84, 1.94 + sin(i * 3.8) * 0.53)
		_water(mist, preload("res://shaders/great_mooring/crossing_spray.gdshader"),
				Vector3(-7.0 + i * 0.72, 0.11, -6.83 + sin(i) * 0.26))


func _water(shape: PrimitiveMesh, shader: Shader, at: Vector3) -> void:
	var surface: ShaderMaterial = ShaderMaterial.new()
	surface.shader = shader
	surface.render_priority = 2
	var paint: ShaderMaterial = Finish.surface(STONE) as ShaderMaterial
	surface.set_shader_parameter(&"wash", paint.get_shader_parameter(&"brush"))
	shape.material = surface
	var jet: MeshInstance3D = MeshInstance3D.new()
	jet.mesh = shape
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.position = at
	jet.extra_cull_margin = 1.0
	add_child(jet)


func _gallery() -> void:
	# Behind the railing a spillway cuts through the left end of the catwalk.
	block(Vector3(2.2, 4.21, -8), Vector3(14.6, 0.55, 2.5), END)
	for i: int in 4:
		var centre: Vector3 = Vector3((i - 1.5) * 4.75, 4.24, -6.78)
		if not fit(MODEL_SLUICE_HEADER, centre, Vector3(4.82, 0.49, 0.36)):
			block(centre, Vector3(4.75, 0.49, 0.36), OAK)
	fit(MODEL_WALL, Vector3(7.72, 1.15, -7.36), Vector3(1.03, 4.29, 1.2))
	fit(MODEL_CROSS_POST, Vector3(7.72, 3.52, -7.36), Vector3(1.12, 1.18, 1.23))
	if not ResourceLoader.exists(MODEL_DECK):
		for i: int in range(11, 46):
			block(Vector3((i - 22.5) * 0.41, 4.49, -8), Vector3(0.4, 0.06, 2.56), OAK)
	else:
		for i: int in 4:
			fit(MODEL_DECK, Vector3(2.2 + (i - 1.5) * 3.65, 4.4, -8), Vector3(3.65, 0.24, 2.56))
	if not ResourceLoader.exists(MODEL_POOL_RAIL):
		for i: int in 15:
			# Frame Clem at the start and at the brake.
			var x: float = (i - 7) * 1.31
			if i == 5:
				x += 0.55
			elif i == 10:
				x += 0.17
			var post: Vector3 = Vector3(x, 4.68, -6.71)
			block(post, Vector3(0.18, 1.24, 0.17), OAK)
			block(post + Vector3.DOWN * 0.51, Vector3(0.24, 0.31, 0.23), IRON)
			block(post + Vector3(0, -0.51, 0.12), Vector3(0.072, 0.072, 0.03), GOLD)
		for h: float in [4.75, 5.16]:
			block(Vector3(0, h, -6.76), Vector3(18.69, 0.11, 0.1), OAK)
	else:
		# Keep the joints either side of Clem when the brake catches.
		for i: int in 6:
			var at: Vector3 = Vector3((i - 2.5) * 3.1 - 0.36, 4.76, -6.58)
			fit(MODEL_POOL_RAIL, at, Vector3(3.23, 0.99, 0.19))
	_rib(Vector3(-9.3, 6.4, -8.24), Vector3(9.3, 6.4, -8.24), 0.27, 0.37, END)
	for side: float in [-1, 1]:
		var bracket: Vector3 = Vector3(side * 3, 6.4, -7.9)
		block(bracket, Vector3(0.16, 0.16, 1.48), IRON)
		_lamp(bracket + Vector3(0, 0.38, 0.73), 8)
		lamp(bracket + Vector3.UP * 0.48, Color("ffab57"), 3.7, 1.85)
	_rib(Vector3(7.72, 2.93, -6.97), Vector3(6.48, 4.06, -6.97), 0.29, 0.3, OAK)
	# The raised bronze nose reaches the rail, clear of Clem's footpath.
	var lip: Vector3 = BRAKE + Vector3(0, 0.12, 1.03)
	if fit(MODEL_PLATE, lip, Vector3(1.32, 0.38, 0.71)):
		lamp(lip + Vector3(0, 0.42, 0.65), Color("ffb447"), 1.78, 2.4)
	if not fit(MODEL_PLATE, BRAKE, Vector3(1.6, 0.12, 1.6)):
		block(BRAKE + Vector3.DOWN * 0.04, Vector3(1.6, 0.12, 1.6), GOLD)
		block(BRAKE + Vector3.UP * 0.03, Vector3(1.27, 0.08, 1.27), IRON)
		block(BRAKE + Vector3.UP * 0.08, Vector3(1.08, 0.08, 1.08), GOLD)


func arrived() -> void:
	place_clem(BRAKE if done("answered") else WATCH)
	if not done("answered"):
		say("Clem is on the gallery above the gate.")


func tick(delta: float) -> void:
	if rescue(-0.75):
		return
	if clem_arrived():
		player.camera_rig.release_shot()
		mark("answered")
		say("Clem has the brake. The bars are lifting.")
	if done("answered"):
		_gate.position.y = move_toward(_gate.position.y, 3.6, delta * 2.8)
		if _gate.position.y > 2.6 and use(ARCH, "Slip into the gallery"):
			go(7)
	elif not _called and use(ARCH, "Knock on the bars", 3.0):
		_called = true
		_view = Camera3D.new()
		_view.fov = 60.0
		add_child(_view)
		_view.position = Vector3(1.1, 3.45, 2.38)
		_view.look_at(Vector3(1.61, 2.22, -8))
		_view.reset_physics_interpolation()
		player.camera_rig.hold_shot(_view)
		send_across(BRAKE)


func _exit_tree() -> void:
	if _view and is_instance_valid(player) and is_instance_valid(player.camera_rig):
		if player.camera_rig.held_shot() == _view:
			player.camera_rig.release_shot(true)
