extends "res://scripts/first_voyage/bay_joinery.gd"
## Gull's Rest, in metres from the centre of the boat's clearance circle.
const Bay = preload("res://scripts/first_voyage/bay_planting.gd")
const FINS := "res://assets/third_party/tripo/gull_chalk/model.glb"
const DRIFT := "res://assets/third_party/meshy/driftwood/model/model.glb"
const STEP := "res://assets/third_party/tripo/bay_stone_step/model.glb"
const LANDING := Vector3(0, 0.28, 9.35)
const PINE := Vector2(-1.25, -2.5)

var _residents: Array[Gull] = []
var _traveller: Node3D
var _rng := RandomNumberGenerator.new()
var _stone := ShaderMaterial.new()
var _noise := FastNoiseLite.new()


func build(traveller: Node3D = null) -> void:
	_traveller = traveller
	_rng.seed = 1154
	_noise.frequency = 0.48
	_stone.shader = load("res://shaders/chalk.gdshader") as Shader
	_beach()
	_bluffs()
	_pine()
	_strand()
	_grow()
	_tideline()
	var flock := GullFlock.new()
	flock.centre = Vector3.ZERO
	flock.count = 4
	flock.circle = Vector2(6, 10)
	flock.height = Vector2(5.0, 7.7)
	flock.spread = Vector2(1, 2)
	flock.painted = true
	add_child(flock)
	_summit_roost()
	_roost(_arch_point(PI * 0.5, 0.0))


func height(x: float, z: float) -> float:
	var r := Vector2(x * 0.91, z).length()
	var grit := _noise.get_noise_2d(x, z)
	var dune := 2.62 * exp(-0.015 * (x + 1.6) ** 2 - 0.041 * (z + 2.0) ** 2)
	var y := 0.87 + dune + (0.09 + 0.21 * smoothstep(0.1, 2.1, dune)) * grit
	var cove := 4.46 + 7.15 * smoothstep(-1.82, 2.08, x) + 0.28 * sin(x * 2)
	var coast := minf(cove - z, 11.5 - r)
	y -= 4.3 * smoothstep(5.75 + 0.43 * sin(z * 0.87), 7.26 + 0.47 * sin(z * 0.87), x)
	y -= 0.69 * (1.0 - smoothstep(-0.68, 5.25, coast))
	y -= 2.55 * (1.0 - smoothstep(-3.7, 0.64, coast))
	y = lerpf(y, 0.28, 1.0 - smoothstep(1.2, 3.1, Vector2(x, z - 9.3).length()))
	# Surf breaks along the lip, just seaward of both landing marks.
	y -= 0.99 * smoothstep(9.5 + 0.63 * smoothstep(0, 3, x), 11.25, z)
	y += 0.48 * exp(-0.28 * (x - 3.8) ** 2 - 0.44 * (z - 10.1) ** 2)
	return maxf(y, -3.8)


func _beach() -> void:
	const N := 144
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in N + 1:
		for i: int in N + 1:
			var x := (i - 72) * 0.2
			var z := (j - 72) * 0.2
			var y := height(x, z)
			var grass := smoothstep(1.1, 1.46, y + 0.31 * _noise.get_noise_2d(x * 2, z * 2))
			var shade := Color("f1ce9c").lerp(Color("908036"), grass)
			ground.set_color(shade.lerp(Color("487f76"), 1.0 - smoothstep(-2.6, 0.2, y)))
			ground.add_vertex(Vector3(x, y, z))
			if i and j:
				var k := i + j * (N + 1)
				for index: int in [k - N - 2, k - N - 1, k, k - N - 2, k, k - 1]:
					ground.add_index(index)
	ground.generate_normals()
	var floor_mesh := ground.commit()
	var paint := ShaderMaterial.new()
	paint.shader = _stone.shader
	paint.set_shader_parameter(&"sand", true)
	piece(Vector3.ZERO, floor_mesh, paint)
	var body := StaticBody3D.new()
	body.collision_layer = IslandPiece.SOLID_LAYER
	body.set_meta(&"step_surface", &"sand")
	body.add_to_group(GroundWalker.WALKABLE)
	add_child(body)
	var hit := CollisionShape3D.new()
	hit.shape = floor_mesh.create_trimesh_shape()
	body.add_child(hit)


func _rock(at: Vector3, size: Vector3, tilt: Vector3, path: String = Bay.SHORE_ROCK) -> ThirdPartyModel:
	var model := art(path if ResourceLoader.exists(path) else Bay.BOULDERS[0], at, size, tilt.y)
	model.rotation = tilt
	_chalk(model)
	if not model.model:
		var fallback := SphereMesh.new()
		fallback.radial_segments = 12
		fallback.rings = 5
		var rock := piece(at + Vector3.UP * size.y * 0.5, fallback, _stone)
		rock.scale = size / Vector3(1, 2, 1)
		rock.rotation = tilt
	if size.y > 1.0:
		solid(at + model.basis.y * size.y * 0.46, size * Vector3(0.7, 0.86, 0.68), tilt)
	return model


func _summit_roost() -> void:
	var rock := _rock(Vector3(-2.94, -0.65, -0.84), Vector3(3.62, 5.0, 2.97),
			Vector3(0.05, -6.79, 0.12), Bay.DOME_ROCK)
	if not rock.model:
		spot("ButtonNest", Vector3(-2.94, 4.35, -0.84))
		return
	var crown := Vector3(0, -INF, 0)
	for part: Node in rock.model.find_children("*", "MeshInstance3D", true, false):
		var stone := part as MeshInstance3D
		var frame := global_transform.affine_inverse() * stone.global_transform
		for point: Vector3 in stone.mesh.get_faces():
			var v := frame * point
			if v.y > crown.y:
				crown = v
	if crown.is_finite():
		spot("ButtonNest", crown - Vector3.UP * 0.038)
		_roost(crown)


func _chalk(model: ThirdPartyModel) -> void:
	if model.model:
		for part: Node in model.model.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = _stone


func _bluffs() -> void:
	var fins := art(FINS, Vector3(-10.12, -0.93, 3.32),
			Vector3(5.96, 7.59, 4.15), 0.016, Color(1.39, 1.29, 1.19))
	fins.rotate_object_local(Vector3.BACK, -0.77)
	fins.rotate(Vector3.BACK, -0.09)
	if fins.model:
		for child: Node in fins.model.find_children("*", "MeshInstance3D", true, false):
			_surface(child as MeshInstance3D)
		# Low, split buttresses break up both feet of the eroded arch.
		for side: int in [-1, 1]:
			var foot := Vector3(8.46 + side * 3.02, -0.87, 4.29)
			var flank := art(FINS, foot, Vector3(2.03, 3.17, 2.85), side * 1.1, Color(1.56, 1.4, 1.23))
			flank.rotation.z = side * 0.34
			solid(foot + Vector3.UP * 1.29, Vector3(1.43, 2.64, 1.75))
	else:
		_fin(Vector3(-9.43, -1, 3.1), Vector3(1.45, 6.45, 1.63), 2.94)
		_fin(Vector3(-11.26, -1, 2.3), Vector3(1.12, 5.66, 1.4), 3.52)
		_fin(Vector3(-8.67, -1, 4.52), Vector3(1.02, 5.4, 1.17), 3.91)
	for mark: Vector4 in [Vector4(-8, 5, 3.4, 1.85), Vector4(-6, 4.4, 4.5, 2.18),
			Vector4(-3.9, 4.3, 4.38, 1.96), Vector4(-10.3, 6.8, 3, 1.23),
			Vector4(-11, -2, 3, 2.6),
			Vector4(5.55, 3.25, 2.7, 2.11), Vector4(11.3, 3.7, 2.54, 1.83),
			Vector4(8.3, 7.1, 3.5, 1.04), Vector4(6.6, 8.7, 2.7, 0.81)]:
		_rock(Vector3(mark.x, -0.65, mark.y), Vector3(mark.z, mark.w + 0.65, mark.z * 0.82),
				Vector3(0.05, mark.x * 2.31, 0.12), Bay.DOME_ROCK)
	_arch()
	for i: int in 28:
		var x := _rng.randf_range(5.7, 10.2) if i % 2 else _rng.randf_range(-10.7, -6.4)
		var z := _rng.randf_range(7.2, 10.58) if x > 0 else _rng.randf_range(4.2, 8.5)
		var radius := _rng.randf_range(0.74, 2.65)
		_rock(Vector3(x, -0.71, z), Vector3(radius, 0.61+radius*0.48, radius*0.87),
				Vector3(0.14, i*0.96, -0.05), Bay.BOULDERS[i%4])
	for i: int in 57:
		var x := _rng.randf_range(-10, 10)
		var z := _rng.randf_range(-1.3, 5.7)
		if x > 5.8 or x > -2.0 and x < 2.5 or absf(x - 3.68) < 0.88 or z < 1 and x < 1:
			continue
		var w := _rng.randf_range(0.62, 2.68)
		_rock(Vector3(x, height(x, z)-w*0.44, z), Vector3(w, w*0.68, w*0.82),
				Vector3(0.1, x*2.11, -0.18), Bay.BOULDERS[i % 4])
	for i: int in 42:
		var a := _rng.randf_range(0.12, PI * 1.15)
		var x := 11.16 * cos(a)
		var z := -10.36 * sin(a)
		if x > 6.2:
			x = 6.25 + 0.34 * cos(z) if z < 0 else x
		var w := _rng.randf_range(1.1, 3.6)
		_rock(Vector3(x, -0.85, z), Vector3(w, 1.51 + w * 0.55, w), Vector3(0, a * 5, 0.15))


func _pine() -> void:
	var painter := Bay.new()
	add_child(painter)
	var tree := painter._traced(Bay.OAK_BENT, Vector2.ZERO, 1.08, 0.56,
			painter._bark(Color.WHITE, 0.18, 0.8))
	tree.position = Vector3(PINE.x, height(PINE.x, PINE.y)-1.52, PINE.y)
	tree.rotation = Vector3(0.0, 0.32, -0.2)
	tree.scale = Vector3(0.68, 0.39, 0.49)
	painter._keep_the_camera_out(tree, tree.position + Vector3.UP * 1.52)
	solid(Vector3(PINE.x + 0.65, tree.position.y + 2.3, PINE.y), Vector3(0.62, 2.0, 0.61))


func _strand() -> void:
	for i: int in 14:
		var x := _rng.randf_range(5.57, 8.05)
		var z := _rng.randf_range(10.02, 12.59)
		var width := _rng.randf_range(1.25, 2.63)
		_rock(Vector3(x, -0.68, z), Vector3(width, 0.55 + width * 0.36, width),
				Vector3(0, i * 1.95, 0.09), Bay.BOULDERS[i%4])
	for i: int in 92:
		var x := _rng.randf_range(-3.8, 5.6)
		var z := _rng.randf_range(4.0, 10.5)
		var h := height(x, z)
		if h < 0.02 or h > 1.06:
			continue
		var w := _rng.randf_range(0.06, 0.39)
		_rock(Vector3(x, h - 0.19*w, z), Vector3(w, w*0.49, w*0.78),
				Vector3(0, z*2, 0), Bay.BOULDERS[i % 4])
	for i: int in 13:
		var f := i / 12.0
		var x := 2.72 + 1.32 * sin(f * 3.6)
		var z := 6.2 - f * 7.5
		var slab := art(STEP, Vector3(x, height(x, z) - 0.35, z), Vector3(1.58, 0.46, 0.72),
				-0.54 * cos(f * 3.6), Color(1.46, 1.4, 1.34))
		_chalk(slab)
	_wrack()


func _wrack() -> void:
	# Thin branches cross the denser pieces where the last tide dropped them.
	for i: int in 7:
		var x := 3.76 + sin(i * 4.0) * 0.44
		var z := 10.2 - 0.17 * i
		var log_model := art(DRIFT, Vector3(x, height(x, z) - 0.36, z),
				Vector3(3.62 - i * 0.2, 0.68, 0.85), i * 2.98 + 0.62,
				Color(2.25, 1.77, 1.27))
		log_model.rotation.z = sin(i * 1.6) * 0.22
	for i: int in 4:
		var x := 3.69 + (i - 1.5) * 0.72
		var z := 10.22 - 0.17 * sin(i * 3.7)
		var branch := art(DRIFT, Vector3(x, height(x, z) - 0.25, z),
				Vector3(2.22, 0.41, 0.54), 0.12 + i * 2.87, Color(1.67,1.31,1.07))
		branch.rotation.z = 0.39 if i < 2 else -0.32
	for i: int in 35:
		var x := 3.55 + cos(i * 3.8) * (1.2 + 0.74 * sin(i * 4.0))
		var z := 10.46 + 0.33 * sin(i * 2.2)
		var w := 0.39 + 0.2 * cos(i)
		_rock(Vector3(x, height(x,z) - 0.21 * w, z), Vector3(w, w * 0.72, w),
				Vector3(0.09, i * 1.57, 0.18), Bay.BOULDERS[i % 4])


func _grow() -> void:
	if not ResourceLoader.exists(Bay.TUFTS[0]):
		return
	var mesh := ReefSchool.mesh_of(Bay.TUFTS[0])
	var blades := MultiMesh.new()
	blades.transform_format = MultiMesh.TRANSFORM_3D
	blades.use_colors = true
	blades.mesh = mesh
	blades.instance_count = 4800
	var n := 0
	for i: int in 12500:
		var x := _rng.randf_range(-10, 10)
		var z := _rng.randf_range(-9, 6.3)
		var y := height(x, z)
		if y < 1.34 + _noise.get_noise_2d(x, z) * 0.3:
			continue
		var step_x := 2.72 + 1.32 * sin((6.2 - z) / 7.5 * 3.6)
		if z > -1.4 and absf(x - step_x) < 0.66:
			continue
		var size := _rng.randf_range(0.18, 0.48)
		var frame := Basis(Vector3.UP, _rng.randf_range(0, TAU))
		frame = frame.scaled(Vector3(0.55, size, 0.55))
		blades.set_instance_transform(n, Transform3D(frame, Vector3(x, y - 0.065, z)))
		var gold := _noise.get_noise_2d(x, z) * 0.65 + _rng.randf_range(0.25, 0.81)
		blades.set_instance_color(n, Color("686125").lerp(Color("e6b64e"), gold))
		n += 1
		if n == blades.instance_count - 300:
			break
	# A thin, uneven lip of grass runs over the sea arch.
	for i: int in 300:
		var a := _rng.randf_range(0.89, 2.27)
		var u := _rng.randf_range(-0.48, 0.43)
		var at := _arch_point(a, u)
		var frame := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		frame = frame.scaled(Vector3(0.39, _rng.randf_range(0.13, 0.29), 0.39))
		blades.set_instance_transform(n, Transform3D(frame, at - Vector3.UP * 0.047))
		blades.set_instance_color(n, Color("937729").lerp(Color("dbbe66"), _rng.randf()))
		n += 1
	blades.visible_instance_count = n
	var tuft := MultiMeshInstance3D.new()
	tuft.multimesh = blades
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/sea_oats.gdshader") as Shader
	tuft.material_override = paint
	add_child(tuft)
	for centre: Vector2 in [Vector2(-4.7, 1.8), Vector2(-3, 2.4), Vector2(-0.37, 2.78),
			Vector2(5.08, 3.22), Vector2(5.32, 6.14), Vector2(-7.9, -2.7), Vector2(4.6, -5.97), Vector2(-1.32, -6.72), Vector2(2.9, -2.6)]:
		for i: int in 9:
			var x := centre.x + _rng.randf_range(-1.3, 1.3)
			var z := centre.y + _rng.randf_range(-0.68, 0.68)
			var h := _rng.randf_range(0.32, 0.59)
			art(Bay.COW_PARSLEY, Vector3(x, height(x, z) - 0.06, z),
					Vector3(0.76, h, 0.72), x * 3.1, Color(1.9, 0.84, 1.25))


# The exposed bedding planes narrow and shear together towards the summit.
func _fin(at: Vector3, size: Vector3, lean: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 16
	for i: int in 16:
		var u := i / 15.0
		var width := (1.0 - pow(u, 3.0)) * (1.0 - 0.47 * u) + 0.025
		for j: int in AROUND:
			var a := TAU * j / AROUND
			var ridge := 0.91 + 0.12 * sin(7 * a + at.x)
			var s := width * (ridge + 0.038 * sin(i * 2.8 + a * 11))
			var x := cos(a) * s + lean * u + 0.05 * sin(u * TAU)
			var y := u + 0.04 * s * cos(a + 0.6)
			st.add_vertex(size * Vector3(x, y, sin(a)*s))
			if i > 0:
				var b := (i - 1) * AROUND + j
				var k := (i - 1) * AROUND + (j + 1) % AROUND
				for index: int in [b, k, k+AROUND, b, k+AROUND, b+AROUND]:
					st.add_index(index)
	for j: int in range(1, AROUND - 1):
		for index: int in [0, j, j+1]:
			st.add_index(15 * AROUND + index)
	st.generate_normals()
	var face := piece(at, st.commit(), _stone)
	_surface(face)


func _surface(face: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = IslandPiece.SOLID_LAYER
	body.set_meta(&"step_surface", &"rough_rock")
	add_child(body)
	var hit := CollisionShape3D.new()
	var hull := face.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	hull.backface_collision = true
	hit.shape = hull
	hit.transform = global_transform.affine_inverse() * face.global_transform
	body.add_child(hit)


func _arch() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 32
	for i: int in 49:
		var a := PI * i / 48
		for j: int in SIDES:
			var t := TAU * j / SIDES
			st.add_vertex(_arch_point(a, t))
			if i > 0:
				var b := (i - 1) * SIDES + j
				var k := (i - 1) * SIDES + (j + 1) % SIDES
				for index: int in [b, b+SIDES, k+SIDES, b, k+SIDES, k]:
					st.add_index(index)
	st.generate_normals()
	_surface(piece(Vector3.ZERO, st.commit(), _stone))


func _roost(at: Vector3) -> void:
	at.y -= 0.038
	var brush := colour("b07a3e", 0.24)
	for i: int in 22:
		var angle := TAU * i / 22
		var out := Vector3(cos(angle), 0, sin(angle))
		var centre := at + out * 0.29 + Vector3.UP * _rng.randf_range(-0.08, 0.045)
		var twig := out.cross(Vector3.UP) * _rng.randf_range(0.14, 0.28)
		rod(centre - twig, centre + twig + Vector3.UP * 0.055, 0.034, brush)
	var bird := Gull.new()
	bird.top_level = true
	add_child(bird)
	bird.rotation.y = 0.9
	bird.seed_value = _rng.randi()
	bird.sit_on(GullPerch.make(GullPerch.Kind.JETTY, self, at), Vector3.ZERO)
	bird.step(0.016, Vector3.ZERO, WindModel.shared)
	_residents.append(bird)


func _process(delta: float) -> void:
	if is_instance_valid(_traveller):
		for bird: Gull in _residents:
			bird.step(delta, _traveller.global_position, WindModel.shared)


func _tideline() -> void:
	for mark: Vector3 in [Vector3(-9.6, 8.35, 3.1), Vector3(-8.5, 9.2, 2.0),
			Vector3(-6.4, 7.7, 2.8), Vector3(-5.7, 7.4, 1.85), Vector3(-4.7, 6.8, 1.5),
			Vector3(5.66, 12.03, 1.66), Vector3(6.93, 12.45, 2.02), Vector3(8.4, 11.65, 3.1),
			Vector3(10.5, 9.8, 2.5), Vector3(11.8, 5.8, 1.86), Vector3(5.65, 10.3, 2.26)]:
		var w := mark.z
		art(Bay.WEED_ROCK, Vector3(mark.x, -w*0.31, mark.y), Vector3(w, w*0.58, w*0.89),
				mark.x * 4.96, Color(1.16, 1.08, 0.93))


func _arch_point(a: float, t: float) -> Vector3:
	var w := 0.52 + 0.09 * cos(a * 7) + 0.085 * sin(a * 18 + 3*t)
	var x := 8.46 - (2.92 + w * cos(t)) * cos(a)
	var y := -0.44 + (3.07 + w * cos(t)) * pow(maxf(0, sin(a)), 0.84)
	y += sin(a) * (0.095 * cos(8*a) - 0.07 + 0.054 * sin(t*7 + a*4))
	var z := 3.86 + sin(t) * (1.19 + 0.4 * sin(a * 4)) + 0.26 * cos(a * 5)
	return Vector3(x, y, z)
