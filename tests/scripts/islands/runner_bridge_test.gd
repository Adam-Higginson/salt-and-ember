extends GameTestSuite
## Walk through the gap beside the cottage, across the stream and back.

const HOME: PackedScene = preload("res://scenes/prototype/intro/home_waters.tscn")
const Surface = preload("res://scripts/player/step_surface.gd")


func after_test() -> void:
	Game.pockets.reset()
	Game.dialogue.reset()


func test_the_cottage_and_runner_field_are_connected_in_both_directions() -> void:
	Game.pockets.restore({"keepsakes": [Pockets.WOODLAND_KEY], "wood_unlocked": true})
	var home: HomeWaters = HOME.instantiate() as HomeWaters
	home.title.enabled = true
	auto_free(home)
	var runner: GdUnitSceneRunner = scene_runner(home)
	hold_islanders_still(home)
	var player: Player3D = (home.get_node(^"ShoreGuard") as ShoreGuard).player
	await physics_ticks(runner, 5)
	var paths: Node = home.get_node(^"Island/Lines/Paths")
	var approach: IslandPath = paths.get_node(^"ToRunnerBridge") as IslandPath
	var field: IslandPath = paths.get_node(^"ToRunnerField") as IslandPath
	var bridge: Node3D = home.get_node(^"Island/RunnerBridge") as Node3D
	var stream: IslandStream = home.get_node(^"Island/Lines/Stream") as IslandStream
	_check_clearance(bridge, stream)
	var route: PackedVector3Array = approach.world_points()
	var crossing: int = route.size()
	route.append(bridge.global_position)
	route.append_array(field.world_points())
	place_player_3d(runner, route[0] + Vector3.UP * 0.3)
	await physics_ticks(runner, 25)
	player.controls_enabled = true
	for direction: int in [1, -1]:
		for i: int in range(1, route.size()):
			var index: int = i if direction == 1 else route.size() - 1 - i
			var reached: bool = await walk_to_3d(runner, player, route[index], 150, 0.26)
			assert_bool(reached).override_failure_message(
					"Stuck at %s going to %s" % [player.global_position, route[index]]).is_true()
			if not reached:
				return
			if index == crossing:
				assert_bool(player.is_on_floor()).is_true()
				assert_str(String(Surface.at(player, player.global_position))).is_equal("wood")


func _check_clearance(bridge: Node3D, stream: IslandStream) -> void:
	var water: MeshInstance3D = stream.water.get_node(^"Water") as MeshInstance3D
	var vertices: PackedVector3Array = water.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var samples: int = 0
	for child: Node in bridge.get_node(^"Deck").get_children():
		var ramp: CollisionShape3D = child as CollisionShape3D
		var half: Vector3 = (ramp.shape as BoxShape3D).size * 0.5
		var local: Transform3D = ramp.global_transform.affine_inverse() * water.global_transform
		for vertex: Vector3 in vertices:
			var at: Vector3 = local * vertex
			if absf(at.x) <= half.x and absf(at.z) <= half.z:
				samples += 1
				assert_float(at.y).override_failure_message(
						"Stream above the deck at %s" % water.to_global(vertex)).is_less(half.y)
	assert_int(samples).is_greater(0)
