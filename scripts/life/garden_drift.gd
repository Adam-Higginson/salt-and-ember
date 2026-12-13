extends MultiMeshInstance3D
## A small gust releases a handful of leaves or petals at the actual plants.
## The drifts stay local to the garden, never following the camera out to sea.

@export var sources: Array[Node3D] = []
const PER_PLANT: int = 4

var _age: float = 0.0
var _travel: Array[Vector2] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var leaves: MultiMesh = MultiMesh.new()
	leaves.transform_format = MultiMesh.TRANSFORM_3D
	leaves.use_colors = true
	leaves.mesh = _leaf()
	leaves.instance_count = sources.size() * PER_PLANT
	for plant: int in sources.size():
		var tree: bool = sources[plant].get_parent().name == &"Trees"
		for j: int in PER_PLANT:
			var colour: Color = Color("daba54") if j % 2 == 0 else Color("afb94b")
			leaves.set_instance_color(plant * PER_PLANT + j, colour if tree else Color("ffdab3"))
			_travel.append(Vector2.ZERO)
	multimesh = leaves
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	var wind: WindModel = WindModel.shared
	var breeze: Vector2 = wind.velocity()
	var local: Transform3D = global_transform.affine_inverse()
	for plant: int in sources.size():
		var source: Node3D = sources[plant]
		var tree: bool = source.get_parent().name == &"Trees"
		var life: float = 4.8 if tree else 2.9
		for j: int in PER_PLANT:
			var i: int = plant * PER_PLANT + j
			var age: float = fposmod(_age + plant * 3.17 - j * 0.24, 9.7 + plant * 0.41)
			var t: float = age / life
			if t >= 1.0:
				_travel[i] = Vector2.ZERO
				multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO),
						to_local(source.global_position)))
				continue
			_travel[i] += breeze * delta * (1.12 + 0.17 * j)
			var arc: float = sin(PI * t)
			var lift: float = lerpf(3.8, 0.3, t) if tree else 0.44 + 0.78 * arc
			var swirl: float = age * 4.2 + i * 2.7
			var at: Vector3 = source.global_position + Vector3(_travel[i].x,
					lift + 0.15 * sin(swirl), _travel[i].y + arc * 0.27 * cos(swirl))
			var size: float = minf(1.0, arc * 3.4) * smoothstep(0.01, 0.55, wind.push())
			size *= 1.0 if tree else 0.49
			var spin: Basis = Basis.from_euler(Vector3(swirl, age * 2.3, sin(swirl)))
			var pose: Transform3D = Transform3D(spin.scaled(Vector3.ONE * size), at)
			multimesh.set_instance_transform(i, local * pose)


func _leaf() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(0, 0, -0.073))
		tool.add_vertex(Vector3(side * 0.037, 0.013, 0.016))
		tool.add_vertex(Vector3(0, 0, 0.069))
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.backlight_enabled = true
	material.backlight = Color(0.55, 0.38, 0.19)
	tool.set_material(material)
	return tool.commit()
