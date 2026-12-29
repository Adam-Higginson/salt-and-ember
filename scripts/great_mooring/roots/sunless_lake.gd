extends "res://scripts/great_mooring/roots/grotto.gd"
## Use the game's real boat and stroke. A reload afloat starts back on the dry jetty.

const BOAT: PackedScene = preload("res://scenes/prototype/intro/rowboat.tscn")
const ROCKS: Array[Vector2] = [
	Vector2(-7, 10), Vector2(5, 12), Vector2(1, 0),
	Vector2(-9, -4), Vector2(9, -5), Vector2(-4, -13)
]
const SHORE: Vector3 = Vector3(0, 0, -23)
const MOORING: Vector3 = Vector3(0, 0, 21)

var _boat: Rowboat
var _riding: bool = false
var _controls: int
var _old_camera: Camera3D
var _wake: Node3D
var _passing: float = -1.0
var _wash: Array[MeshInstance3D] = []
var _shuddered: bool = false


func build() -> void:
	follow = false
	grotto(19, 29, -0.57)
	_mist()
	if done("beacons"):
		_buoys()
	spawn = Vector3(0, 0.05, 24)
	arch(Vector3(0, 0, -26))
	for s: float in [-1.0, 1.0]:
		landing(Vector3(0, -0.4, 25 * s), Vector3(7, 0.8, 8), OAK, true)
		for side: float in [-1.0, 1.0]:
			var post: Vector3 = Vector3(side * 3, 0, s * 21.5)
			pile(post, Vector3(0.44, 3, 0.44))
			_lamp(post + Vector3.UP * 1.8, 10)
	for point: Vector2 in ROCKS:
		var column: Vector3 = Vector3(point.x, 0, point.y)
		drum(column, 1.65, 40, SLATE)
		barrier(column, Vector3(2.55, 20, 2.55))
		if not prop(MODEL_PILLAR, column + Vector3.UP * 0.65, Vector3(3.65, 3.86, 3.65)):
			_tide_mark(column + Vector3.DOWN * 0.57, 1.65)
		var band: Vector3 = column + Vector3.UP * 2.26
		drum(band, 1.73, 0.41, PATINA)
		for edge: float in [-0.22, 0.22]:
			drum(band + Vector3.UP * edge, 1.755, 0.049, IRON)
		for i: int in 18:
			var turn: Basis = Basis(Vector3.UP, TAU * i / 18.0)
			var stud: Vector3 = band + turn.z * 1.74
			block(stud, Vector3(0.136, 0.136, 0.086), IRON, turn * Basis(Vector3.BACK, 0.77))
			block(stud + turn.z * 0.059, Vector3(0.087, 0.087, 0.055), PATINA, turn)
		lamp(column + Vector3(0, 1.1, 2.65), Color("9ab6cd"), 6.5, 1.68)
	_boat = BOAT.instantiate() as Rowboat
	_boat.controls_enabled = false
	_boat.position = Vector3(0, -0.22, 18.6)
	_boat.turn_speed = 77.0
	_boat.turn_response = 5.0
	_boat.stroke_power = 7.0
	add_child(_boat)
	var prow: OmniLight3D = OmniLight3D.new()
	prow.light_color = Color("f7bc71")
	prow.light_energy = 2.3
	prow.omni_range = 6.3
	prow.position = Vector3(0, 2, -1.7)
	_boat.add_child(prow)
	(_boat.get_node(^"Rower") as Node3D).hide()
	_wake = Node3D.new()
	add_child(_wake)
	_wake.hide()
	for i: int in 13:
		var scale_z: float = 0.4 + 0.18 * mini(i, 12 - i)
		chunk(_wake, Vector3(i - 6, 0, 0), Vector3(1, 0.06, scale_z), Color("041823"))
		var foam: MeshInstance3D = chunk(_wake, Vector3(i - 6, 0.03, scale_z * 0.55),
				Vector3(0.8, 0.04, 0.15), VEIN)
		_wash.append(foam)
	for side: float in [-1, 1]:
		chunk(_wake, Vector3(4.5, 0.09, side * 0.33), Vector3(0.17, 0.04, 0.12), GLOW)


func tick(delta: float) -> void:
	if _riding:
		_steer(delta)
		return
	if player.position.y < -0.8:
		player.position = spawn
		player.reset_motion()
	if use(MOORING, "Take the oars", 2.5):
		_controls = player.take_controls()
		player.reset_motion()
		_old_camera = get_viewport().get_camera_3d()
		player.hide()
		(_boat.get_node(^"Rower") as Node3D).show()
		var camera: FollowCamera = FollowCamera.new()
		camera.target = _boat
		camera.height = 3.65
		add_child(camera)
		camera.make_current()
		_boat.controls_enabled = true
		_riding = true
		if done("beacons"):
			say("The lanterns from the mill! They lead between the pillars.", 5.0)
		else:
			say("Two amber lamps on the far jetty. Steer between the pillars.", 5.0)


func _steer(delta: float) -> void:
	var point: Vector2 = Vector2(_boat.position.x, _boat.position.z)
	point = point.clamp(Vector2(-14, -19), Vector2(14, 19))
	for rock: Vector2 in ROCKS:
		var offset: Vector2 = point - rock
		if offset.length() < 3.7:
			var outward: Vector2 = offset.normalized()
			point = rock + outward * 3.7
			_boat.velocity -= minf(_boat.velocity.dot(outward), 0) * outward
	_boat.position.x = point.x
	_boat.position.z = point.y
	if _passing < 0 and point.y < 11:
		_passing = 0
		_wake.show()
	if _passing >= 0 and _wake.visible:
		_passing += delta
		_wake.position = Vector3(-22 + 10 * _passing, -0.49, 4)
		for i: int in _wash.size():
			_wash[i].position.y = 0.04 + 0.09 * sin(_passing * 5.0 - i * 0.9)
		if not _shuddered and _wake.position.x + 4.5 > point.x:
			_shuddered = true
			# A second line of foam chases the shadow across the bow.
			for foam: MeshInstance3D in _wash:
				foam.scale.z = 2.5
				foam.position.z += 0.4
		if _passing > 4.5:
			_wake.hide()
	if point.y < SHORE.z + 5.0 and absf(point.x) <= 3.8:
		_disembark()
		go(12)


func _disembark() -> void:
	_riding = false
	_boat.controls_enabled = false
	player.give_back_controls(_controls)
	player.show()
	_old_camera.make_current()


func _exit_tree() -> void:
	if _riding and is_instance_valid(player) and player.is_inside_tree():
		player.give_back_controls(_controls)
		player.show()
		if is_instance_valid(_old_camera) and _old_camera.is_inside_tree():
			_old_camera.make_current()


func _mist() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var mist: Environment = Environment.new()
	mist.background_mode = Environment.BG_COLOR
	mist.background_color = Color("030d1a")
	mist.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	mist.ambient_light_color = Color("567595")
	mist.ambient_light_energy = 0.28
	mist.glow_enabled = true
	mist.glow_bloom = 0.08
	mist.glow_intensity = 0.85
	mist.fog_enabled = true
	mist.fog_light_color = Color("153e51")
	mist.fog_light_energy = 0.55
	mist.fog_density = 0.025
	world.environment = mist
	add_child(world)
	# The paired lamps must read behind the darker pillars even without the shortcut.
	for side: float in [-1, 1]:
		block(Vector3(side * 3, 2.55, -21.5), Vector3(0.6, 1.05, 0.6), GLOW)
		pile(Vector3(side * 3, 4.6, -21.5), Vector3(0.24, 2.8, 0.24))
		_beacon(Vector3(side * 3, 2.65, -21.5), Vector3(0.91, 1.88, 0.91))
		_beacon(Vector3(side * 3, 5.51, -21.5), Vector3(0.64, 1.27, 0.64))
		block(Vector3(side * 3, 5.45, -21.5), Vector3(0.4, 0.7, 0.4), GLOW)


func _beacon(at: Vector3, size: Vector3) -> bool:
	var model: Node3D = fit(MODEL_LANTERN, at, size)
	if not model:
		return false
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		var glass: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
		if glass:
			glass = glass.duplicate() as StandardMaterial3D
			glass.emission_enabled = true
			glass.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			glass.emission_texture = glass.albedo_texture
			glass.emission = Color("ffb75c")
			glass.emission_energy_multiplier = 3.8
			mesh.material_override = glass
	return true


func _buoys() -> void:
	# Keep the amber line on the clear side of each submerged foundation.
	for point: Vector2 in [Vector2(-1, 13), Vector2(-3.55, 6), Vector2(-3.6, 0),
			Vector2(-0.5, -5), Vector2(1.25, -10), Vector2(1.25, -15)]:
		var at: Vector3 = Vector3(point.x, -0.44, point.y)
		if not fit(MODEL_BARREL, at + Vector3.DOWN * 0.08, Vector3(0.72, 0.39, 0.72)):
			taper(at, 0.37, 0.22, 0.22, OAK)
		hoop(at + Vector3.UP * 0.11, 0.36, 0.054, GOLD)
		drum(at + Vector3.UP * 0.23, 0.134, 0.24, GLOW)
		if not _beacon(at + Vector3.UP * 0.29, Vector3(0.44, 0.54, 0.44)):
			taper(at + Vector3.UP * 0.38, 0.058, 0.18, 0.09, IRON)
			hoop(at + Vector3.UP * 0.45, 0.075, 0.02, GOLD, Vector3.BACK)
		lamp(at + Vector3.UP * 0.47, GLOW, 3.4, 3.5)
