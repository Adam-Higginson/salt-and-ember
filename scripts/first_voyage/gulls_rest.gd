extends Node3D
## Gull's Rest. The voyage owns the crossing and remembers who took the lens.

const LANDING: Vector3 = Vector3(-48.0, 1.15, -42.0)
const CLIFF: PackedScene = preload("res://scenes/props/home/island/cliff_a.tscn")
const STACK: PackedScene = preload("res://scenes/props/home/island/cliff_corner.tscn")
const GRIP: PackedScene = preload("res://scenes/props/home/grip.tscn")
const WOOD: Material = preload("res://assets/placeholder/materials/weathered_wood.tres")
const TIMBER: Material = preload("res://assets/placeholder/materials/dark_prop_wood.tres")
const ROCK: Material = preload("res://assets/placeholder/materials/path_stone.tres")
const BRASS: Material = preload("res://assets/placeholder/materials/brass.tres")
const SAIL: ShaderMaterial = preload("res://assets/placeholder/materials/sail_canvas.tres")

const Shore = preload("res://scripts/first_voyage/gull_shore.gd")

var beach_landing: bool = false
var nest_site: Node3D
var landing := LANDING
var _glass: MeshInstance3D


func setup(world: HomeWaters) -> void:
	global_position = Vector3(-48, 0, -52)
	if beach_landing:
		var shore := Shore.new()
		add_child(shore)
		shore.build(world.walk.player)
		# ReefWaters keeps its own copy of the sea material.
		if world is ReefWaters:
			var sea := world.sea.material_override as ShaderMaterial
			var chalk := Vector3(global_position.x, global_position.z, 1.0)
			sea.set_shader_parameter(&"chalk_shore", chalk)
			var banks := world.get_node_or_null(^"HorizonFog") as MeshInstance3D
			if banks and banks.material_override is ShaderMaterial:
				(banks.material_override as ShaderMaterial).set_shader_parameter(&"chalk_shore", chalk)
			var spray := world.get_node_or_null(^"SurfSpray") as ReefSurfSpray
			if spray:
				spray.watch_arch(global_position)
		nest_site = shore.nest()
		landing = shore.to_global(shore.anchor(^"Landing"))
		var summit := shore.anchor(^"LensFoot")
		# Nestle the salvaged lens into the grass at the top of the steps.
		_lens(summit + Vector3.UP * 0.19)
		_glass.scale *= 0.54
		_glass.rotation.x = -0.98
		return
	_jetty()
	_bluffs()
	_signal()
	_mount(Vector3(-5.5, 5.35, -2.85))
	var flock: GullFlock = GullFlock.new()
	flock.centre = Vector3.ZERO
	flock.count = 5
	flock.circle = Vector2(6, 10)
	flock.height = Vector2(11, 15)
	flock.spread = Vector2(2, 2)
	flock.painted = true
	add_child(flock)


func lens_point() -> Vector3:
	return _glass.global_position


func set_taken(taken: bool) -> void:
	_glass.visible = not taken


func _jetty() -> void:
	var deck: Vector3 = Vector3(0, LANDING.y, 9)
	# Clem stands here too, not on the sea bed under it.
	_solid(deck, Vector3(5, 0.28, 4), &"wood").add_to_group(GroundWalker.WALKABLE)
	for index: int in 12:
		var plank: Vector3 = deck + Vector3(0, -0.1, (index - 5.5) / 3.0)
		_box(plank, Vector3(5.0 + 0.06 * sin(index * 3.7), 0.2, 0.325), WOOD)
	for side: int in [-1, 1]:
		var x: float = 2.28 * side
		_box(Vector3(x, 0.84, 9), Vector3(0.26, 0.28, 4.15), TIMBER)
		for z: float in [7.3, 10.7]:
			_box(Vector3(x, -0.42, z), Vector3(0.28, 4.2, 0.28), TIMBER)
			_box(Vector3(x, 1.53, z), Vector3(0.3, 0.09, 0.3), BRASS)
	# The foot is submerged so a swimmer can stand up before climbing out.
	_flight(Vector3(7, -1.2, 9), PI / 2, 4.5, 2.35, 2.5, 13, WOOD)


func _bluffs() -> void:
	# The paired spires frame the steps from the water. Keep the lower western
	# spur below a line from the jetty to the ring.
	_crag(STACK, Vector3(4.35, -2, -0.6), Vector3(5.4, 9.2, 6), 0.0)
	_crag(STACK, Vector3(4, -2, 3.55), Vector3(4.2, 5.1, 4.6), 0.13)
	_crag(CLIFF, Vector3(-4, -2, 2.3), Vector3(4.8, 4.6, 4.8), -0.04)
	_crag(CLIFF, Vector3(0.3, -2, -5), Vector3(8, 6.25, 4.3), PI)
	_crag(STACK, Vector3(-5.68, -2, -2.25), Vector3(4.4, 7.26, 4.9), 0.0)

	_flight(Vector3(0, LANDING.y, 7), 0, 7.5, 3.2, 3, 18, ROCK)
	_platform(Vector3(0, 4.35, -2), Vector3(3, 0.35, 3))
	_flight(Vector3(-1.5, 4.35, -2), PI / 2, 2, 1, 3, 6, ROCK)
	_platform(Vector3(-5.5, 5.35, -2.25), Vector3(4, 0.35, 4.5))

	var grip: Grip = GRIP.instantiate() as Grip
	grip.position = Vector3(-4.65, 5.35, -0.32)
	(grip.get_node("PostFoot") as PostFoot).on_the_ground = false
	(grip.get_node("Landing") as Marker3D).position = Vector3(-0.55, 0.3, -0.95)
	add_child(grip)


func _crag(scene: PackedScene, foot: Vector3, size: Vector3, yaw: float) -> void:
	var face: Node3D = scene.instantiate() as Node3D
	face.position = foot
	face.rotation.y = yaw
	face.scale = size / (Vector3(6, 9, 6) if scene == STACK else Vector3(8, 6, 4))
	add_child(face)
	# Set the core back from the painted lip.
	var core: StaticBody3D = _solid(foot + Vector3.UP * size.y,
			size - Vector3(0.55, 0, 0.55), &"rough_rock")
	core.rotation.y = yaw


func _platform(top: Vector3, size: Vector3) -> void:
	_solid(top, size, &"stone")
	_box(top - Vector3.UP * size.y * 0.5, size, ROCK)


func _flight(foot: Vector3, yaw: float, run: float, rise: float, width: float,
		count: int, paint: Material) -> void:
	var steps: Stairs = Stairs.new()
	steps.position = foot
	steps.rotation.y = yaw
	steps.steps = count
	steps.run = run
	steps.rise = rise
	steps.width = width
	steps.material = paint
	steps.thickness = rise
	add_child(steps)
	# One smooth slope spans every tread, solid down to the seabed.
	var points: PackedVector3Array = PackedVector3Array()
	for x: float in [-width * 0.5, width * 0.5]:
		points.append(Vector3(x, 0, 0))
		points.append(Vector3(x, rise, -run))
		points.append(Vector3(x, -2 - foot.y, -run))
		points.append(Vector3(x, -2 - foot.y, 0))
	var wedge: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	wedge.points = points
	var body: StaticBody3D = _body(wedge, &"wood" if paint == WOOD else &"stone")
	body.transform = steps.transform
	if paint == ROCK:
		var base: Vector3 = steps.transform * Vector3(0, 0, -run * 0.5)
		_box(base - Vector3.UP * (foot.y + 2) * 0.5,
				Vector3(width, foot.y + 2, run), ROCK).rotation.y = yaw


func _signal() -> void:
	var mast: Vector3 = Vector3(-6.9, 5.35, -3.75)
	_box(mast + Vector3.UP * 2.6, Vector3(0.18, 5.2, 0.18), TIMBER)
	_solid(mast + Vector3.UP * 5.2, Vector3(0.18, 5.2, 0.18), &"wood")
	_box(mast + Vector3.UP * 5.18, Vector3(0.23, 0.17, 0.23), BRASS)
	_box(mast + Vector3(1.4, 4.85, 0), Vector3(3.6, 0.12, 0.12), WOOD)
	var canvas: ShaderMaterial = SAIL.duplicate() as ShaderMaterial
	canvas.set_shader_parameter(&"albedo", Color("e44324"))
	var cloth: QuadMesh = QuadMesh.new()
	cloth.subdivide_width = 16
	cloth.subdivide_depth = 10
	cloth.size = Vector2(2.9, 1.65)
	canvas.set_shader_parameter(&"size", cloth.size)
	var flag: MeshInstance3D = _part(mast + Vector3(1.54, 4, 0), cloth, canvas)
	flag.set_instance_shader_parameter(&"billow", 0.42)


func _mount(base: Vector3) -> void:
	_box(base + Vector3.UP * 0.34, Vector3(0.46, 0.68, 0.46), WOOD)
	_solid(base + Vector3.UP * 0.87, Vector3(0.46, 0.87, 0.46), &"wood")
	for height: float in [0.08, 0.63]:
		_box(base + Vector3.UP * height, Vector3(0.51, 0.1, 0.51), BRASS)
	var hub: Vector3 = base + Vector3.UP * 1.15
	var rim: TorusMesh = TorusMesh.new()
	rim.inner_radius = 0.41
	rim.outer_radius = 0.52
	_part(hub, rim, BRASS).rotation.x = PI / 2
	_lens(hub)


func _lens(hub: Vector3) -> void:
	var sea_glass: StandardMaterial3D = StandardMaterial3D.new()
	sea_glass.albedo_color = Color("75f2e4")
	sea_glass.roughness = 0.12
	sea_glass.emission_enabled = true
	sea_glass.emission = Color("30bace")
	sea_glass.emission_energy_multiplier = 2.0
	_glass = _part(hub, SphereMesh.new(), sea_glass)
	_glass.scale = Vector3(0.9, 0.9, 0.38)


func _box(at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return _part(at, box, paint)


func _part(at: Vector3, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.position = at
	part.mesh = mesh
	part.material_override = paint
	add_child(part)
	return part


func _solid(top: Vector3, size: Vector3, surface: StringName) -> StaticBody3D:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var body: StaticBody3D = _body(box, surface)
	body.position = top - Vector3.UP * size.y * 0.5
	return body


func _body(shape: Shape3D, surface: StringName) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"step_surface", surface)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	return body
