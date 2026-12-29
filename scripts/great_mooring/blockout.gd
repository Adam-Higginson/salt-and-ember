@tool
extends Node3D
## Room-scale blocks grouped by material. The geometry is disposable, the authored
## subscene transforms and the wheel's axle are stable throughout the greybox.

const OAK: Color = Color("a27252")
const END: Color = Color("6f4938")
const BOARD: Color = Color("cc9968")
const STONE: Color = Color("78818a")
const DARK: Color = Color("354354")
const IRON: Color = Color("3f3938")
const GOLD: Color = Color("e7a646")
const GLOW: Color = Color("ffb658")

var _groups: Dictionary[Color, Array] = {}
var _solid: StaticBody3D


func _ready() -> void:
	build()
	for color: Color in _groups:
		var surface: StandardMaterial3D = StandardMaterial3D.new()
		surface.albedo_color = color
		if color == Color("128e96"):
			surface.emission_enabled = true
			surface.emission = Color("087783")
			surface.emission_energy_multiplier = 0.85
		if color == GLOW:
			surface.emission_enabled = true
			surface.emission = color
			surface.emission_energy_multiplier = 3.0
		var cube: BoxMesh = BoxMesh.new()
		cube.material = surface
		var batch: MultiMesh = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = _groups[color].size()
		for i: int in batch.instance_count:
			var pose: Transform3D = _groups[color][i]
			batch.set_instance_transform(i, pose)
		var view: MultiMeshInstance3D = MultiMeshInstance3D.new()
		view.multimesh = batch
		add_child(view)
	_groups.clear()


func build() -> void:
	pass


func block(at: Vector3, size: Vector3, color: Color, axes: Basis = Basis.IDENTITY,
		solid: bool = false) -> void:
	if not _groups.has(color):
		_groups[color] = []
	_groups[color].append(Transform3D(axes.scaled_local(size), at))
	if solid:
		barrier(at, size, axes)


func barrier(at: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY) -> void:
	if not _solid:
		_solid = StaticBody3D.new()
		add_child(_solid)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(axes, at)
	_solid.add_child(collision)


func span(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var axis: Vector3 = (b - a).normalized()
	var up: Vector3 = Vector3.UP if absf(axis.y) < 0.999 else Vector3.RIGHT
	block((a + b) * 0.5, Vector3(width, depth, a.distance_to(b)), color,
			Basis.looking_at(axis, up))


func drum(at: Vector3, radius: float, length: float, color: Color,
		axis: Vector3 = Vector3.UP, holder: Node3D = self) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.radial_segments = 24
	mesh.height = length
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	var surface: StandardMaterial3D = StandardMaterial3D.new()
	surface.albedo_color = color
	mesh.material = surface
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)), at)
	holder.add_child(view)


func ring(at: Vector3, radius: float, normal: Vector3, holder: Node3D = self) -> void:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius * 0.68
	mesh.rings = 24
	mesh.ring_segments = 8
	var surface: StandardMaterial3D = StandardMaterial3D.new()
	surface.albedo_color = GOLD
	surface.metallic = 0.45
	surface.roughness = 0.34
	mesh.material = surface
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), at)
	holder.add_child(view)


func _lamp(at: Vector3, reach: float) -> void:
	block(at, Vector3(0.33, 0.59, 0.33), GLOW)
	for side: float in [-1.0, 1.0]:
		block(at + Vector3.UP * side * 0.35, Vector3(0.45, 0.12, 0.45), IRON)
	var light: OmniLight3D = OmniLight3D.new()
	light.position = at
	light.light_color = Color("ffae56")
	light.light_energy = 5.0
	light.omni_range = reach
	add_child(light)
