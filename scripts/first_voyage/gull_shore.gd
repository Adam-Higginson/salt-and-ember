extends "res://scripts/first_voyage/bay_joinery.gd"
## Fixed land, cut stone, driftwood and planting positions come from tools/props/gulls_rest.py.
const Bay = preload("res://scripts/first_voyage/bay_planting.gd")
const COAST = preload("res://assets/placeholder/bay/gulls_rest.glb")
const FINS := "res://assets/third_party/tripo/gull_chalk/model.glb"
const LIGHT_GULL = preload("res://shaders/chalk_gull.gdshader")
const CHALK = preload("res://shaders/chalk.gdshader")

var _residents: Array[Gull] = []
var _traveller: Node3D
var _rng := RandomNumberGenerator.new()
var _stone := ShaderMaterial.new()
var _coast: Node3D


func build(traveller: Node3D = null) -> void:
	_traveller = traveller
	_rng.seed = 1154
	_stone.shader = CHALK
	_coast = COAST.instantiate() as Node3D
	add_child(_coast)
	var sand := ShaderMaterial.new()
	sand.shader = CHALK
	sand.set_shader_parameter(&"sand", true)
	var weed := ShaderMaterial.new()
	weed.shader = CHALK
	weed.set_shader_parameter(&"wrack", true)
	var wood := ShaderMaterial.new()
	wood.shader = CHALK
	wood.set_shader_parameter(&"wood", true)
	for child: Node in _coast.get_children():
		if not child is MeshInstance3D:
			continue
		var part := child as MeshInstance3D
		match part.name:
			&"Tufts", &"Blossoms", &"OakForks":
				part.hide()
			&"Strand":
				part.material_override = sand
				_surface(part, &"sand")
			&"Wrack":
				part.material_override = weed
			&"DriftAndRoots", &"NestReeds":
				part.material_override = wood
			&"SplitChalk":
				var pale := _stone.duplicate() as ShaderMaterial
				pale.set_shader_parameter(&"split", true)
				part.material_override = pale
				_surface(part)
			&"Treads", &"Shingle":
				# Follow the slope underneath instead of catching feet on each lip.
				part.material_override = _stone
			_:
				part.material_override = _stone
				_surface(part)
	_bluffs()
	_pine()
	_grow()
	_tideline()
	_roost(anchor(^"ButtonNest"))
	_roost(anchor(^"ArchNest"))
	_roost(anchor(^"SillPerch"))
	var flock := GullFlock.new()
	flock.centre = Vector3.ZERO
	flock.count = 4
	flock.circle = Vector2(6, 10)
	flock.height = Vector2(5.0, 7.7)
	flock.spread = Vector2(1, 2)
	flock.painted = true
	add_child(flock)
	_sea_light(flock)

# Let sunlight reflected by the chalk reach the shaded side of the wings.
# Only the painted rig has a feather texture. Keep the fallback intact.
func _sea_light(birds: Node3D) -> void:
	for child: Node in birds.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var coat := part.get_active_material(0) as StandardMaterial3D
		if not coat or not coat.albedo_texture:
			continue
		var paint := ShaderMaterial.new()
		paint.shader = LIGHT_GULL
		paint.set_shader_parameter(&"feathers", coat.albedo_texture)
		part.material_override = paint


func anchor(path: NodePath) -> Vector3:
	return to_local((_coast.get_node(path) as Node3D).global_position)


func nest() -> Node3D:
	return _coast.get_node(^"ButtonNest") as Node3D


func _bluffs() -> void:
	var pin := _coast.get_node(^"Pinnacles") as Node3D
	var fins := ThirdPartyModel.new()
	fins.path = FINS
	fins.stretch = true
	fins.fit_size = pin.scale
	fins.position = pin.position
	fins.rotation = pin.rotation
	fins.surface = ShaderMaterial.new()
	fins.surface.shader = CHALK
	fins.surface.set_shader_parameter(&"pinnacle", true)
	add_child(fins)
	if fins.model:
		for child: Node in fins.model.find_children("*", "MeshInstance3D", true, false):
			_surface(child as MeshInstance3D)
	else:
		_fin(Vector3(-9.43, -1, 3.1), Vector3(1.45, 6.45, 1.63), 2.94)
		_fin(Vector3(-11.26, -1, 2.3), Vector3(1.12, 5.66, 1.4), 3.52)
		_fin(Vector3(-8.67, -1, 4.52), Vector3(1.02, 5.4, 1.17), 3.91)


func _pine() -> void:
	var painter := Bay.new()
	add_child(painter)
	var bark := painter._bark(Color(1.22, 1.25, 1.23), 0.32, 1.08)
	var tree := painter._traced(Bay.OAK_BENT, Vector2.ZERO, 1.04, 0.43, bark)
	var foot := anchor(^"PineFoot")
	tree.position = foot + Vector3(0.12, -1.36, 0)
	tree.rotation = Vector3(-0.085, -0.21, -0.29)
	tree.scale = Vector3(0.72, 0.378, 0.49)
	bark.set_shader_parameter(&"sunward", Vector3(-0.72, 0.81, 0.6))
	bark.set_shader_parameter(&"plate_light", Color("aa896a"))
	bark.set_shader_parameter(&"plate_dark", Color("392729"))
	bark.set_shader_parameter(&"sun_color", Color("ffdeb8"))
	bark.set_shader_parameter(&"close_moss", true)
	bark.set_shader_parameter(&"inking", 1.0)
	# OakForks includes the wind oak's bent trunk. Keep its original leaf
	# markers and the camera guard around the unchanged foot.
	(tree.get_node(^"Wood") as MeshInstance3D).hide()
	var forks := _coast.get_node(^"OakForks") as MeshInstance3D
	forks.material_override = bark
	forks.show()
	_shape_crown(tree)
	painter._keep_the_camera_out(tree, foot)
	solid(foot + Vector3(0.65, 0.78, 0), Vector3(0.62, 2.0, 0.61))


# The bay oak includes the shrubs on its original bank. Keep only the high
# sprays and sweep their tips along the exposed forks above the landing.
func _shape_crown(tree: Node3D) -> void:
	var sprays := tree.get_node(^"Sprays") as MultiMeshInstance3D
	var paint := sprays.material_override as ShaderMaterial
	paint.set_shader_parameter(&"shade_color", Color("211b19"))
	paint.set_shader_parameter(&"leaf_color", Color("31401a"))
	paint.set_shader_parameter(&"gold_color", Color("a88928"))
	var source := sprays.multimesh
	var crown := MultiMesh.new()
	crown.transform_format = source.transform_format
	crown.use_custom_data = true
	crown.mesh = source.mesh
	crown.instance_count = source.instance_count
	var to_tree := tree.transform.affine_inverse()
	var kept := 0
	for i: int in crown.instance_count:
		var leaf := source.get_instance_transform(i)
		var p := leaf.origin
		if p.y < 9.82 or p.x < -2.79 or (p.y < 10.91 and p.x > 2.8):
			continue
		var tip := smoothstep(2.4, 6.5, p.x)
		p.x = 1.03 + p.x * 0.95 + 0.94 * tip
		p.y = 13.54 + (p.y - 12.75) * (0.88 - 0.32 * tip) + 0.13 * p.x - 0.51 * tip
		p.y -= 0.21 * (1.0 - smoothstep(-0.6, 2.1, p.x))
		# Round off separate pads, with open sky between the leeward forks.
		var pad := sin(p.x * 2.58 + 0.62 * p.z) * cos(1.49 * p.z - 0.43 * p.x)
		p.y += 0.49 * pad + 0.19 * sin(p.z * 3.81 + p.x * 3.01)
		p.y -= 1.05 * smoothstep(4.25, 5.36, p.x)
		p.y += 1.78 * smoothstep(5.36, 8.0, p.x)
		# Lift the centre pad above the new elbow and shelter the low tips.
		var reach := smoothstep(4.25, 7.55, p.x)
		var crest := 1.0 - smoothstep(0.0, 1.94, absf(p.x - 1.54))
		p.y += 0.61 - 0.36 * tip + 0.94 * crest - 1.49 * reach
		p.y += 0.15 * sin(p.x * 3.2 + p.z) - 0.25 * cos(p.z * 2.5 + p.x * 0.67)
		p.y += (0.31 * smoothstep(3.34, 4.8, p.x) + 0.79 * smoothstep(4.0, 5.3, p.x)) * (1.0 - reach)
		p.x -= 0.36 + 0.53 * reach
		# Set the pads over the bent forks in island space before applying wind.
		var pad_pos := tree.transform * p
		pad_pos.x += 0.13
		pad_pos.y -= 0.34 * smoothstep(0.3, 3.1, pad_pos.x) * (1.0 - smoothstep(3.1, 5.44, pad_pos.x))
		leaf.origin = to_tree * pad_pos
		leaf.basis = leaf.basis.scaled(Vector3.ONE * 0.8112)
		crown.set_instance_transform(kept, leaf)
		# The spray shader stores its lighting normal in RGB. Turn the low tips away from the sun.
		var light := source.get_instance_custom_data(i)
		light.g = lerpf(light.g, 0.33, 0.44 * tip)
		light.g = lerpf(light.g, 0.34, 0.26 * reach)
		crown.set_instance_custom_data(kept, light)
		kept += 1
	crown.visible_instance_count = kept
	sprays.multimesh = crown


func _places(path: NodePath) -> PackedVector3Array:
	var marks := _coast.get_node(path) as MeshInstance3D
	var face := marks.mesh.get_faces()
	var points := PackedVector3Array()
	for i: int in range(0, face.size(), 3):
		points.append(marks.transform * ((face[i] + face[i+1] + face[i+2]) / 3.0))
	return points


func _grow() -> void:
	var points := _places(^"Tufts")
	var blades := MultiMesh.new()
	blades.transform_format = MultiMesh.TRANSFORM_3D
	blades.use_colors = true
	blades.use_custom_data = true
	blades.mesh = IslandGrass.patch_mesh(15, 0.78, 2, false)
	blades.instance_count = points.size()
	var patch := FastNoiseLite.new()
	patch.frequency = 0.48
	var foot := anchor(^"PineFoot")
	var flowers := PackedInt32Array()
	var pink_heads := PackedByteArray()
	for i: int in points.size():
		var at := points[i]
		var size := _rng.randf_range(0.16, 0.35) * (0.59 if at.x > 6.0 else 1.0)
		if at.z > 3.42 and absf(at.x) < 2.3:
			size *= 0.56
		size *= lerpf(0.33, 1.0, smoothstep(0.55, 1.94, at.distance_to(foot)))
		var frame := Basis(Vector3.UP, _rng.randf_range(0, TAU))
		frame = frame.scaled(Vector3(0.443, size, 0.443))
		var root := at - Vector3.UP * 0.041
		var patch_colour := patch.get_noise_2d(at.x, at.z)
		var gold := clampf(patch_colour * 0.64 + _rng.randf_range(0.29, 0.96), 0.0, 1.0)
		var lush := 1.0 - smoothstep(-0.42, 0.0, patch_colour)
		# Spread across the bank beneath the oak and follow its fall towards
		# the beach. The last two custom channels are the slope in X and Z.
		var slope := 0.0
		if root.y > 1.05 and absf(root.x) < 3.3 and root.z < 3.64:
			var bank := smoothstep(1.05, 1.63, root.y) * (1.0 - smoothstep(0.25, 1.87, root.x))
			frame.x *= 1.0 + bank * 0.22
			frame.z *= 1.0 + bank * 0.27
			frame.y *= 1.0 + bank * 0.16
			root.y += 0.026 * bank
			lush = maxf(lush, smoothstep(0.55, 2.65, root.z))
			slope = -0.41 * smoothstep(-1.0, 2.83, root.z)
		blades.set_instance_transform(i, Transform3D(frame, root))
		blades.set_instance_custom_data(i, Color(0.0, lush, 0.0, slope))
		# Pink drifts in the hollows, scattered cream flowers on the ridge.
		var pink := root.z > 1.18 and root.y > 0.77 and root.y < 2.56 and (
				sin(root.z * 3.8 + root.x * 1.45 + 0.8 * sin(2.3 * root.x)) > 0.29)
		if pink:
			if frame.y.y >= 0.15:
				flowers.append(i)
				pink_heads.append(1)
		elif root.y >= 1.18 and frame.y.y >= 0.225 and i % 4 == 1 and (
				sin(root.x * 4.2 + root.z * 2.36) + cos(root.z * 5.46) >= -0.24):
			flowers.append(i)
			pink_heads.append(0)
		blades.set_instance_color(i, Color("799348").lerp(Color("ffe7b4"), gold))
	var tuft := MultiMeshInstance3D.new()
	tuft.multimesh = blades
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/meadow_grass.gdshader") as Shader
	paint.set_shader_parameter(&"blade_height", 1.22)
	paint.set_shader_parameter(&"blade_width", 0.018)
	paint.set_shader_parameter(&"clump_height", 0.195)
	paint.set_shader_parameter(&"wind_lean", 0.82)
	paint.set_shader_parameter(&"rooted", 0.56)
	paint.set_shader_parameter(&"root_color", Color("4e5226"))
	paint.set_shader_parameter(&"body_color", Color("8c853c"))
	paint.set_shader_parameter(&"tip_dry", Color("ffe6a3"))
	paint.set_shader_parameter(&"tip_lush", Color("a2b558"))
	paint.set_shader_parameter(&"glow", 1.03)
	paint.set_shader_parameter(&"glow_tightness", 2.35)
	paint.set_shader_parameter(&"sheen", 0.28)
	paint.set_shader_parameter(&"root_shade", 0.94)
	paint.set_shader_parameter(&"light_wrap", 0.87)
	paint.set_shader_parameter(&"soften_from", 11.0)
	paint.set_shader_parameter(&"soften_to", 37.0)
	paint.set_shader_parameter(&"clump_pull", 0.052)
	paint.set_shader_parameter(&"patch_amount", 0.16)
	tuft.material_override = paint
	add_child(tuft)
	_wildflowers(blades, paint, flowers, pink_heads)
	var greens: Array[Vector3] = []
	for p: Vector3 in _places(^"Blossoms"):
		var h := _rng.randf_range(0.19, 0.415)
		if p.z > 1.8 and not greens.any(func(pt: Vector3) -> bool: return pt.distance_squared_to(p) < 0.79):
			greens.append(p)
			art(Bay.FERN_BANK, p - Vector3.UP * 0.13, Vector3(1.09, 0.40, 0.96),
					p.z * 2.7, Color(1.23, 1.05, 0.74))
		art(Bay.COW_PARSLEY, p - Vector3.UP * 0.06, Vector3(0.55, h, 0.52),
				p.x * 3.1, Color(1.66, 0.53, 0.90).lerp(Color(1.52, 1.15, 1.21),
					smoothstep(-0.26, 0.54, patch.get_noise_2d(p.x * 1.9, p.z * 1.9))))


# Share the parent tufts' slope and wind without drawing blooms on every blade.
func _wildflowers(blades: MultiMesh, paint: ShaderMaterial, flowers: PackedInt32Array,
		pink_heads: PackedByteArray) -> void:
	var stems := MultiMesh.new()
	stems.transform_format = MultiMesh.TRANSFORM_3D
	stems.use_colors = true
	stems.use_custom_data = true
	stems.mesh = IslandGrass.patch_mesh(3, 0.78, 3, true)
	stems.instance_count = flowers.size()
	for j: int in flowers.size():
		var pink := pink_heads[j] == 1
		var i := flowers[j]
		var frame := blades.get_instance_transform(i)
		var p := frame.origin
		var tint := sin(p.x * 5.0 + p.z * 7.0) * 0.5 + 0.5
		var head := Color("e4b660").lerp(Color("fff5c8"), tint)
		if pink:
			frame.basis.y *= 1.04
			head = Color("e71f59").lerp(Color("ff9dbb"), tint)
		stems.set_instance_transform(j, frame)
		stems.set_instance_custom_data(j, blades.get_instance_custom_data(i))
		stems.set_instance_color(j, head)
	var tips := paint.duplicate() as ShaderMaterial
	tips.set_shader_parameter(&"blade_height", 1.66)
	tips.set_shader_parameter(&"blade_width", 0.006)
	tips.set_shader_parameter(&"head_scale", 1.01)
	tips.set_shader_parameter(&"flower_heads", true)
	tips.set_shader_parameter(&"eye_color", Color("ca6e31"))
	tips.set_shader_parameter(&"bloom_glow", 0.0)
	tips.set_shader_parameter(&"bloom_lift", 1.19)
	tips.set_shader_parameter(&"tint_from_instance", false)
	var blooms := MultiMeshInstance3D.new()
	blooms.name = "Wildflowers"
	blooms.multimesh = stems
	blooms.material_override = tips
	blooms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blooms)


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


func _surface(face: MeshInstance3D, surface: StringName = &"rough_rock") -> void:
	var body := StaticBody3D.new()
	body.collision_layer = IslandPiece.SOLID_LAYER
	body.set_meta(&"step_surface", surface)
	if surface == &"sand":
		body.add_to_group(GroundWalker.WALKABLE)
	add_child(body)
	var hit := CollisionShape3D.new()
	var hull := face.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	hull.backface_collision = true
	hit.shape = hull
	hit.transform = global_transform.affine_inverse() * face.global_transform
	body.add_child(hit)


func _roost(at: Vector3) -> void:
	var bird := Gull.new()
	bird.top_level = true
	add_child(bird)
	_sea_light(bird)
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
	for child: Node in _coast.get_children():
		if child.name.begins_with("WrackStone"):
			var stone := child as Node3D
			art(Bay.WEED_ROCK, stone.position, stone.scale, stone.rotation.y, Color(1.51, 1.36, 1.17))
