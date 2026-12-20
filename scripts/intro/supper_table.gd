extends Node3D
## Settle the still life once, after the imported models have replaced their
## stand-ins. The player collider is deliberately simpler than the carved top.
const DROP: float = 0.16
const ITEMS: Array[StringName] = [
	&"ChoppedLeek", &"CarrotsAndLeeks", &"LeafBowl", &"Onion", &"SecondOnion",
	&"SaltCrock", &"NellsTea", &"NellsCoin1", &"NellsCoin2", &"NellsCoin3",
]


func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	# A private space keeps these temporary triangles out of gameplay queries.
	var world := World3D.new()
	var surface: RID = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(surface, PhysicsServer3D.BODY_MODE_STATIC)
	var top := ConcavePolygonShape3D.new()
	var faces: PackedVector3Array = _geometry($FamilyTable as Node3D, true)
	var towel: MeshInstance3D = $TeaTowel
	faces.append_array(towel.transform * towel.mesh.get_faces())
	top.backface_collision = true
	top.set_faces(faces)
	PhysicsServer3D.body_add_shape(surface, top.get_rid())
	PhysicsServer3D.body_set_space(surface, world.space)
	for item: StringName in ITEMS:
		var prop := get_node(NodePath(item)) as Node3D
		var vertices: PackedVector3Array = _geometry(prop, false)
		if vertices.is_empty():
			continue
		var hull := ConvexPolygonShape3D.new()
		hull.margin = 0.0002
		hull.points = vertices
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = hull
		query.transform = Transform3D(Basis.IDENTITY, Vector3.UP * DROP)
		query.motion = Vector3.DOWN * (2.0 * DROP)
		var hit: PackedFloat32Array = world.direct_space_state.cast_motion(query)
		if hit.size() == 2 and hit[0] < 1.0:
			prop.position.y += DROP * (1.0 - 2.0 * hit[0])
	PhysicsServer3D.free_rid(surface)


func _geometry(prop: Node3D, triangles: bool) -> PackedVector3Array:
	var result := PackedVector3Array()
	for child: Node in prop.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if part.mesh and part.visible:
			var relative: Transform3D = global_transform.affine_inverse() * part.global_transform
			if triangles:
				result.append_array(relative * part.mesh.get_faces())
			else:
				for index: int in part.mesh.get_surface_count():
					var arrays: Array = part.mesh.surface_get_arrays(index)
					var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					result.append_array(relative * points)
	return result
