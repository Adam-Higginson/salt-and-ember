@tool
extends Node3D
## The upper pool feeds a narrow wooden race. The downstream buckets descend towards -Z.

const PIGMENT: Material = preload("res://assets/placeholder/households/pigment.tres")
const SHELL: String = "res://assets/third_party/meshy/mill_lean_to/mill_lean_to.glb"
const WORKS: String = "res://assets/third_party/meshy/mill_lean_to/mill_works.glb"
const WATER: Shader = preload("res://shaders/stream_water.gdshader")

var _vertex_count: int = 0

@onready var _wheel: Node3D = $Wheel
@onready var _shelter: Node3D = $Shelter
@onready var _race: MeshInstance3D = $Race


func _ready() -> void:
	(_wheel.get_child(0) as MeshInstance3D).material_override = PIGMENT
	(_shelter.get_child(0) as MeshInstance3D).material_override = PIGMENT
	_fit_shelter()
	set_process(not Engine.is_editor_hint())
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter(&"flow_speed", 1.65)
	_vertex_count = 0
	var strip: SurfaceTool = SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two points per cross-section, from pool to chute, then over the buckets.
	_channel(strip, [
		Vector2(4.25, 5.07), Vector2(3.6, 4.91), Vector2(1.5, 4.28),
		Vector2(-0.31, 3.74), Vector2(-0.47, 3.65), Vector2(-0.59, 3.47),
		Vector2(-0.68, 3.12), Vector2(-0.76, 2.92)
	], 0.27)
	_channel(strip, [Vector2(1.54, 0.17), Vector2(0.0, 0.16),
			Vector2(-1.0, 0.15), Vector2(-1.65, 0.14)], 0.34)
	strip.generate_normals()
	strip.generate_tangents()
	_race.mesh = strip.commit()
	_race.material_override = material


# The public shelter includes its machinery. Only swap the two together.
func _fit_shelter() -> void:
	if not ResourceLoader.exists(SHELL) or not ResourceLoader.exists(WORKS):
		return
	var asset: PackedScene = load(SHELL) as PackedScene
	var machinery: PackedScene = load(WORKS) as PackedScene
	if not asset or not machinery:
		return
	var shell: Node3D = asset.instantiate() as Node3D
	var works: Node3D = machinery.instantiate() as Node3D
	(works.get_child(0) as MeshInstance3D).material_override = PIGMENT
	shell.transform = Transform3D(Basis.from_scale(Vector3(2.76, 4.10, 4.80))
			* Basis(Vector3.UP, PI / 2.0), Vector3(-1.87, 1.57, 0.09))
	add_child(shell)
	add_child(works)
	_shelter.hide()


func _process(delta: float) -> void:
	_wheel.rotate_x(-0.54 * delta)


func _channel(strip: SurfaceTool, profile: Array[Vector2], half_width: float) -> void:
	var base: int = _vertex_count
	_vertex_count += profile.size() * 2
	var along: float = 0.0
	for i: int in profile.size():
		if i > 0:
			along += profile[i].distance_to(profile[i - 1])
		var spill: float = smoothstep(3.0, 5.0, float(i))
		for side: float in [-1.0, 1.0]:
			strip.set_color(Color(spill, 0.18 if base > 0 else 0.0, spill))
			strip.set_uv(Vector2(side * 0.5 + 0.5, along))
			strip.add_vertex(Vector3(side * half_width, profile[i].y, profile[i].x))
		if i > 0:
			for offset: int in [0, 1, 2, 2, 1, 3]:
				strip.add_index(base + (i - 1) * 2 + offset)
