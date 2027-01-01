extends Node3D
## Small timber structures on the twins' side of the island.
const Rail = preload("res://scripts/first_voyage/rail_rope.gd")
const WOOD: StandardMaterial3D = preload("res://assets/placeholder/materials/weathered_wood.tres")
const STONE: Material = preload("res://assets/placeholder/materials/path_stone.tres")
const ROPE: Material = preload("res://assets/placeholder/materials/rope.tres")
const CHART: Material = preload("res://assets/placeholder/materials/chart.tres")

var oak: StandardMaterial3D = stain("cb9564")
var bark: StandardMaterial3D = stain("81513f")
var faded: StandardMaterial3D = stain("fff1bb")
var sea: StandardMaterial3D = colour("288b91")
var red: StandardMaterial3D = stain("d95539")
var brass: StandardMaterial3D = colour("edac4f")
var glow: StandardMaterial3D = colour("ffb445", 2.2)
var _body: StaticBody3D


func stain(hex: String) -> StandardMaterial3D:
	var mat: StandardMaterial3D = WOOD.duplicate() as StandardMaterial3D
	mat.albedo_color = Color(hex).lerp(Color.WHITE,0.15)
	mat.uv1_scale = Vector3(0.78, 2.8, 2.8)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func colour(hex: String, energy: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = 0.65
	if energy > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(hex)
		mat.emission_energy_multiplier = energy
	return mat


func spot(label: String, point: Vector3) -> Marker3D:
	var mark: Marker3D = Marker3D.new()
	mark.name = label
	mark.position = point
	add_child(mark)
	return mark


func piece(at: Vector3, shape: Mesh, finish: Material) -> MeshInstance3D:
	var model: MeshInstance3D = MeshInstance3D.new()
	model.mesh = shape
	model.material_override = finish
	model.position = at
	add_child(model)
	return model


func box(at: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var block: BoxMesh = BoxMesh.new()
	block.size = size
	return piece(at, block, finish)


func solid(at: Vector3, size: Vector3, tilt: Vector3 = Vector3.ZERO) -> void:
	if not _body:
		_body = StaticBody3D.new()
		_body.collision_layer = IslandPiece.SOLID_LAYER
		add_child(_body)
	var block: BoxShape3D = BoxShape3D.new()
	block.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.position = at
	collider.rotation = tilt
	collider.shape = block
	_body.add_child(collider)


func rod(a: Vector3, b: Vector3, radius: float, finish: Material) -> MeshInstance3D:
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.radial_segments = 14
	shaft.top_radius = radius
	shaft.bottom_radius = radius
	shaft.height = a.distance_to(b)
	var model: MeshInstance3D = piece((a + b) * 0.5, shaft, finish)
	model.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return model


func ring(at: Vector3, radius: float, thickness: float, finish: Material) -> MeshInstance3D:
	var rim: TorusMesh = TorusMesh.new()
	rim.rings = 28
	rim.ring_segments = 8
	rim.inner_radius = radius - thickness
	rim.outer_radius = radius + thickness
	return piece(at, rim, finish)


func lamp(at: Vector3, finish: Material) -> void:
	var shade: SphereMesh = SphereMesh.new()
	shade.height = 0.31
	shade.radius = 0.145
	shade.radial_segments = 16
	shade.rings = 9
	piece(at, shade, finish)
	rod(at - Vector3.UP * 0.167, at + Vector3.UP * 0.167, 0.064, bark)
	for i: int in [-1, 0, 1]:
		ring(at + Vector3.UP * i * 0.074, 0.145 if i == 0 else 0.128, 0.006, brass)


func light_at(at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color("ffb558")
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	add_child(light)
	return light


## A model stood at [param at], stretched to [param extent] (its own x, y and z).
func art(path: String, at: Vector3, extent: Vector3, yaw: float,
		tint: Color = Color.WHITE) -> ThirdPartyModel:
	var made: ThirdPartyModel = ThirdPartyModel.new()
	made.path = path
	made.stretch = true
	made.fit_size = extent
	made.tint = tint
	made.position = at
	made.rotation.y = yaw
	add_child(made)
	return made
