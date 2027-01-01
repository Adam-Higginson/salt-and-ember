extends Node3D
## The twins’ chart table on the hideout rail. The view is temporary, the fitting stays.

signal changed
## The arch on the pennant has come clear in the glass.
signal recognised

const Den = preload("res://scripts/first_voyage/twins_den.gd")
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Fleet = preload("res://scripts/sea/flagship_view.gd")
const Gate = preload("res://scripts/intro/wood_gate.gd")
const TIMBER: Material = preload("res://assets/placeholder/materials/weathered_wood.tres")
const CHART: Material = preload("res://assets/placeholder/materials/chart.tres")
const CORD: Material = preload("res://assets/placeholder/materials/rope.tres")
const REACH: float = 2.1
const TRIPOD: Vector3 = Den.Nest.TRIPOD
const BARREL: Vector3 = Den.Nest.BARREL

var _book: Logbook
var _notes: Notes
var _player: Player3D
var _gate: Gate
var _ship: FarShip
var _table: Node3D = Node3D.new()
var _fitting: Node3D = Node3D.new()
var _nest: Den.Nest
var _chain: HangingChain
var _buoy: Node3D
var _bearing: Basis
var _previous: Camera3D
var _camera: Camera3D
var _fleet: Fleet
var _offset: Vector2
var _zoom: float
var _recognised: bool


func setup(world: HomeWaters, book: Logbook, notes: Notes) -> void:
	_player = world.walk.player
	_book = book
	_notes = notes
	_gate = world.get_node(^"ShrineWood/WoodGate") as Gate
	_ship = world.get_node(^"FarWorld/Ships/ShipRight") as FarShip
	var hut: Den = Den.new()
	world.add_child(hut)
	hut.setup(world)
	_nest = hut.nest
	_chain = world.get_node(^"Chain") as HangingChain
	_buoy = world.buoy
	add_child(_table)
	_table.global_transform = hut.global_transform.translated_local(Den.TABLE)
	_build_table()
	set_process(false)
	set_process_input(false)
	refresh()


func refresh() -> void:
	close_view()
	_fitting.visible = _book.lens_fitted
	# This voyage has no key errand. Leave campaign pockets untouched.
	_gate.set_physics_process(false)
	(_gate.get_node(^"Boundary") as StaticBody3D).collision_layer = 0
	(_gate.get_node(^"Hinge") as StaticBody3D).rotation.y = deg_to_rad(Gate.OPEN_ANGLE)
	(_gate.get_node(^"Reach") as Interactable3D).enabled = false


## Clear standing room on the deck, just in front of the chart.
func station() -> Vector3:
	return _table.to_global(Vector3(-0.68, 0, -0.75))


func lookout_eye() -> Vector3:
	return _nest.to_global(TRIPOD + Vector3.UP * Den.Nest.EYE_HEIGHT + BARREL * 0.95)


## Standing room behind the eyepiece on the upper deck.
func lookout_station() -> Vector3:
	return _nest.to_global(TRIPOD - BARREL)


func _at_lookout() -> bool:
	return _player.global_position.distance_to(_nest.to_global(TRIPOD)) <= REACH


func prompt() -> String:
	if viewing():
		return "Lower the glass"
	if _at_lookout():
		return "Watch the bay through the spyglass"
	if _player.global_position.distance_to(_table.global_position) > REACH:
		return ""
	if _book.lens_fitted:
		return "Look through the twins’ spyglass"
	return "Fit the recovered lens" if _book.lens_found else "Examine the empty brass rim"


func use() -> void:
	if prompt().is_empty():
		return
	if viewing():
		close_view()
	elif _at_lookout() or _book.lens_fitted:
		_open_view()
	elif _book.lens_found:
		_book.lens_fitted = true
		_fitting.show()
		changed.emit()
		_notes.tell("The lens fits snugly. Try the glass.")
	else:
		_notes.tell("The big lens is missing. The chart marks Gull’s Rest.")


func viewing() -> bool:
	return _camera != null


func close_view() -> void:
	if not viewing():
		return
	set_process(false)
	set_process_input(false)
	_notes.glass(false)
	_notes.tell("", 0.0)
	_previous.make_current()
	_player.controls_enabled = true
	_camera.queue_free()
	_camera = null
	# Restore the distant hulls before another look can begin.
	if _fleet != null:
		_fleet.free()
		_fleet = null


func _open_view() -> void:
	_previous = get_viewport().get_camera_3d()
	_player.controls_enabled = false
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.fov = Fleet.BASE_FOV
	_notes.glass(true)
	if _at_lookout():
		# Just clear the far end of the tube. Only the bearing changes as we pan.
		_camera.global_position = lookout_eye()
		_camera.look_at(_buoy.global_position + Vector3.UP * 5.0)
		_bearing = _camera.global_basis
		_chain_foam(_chain)
		_offset = Vector2.ZERO
	else:
		_fleet = Fleet.new()
		_ship.add_child(_fleet)
		_fleet.build(_ship)
		_offset = _fleet.aim(_camera, Vector2.ZERO, true).limit_length(0.32)
		_fleet.aim(_camera, _offset)
		_notes.tell("Follow the mast up to the blue pennant.", 6.0)
	_camera.make_current()
	_recognised = false
	_zoom = 1.0
	set_process(true)
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pan((event as InputEventMouseMotion).relative * 0.0015)
	elif event.is_action_pressed(&"zoom_in"):
		_zoom = minf(1.5, _zoom + 0.1)
	elif event.is_action_pressed(&"zoom_out"):
		_zoom = maxf(1.0, _zoom - 0.1)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var steer: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_pan(steer * delta * 0.42)
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(Fleet.BASE_FOV * 0.5)) / _zoom))
	if _fleet == null:
		var yaw: Basis = _bearing.rotated(Vector3.UP, -_offset.x)
		_camera.global_basis = yaw.rotated(yaw.x, -_offset.y)
		return
	_fleet.aim(_camera, _offset)
	_notes.lens.focus = 1.0 - smoothstep(0.07, 0.3, _offset.length())
	if not _recognised and _offset.length() < 0.09:
		_recognised = true
		recognised.emit()
		_notes.tell("The arch on blue! The Returners are sailing in beyond Gull’s Rest.", 7.0)


func _pan(amount: Vector2) -> void:
	_offset += amount / _zoom
	if _fleet == null:
		_offset = _offset.clamp(Vector2(-1.2, -0.55), Vector2(1.2, 0.8))
	else:
		_offset = _offset.limit_length(0.44)


## Break the waterline around the submerged link, visible from the upper glass.
func _chain_foam(chain: HangingChain) -> void:
	var high: float = 0.0
	var low: float = 1.0
	for i: int in 12:
		var mid: float = (high + low) * 0.5
		if chain.to_global(chain.point_at(mid)).y > 0.0:
			high = mid
		else:
			low = mid
	var foam := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(25.0, 40.0)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/splash_ring.gdshader")
	paint.set_shader_parameter(&"spread", 0.37)
	paint.set_shader_parameter(&"strength", 1.35)
	paint.render_priority = 10
	sheet.material = paint
	foam.mesh = sheet
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camera.add_child(foam)
	foam.top_level = true
	foam.global_position = chain.to_global(chain.point_at(low)) + Vector3(0, 0.25, 4)


func _build_table() -> void:
	var brass: StandardMaterial3D = StandardMaterial3D.new()
	brass.albedo_color = Color("f5ae48")
	brass.metallic = 0.48
	brass.roughness = 0.32
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color("3acbd6")
	glass.emission_enabled = true
	glass.emission = Color("218d9c")
	glass.roughness = 0.12
	var table := ThirdPartyModel.new()
	table.path = "res://assets/third_party/tripo/side_table/side_table.fbx"
	table.fit_size = Vector3(1.32, 0.78, 0.61)
	table.stretch = true
	_table.add_child(table)
	if not table.model:
		for x: float in [-0.56, 0.56]:
			_board(Vector3(x, 0.36, 0), Vector3(0.09, 0.72, 0.12), TIMBER)
		_board(Vector3(0, 0.74, 0), Vector3(1.32, 0.09, 0.61), TIMBER)
	_board(Vector3(0.24, 0.795, 0), Vector3(0.67, 0.015, 0.49), CHART)
	var mark: TorusMesh = TorusMesh.new()
	mark.inner_radius = 0.045
	mark.outer_radius = 0.065
	mark.material = brass
	var pin: MeshInstance3D = MeshInstance3D.new()
	pin.mesh = mark
	pin.position = Vector3(0.27, 0.812, 0.08)
	_table.add_child(pin)
	_board(Vector3(-0.38, 0.98, 0), Vector3(0.1, 0.42, 0.1), TIMBER)
	var solid: StaticBody3D = StaticBody3D.new()
	solid.collision_layer = IslandPiece.SOLID_LAYER
	_table.add_child(solid)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.32, 0.79, 0.61)
	var hit: CollisionShape3D = CollisionShape3D.new()
	hit.shape = shape
	hit.position.y = 0.395
	solid.add_child(hit)

	var tube: Node3D = Node3D.new()
	_table.add_child(tube)
	tube.position = Vector3(-0.38, 1.22, 0)
	var direction: Vector3 = _ship.global_position - tube.global_position
	direction.y = 0.0
	tube.global_basis = Basis(Quaternion(Vector3.UP, direction.normalized()))
	_band(tube, 0.098, 0.72, 0, TIMBER)
	_band(tube, 0.07, 0.22, -0.43, brass)
	_band(tube, 0.113, 0.1, -0.28, CORD)
	_band(tube, 0.113, 0.1, 0.16, CORD)
	_band(tube, 0.135, 0.07, 0.36, brass)
	tube.add_child(_fitting)
	_band(_fitting, 0.175, 0.18, 0.48, brass)
	_band(_fitting, 0.151, 0.025, 0.575, glass)
	_band(_fitting, 0.06, 0.02, -0.545, glass)


func _board(at: Vector3, size: Vector3, finish: Material) -> void:
	var board: BoxMesh = BoxMesh.new()
	board.size = size
	board.material = finish
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = board
	piece.position = at
	_table.add_child(piece)


func _band(parent: Node3D, radius: float, length_m: float, at: float, finish: Material) -> void:
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = radius
	ring.bottom_radius = radius
	ring.height = length_m
	ring.material = finish
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = ring
	piece.position.y = at
	parent.add_child(piece)
