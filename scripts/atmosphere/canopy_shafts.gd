@tool
class_name CanopyShafts
extends MultiMeshInstance3D
## The shafts of sun that come down through the leaves over a clearing (#902), one into each patch of
## light on the grass. They are as bright as [member light], so they go when it goes. The patches on
## the grass are that light's picture (tools/props/great_trees_paint.py).

const SHADER: Shader = preload("res://shaders/sun_shaft.gdshader")

## The light the shafts belong to: they lie along it.
@export var light: SpotLight3D
## Where each comes down: x and z from this node, and how wide the patch is.
@export var patches: PackedVector3Array = PackedVector3Array()
## How long a shaft is: up into the leaves.
@export var length: float = 15.0
@export var energy: float = 0.11

var _paint: ShaderMaterial = ShaderMaterial.new()
var _full: float = 1.0


func _validate_property(property: Dictionary) -> void:
	Unsaved.not_stored(property, [&"multimesh", &"material_override"])


func _ready() -> void:
	_paint.shader = SHADER
	_paint.set_shader_parameter(&"near_metres", 3.5)
	_paint.set_shader_parameter(&"soft_metres", 1.0)
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if light != null:
		_full = light.light_energy
	_lay()


func _process(_delta: float) -> void:
	if light == null:
		return
	var part: float = light.light_energy / _full if light.visible else 0.0
	# Only sunlight makes them: none under a storm.
	part *= smoothstep(0.25, 0.6, part)
	visible = part > 0.02
	_paint.set_shader_parameter(&"energy", energy * part)
	_paint.set_shader_parameter(&"colour", light.light_color)


func _lay() -> void:
	var up: Vector3 = light.global_basis.z.normalized() if light != null else Vector3.UP
	var side: Vector3 = up.cross(Vector3.UP).normalized()
	var front: Vector3 = side.cross(up)
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _mesh()
	many.instance_count = patches.size()
	for i: int in patches.size():
		var patch: Vector3 = patches[i]
		var wide: float = patch.z * 1.35
		var long: float = length * (0.9 + 0.2 * fposmod(i * 0.37, 1.0))
		many.set_instance_transform(i, Transform3D(Basis(side * wide, up * long, front * wide),
				Vector3(patch.x, 0.0, patch.y) - up * 0.8))
	multimesh = many


# Three strips crossed along their length, one unit long and wide: some body from any side.
func _mesh() -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	for turn: int in 3:
		var across: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 3.0)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0),
				Vector2(1, 1), Vector2(0, 1)]:
			# Narrower at the top, where it comes through the leaves.
			points.append(across * (corner.x - 0.5) * (1.0 - 0.45 * corner.y) + Vector3.UP * corner.y)
			uvs.append(corner)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
