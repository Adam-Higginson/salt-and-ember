@tool
extends "res://scripts/great_mooring/blockout.gd"
## The wheel pit was cut out of the cliff. The two tiers of masonry stop
## at the rock roof, leaving the galleries recessed in the wall.

const Portal = preload("res://scripts/great_mooring/route.gd")
const OCEAN: ShaderMaterial = preload("res://assets/placeholder/materials/water_dusk.tres")
const FLUME: String = "res://assets/third_party/tripo/great_mooring/millflume.glb"
const ARCADE: String = "res://assets/third_party/tripo/great_mooring/millbay.glb"
const CLIFF: String = "res://assets/third_party/tripo/great_mooring/millcliff.glb"
const UPPER_FLOOR: float = 6.55


func build() -> void:
	_pool()
	for i: int in 32:
		var axes: Basis = Basis(Vector3.UP, TAU * i / 32.0)
		if i in [1, 31]:
			var shift: float = 1.34 if i == 1 else -1.34
			block(axes.z * 22 + axes.x * shift + Vector3.UP * 6,
					Vector3(1.87, 32, 1.6), DARK, axes, true)
		elif i != 0:
			block(axes.z * 22.0 + Vector3.UP * 6, Vector3(4.55, 32, 1.6), DARK, axes, true)
		else:
			block(axes.z * 22.0 + Vector3.UP * 14, Vector3(4.55, 16, 1.6), DARK, axes)
		if ResourceLoader.exists(CLIFF):
			continue
		# A faceted wall rising away from the parapet, clad in dark rock.
		for j: int in 3:
			var h: float = sin(3.8 * i + 4.3 * j)
			var tilt: Basis = axes * Basis(Vector3.RIGHT, 0.21 * h)
			var ledge: Vector3 = axes.z * (20.83 + h * 0.53) + Vector3.UP * (15.64 + h)
			block(ledge + axes.x * (j - 1) * 1.5, Vector3(2.4, 7, 2.9), DARK, tilt)
		if i % 3 == 1:
			moss(axes.z * 19.6 + Vector3.UP * 14.3, 2.4, 1.64, axes.rotated(Vector3.UP, PI))
	block(Vector3.UP * 23, Vector3(48, 1, 48), DARK)
	if ResourceLoader.exists(CLIFF):
		_overhang()
	else:
		_ceiling()
	_arcade(false)
	_arcade(true)
	_entrance()
	_routes()
	_aqueduct()


func _pool() -> void:
	# The same home-water material, with the sky replaced by the light in the cave.
	var surface: ShaderMaterial = OCEAN.duplicate() as ShaderMaterial
	# The shader cuts a hole around the ship. Park that cutout outside the hall.
	var away: Transform3D = Transform3D(Basis.IDENTITY, Vector3(100, 0, 100))
	surface.set_shader_parameter(&"hull_inverse", Projection(away))
	surface.set_shader_parameter(&"reflect_sky", 0.0)
	surface.set_shader_parameter(&"sky_reflection", Color("6bb0bd"))
	surface.set_shader_parameter(&"deep_color", Color("094558"))
	surface.set_shader_parameter(&"crest_color", Color("23958f"))
	surface.set_shader_parameter(&"clear_tint", Color("44b5ac"))
	surface.set_shader_parameter(&"foam_color", Color("9ad9d4"))
	surface.set_shader_parameter(&"edge_foam", 0.78)
	surface.set_shader_parameter(&"edge_foam_width", 0.38)
	surface.set_shader_parameter(&"edge_foam_sun", 0.0)
	surface.set_shader_parameter(&"crest_foam_from", 0.78)
	surface.set_shader_parameter(&"night_glow", 0.65)
	surface.set_shader_parameter(&"glimmer", 0.34)
	surface.set_shader_parameter(&"glitter", 0.0)
	surface.set_shader_parameter(&"sun_path", 0.0)
	surface.set_shader_parameter(&"sky_clouds", 0.0)
	surface.set_shader_parameter(&"lamp_streaks", 0.58)
	surface.set_shader_parameter(&"lamp_streak_width", 0.043)
	surface.set_shader_parameter(&"lamp_reach", 18.0)
	surface.set_shader_parameter(&"paint_wave_length", 2.8)
	surface.set_shader_parameter(&"detail_scale", 0.13)
	surface.set_shader_parameter(&"detail_strength", 0.27)
	var grid: PlaneMesh = PlaneMesh.new()
	grid.size = Vector2(47, 47)
	grid.subdivide_width = 223
	grid.subdivide_depth = 223
	var pool: Sea = Sea.new()
	pool.name = "MillPool"
	pool.mesh = grid
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.material_override = surface
	pool.position.y = -2.30
	pool.settings = WaveSettings.new()
	pool.settings.time_scale = 0.74
	pool.settings.layers = [
		_swell(238, 4.3, 0.076, 0.22),
		_swell(114, 2.1, 0.038, 0.14),
		_swell(27, 1.2, 0.021, 0.12),
	]
	add_child(pool)
	if not Engine.is_editor_hint():
		_reflect_lamps.call_deferred(pool)


func _swell(direction: float, length_m: float, height: float, peak: float) -> WaveLayer:
	var layer: WaveLayer = WaveLayer.new()
	layer.direction_degrees = direction
	layer.wavelength = length_m
	layer.amplitude = height
	layer.peak = peak
	return layer


func _reflect_lamps(pool: Sea) -> void:
	var lights: LampReflections = LampReflections.new()
	lights.sea = pool
	lights.search = get_parent()
	pool.add_child(lights)
	# The workshop lanterns are built directly, outside the island lantern system.
	for source: Node in get_parent().find_children("*", "OmniLight3D", true, false):
		var light: OmniLight3D = source as OmniLight3D
		if light.light_color == Color("ffae56") and not lights.lights.has(light):
			lights.lights.append(light)


func _overhang() -> void:
	# Irregular ledges break up the round masonry above the second storey.
	for i: int in 16:
		var angle: float = TAU * i / 16.0
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, angle)
		var at: Vector3 = out * (19.8 + 0.73 * sin(i * 5.3))
		at.y = 15.99 + 0.6 * cos(i * 1.83)
		prop(CLIFF, at, Vector3.ONE * (11.7 + 1.1 * sin(i * 3.8)), angle + i * 1.37)
	for i: int in 9:
		var angle: float = TAU * i / 9.0
		var at: Vector3 = Vector3.BACK.rotated(Vector3.UP, angle) * 10.7
		at.y = 20.39 + sin(i * 2.5)
		prop(CLIFF, at, Vector3.ONE * 11.9, angle + 0.8 * i)


func _arcade(upper: bool) -> void:
	if upper and ResourceLoader.exists(ARCADE):
		_upper_walk()
		return
	# The lower bays line up with the four doors. The upper arches have a
	# tighter rhythm and share an uninterrupted maintenance walk.
	var count: int = 32 if upper else 24
	var step: float = TAU / count
	var floor_y: float = UPPER_FLOOR if upper else -0.62
	var crown: float = 11.75 if upper else UPPER_FLOOR
	var radius: float = 1.55 if upper else 2.15
	var width: float = 0.45 if upper else 0.58
	var spring: float = crown - radius - width - 0.4
	var arch_mesh: ArrayMesh = Portal.arch_stones(radius, width, 1.36, 11)
	var length: float = 39.3 * tan(step / 2.0)
	for i: int in count:
		var axes: Basis = Basis(Vector3.UP, PI + i * step)
		var wall: Vector3 = -axes.z * 19.65
		var lip: Vector3 = wall + axes.z * 1.1 + Vector3.UP * crown
		block(lip - axes.z * 1.28 + Vector3.DOWN * 0.21,
				Vector3(length + 0.06, 0.42, 2.6), STONE, axes)
		block(lip - axes.z * 0.53 + Vector3.DOWN * 0.41,
				Vector3(length - 0.16, 0.14, 0.91), DARK, axes)
		_railing(axes, lip, step)
		if i % 4 == 2 or i % 7 == 1:
			moss(lip + axes.x * 0.47, 1.72, 0.63, axes)
		if not upper and i in [0, 1, 2, 7, 17, 23]:
			continue
		var bottom: float = floor_y if upper else -2.95
		var height: float = crown - bottom - 0.33
		if fit(MODEL_ARCH, wall + Vector3.UP * (bottom + height * 0.5),
				Vector3(length + 0.14, height, 1.52), axes):
			continue
		var arch: MeshInstance3D = MeshInstance3D.new()
		arch.mesh = arch_mesh
		arch.transform = Transform3D(axes, wall + Vector3.UP * spring)
		add_child(arch)
		var pillar: Basis = axes * Basis(Vector3.UP, step * 0.5)
		var axis: Vector3 = -pillar.z * 20.41
		var courses: int = 5 if upper else 10
		var base: float = floor_y if upper else -3.0
		var rise: float = (spring - base) / courses
		for j: int in courses:
			var centre: Vector3 = axis + Vector3.UP * (base + rise * (j + 0.5))
			block(centre, Vector3(length - 2 * radius + 0.06, rise - 0.015, 1.54), STONE, pillar)
		block(axis + Vector3.UP * spring, Vector3(width * 2.36, 0.15, 1.72), STONE, pillar)
		# Fill the spandrels behind the ring without closing the arch opening.
		for side: float in [-1, 1]:
			for j: int in 7:
				var x: float = radius * (j + 0.5) / 7.0
				var low: float = spring + sqrt(radius * radius - x * x) + 0.16
				var middle: Vector3 = wall + axes.x * side * x + Vector3.UP * (low + crown) * 0.5
				block(middle - axes.z * 0.57, Vector3(radius / 7.0, crown - low, 0.85), DARK, axes)
		block(axis + Vector3.UP * (spring + crown) * 0.5 - pillar.z * 0.15,
				Vector3(length - 2 * radius + 0.12, crown - spring, 1.4), DARK, pillar)
		if (i + (1 if upper else 2)) % 5 == 0:
			var niche: Vector3 = wall - axes.z * 1.11 + Vector3.UP * (floor_y + 2.1)
			block(niche - axes.z * 0.3, Vector3(0.8, 1.36, 0.12), END, axes)
			_lamp(niche, 4.2)


func _upper_walk() -> void:
	# A deeper ledge on the workshop side pushes the lanterns out of shadow.
	for i: int in 13:
		var angle: float = TAU * i / 13.0
		var inward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, angle)
		var centre: Vector3 = -inward * (20.09 + sin(i * 4.1) * 0.18)
		centre.y = 8.91
		prop(ARCADE, centre, Vector3.ONE * 10.17, angle + PI / 2)
		if i % 3 != 1:
			var lantern: Vector3 = centre + inward * 1.72 + Vector3.DOWN * 0.25
			_lamp(lantern, 5.4)
			drum(lantern + Vector3.UP * 1.27, 0.025, 1.42, IRON)


func _railing(axes: Basis, lip: Vector3, step: float) -> void:
	var length: float = 2.0 * 18.83 * tan(step * 0.5)
	var centre: Vector3 = lip - axes.z * 0.28
	if fit(MODEL_RAIL, centre + Vector3.UP * 0.51, Vector3(length + 0.11, 1.1, 0.18), axes):
		return
	for i: int in 2:
		var base: Vector3 = centre - axes.x * length * i * 0.5
		block(base + Vector3.UP * 0.51, Vector3(0.12, 1.04, 0.12), END, axes)
		block(base + Vector3.UP * 1.03, Vector3(0.16, 0.07, 0.16), IRON, axes)
	for h: float in [0.41, 0.89]:
		block(centre + Vector3.UP * h, Vector3(length + 0.03, 0.09, 0.09), OAK, axes)


func _entrance() -> void:
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 5.68, 2.8, 23.7), Vector3(2, 6, 7), STONE, Basis.IDENTITY, true)
		block(Vector3(side * 3.46, -1.59, 23), Vector3(2.96, 3.14, 8.26), DARK)
		var post: Vector3 = Vector3(side * 3.76, 0, 19.0)
		if not prop(MODEL_OAK, post + Vector3.UP * 2.9, Vector3(3.46, 5.8, 3.6)):
			block(post + Vector3.UP * 2.9, Vector3(0.51, 5.8, 0.56), OAK)
		block(post + Vector3.UP * 0.28, Vector3(0.59, 0.62, 0.61), DARK)
		block(post + Vector3.UP * 0.64, Vector3(0.54, 0.14, 0.58), IRON)
		moss(post + Vector3(0, 0.59, 0.3), 0.42, 0.23)
		moss(post + Vector3(-side * 0.17, 1.23, 0.31), 0.31, 0.4)
		for y: float in [0.92, 4.24]:
			var belt: Vector3 = post + Vector3.UP * y
			block(belt, Vector3(0.55, 0.178, 0.6), IRON)
			for edge: float in [-1, 1]:
				var bolt: Vector3 = belt + Vector3(edge * 0.16, 0, 0.302)
				block(bolt, Vector3(0.052, 0.052, 0.03), GOLD, Basis(Vector3.BACK, 0.78))
				block(belt + Vector3(-side * 0.276, 0, edge * 0.17),
						Vector3(0.033, 0.062, 0.062), GOLD, Basis(Vector3.RIGHT, 0.78))
		span(post + Vector3.UP * 4.28, Vector3(side * 2.36, 5.5, 19.0), 0.42, 0.4, OAK)
		# The eyelets stand proud of the post so the light picks up their silhouettes.
		var hook: Vector3 = Vector3(side * 3.56, 3.48, 19.33)
		block(hook + Vector3(0, 0.135, -0.055), Vector3(0.104, 0.165, 0.14), GOLD)
		drum(hook + Vector3(0, 0.16, 0.025), 0.022, 0.036, IRON, Vector3.BACK)
		forged_ring(hook, 0.221, Vector3.BACK)
		_lamp(Vector3(side * 4.28, 2.45, 22.6), 5.0)
	block(Vector3(0, 5.9, 23.2), Vector3(11, 0.8, 8), END, Basis.IDENTITY, true)
	block(Vector3(0, 2.75, 27.1), Vector3(10, 5.5, 0.55), OAK, Basis.IDENTITY, true)
	if not fit(MODEL_GATE, Vector3(0, 2.75, 26.77), Vector3(4.48, 5.5, 0.29), Basis(Vector3.UP, PI)):
		for i: int in 13:
			block(Vector3((i - 6) * 0.34, 2.73, 26.82), Vector3(0.33, 5.5, 0.09), END)
		for h: float in [0.95, 3.12, 4.8]:
			block(Vector3(0, h, 26.73), Vector3(4.4, 0.21, 0.13), IRON)
			for i: int in 6:
				block(Vector3((i - 2.5) * 0.72, h, 26.65), Vector3(0.07, 0.07, 0.05), GOLD)
	forged_ring(Vector3(0, 1.88, 26.63), 0.24, Vector3.FORWARD)


func _routes() -> void:
	var lift: Basis = Basis(Vector3.UP, PI / 6)
	barrier(lift.z * 19.86 + Vector3.UP * 2.45, Vector3(4.4, 5.0, 0.28), lift)
	for s: float in [-1.0, 1.0]:
		block(lift.z * 19.8 + lift.x * s * 2 + Vector3.UP, Vector3(0.42, 16, 0.42), IRON, lift)
		var jib: Vector3 = lift.z * 19.6 + lift.x * s * 1.05 + Vector3.UP * 5.26
		if not fit(MODEL_PULLEY, jib, Vector3(1.09, 1.32, 0.62), lift):
			drum(jib, 0.54, 0.27, END, -lift.z)
			drum(jib - lift.z * 0.15, 0.17, 0.12, GOLD, -lift.z)
	if not fit(MODEL_GRILLE, lift.z * 19.8 + Vector3.UP * 1.6, Vector3(3.96, 3.2, 0.27), lift):
		for i: int in 9:
			block(lift.z * 19.8 + lift.x * (i - 4) * 0.44 + Vector3.UP * 1.6,
					Vector3(0.13, 3.2, 0.13), IRON, lift)
	for h: float in [0.24, 3.2, 5.0]:
		block(lift.z * 19.8 + Vector3.UP * h, Vector3(4.4, 0.32, 0.44), END, lift)
	_lamp(lift.z * 19.1 + Vector3.UP * 4.95, 5.0)
	forged_ring(lift.z * 19.46 + Vector3.UP * 4.02, 0.51, lift.z)


func _aqueduct() -> void:
	# Align the lip with the sluice stream and leave the wheel free underneath.
	if prop(FLUME, Vector3(-10.38, 6.79, -1.50), Vector3.ONE * 21.9, -PI / 2.0):
		return
	block(Vector3(-10.5, 14.13, -1.5), Vector3(22, 0.42, 3.2), END)
	for side: float in [-1.0, 1.0]:
		for panel: int in 8:
			var at: Vector3 = Vector3(-20.125 + panel * 2.75, 14.87, -1.5 + side * 1.53)
			if fit(MODEL_BUCKET, at, Vector3(2.78, 1.27, 0.23)):
				continue
			block(at, Vector3(2.75, 1.27, 0.23), OAK)
		block(Vector3(-10.5, 15.56, -1.5 + side * 1.53), Vector3(22, 0.13, 0.3), BOARD)
	for i: int in 9:
		var x: float = -20.5 + i * 2.55
		block(Vector3(x, 13.8, -1.5), Vector3(0.36, 0.26, 3.85), END)
		for side: float in [-1.0, 1.0]:
			block(Vector3(x, 14.8, -1.5 + side * 1.68), Vector3(0.29, 1.85, 0.15), IRON)
			for h: float in [14.17, 15.46]:
				block(Vector3(x, h, -1.5 + side * 1.77), Vector3(0.09, 0.09, 0.05), GOLD)
	for z: float in [-3, 0]:
		if not fit(MODEL_SPOKE, Vector3(-10.3, 5.6, z), Vector3(0.93, 16.5, 0.93)):
			block(Vector3(-10.3, 5.6, z), Vector3(0.83, 16.5, 0.82), END)
		for h: float in [-0.52, 0.4, 1.26]:
			block(Vector3(-10.3, h, z), Vector3(1.14, 0.21, 1.18), IRON)
		for side: float in [-1.0, 1.0]:
			span(Vector3(-10.3, 9.6, z), Vector3(-10.3 + side * 3, 13.79, z), 0.55, 0.54, OAK)
		block(Vector3(-10.3, 13.4, z), Vector3(1.62, 0.58, 0.98), END)
		moss(Vector3(-10.3, 0.49, z + 0.58), 1.16, 0.78)


func _ceiling() -> void:
	# Short teeth in the centre, deeper fractured shelves where roof meets wall.
	var rock: SurfaceTool = SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	rock.set_smooth_group(-1)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12376
	for i: int in 87:
		var axis: Vector3 = Vector3.BACK.rotated(Vector3.UP, i * TAU / 87)
		var top: Vector3 = axis * rng.randf_range(18.7, 20.7) + Vector3.UP * 22.65
		_tooth(rock, rng, top, rng.randf_range(2.7, 4.9), rng.randf_range(7.0, 11.5))
		for j: int in 3:
			_tooth(rock, rng, top - axis * rng.randf_range(1, 3.4),
					rng.randf_range(0.6, 1.3), rng.randf_range(6.0, 11.2))
	for i: int in 220:
		var axis: Vector3 = Vector3.BACK.rotated(Vector3.UP, rng.randf_range(0, TAU))
		var top: Vector3 = axis * rng.randf_range(0, 17) + Vector3.UP * 22.65
		_tooth(rock, rng, top, rng.randf_range(1.2, 3.1), rng.randf_range(1.2, 5.3))
	rock.generate_normals()
	rock.set_material(Finish.surface(Color("293848"), false))
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = rock.commit()
	add_child(view)


func _tooth(rock: SurfaceTool, rng: RandomNumberGenerator, top: Vector3,
		radius: float, height: float) -> void:
	var tip: Vector3 = top + Vector3.DOWN * height + Vector3.RIGHT * rng.randf_range(-0.6, 0.6)
	var rim: PackedVector3Array = []
	var edge: PackedVector3Array = []
	for i: int in 6:
		var spoke: Vector3 = Vector3.RIGHT.rotated(Vector3.DOWN, i * TAU / 6)
		rim.append(top + spoke * radius * rng.randf_range(0.86, 1.2))
		edge.append(top.lerp(tip, rng.randf_range(0.56, 0.83)) + spoke * radius * 0.52)
	for i: int in 6:
		var j: int = (i + 1) % 6
		for point: Vector3 in [rim[i], edge[i], edge[j], rim[i], edge[j], rim[j],
				edge[i], tip, edge[j]]:
			rock.add_vertex(point)
