extends GameTestSuite
## Tests for the follow camera keeping out of solid geometry (#636): it pulls
## in when something solid is between it and the target, it never ends up
## inside the thing, it eases back out when the way is clear, and it looks
## through the target's own body, people and anything not solid.


func _scene(distance: float = 6.5) -> Dictionary:
	var target: CharacterBody3D = auto_free(CharacterBody3D.new())
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	target.add_child(shape)
	add_child(target)
	var camera: FollowCamera = auto_free(FollowCamera.new())
	camera.target = target
	camera.distance = distance
	add_child(camera)
	return {"target": target, "camera": camera}


func _wall(at: Vector3, layer: int = 1) -> StaticBody3D:
	var wall: StaticBody3D = auto_free(StaticBody3D.new())
	wall.collision_layer = layer
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(40.0, 40.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = at
	return wall


func _settle(frames: int) -> void:
	for tick: int in frames:
		await get_tree().physics_frame
		await get_tree().process_frame


func _gap(scene: Dictionary) -> float:
	var camera: FollowCamera = scene["camera"]
	var target: Node3D = scene["target"]
	return camera.global_position.distance_to(target.global_position + Vector3.UP * camera.look_height)


func test_a_clear_view_keeps_the_usual_distance() -> void:
	var scene: Dictionary = _scene()
	await _settle(3)
	var camera: FollowCamera = scene["camera"]
	var usual: float = Vector2(camera.distance, camera.height).length()
	assert_float(_gap(scene)).is_between(usual - 0.5, usual + 0.5)


func test_a_wall_behind_the_target_pulls_the_camera_in_and_never_into_it() -> void:
	var scene: Dictionary = _scene()
	# The target faces -Z, so the camera sits at +Z; the wall is 3 m behind it.
	_wall(Vector3(0.0, 0.0, 3.0))
	await _settle(40)
	var camera: FollowCamera = scene["camera"]
	assert_float(camera.global_position.z).is_less(3.0 - 0.25 + 0.01)
	assert_float(_gap(scene)).is_less(4.0)


func test_it_eases_back_out_when_the_wall_goes_and_does_not_snap() -> void:
	var scene: Dictionary = _scene()
	var wall: StaticBody3D = _wall(Vector3(0.0, 0.0, 3.0))
	await _settle(40)
	var pulled: float = _gap(scene)
	wall.queue_free()
	await _settle(2)
	var soon: float = _gap(scene)
	assert_float(soon - pulled).is_less(1.0)
	await _settle(240)
	assert_float(_gap(scene)).is_greater(soon)
	assert_float(_gap(scene)).is_greater(pulled + 2.0)


func test_the_camera_stays_a_minimum_distance_from_the_target() -> void:
	var scene: Dictionary = _scene()
	_wall(Vector3(0.0, 0.0, 0.8))
	await _settle(60)
	var camera: FollowCamera = scene["camera"]
	assert_float(_gap(scene)).is_greater_equal(camera.min_distance - 0.05)


func test_the_islands_solid_layer_counts_too() -> void:
	var scene: Dictionary = _scene()
	_wall(Vector3(0.0, 0.0, 3.0), IslandPiece.SOLID_LAYER)
	await _settle(40)
	assert_float(_gap(scene)).is_less(4.0)


func test_something_not_solid_does_not_block() -> void:
	var scene: Dictionary = _scene()
	_wall(Vector3(0.0, 0.0, 3.0), 1 << 10)
	await _settle(10)
	var camera: FollowCamera = scene["camera"]
	var usual: float = Vector2(camera.distance, camera.height).length()
	assert_float(_gap(scene)).is_greater(usual - 0.5)


func test_it_can_be_turned_off() -> void:
	var scene: Dictionary = _scene()
	var camera: FollowCamera = scene["camera"]
	camera.avoid_geometry = false
	_wall(Vector3(0.0, 0.0, 3.0))
	await _settle(20)
	assert_float(camera.global_position.z).is_greater(3.0)


func test_the_targets_own_body_does_not_block_the_camera() -> void:
	var scene: Dictionary = _scene()
	await _settle(40)
	var camera: FollowCamera = scene["camera"]
	var usual: float = Vector2(camera.distance, camera.height).length()
	# The capsule on layer 1 is right at the start of the cast.
	assert_float(_gap(scene)).is_greater(usual - 0.5)


func test_a_wall_that_appears_suddenly_is_never_entered() -> void:
	var scene: Dictionary = _scene()
	await _settle(5)
	_wall(Vector3(0.0, 0.0, 3.0))
	var camera: FollowCamera = scene["camera"]
	# Frame by frame as it pulls in: never past the wall's near face (z = 2.75).
	for tick: int in 30:
		await _settle(1)
		assert_float(camera.global_position.z).is_less(2.75)
