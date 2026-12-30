extends "res://scripts/great_mooring/upper/works.gd"
## A shallow, forgiving crossing. The same path leads outside after the repair.

const BEAM: Shader = preload("res://shaders/great_mooring/sunbeam.gdshader")
const DAY: Vector3 = Vector3(-3, 0, 10.7)
const Grotto = preload("res://scripts/great_mooring/grotto.gd")
const SHORE_CRAB: String = "res://assets/third_party/meshy/crab/crab.glb"
const POOLS: Color = Color("56aba8")


func build() -> void:
	spawn = Vector3(-2.9, 0.05, 7.4)
	look = Vector3(2.3, 0, -8)
	if previous == 2:
		spawn = Vector3(0, 0.05, -7.7)
		look = Vector3(-3, 0, 9)
	block(Vector3.DOWN * 0.36, Vector3(22, 0.5, 24), WATER)
	barrier(Vector3.DOWN * 0.28, Vector3(22, 0.56, 24))
	portal(-11)
	if linked_entrance:
		_passage_to_mill()
	else:
		barrier(Vector3(0, 4.9, -12), Vector3(24, 12, 0.9))
		block(Vector3(0, 4, -14), Vector3(26, 13, 1), Color("111c23"))
	block(Vector3(0, 4.9, 12), Vector3(24, 12, 0.9), SPLASH, Basis.IDENTITY, true)
	lamp(DAY + Vector3.UP * 4, Color("ffefba"), 16, 3.6)
	lamp(Vector3(-6, 5, 1), Color("c3f5ff"), 22, 3.2)
	lamp(Vector3(3, 3, -6), Color("ffc966"), 12, 1.32)
	var cave: Grotto = Grotto.new()
	_crossing(cave)
	_cliffs(cave)
	for i: int in 6:
		var z: float = 7.5 - i * 3.1
		prop(MODEL_BASALT, Vector3(5.84, 0.35, z), Vector3(3.8, 3.7, 4.1), 0.23 * i)
		prop(MODEL_FERN, Vector3(4.6, 1.86, z), Vector3(1.93, 1.53, 1.83), i * 1.72)
	_roof(cave)
	_daylight()
	_cascade(cave)
	cave.bake(self)
	_creel(Vector3(0.4, 0, 3.4))


# The cave floor ends at -12. The mill bridge starts four metres beyond it.
func _passage_to_mill() -> void:
	barrier(Vector3(0, -0.25, -14), Vector3(4, 0.5, 4))
	block(Vector3(0, -0.38, -14), Vector3(4, 0.48, 4), END)
	for i: int in 2:
		var at: Vector3 = Vector3(0, -0.07, -12.47 - i * 2.34)
		if not fit(MODEL_DECK, at, Vector3(4.0, 0.14, 2.39)):
			block(at, Vector3(4, 0.14, 2.39), OAK)
	for side: float in [-1, 1]:
		barrier(Vector3(side * 6.93, 3, -12), Vector3(10.14, 9, 1.2))
		var wall: Vector3 = Vector3(side * 2.25, 2.1, -13.7)
		block(wall, Vector3(0.72, 5.2, 5.1), DARK, Basis.IDENTITY, true)
		fit(MODEL_WALL, wall, Vector3(5.14, 5.18, 0.88), Basis(Vector3.UP, side * PI / 2))
		fit(MODEL_OAK, Vector3(side * 1.94, 2.18, -15.74), Vector3(0.49, 4.5, 0.52))
		_lamp(Vector3(side * 1.59, 2.54, -15.48), 5.1, 0.69)
	block(Vector3(0, 4.84, -13.65), Vector3(5, 1.04, 5.1), DARK, Basis.IDENTITY, true)
	timber(Vector3(-2.24, 4.22, -15.74), Vector3(2.24, 4.22, -15.74), 0.43, 0.5, OAK)


func _daylight() -> void:
	var source: Vector3 = Vector3(6.24, 6.77, -3.72)
	var target: Vector3 = Vector3(1.42, -0.82, -3.28)
	var sun: Color = Color("ffdb8f")
	var beam_material: ShaderMaterial = ShaderMaterial.new()
	beam_material.shader = BEAM
	beam_material.set_shader_parameter(&"colour", sun)
	beam_material.set_shader_parameter(&"energy", 0.61)
	beam_material.set_shader_parameter(&"flash", 1.0)
	beam_material.set_shader_parameter(&"fade", 1.68)
	var beam: CylinderMesh = CylinderMesh.new()
	beam.material = beam_material
	beam.top_radius = 0.76
	beam.bottom_radius = 2.22
	beam.height = source.distance_to(target)
	beam.cap_top = false
	beam.cap_bottom = false
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.mesh = beam
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = source.lerp(target, 0.5)
	shaft.basis = Basis(Quaternion(Vector3.UP, (source - target).normalized()))
	add_child(shaft)
	var light: SpotLight3D = SpotLight3D.new()
	light.light_color = sun
	light.light_energy = 10.4
	light.spot_range = 11
	light.spot_angle = 23
	light.position = source
	light.basis = Basis.looking_at(target - source)
	add_child(light)


func _crossing(cave: Grotto) -> void:
	# Keep the forgiving shallow collider beneath all the stepping stones.
	for i: int in 14:
		var z: float = i * 1.65 - 10.5
		var center: float = -2.18 * sin(z * 0.24) - 1.18 + sin(i * 2.4) * 0.31
		if z < -6.0:
			center *= clampf((z + 9.4) / 3.4, 0, 1)
		var axes: Basis = Basis(Vector3.UP, sin(i * 2.6) * 0.45)
		var at: Vector3 = Vector3(center, -0.14 + cos(i) * 0.019, z)
		var slab: Vector3 = Vector3(3.34 + cos(i) * 0.48, 0.3, 1.54)
		if linked_entrance and i == 0:
			# Tuck the rear edge of the last stone under the first board.
			at.z = -10.59
			slab.z = 1.78
		# Alternate the exposed chipped edge, preserving the original top height.
		var turn: Basis = axes * Basis(Vector3.UP, PI if i % 2 else 0.0)
		if not fit(MODEL_SLAB, at, slab, turn):
			var tint: Color = Color("626971") if i % 3 != 0 else Color("535e66")
			cave.rock(at, slab, tint, axes, 0.075)
	for i: int in 8:
		var z: float = -3.8 + 1.86 * i
		var rock: Vector3 = Vector3(-5.86, -0.16, z)
		var edge: Vector3 = Vector3(1.38, 0.29, 1.4)
		if not fit(MODEL_BASALT, rock, edge, Basis(Vector3.UP, i * 2.4)):
			cave.rock(rock, edge, STONE)
	# Dark cobbles show through the moving shallows.
	for i: int in 90:
		var at: Vector3 = Vector3(cave.rng.randf_range(-6, 6), -0.73, cave.rng.randf_range(-11, 11))
		cave.rock(at, Vector3(2.1, 0.58, 1.73), DARK, Basis.IDENTITY, 0.18, 6)


func _cliffs(cave: Grotto) -> void:
	for side: float in [-1.0, 1.0]:
		barrier(Vector3(side * 6.2, 2, 0), Vector3(0.5, 8, 24))
		block(Vector3(side * 9.4, 4, 0), Vector3(0.64, 14, 29), DARK)
		for i: int in 17:
			var z: float = i * 1.5 - 12
			var x: float = side * (8.6 + 0.33 * cos(i * 2.73))
			if side > 0 or z < -5:
				_bank(cave, Vector3(x, 0, z), side)
			if i % 2 == 0:
				var tilt: Basis = Basis(Vector3.BACK, side * 0.67)
				cave.rock(Vector3(side * 5.92, 7.62 + smoothstep(0, 7, z), z),
						Vector3(4.4, 6.8, 5.52), Color("1f2b39"), tilt)
				cave.rock(Vector3(0, 9.1, z), Vector3(12, 2.65, 5.42), Color("152636"), tilt.slerp(
						Basis.IDENTITY, 0.87))
		# Overhanging shelves catch the waterfall before it clears the cave lip.
		for i: int in 4:
			var shelf: Vector3 = Vector3(side * 6.6, 6.5 + 0.42 * cos(i), i * 5.4 - 7.6)
			var slope: Basis = Basis(Vector3.BACK, 1.93 * side)
			fit(MODEL_BASALT, shelf, Vector3(5.2, 5.8, 6.9), slope)
		for i: int in 3:
			var at: Vector3 = Vector3(side * (4.23 + 2.4 * i), 3.74, -12.07)
			var face: Basis = Basis(Vector3.UP, side * i * 1.8)
			var size: Vector3 = Vector3(3.72, 9.64, 3.9)
			if not fit(MODEL_BASALT, at, size, face):
				cave.rock(at, size, DARK)
		cave.rock(Vector3(side * 1.78, 6.73, -11.6), Vector3(5.5, 3.85, 4.6), DARK)
		var plant: Vector3 = Vector3(side * 2.82, 4.93, -10.34)
		if not fit(MODEL_FERN, plant + Vector3.UP * 0.5, Vector3(2, 1.35, 1.74)):
			cave.fern(plant, 1.57)
		moss(Vector3(side * 2.75, 5.38, -9.84), 1.87, 1.32)


func _roof(cave: Grotto) -> void:
	if not linked_entrance:
		cave.rock(Vector3(0, 2.3, -11.73), Vector3(4.9, 5.4, 0.33), Color("101c25"))
	for i: int in 48:
		var x: float = cave.rng.randf_range(-5, 5)
		var z: float = cave.rng.randf_range(-11.2, 11.5)
		var at: Vector3 = Vector3(x, 7.93 - absf(x) * 0.23 + smoothstep(-3, 4, z) * 1.98, z)
		var axes: Basis = Basis(Vector3.BACK, cave.rng.randf_range(-0.57, 0.55))
		axes = axes.rotated(Vector3.UP, cave.rng.randf_range(-1.1, 1.1))
		var size: Vector3 = Vector3(2.95, cave.rng.randf_range(1.1, 2.26), 3.65)
		cave.rock(at, size, Color("1e2e3a"), axes, 0.21, 8)
		if i % 5 != 0:
			continue
		var turn: Basis = Basis(Vector3.UP, z) * Basis(Vector3.BACK, -1.39 + 0.2 * sin(x))
		if fit(MODEL_ROOT, at + Vector3.DOWN * 1.38, Vector3(3.51, 1.35, 0.77), turn):
			continue
		var start: Vector3 = at
		for j: int in 11:
			var end: Vector3 = start + Vector3(0.13 * sin(j + x), -0.28, 0.08 * cos(j))
			var w: float = 0.15 - 0.012 * j
			span(start, end, w, w, Color("493328"))
			if j in [5, 8]:
				span(end, end + Vector3(0.26, -0.53, 0.21), w * 0.6, w * 0.6, END)
			if j == 6:
				moss(end, 0.25, 0.33)
			start = end


func _bank(cave: Grotto, at: Vector3, side: float) -> void:
	var foot: Vector3 = at - Vector3.RIGHT * side * 1.46
	var tilt: Basis = Basis(Vector3.BACK, side * cave.rng.randf_range(-0.22, 0.13))
	cave.rock(at + Vector3.UP * 3.67, Vector3(4.64, 10.63, 3.73), DARK, tilt, 0.22)
	cave.rock(at + Vector3.UP * 2.51, Vector3(4.92, 6.74, 2.25), Color("2b3d48"), tilt)
	cave.rock(foot + Vector3.UP * 0.47, Vector3(3.85, 1.78, 1.9), Color("435565"))
	cave.rock(foot + Vector3.UP * 1.35, Vector3(3.41, 0.14, 1.74), Color("56672f"))
	var root: Vector3 = foot + Vector3(-side * 1.12, 1.39, 0)
	var h: float = cave.rng.randf_range(0.84, 1.78)
	var turn: Basis = Basis(Vector3.UP, at.z * 2.3)
	if not fit(MODEL_FERN, root + Vector3.UP * h * 0.38, Vector3(1.83, h, 1.56), turn):
		cave.fern(root, h)
	moss(root - Vector3.RIGHT * side * 0.56, 0.72, 0.34, Basis(Vector3.UP, -side * PI / 2))
	cave.rock(foot + Vector3(-side * 1.64, -0.03, 0), Vector3(0.66, 0.84, 1.36),
			Color("465969"), Basis.IDENTITY, 0.09, 7)
	for j: int in 14:
		var bead: Vector3 = foot + Vector3(-side * 1.955, cave.rng.randf_range(-0.09, 0.26),
				cave.rng.randf_range(-0.42, 0.42))
		var radius: float = cave.rng.randf_range(0.065, 0.156)
		cave.rock(bead, Vector3.ONE * radius, Color("aba591"), Basis.IDENTITY, 0.14, 5)


func _cascade(cave: Grotto) -> void:
	# A continuous sheet behind broken foreground ribbons. After repair the
	# wider ribbons join up and reach farther over the shelves.
	block(Vector3(-6.84, 4, 3.5), Vector3(0.52, 8.8, 17.2), POOLS)
	for i: int in 49:
		var z: float = -4.8 + i * 0.34
		var foot: Vector3 = Vector3(-6.47 + cos(i * 3.5) * 0.19, 0, z)
		if i % 4 != 0 or done("restored"):
			var width: float = 0.56 if done("restored") else 0.34
			block(foot + Vector3.UP * 4, Vector3(0.28, 8.5, width), SPLASH)
		for j: int in 5:
			var spray: Vector3 = foot + Vector3(cave.rng.randf_range(0.08, 0.61),
					cave.rng.randf_range(-0.07, 0.27), cave.rng.randf_range(-0.18, 0.18))
			cave.rock(spray, Vector3.ONE * cave.rng.randf_range(0.03, 0.095),
					Color("c1e7e9"), Basis.IDENTITY, 0.16, 5)


func tick(_delta: float) -> void:
	if not linked_entrance and use(DOOR, "Enter Mill Hall", 2.6):
		go(2)
	if done("restored") and use(to_global(DAY), "Return to daylight", 3.0):
		go(0)


func _creel(at: Vector3) -> void:
	var centre: Vector3 = at + Vector3.UP * 0.07
	var roll: Basis = Basis(Vector3.BACK, PI * 0.5)
	if not fit(MODEL_BARREL, centre, Vector3(0.98, 1.11, 0.98), roll):
		drum(centre, 0.44, 1.08, END, Vector3.RIGHT)
		for i: int in 16:
			var axes: Basis = Basis(Vector3.RIGHT, TAU * i / 16)
			block(centre + axes.y * 0.446, Vector3(1.11, 0.054, 0.168), BOARD, axes)
		for x: float in [-0.46, -0.28, 0.28, 0.46]:
			drum(centre + Vector3.RIGHT * x, 0.49, 0.059, IRON, Vector3.RIGHT)
	var crab: Vector3 = at + Vector3(-0.72, 0.13, -0.7)
	if fit(SHORE_CRAB, crab, Vector3(0.64, 0.28, 0.48), Basis(Vector3.UP, 0.56)):
		return
	var shell_color: Color = Color("e25a26")
	drum(crab, 0.18, 0.17, shell_color)
	for s: float in [-1.0, 1.0]:
		for i: int in 3:
			span(crab, crab + Vector3(s * 0.32, -0.12, 0.13 * (i - 1)), 0.04, 0.04, shell_color)
		block(crab + Vector3(s * 0.17, 0.07, 0.21), Vector3(0.12, 0.11, 0.1), shell_color)
