class_name FarShip
extends Node3D
## A sailing ship far out on the sea: a small, warm silhouette on its own
## journey. It makes the home waters feel part of a bigger, inhabited world
## (the opening shot's horizon).
##
## It is built here in code from a handful of shapes (a hull, two or three
## masts with curved square sails, a pennant), because at this distance the
## silhouette and the way it moves matter, not the detail. It drifts along
## [member heading_degrees] at [member speed] (a few metres a minute, so
## across the horizon it barely seems to move), rocks on the swell, and its
## pennant flutters. Nothing here collides.
##
## Every look and movement setting is an export: select the node and change
## it in the Inspector. The ship stands where you put the node; its bow
## points along the heading.

## The way it sails, as a compass bearing: 0 is north (-Z), 90 is east (+X).
@export_range(0.0, 360.0) var heading_degrees: float = 90.0:
	set(value):
		heading_degrees = value
		if is_node_ready():
			_face_heading()
## How fast it sails, in metres a second.
@export var speed: float = 0.3
## How long the hull is, in metres.
@export var hull_length: float = 22.0:
	set(value):
		hull_length = value
		if is_node_ready():
			build()
## How many masts it has, one to three.
@export_range(1, 3) var masts: int = 3:
	set(value):
		masts = value
		if is_node_ready():
			build()
## The hull, before the haze.
@export var hull_color: Color = Color(0.22, 0.13, 0.17):
	set(value):
		hull_color = value
		if is_node_ready():
			build()
## The sails' cloth.
@export var sail_color: Color = Color(0.93, 0.78, 0.62):
	set(value):
		sail_color = value
		if is_node_ready():
			build()
## How much the sails glow with the sunset, 0 to 1: the light they catch.
@export_range(0.0, 1.0) var sail_glow: float = 0.35:
	set(value):
		sail_glow = value
		if is_node_ready():
			build()
## The pennant at the top of the tallest mast.
@export var flag_color: Color = Color(0.72, 0.2, 0.18):
	set(value):
		flag_color = value
		if is_node_ready():
			build()
@export_group("Rocking")
## How far it rolls and pitches on the swell, in degrees.
@export var rock_degrees: float = 1.6
## How long one roll takes, in seconds.
@export var rock_seconds: float = 7.0
## How far it rises and falls, in metres.
@export var bob_metres: float = 0.12

var _time: float = 0.0
## The part that rocks: the hull, masts and sails. The ship's node itself
## only sails.
var _body: Node3D = null
var _pennant: Node3D = null


func _ready() -> void:
	# Placed afresh every drawn frame: nothing for physics to smooth.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	build()
	_face_heading()
	# Each ship rocks to its own time, so two never sway together.
	_time = fposmod(global_position.x * 0.37 + global_position.z * 0.23, rock_seconds)


func _process(delta: float) -> void:
	advance(delta)


## Moves time on by [param delta] seconds: the ship sails on and rocks.
func advance(delta: float) -> void:
	_time += delta
	position += heading_vector() * speed * delta
	_rock()


## The unit vector the ship sails along, level with the sea.
func heading_vector() -> Vector3:
	var radians: float = deg_to_rad(heading_degrees)
	return Vector3(sin(radians), 0.0, -cos(radians))


## Builds the ship afresh, as children of this node.
func build() -> void:
	if _body != null:
		remove_child(_body)
		_body.free()
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var length: float = hull_length
	_add_mesh("Hull", _hull_mesh(length), _paint(hull_color, 0.0), Vector3.ZERO)
	# The masts, from the bow: each a tall thin pole with two square sails.
	var spots: Array[float] = [-0.22, 0.04, 0.26]
	var heights: Array[float] = [0.6, 0.76, 0.52]
	var first: int = 3 - masts
	for index: int in range(first, 3):
		var z: float = spots[index] * length
		var tall: float = heights[index] * length
		var pole: CylinderMesh = CylinderMesh.new()
		pole.top_radius = length * 0.008
		pole.bottom_radius = length * 0.011
		pole.height = tall
		pole.radial_segments = 5
		_add_mesh("Mast%d" % index, pole, _paint(hull_color, 0.0),
				Vector3(0.0, tall * 0.5, z))
		_add_mesh("Sail%dLow" % index,
				_sail_mesh(length * 0.5, tall * 0.34, length * 0.07),
				_paint(sail_color, sail_glow), Vector3(0.0, tall * 0.31, z))
		_add_mesh("Sail%dHigh" % index,
				_sail_mesh(length * 0.38, tall * 0.26, length * 0.055),
				_paint(sail_color.darkened(0.06), sail_glow * 0.9),
				Vector3(0.0, tall * 0.65, z))
	# A bowsprit and a jib out in front.
	var sprit: CylinderMesh = CylinderMesh.new()
	sprit.top_radius = length * 0.006
	sprit.bottom_radius = length * 0.009
	sprit.height = length * 0.22
	sprit.radial_segments = 4
	_add_mesh("Bowsprit", sprit, _paint(hull_color, 0.0), Vector3(0.0, length * 0.07,
			-length * 0.56), Vector3(-80.0, 0.0, 0.0))
	# The pennant, on a pivot at the tallest mast's top so it can flutter.
	var top: float = heights[1 if first <= 1 else first] * length
	var top_z: float = spots[1 if first <= 1 else first] * length
	_pennant = Node3D.new()
	_pennant.name = "Pennant"
	_pennant.position = Vector3(0.0, top, top_z)
	_body.add_child(_pennant)
	var cloth: MeshInstance3D = MeshInstance3D.new()
	cloth.name = "Cloth"
	cloth.mesh = _sail_mesh(length * 0.14, length * 0.035, 0.0)
	cloth.material_override = _paint(flag_color, 0.5)
	cloth.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	cloth.position = Vector3(0.0, 0.0, length * 0.07)
	_pennant.add_child(cloth)
	_rock()


# Turns the ship so its bow (-Z) points along the heading.
func _face_heading() -> void:
	rotation = Vector3(0.0, -deg_to_rad(heading_degrees), 0.0)


# Rocks the body on the swell: a slow roll, a slower pitch, a little rise and
# fall, and the pennant streaming a little to one side.
func _rock() -> void:
	if _body == null:
		return
	var phase: float = _time * TAU / maxf(rock_seconds, 0.1)
	var tilt: float = deg_to_rad(rock_degrees)
	_body.rotation = Vector3(sin(phase * 0.7 + 1.3) * tilt * 0.5, 0.0, sin(phase) * tilt)
	_body.position.y = sin(phase * 0.9 + 0.5) * bob_metres
	if _pennant != null:
		_pennant.rotation.y = deg_to_rad(18.0 + 14.0 * sin(_time * 2.3))


func _add_mesh(label: String, mesh: Mesh, material: Material, at: Vector3,
		turn_degrees: Vector3 = Vector3.ZERO) -> void:
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.material_override = material
	piece.position = at
	piece.rotation_degrees = turn_degrees
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(piece)


# A matte material of one colour that can glow a little (the light a sail catches).
func _paint(color: Color, glow: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	return material


# The hull: a pointed bow, full midships and a raised, squarer stern, as one
# shell of flat planes from the waterline up to the deck.
func _hull_mesh(length: float) -> ArrayMesh:
	var stations: int = 12
	var beam: float = length * 0.27
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Array[Vector3] = []
	for index: int in stations + 1:
		var t: float = float(index) / float(stations)
		var half: float = beam * 0.5 * _hull_width(t)
		var z: float = lerpf(-length * 0.5, length * 0.5, t)
		var deck: float = length * (0.05 + 0.035 * maxf(0.0, (0.25 - t) / 0.25)
				+ 0.05 * maxf(0.0, (t - 0.78) / 0.22))
		var keel: float = -length * 0.06
		# Port deck, port keel, starboard keel, starboard deck.
		var ring: Array[Vector3] = [
			Vector3(-half, deck, z), Vector3(-half * 0.55, keel, z),
			Vector3(half * 0.55, keel, z), Vector3(half, deck, z)]
		if not previous.is_empty():
			for side: int in 3:
				_quad(tool, previous[side], previous[side + 1], ring[side + 1], ring[side])
			# The deck's top.
			_quad(tool, previous[0], previous[3], ring[3], ring[0])
		previous = ring
	# The stern's flat face.
	_quad(tool, previous[0], previous[1], previous[2], previous[3])
	tool.generate_normals()
	return tool.commit()


# How full the hull is at [param t], 0 at the bow and 1 at the stern, as a
# share of its beam.
func _hull_width(t: float) -> float:
	if t < 0.4:
		return sqrt(t / 0.4)
	if t < 0.85:
		return 1.0
	return 1.0 - 0.3 * (t - 0.85) / 0.15


# A sail: a curved sheet [param wide] across and [param tall] up, belly
# [param belly] metres towards the bow, centred on its own middle.
func _sail_mesh(wide: float, tall: float, belly: float) -> ArrayMesh:
	var across: int = 6
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in across:
		var u0: float = float(index) / float(across)
		var u1: float = float(index + 1) / float(across)
		var a: Vector3 = _sail_point(u0, 0.0, wide, tall, belly)
		var b: Vector3 = _sail_point(u1, 0.0, wide, tall, belly)
		var c: Vector3 = _sail_point(u1, 1.0, wide, tall, belly)
		var d: Vector3 = _sail_point(u0, 1.0, wide, tall, belly)
		_quad(tool, a, b, c, d)
	tool.generate_normals()
	return tool.commit()


func _sail_point(u: float, v: float, wide: float, tall: float, belly: float) -> Vector3:
	# Fullest in the middle, flatter at the top than the foot.
	var curve: float = sin(u * PI) * (0.7 + 0.3 * (1.0 - v))
	return Vector3((u - 0.5) * wide, (v - 0.5) * tall, -belly * curve)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for corner: Vector3 in [a, b, c, a, c, d]:
		tool.add_vertex(corner)
