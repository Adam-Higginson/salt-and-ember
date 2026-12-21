extends Node
## Watch the animated whale, not a route marker. The optional Starback scene
## creates a new body for each crossing and removes it again after the dive.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const WATCH_SECONDS: float = 0.35

var _walk: HomeWalk
var _sea: Node3D
var _body: Skeleton3D
var _bones: Array[int] = []
var _seen: float = 0.0


func watch(whale: Node3D, walk: HomeWalk) -> void:
	_walk = walk
	_sea = whale.get_node_or_null("../SeaSurface") as Node3D
	set_physics_process(false)
	whale.child_entered_tree.connect(_crossing)
	for child: Node in whale.get_children():
		_crossing(child)


func _crossing(child: Node) -> void:
	if child is Marker3D or _sea == null:
		return
	# The mesh is added after the crossing enters the tree.
	_find_body.call_deferred(child)


func _find_body(child: Node) -> void:
	if not is_instance_valid(child):
		return
	var bodies: Array[Node] = child.find_children("*", "Skeleton3D", true, false)
	if bodies.is_empty():
		return
	_body = bodies[0] as Skeleton3D
	_seen = 0.0
	_bones.clear()
	for part: StringName in [&"Spine", &"Arch", &"Flukes"]:
		var index: int = _body.find_bone(part)
		if index >= 0:
			_bones.append(index)
	set_physics_process(not _bones.is_empty())


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_body) or Game.dialogue.is_set(Notes.STARBACK):
		set_physics_process(false)
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not _body.is_visible_in_tree() or not _walk.player.controls_enabled \
			or _walk.phase != HomeWalk.Phase.ASHORE or not _visible_above_water(camera):
		_seen = 0.0
		return
	_seen += delta
	if _seen >= WATCH_SECONDS:
		Notes.record(Game.dialogue, Notes.STARBACK)
		set_physics_process(false)


func _visible_above_water(camera: Camera3D) -> bool:
	for index: int in _bones:
		var point: Vector3 = _body.to_global(_body.get_bone_global_pose(index).origin)
		# The spine runs inside the body. Sample the visible crest above it.
		if _body.get_bone_name(index) != "Flukes":
			point.y += 1.3
		if point.y <= _sea.global_position.y or not camera.is_position_in_frustum(point):
			continue
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				camera.global_position, point, 1 | IslandPiece.SOLID_LAYER, [_walk.player.get_rid()])
		if camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false
