@tool
class_name ReefPiece
extends Node3D
## One set piece of the reef (#1143): an arch, a spire, a drowned stair. Drag it about like any
## other node; [member piece] is the model's name in assets/placeholder/reef.

const GROUP: StringName = &"reef_pieces"

@export var piece: String = "rock_lump_a":
	set(value):
		piece = value
		if is_node_ready():
			_build()
## Whether you can swim into it and stand on it.
@export var solid: bool = true
## Whether fish swim round it. Off for an arch: they go through.
@export var in_the_way: bool = true

var _drawn: MeshInstance3D


func _ready() -> void:
	add_to_group(GROUP)
	_build()


## Its middle and how wide it is, for whatever must go round it.
func bulk() -> Vector4:
	var model: Mesh = ReefKit.mesh(piece)
	if model == null:
		return Vector4(global_position.x, global_position.y, global_position.z, 0.5)
	var box: AABB = global_transform * model.get_aabb()
	var middle: Vector3 = box.get_center()
	return Vector4(middle.x, middle.y, middle.z, maxf(minf(box.size.x, box.size.z), 1.0) * 0.6)


func _build() -> void:
	if _drawn != null:
		_drawn.queue_free()
	_drawn = MeshInstance3D.new()
	_drawn.mesh = ReefKit.mesh(piece)
	_drawn.material_override = ReefKit.paint(piece)
	add_child(_drawn)
	_spare_the_far()
	if solid and _drawn.mesh != null and not Engine.is_editor_hint():
		var body: StaticBody3D = StaticBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = _drawn.mesh.create_trimesh_shape()
		(shape.shape as ConcavePolygonShape3D).backface_collision = true
		body.add_child(shape)
		_drawn.add_child(body)


# From across the bay the water hides the small ones long before it hides a stack.
func _spare_the_far() -> void:
	if _drawn.mesh == null:
		return
	var across: float = (global_transform * _drawn.mesh.get_aabb()).get_longest_axis_size()
	_drawn.visibility_range_end = 55.0 + across * 12.0
	if across < 1.6:
		_drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
