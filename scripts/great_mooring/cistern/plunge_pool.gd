extends "res://scripts/great_mooring/cistern/chamber.gd"
## An answer from the other bank, before the long stretch alone.

const Grotto = preload("res://scripts/great_mooring/grotto.gd")
const ARCH: Vector3 = Vector3(4, 0, -10)
const BRAKE: Vector3 = Vector3(3.5, 4.55, -7.9)
const WATCH: Vector3 = Vector3(-3, 4.55, -7.9)
var _gate: Node3D
var _called: bool = false
var _view: Marker3D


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
	block(Vector3.DOWN * 0.46, Vector3(20, 0.3, 22), DEEP)
	_falls()
	for i: int in 3:
		prop(MODEL_BASALT, Vector3(-2.8 + 1.44 * i, 0.12, -8.1),
				Vector3(2.85, 3.4, 2.65), i * 1.67)
		prop(MODEL_FERN, Vector3(-2.76 + i * 1.44, 1.12, -7.65), Vector3.ONE * 0.94, i)
	_gallery()
	lamp(Vector3(1.6, 5.9, -5.5), Color("ffd397"), 8, 2.1)
	lamp(Vector3(4.6, 2.8, -7), Color("ffae62"), 7.5, 1.8)
	lamp(Vector3(-6.2, 0.75, -6.3), Color("7cd7ed"), 5.6, 2.8)
	door(ARCH)
	block(ARCH + Vector3(0, 1.74, 0.168), Vector3(2.94, 3.48, 0.04), Color("090d0c"))
	_gate = Node3D.new()
	_gate.position = ARCH + Vector3.BACK * 0.35
	add_child(_gate)
	if not fit(MODEL_GRILLE, Vector3.UP * 1.75, Vector3(2.96, 3.5, 0.32),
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
	# The masonry runs out on the up-stream side. Basalt behind the spill
	# leaves the iron gate and Clem's crossing clear of the rock face.
	# Vary the exposed rock so the two banks have different silhouettes.
	if ResourceLoader.exists(MODEL_BASALT):
		for i: int in 4:
			var edge: Vector3 = Vector3(-8.2 + i * 2.47, 4.25, -10.46)
			fit(MODEL_BASALT, edge, Vector3(4.8, 13.0, 3.9), Basis(Vector3.UP, i * 1.72))
		for i: int in 5:
			var edge: Vector3 = Vector3(-9.43, 3.6, i * 4.22 - 8.5)
			fit(MODEL_BASALT, edge, Vector3(4.1, 13.0, 6.8), Basis(Vector3.UP, i * 0.72))
			if i > 0:
				fit(MODEL_BASALT, edge + Vector3(1.37, -3.89, 0), Vector3(3.7, 1.92, 5.2))
				fit(MODEL_FERN, edge + Vector3(2.12, -2.87, 0), Vector3(1.4, 1, 1.42))
		fit(MODEL_ROOT, Vector3(-3.4, 8.6, -8.99), Vector3(5.35, 2.18, 1.7))
		fit(MODEL_BASALT, Vector3(-2.4, 3.41, -9.63), Vector3(5.3, 4.5, 2.68))
		fit(MODEL_BASALT, Vector3(8.4, 3.14, -9.87), Vector3(4.71, 10.24, 3.81))
	else:
		_rock_backing(cave)
	_spillway(cave)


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


func _spillway(cave: Grotto) -> void:
	for i: int in 3:
		var ledge: Vector3 = Vector3(-4.54, 1.3, -8.44) + Vector3(i * 1.32, sin(i * 4.0), 0)
		if fit(MODEL_BASALT, ledge - Vector3.UP * 0.5, Vector3(2.6, 1.65, 1.6)):
			fit(MODEL_FERN, ledge + Vector3.UP * 0.43, Vector3(0.91, 0.83, 0.89))
			continue
		cave.rock(ledge - Vector3.UP * 0.5, Vector3(2.14, 1.45, 1.25), DARK,
				Basis(Vector3.RIGHT, 0.16), 0.24)
		cave.fern(ledge + Vector3.UP * 0.21, 0.64)
	cave.fern(Vector3(1.46, 0, -9.12), 0.84)
	cave.fern(Vector3(6.62, 0, -9.32), 0.42)
	for i: int in 4:
		var at: Vector3 = Vector3(-7.61 + i * 0.9, 6.28 + cos(i * 2.7) * 0.2, -8.91)
		if fit(MODEL_BASALT, at, Vector3(2.25, 1.8, 2.65), Basis(Vector3.BACK, -0.26)):
			continue
		cave.rock(at, Vector3(1.68, 1.46, 1.83), DARK, Basis(Vector3.BACK, -0.26), 0.21)
	cave.rock(Vector3(-4.65, 6.41, -8.42), Vector3(1.69, 2.45, 1.84),
			DARK, Basis(Vector3.BACK, -0.53), 0.26)
	moss(Vector3(-5.03, 6.91, -7.31), 1.01, 0.74)
	for i: int in 12:
		var x: float = -7.54 + i * 0.178
		var z: float = -7.17 + cos(i * 5.45) * 0.077
		block(Vector3(x, 3.29, z), Vector3(0.19, 7.58 + sin(i * 4.0) * 0.38, 0.22), COLD)
		for j: int in 21:
			var splash: Vector3 = Vector3(x + cave.rng.randf_range(-0.33, 0.33),
					cave.rng.randf_range(-0.4, 0.14), z + cave.rng.randf_range(-0.7, 0.7))
			var radius: float = cave.rng.randf_range(0.018, 0.076)
			cave.rock(splash, Vector3.ONE * radius, Color("daebed"), Basis.IDENTITY, 0.22, 5)
	for i: int in 52:
		var angle: float = TAU * i / 52.0
		var radius: float = 1.0 + 0.21 * sin(i * 18.4)
		var churn: Vector3 = Vector3(-6.54 + cos(angle) * radius * 1.22,
				-0.26 + 0.04 * sin(i * 3.2), -7 + sin(angle) * radius * 0.65)
		cave.rock(churn, Vector3(0.52, 0.17, 0.36), Color("bbdadd"), Basis.IDENTITY, 0.4, 6)
	cave.bake(self)


func _gallery() -> void:
	# Behind the railing a spillway cuts through the left end of the catwalk.
	block(Vector3(2.2, 4.21, -8), Vector3(14.6, 0.55, 2.5), END)
	block(Vector3(0, 4.21, -6.78), Vector3(19, 0.53, 0.24), OAK)
	if not ResourceLoader.exists(MODEL_DECK):
		for i: int in range(11, 46):
			block(Vector3((i - 22.5) * 0.41, 4.49, -8), Vector3(0.4, 0.06, 2.56), OAK)
	else:
		for i: int in 4:
			fit(MODEL_DECK, Vector3(2.2 + (i - 1.5) * 3.65, 4.4, -8), Vector3(3.65, 0.24, 2.56))
	if not ResourceLoader.exists(MODEL_RAIL):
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
			var at: Vector3 = Vector3((i - 2.5) * 3.1, 4.67, -6.71)
			fit(MODEL_RAIL, at, Vector3(3.38, 1.01, 0.22))
	_rib(Vector3(-9.3, 7.5, -8.24), Vector3(9.3, 7.5, -8.24), 0.27, 0.37, END)
	for side: float in [-1, 1]:
		var bracket: Vector3 = Vector3(side * 3, 7.48, -7.9)
		block(bracket, Vector3(0.16, 0.16, 1.48), IRON)
		_lamp(bracket + Vector3(0, -0.37, 0.73), 8)
	_rib(Vector3(8.62, 2.9, -7.27), Vector3(7.16, 4.0, -7.27), 0.29, 0.3, OAK)
	if not fit(MODEL_PLATE, BRAKE, Vector3(1.6, 0.17, 1.6)):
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
		_view = Marker3D.new()
		add_child(_view)
		_view.position = Vector3(1.2, 5, 3)
		_view.look_at(Vector3(1.2, 3.1, -8))
		_view.reset_physics_interpolation()
		player.camera_rig.hold_shot(_view)
		send_across(BRAKE)


func _exit_tree() -> void:
	if _view and is_instance_valid(player) and is_instance_valid(player.camera_rig):
		if player.camera_rig.held_shot() == _view:
			player.camera_rig.release_shot(true)
