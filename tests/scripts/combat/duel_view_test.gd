extends GameTestSuite
## A stump in front of the lens is thinned on its own, and gets its own paint back (#902).


func test_a_thinned_stump_leaves_others_alone_and_gets_its_paint_back() -> void:
	var view: DuelView = auto_free(DuelView.new())
	add_child(view)
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://shaders/island_leaf.gdshader")
	var shape: BoxMesh = BoxMesh.new()
	shape.material = paint
	var stump: MeshInstance3D = auto_free(MeshInstance3D.new())
	stump.mesh = shape
	view._thin(stump, 0.3)
	view._thin(stump, 0.9)
	var thin: ShaderMaterial = stump.get_active_material(0) as ShaderMaterial
	assert_object(thin).is_not_same(paint)
	assert_that(thin.get_shader_parameter(&"thinned")).is_equal(0.9)
	assert_that(paint.get_shader_parameter(&"thinned")).is_null()
	view._thin(stump, 0.0)
	assert_object(stump.get_active_material(0)).is_same(paint)
	assert_object(stump.get_surface_override_material(0)).is_null()


# The clearing in small (#1009): the boulder near one side, a rock by another. Wherever the two of
# you are when you lock on, facing the wrong way, you're both in view almost at once.
func test_locking_on_from_round_the_clearing_soon_shows_you_both() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	var boulder: MeshInstance3D = _stone(world, Vector3(5, 1.6, 0), Vector3(2.0, 3.4, 4.4), 1)
	_stone(world, Vector3(-3, 1.2, 5), Vector3(3.0, 2.4, 2.0), 8)
	var foe: Stumpback = Stumpback.new()
	world.add_child(foe)
	var view: DuelView = DuelView.new()
	world.add_child(view)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 4)
	duellist_of(player).reset_woodland_duel(foe)
	foe.begin()
	view.start(player, foe, Vector3.ZERO, 11.4)
	var lock: LockOn = player.get_node(^"LockOn") as LockOn
	# You, then it: across the boulder, your back to it, close to it, and round the rest.
	var places: Array[Array] = [
		[Vector3(8, 0, 1), Vector3(1.5, 0, -1)], [Vector3(2, 0, 0), Vector3(-6, 0, 0)],
		[Vector3(5, 0, 4), Vector3(5, 0, -4)], [Vector3(-2, 0, 0), Vector3(8, 0, 0)],
		[Vector3(-3, 0, 8), Vector3(-3, 0, 1)], [Vector3(0, 0, -7), Vector3(0, 0, 3)],
		[Vector3(-7, 0, -2), Vector3(3, 0, 1)], [Vector3(4, 0, -6), Vector3(-4, 0, 6)],
	]
	for place: Array in places:
		var here: Vector3 = place[0]
		var there: Vector3 = place[1]
		if lock.target != null:
			lock.press()
		player.global_position = here
		player.reset_motion()
		foe.global_position = there
		foe.reset_physics_interpolation()
		player.camera_rig.look_along(here - there)
		await physics_ticks(runner, 3)
		lock.press()
		await physics_ticks(runner, 75)
		var lens: Camera3D = player.camera_rig.camera
		var eye: Vector3 = lens.get_camera_transform().origin
		var at: String = "you at %s, it at %s, lens at %s" % [here, there, eye]
		for seen: Vector3 in [player.global_position + Vector3.UP, there + Vector3.UP * 1.4]:
			assert_bool(lens.is_position_in_frustum(seen)) \
					.override_failure_message("Off screen: " + at).is_true()
			assert_str(_covering(lens, eye, seen)) \
					.override_failure_message("Covered: " + at).is_empty()
		assert_float(eye.distance_to(player.global_position + Vector3.UP * 1.3)) \
				.override_failure_message("In your face: " + at).is_greater(1.6)
		assert_bool(_is_inside_something(lens, eye, player)) \
				.override_failure_message("Lens inside something: " + at).is_false()
		# Seen through, never gone: you have to know it can be rammed.
		assert_float(boulder.transparency).is_less(0.8)
	view.stop(true)
	assert_float(boulder.transparency).is_equal_approx(0.0, 0.001)


# A solid lump with a mesh, made the way the wood's rocks are: the body under what's drawn.
func _stone(world: Node, at: Vector3, size: Vector3, layer: int) -> MeshInstance3D:
	var drawn: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	drawn.mesh = box
	drawn.position = at
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = layer
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	body.add_child(shape)
	drawn.add_child(body)
	world.add_child(drawn)
	return drawn


# The name of whatever solid, not seen through, is between [param eye] and [param seen].
func _covering(lens: Camera3D, eye: Vector3, seen: Vector3) -> String:
	var player: Array[RID] = []
	for node: Node in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		player.append((node as CharacterBody3D).get_rid())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			eye, seen, Stumpback.WALLS, player)
	var struck: Dictionary = lens.get_world_3d().direct_space_state.intersect_ray(query)
	if struck.is_empty():
		return ""
	var body: Node = struck["collider"]
	var drawn: GeometryInstance3D = body.get_parent() as GeometryInstance3D
	return "" if drawn != null and drawn.transparency >= 0.4 else str(body.get_parent().name)


func _is_inside_something(lens: Camera3D, eye: Vector3, player: Player3D) -> bool:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.15
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, eye)
	query.collision_mask = Stumpback.WALLS
	query.exclude = [player.get_rid()]
	return not lens.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
