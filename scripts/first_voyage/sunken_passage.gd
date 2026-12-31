extends Node3D
## Cross sections follow the sand down to the shelf. The far wall returns below
## the ledge so the deep remains visible without a second surface entrance.
const HULL := "res://assets/third_party/tripo/reef_wreck/reef_wreck.glb"
const GIANT := "res://assets/third_party/tripo/reef_deep/reef_deep.glb"
const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const CACHE := Vector2(26.8, 14.8)
const LENGTH := 35.0
const TIMBER: Array[AudioStream] = [
	preload("res://assets/audio/ship/hull_creak_1.ogg"),
	preload("res://assets/audio/ship/hull_creak_3.ogg"),
	preload("res://assets/audio/ship/hull_creak_4.ogg"),
]
var _bed: Terrain3D
var _visitor: Node3D
var _clock: float = 0.0
var _stone := FastNoiseLite.new()
var _beam: ShaderMaterial
var _tide: ShaderMaterial


var _sound: ReefSound
var _creak := AudioStreamPlayer3D.new()
var _wake := AudioStreamPlayer3D.new()
var _delay: float = 0.0
var _take: int = 0
var _gain: float = 0.0
var _quiet: float = 0.0
var _waters: ReefWaters


func _listen() -> void:
	_waters = get_parent().get_parent() as ReefWaters
	_sound = _waters.get_node_or_null(^"Sound") as ReefSound
	add_child(_creak)
	_creak.position = BayFrame.point(28, 15, -6.7)
	_creak.pitch_scale = 0.75
	_creak.unit_size = 5
	_creak.max_distance = 22
	var wash := preload("res://assets/audio/reef/current.ogg").duplicate() as AudioStreamOggVorbis
	wash.loop = true
	_wake.stream = wash
	_wake.unit_size = 8
	_wake.pitch_scale = 0.65
	_wake.max_distance = 23
	add_child(_wake)


func reward() -> void:
	_quiet = 3.0
	_delay = maxf(_delay, 6.0)


func _mix(delta: float) -> void:
	var lens := get_viewport().get_camera_3d()
	if lens == null:
		return
	var eye := lens.global_position
	var at := BayFrame.seen(eye)
	var inside := smoothstep(12, 17, at.x) * (1.0 - smoothstep(32, 36, at.x))
	var span := 2.3 + 5.4 * smoothstep(21, 29, at.x)
	inside *= 1.0 - smoothstep(span, span + 1.5, absf(at.y - channel(at.x)))
	inside *= smoothstep(0.75, 2.4, -eye.y)
	_waters.optics._lens.set_shader_parameter(&"cavern", inside)
	if _sound == null:
		return
	_sound.cavern = inside
	var heard := inside * _sound.wet
	var short := _sound.swimmer.need() if _sound.swimmer != null else 0.0
	_quiet = maxf(0, _quiet - delta)
	var duck := -6.0 * short - 12.0 * smoothstep(0.0, 0.5, _quiet)
	var near := 0.0
	if _visitor != null:
		_wake.position = _visitor.position
		near = 1.0 - smoothstep(8, 15, eye.distance_to(_wake.position))
	_gain = move_toward(_gain, near, delta * (0.5 if near > _gain else 0.25))
	_wake.volume_db = -13.0 + duck + linear_to_db(maxf(0.0001, _gain * heard))
	if _gain * heard > 0.005:
		if not _wake.playing:
			_wake.play()
	elif _wake.playing:
		_wake.stop()
	_creak.volume_db = -14.0 + duck + linear_to_db(maxf(0.0001, heard))
	_delay -= delta
	if heard > 0.55 and _delay <= 0 and near < 0.2 and _gain < 0.15:
		_creak.stream = TIMBER[_take]
		_creak.pitch_scale = randf_range(0.70, 0.80)
		_creak.play()
		_take = (_take + 1) % TIMBER.size()
		_delay = randf_range(9, 17)


func build(terrain: Terrain3D) -> void:
	_bed = terrain
	_stone.frequency = 0.61
	_stone.fractal_octaves = 4
	_stone.seed = 1154
	_vault()
	_lip()
	_shelf()
	_trail()
	_silvers()
	_swimmer()
	_listen()


static func channel(x: float) -> float:
	return 14.0 - 1.3 * smoothstep(13, 18, x) + 2.7 * smoothstep(18, 23, x) - 3.2 * smoothstep(23, 29, x)


func floor_point(x: float, z: float) -> Vector3:
	var p := BayFrame.point(x, z, 0)
	p.y = GroundSnap.height_at(_bed, p.x, p.z)
	return p


func _section(x: float, angle: float) -> Vector3:
	var chamber := smoothstep(21, 29, x)
	var centre := channel(x)
	var span := 2.85 + 0.38 * sin(x * 1.05) + 5.4 * chamber
	var z := centre + span * cos(angle)
	var crown := -0.62 - 0.30 * (x - 14.0) + 2.45 * chamber
	var edge := minf(1.0, minf((x - 13.2) / 0.9, (LENGTH - x) / 1.7))
	var closing := smoothstep(31, LENGTH, x)
	var y := crown - (3.45 + 4.0 * chamber) * (1.0 - sin(angle))
	y -= 0.66 * (1.0 - edge)
	y -= (22.0 * closing + chamber * 19.0 * (1.0 - smoothstep(0.0, 0.48, sin(angle))))
	var q := Vector3(x, y, z)
	var ripple := _stone.get_noise_3dv(q * Vector3(1.0, 2.1, 1.0))
	var fold := _stone.get_noise_3dv(q * 0.57)
	var relief := ripple * 0.42 + fold * 0.69
	z += cos(angle) * relief
	y += sin(angle) * relief
	return BayFrame.point(x + fold * 0.68 + (1.0 - smoothstep(13.2, 17, x)) * (0.64 * cos(angle) - 0.47 * sin(angle)), z, minf(y, -0.37))


func _vault() -> void:
	const ROWS := 104
	const SIDES := 52
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := 2 * SIDES
	for row: int in ROWS + 1:
		var x := lerpf(13.2, LENGTH, row / float(ROWS))
		for j: int in outer:
			var inner: bool = j <= SIDES
			var angle := PI * float(j if inner else outer - j) / SIDES
			var p := _section(x, angle)
			if not inner:
				var up := sin(angle)
				p.y = minf(p.y + up * (1.55 + smoothstep(27, LENGTH, x) * 4.0), -0.29 - (0.27 + 0.22 * cos(angle * 5)) * (1.0 - smoothstep(13.2, 15.3, x)))
				p += Vector3(BayFrame.AHEAD.x, 0, BayFrame.AHEAD.y) * (1.43 * cos(angle) * smoothstep(0, 0.3, up))
			st.add_vertex(p)
	for row: int in ROWS:
		for j: int in outer:
			var a := row * outer + j
			var b := row * outer + (j + 1) % outer
			for index: int in [a, a + outer, b, b, a + outer, b + outer]:
				st.add_index(index)
	for start: int in [0, ROWS * outer]:
		for j: int in SIDES:
			var lo := start + (outer - j) % outer
			var hi := start + outer - j - 1
			var k := start + j
			for index: int in [lo, k, hi, hi, k, k + 1]:
				st.add_index(index)
	st.generate_normals()
	var arch := MeshInstance3D.new()
	arch.mesh = st.commit()
	var rock := ShaderMaterial.new()
	rock.shader = load("res://shaders/reef/vault.gdshader") as Shader
	arch.material_override = rock
	add_child(arch)
	var solid := StaticBody3D.new()
	solid.collision_layer = IslandPiece.SOLID_LAYER
	add_child(solid)
	var wall := CollisionShape3D.new()
	var shell := arch.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shell.backface_collision = true
	wall.shape = shell
	solid.add_child(wall)


func _lip() -> void:
	const Bay = preload("res://scripts/first_voyage/bay_planting.gd")
	var trim := Joinery.new()
	add_child(trim)
	for i: int in 17:
		var angle := PI * i / 16.0
		var p := _section(13.2, angle)
		var size := 1.38 + 0.32 * sin(i * 1.51)
		var h := size * 0.73
		p.y = minf(p.y - 0.03, -h - 0.13)
		if i == 4 or i == 12:
			p.y -= 0.16
		var lip := trim.art(Bay.SHORE_ROCK if i % 3 else Bay.WEED_ROCK, p,
				Vector3(size * 1.5, h, size * 1.42), i * 2.53, Color("898190"))
		lip.rotation.z = 0.39 * sin(i * 2.37)
		lip.position.y -= (0.29 if i == 9 else 0.08 * (1.0 + sin(i * 2.08)))
	for side: float in [-1.0, 1.0]:
		for step: int in 3:
			var foot := floor_point(13.4 + step * 0.5, 14.0 + side * (3.3 + step * 1.4))
			var high := -foot.y - 0.14 - step * 0.45
			trim.art(Bay.WEED_ROCK, foot - Vector3.UP * 0.32,
					Vector3(4.3, high + 0.16, 3.7), step * 0.85, Color("ad9d96"))
		for i: int in 10:
			var x := 10.2 + 1.56 * i
			var z := channel(x) + side * (2.57 + sin(i * 2.4) * 0.32)
			var p := floor_point(x, z)
			trim.art(Bay.WEED_ROCK if i % 3 else Bay.SHORE_ROCK, p - Vector3.UP * 0.32,
					Vector3(2.24, 1.36, 2.06), i * 2.14, Color("b8aaba"))


func _shelf() -> void:
	const Art = preload("res://scripts/first_voyage/bay_carving.gd")
	const Bay = preload("res://scripts/first_voyage/bay_planting.gd")
	var trim := Joinery.new()
	add_child(trim)
	var ribs := Art.place(self, Art.WRECK)
	ribs.position = floor_point(18.4, 10.55) - Vector3.UP * 0.97
	ribs.rotation = Vector3(0.32, BayFrame.FACING + PI, -0.27)
	ribs.scale = Vector3.ONE * 0.78
	var base := floor_point(CACHE.x, CACHE.y)
	for i: int in 3:
		var foot := BayFrame.point(27.4 + i * 0.36, 14.1, base.y - 2.18 - i * 1.55)
		trim.art(Bay.WEED_ROCK, foot, Vector3(4.1, 2.34, 4.25), 0.54 + i * 1.2, Color("947e77"))
	var pad := trim.box(base - Vector3.UP * 0.115, Vector3(2.53, 0.23, 1.62), trim.stain("996e45"))
	pad.rotation.y = BayFrame.FACING + PI / 2
	trim.solid(pad.position, Vector3(2.53, 0.23, 1.62), pad.rotation)
	for i: int in 4:
		var plank := trim.box(base + pad.basis * Vector3(0.28, -0.042, i * 0.39 - 0.6),
				Vector3(2.96 - i * 0.17, 0.09, 0.38), trim.stain("c39a63" if i % 2 else "b39060"))
		plank.rotation.y = pad.rotation.y + 0.022 * sin(i * 2.5)
	var hull := ThirdPartyModel.new()
	hull.path = HULL
	hull.fit_size = Vector3.ONE * 9.6
	hull.position = floor_point(CACHE.x, CACHE.y) + Vector3(0, -1.45, 0)
	hull.position += BayFrame.point(2.38, -0.34, 0) - BayFrame.point(0,0,0)
	hull.rotation = Vector3(0.08, BayFrame.FACING + 1.45, -0.26)
	add_child(hull)
	_beam = ShaderMaterial.new()
	_beam.shader = load("res://shaders/reef/rift.gdshader") as Shader
	_light(BayFrame.point(17.8, 12.6, -4.82), 3.65, 0.85, Color("9ee8dc"))
	_light(BayFrame.point(23, 15.6, -5.94), 3.0, 0.78, Color("72e6fa"))
	_light(BayFrame.point(28.2, 14.5, -6.35), 4.35, 1.8, Color("ffedbc"))
	_light(BayFrame.point(26.9, 14.55, -8.1), 5.35, 1.72, Color("ffdf92"))


func _light(p: Vector3, height: float, width: float, tint: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = 2.85 if width > 1.75 else 1.76
	light.omni_range = width * 2.7
	light.position = p + Vector3.UP * 1.05
	add_child(light)
	var shaft := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = width * 0.26
	cone.bottom_radius = width
	cone.height = height
	cone.cap_top = false
	cone.cap_bottom = false
	shaft.mesh = cone
	var air := _beam.duplicate() as ShaderMaterial
	air.set_shader_parameter(&"height", height)
	shaft.material_override = air
	shaft.position = p + Vector3.UP * height * 0.5
	shaft.rotation.z = 0.32
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)


func _silvers() -> void:
	for i: int in 3:
		var plan := ReefSchoolPlan.new()
		var x := 12.0 + 6.3 * i
		plan.home = BayFrame.point(x, channel(x), -1.95 - i * 1.79)
		plan.band = Vector2(plan.home.y - 0.51, plan.home.y + 0.47)
		plan.route = [plan.home, plan.home + Vector3(BayFrame.RIGHT.x, -0.22, BayFrame.RIGHT.y) * 2]
		plan.count = 10
		plan.spread = 0.65
		plan.size = 0.64
		plan.glow = 0.19
		plan.cruise = 0.53
		plan.seed_value = 118 + i
		var fish := ReefSchool.new()
		fish.plan = plan
		add_child(fish)


func _trail() -> void:
	var trim := Joinery.new()
	add_child(trim)
	var last := Vector3.ZERO
	for i: int in 92:
		var x := 13.2 + i * 0.14
		var z := channel(x) + 0.73 + 0.43 * sin(x * 1.8) + 0.22 * cos(x * 2.65)
		var next := floor_point(x, z) + Vector3.UP * 0.051
		if i > 0:
			trim.rod(last, next, 0.041, Joinery.ROPE)
		last = next
	trim.art(preload("res://scripts/first_voyage/bay_planting.gd").SHORE_ROCK,
			last - Vector3.UP * 0.25, Vector3(1.42, 0.45, 0.9), 0.9)


func _swimmer() -> void:
	if not ResourceLoader.exists(GIANT):
		return
	var school := load(GIANT) as PackedScene
	_visitor = school.instantiate() as Node3D
	add_child(_visitor)
	_visitor.scale = Vector3.ONE * 10.4
	_tide = ShaderMaterial.new()
	_tide.shader = load("res://shaders/reef/passing.gdshader") as Shader
	for part: Node in _visitor.find_children("*", "MeshInstance3D", true, false):
		var fish := part as MeshInstance3D
		var paint := fish.get_active_material(0) as StandardMaterial3D
		if paint:
			_tide.set_shader_parameter(&"skin", paint.albedo_texture)
		fish.material_override = _tide
		fish.extra_cull_margin = 2
		fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# It is passing through the current far below, indifferent to the swimmer.
func _process(delta: float) -> void:
	_mix(delta)
	if _visitor == null:
		return
	_clock += delta
	var a := _clock * 0.135
	var spot := BayFrame.point(30.0 + 2.8 * cos(a), 9.5 + 3.0 * sin(a), -12.8 - 1.2 * sin(a))
	var along := BayFrame.point(-2.8 * sin(a), 3.0 * cos(a), -1.2 * cos(a)) - BayFrame.point(0,0,0)
	_visitor.position = spot
	_visitor.look_at(spot + along, Vector3.UP, true)
