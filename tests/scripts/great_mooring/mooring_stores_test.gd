extends MooringSuite
## The pots, barrels and crates left down there, and what you got out of them.


func _path() -> String:
	return "user://mooring_stores_%s_%d.cfg" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func _all() -> Array[Breakable]:
	var found: Array[Breakable] = []
	for node: Node in get_tree().get_nodes_in_group(Breakable.GROUP):
		if trial.is_ancestor_of(node):
			found.append(node as Breakable)
	return found


func _loose() -> Array[Pickup3D]:
	var found: Array[Pickup3D] = []
	for node: Node in get_tree().get_nodes_in_group(Pickup3D.GROUP):
		if trial.is_ancestor_of(node) and not node.is_queued_for_deletion():
			found.append(node as Pickup3D)
	return found


func test_what_you_smashed_left_lying_and_carried_off_is_there_after_loading() -> void:
	await open("saved", _path())
	await physics_ticks(runner, 12)
	# Each stands on the floor, and not in a wall.
	var space: PhysicsDirectSpaceState3D = trial.get_world_3d().direct_space_state
	var full: Array[Breakable] = []
	for prop: Breakable in _all():
		var at: Vector3 = prop.global_position
		var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.15, 1, [prop.get_rid()])
		assert_bool(space.intersect_ray(down).is_empty()) \
				.override_failure_message("%s isn't standing on anything" % prop.name).is_false()
		var ball: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var shape: SphereShape3D = SphereShape3D.new()
		shape.radius = 0.15
		ball.shape = shape
		ball.transform.origin = at + Vector3.UP * 0.3
		ball.exclude = [prop.get_rid()]
		ball.collision_mask = 1
		assert_array(space.intersect_shape(ball, 1)) \
				.override_failure_message("%s is buried" % prop.name).is_empty()
		if prop.item != null:
			full.append(prop)
	assert_int(full.size()).is_greater(1)
	var whole: int = _all().size()
	# One thing picked up, and one left where it fell.
	full[0].smash(full[0].global_position + Vector3.BACK)
	var taken: Item = full[0].item
	assert_bool(_loose()[0].pick_up(player)).is_true()
	await physics_ticks(runner, 2)
	full[1].smash(full[1].global_position + Vector3.BACK)
	var left: Item = full[1].item
	await physics_ticks(runner, 4)
	var names: Array[StringName] = [full[0].name, full[1].name]
	trial.get_parent().remove_child(trial)

	await open("saved", _path())
	await physics_ticks(runner, 12)
	assert_int(_all().size()).is_equal(whole)
	for prop: Breakable in _all():
		assert_bool(prop.is_broken).is_equal(prop.name in names)
	assert_bool(player.toolbar.has_item(taken.id)).is_true()
	assert_int(_loose().size()).is_equal(1)
	assert_str(String(_loose()[0].item.item.id)).is_equal(String(left.id))
	# Nothing is paid twice.
	for prop: Breakable in _all():
		if prop.name in names:
			assert_bool(prop.smash(prop.global_position + Vector3.BACK)).is_false()


## Fired by the buttons, with the launcher you win down there.
func test_the_clawshot_breaks_a_pot() -> void:
	await open("nest")
	var pot: Breakable = null
	for prop: Breakable in _all():
		if prop.name == &"NestPotToo":
			pot = prop
	var at: Vector3 = pot.global_position
	player.global_position = at + (Vector3(5, at.y, 107) - at).normalized() * 4.0 + Vector3.UP * 0.1
	player.reset_motion()
	await until(func() -> bool: return player.controls_enabled and player.is_on_floor(), "a free hand")
	runner.simulate_action_press("lock_on")
	for i: int in 45:
		_aim_at(pot.global_position + Vector3.UP * 0.2)
		await physics_ticks(runner, 1)
	await press(runner, "use_tool")
	runner.simulate_action_release("lock_on")
	assert_bool(await until(func() -> bool: return pot.is_broken, "a broken pot", 200)).is_true()
	assert_bool(await until(func() -> bool: return not hook.is_busy(), "the claw back", 200)).is_true()
