extends Node3D
## The posts follow the ground from the latch round to the hinge. The visible
## rails stay solid when the gate swings back. While shut, the cliff and shore
## complete the boundary, including the drop from the high side of the wood.

@export var stream: PackedVector3Array
@export var cliff: PackedVector3Array
@export var meadow: PackedVector3Array
@export var shore: PackedVector3Array
@export var field: PackedVector3Array

var _outline: PackedVector2Array = PackedVector2Array()

@onready var _player: Player3D = get_node_or_null("../../Player") as Player3D
@onready var _approach: Marker3D = $Approach
@onready var _hinge: StaticBody3D = $Hinge
@onready var _fence: StaticBody3D = $Fence
@onready var _boundary: StaticBody3D = $Boundary


func _ready() -> void:
	for posts: PackedVector3Array in [stream, meadow, field]:
		for i: int in range(1, posts.size()):
			_span(_fence, posts[i - 1], posts[i], false)
	var ring: PackedVector3Array = stream + cliff + meadow + shore + field
	for i: int in ring.size():
		_outline.append(Vector2(ring[i].x, ring[i].z))
		_span(_boundary, ring[i - 1], ring[i], true)
	Game.dialogue.flag_changed.connect(_changed)
	Game.dialogue.restored.connect(_stage)
	_stage()


func _span(body: StaticBody3D, a: Vector3, b: Vector3, guard: bool) -> void:
	var line: Vector3 = b - a
	line.y = 0.0
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(line.length() + 0.16, 64.0 if guard else absf(b.y - a.y) + 1.5, 0.22)
	var span: CollisionShape3D = CollisionShape3D.new()
	span.shape = box
	span.position = (a + b) * 0.5
	span.position.y = 0.0 if guard else span.position.y + 0.37
	span.rotation.y = atan2(-line.z, line.x)
	body.add_child(span)


func _changed(flag: StringName, _value: int) -> void:
	if flag == &"home_wood_open":
		_stage()


func _stage() -> void:
	var opened: bool = Game.dialogue.is_set(&"home_wood_open")
	_boundary.collision_layer = 0 if opened else IslandPiece.SOLID_LAYER
	_hinge.rotation.y = deg_to_rad(-108.0) if opened else 0.0
	# A restored earlier story state must never shut the player inside.
	if opened or _player == null or not _player.is_node_ready():
		return
	var here: Vector3 = to_local(_player.global_position)
	if Geometry2D.is_point_in_polygon(Vector2(here.x, here.z), _outline):
		_player.global_position = _approach.global_position
		_player.reset_motion()
		_player.reset_physics_interpolation()
