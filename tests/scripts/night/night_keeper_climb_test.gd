extends NightKeeperSuite
## Going back to the climb and to the stone (#880), which the game saves by itself:
## in the fog there's no saving of your own.

const Shrine = preload("res://scripts/night/night_shrine.gd")


func test_the_climb_starts_at_nells_step_and_leads_to_the_stone() -> void:
	await open_night([&"home_twins_asleep", &"home_night_path"], {"stage": "climb"},
			_place_of(&"NellsStepOut"))
	assert_int(night().part).is_equal(Night.Part.RUN)
	assert_bool(player().controls_enabled).is_true()
	assert_str(keeper().why_not()).is_not_empty()
	var clem: Vector3 = twin().global_position
	assert_float(clem.distance_to(player().global_position)).is_less(4.0)
	await ticks(120)
	assert_float(twin().global_position.distance_to(clem)).is_greater(1.0)
	# On to the stone, where the song saves the voyage before it starts.
	var stone: Vector3 = (_world.get_node(^"ShrineWood/ShrineStone") as Node3D).global_position
	twin().global_position = stone + Vector3(-2.6, 0.5, 0)
	await stand_at(stone + Vector3(-3, 0.5, 0))
	assert_bool(await play_until(func() -> bool:
		return night().part == Night.Part.STONE, 3.0)).is_true()
	assert_str(str(newest_mark().get("stage"))).is_equal(String(Checkpoint.STONE))
	await go_back_to_the_newest()
	assert_int(night().part).is_equal(Night.Part.STONE)
	# The mist still answers the storm.
	assert_object(night()._reply).is_not_null()
	assert_bool(await play_until(func() -> bool:
		return night().shrine.stage == Shrine.ShrineBeat.HUM, 20.0)).is_true()
	# What the end of it does, without the minute of film.
	night().shrine.reset()
	night().shrine.rescued.emit()
	assert_int(night().part).is_equal(Night.Part.RETURN)
	assert_bool(Checkpoint.is_latest()).is_true()


func _place_of(mark: StringName) -> Vector3:
	var nodes: SceneState = SCENE.get_state()
	for node: int in nodes.get_node_count():
		if nodes.get_node_name(node) == mark:
			for property: int in nodes.get_node_property_count(node):
				if nodes.get_node_property_name(node, property) == &"transform":
					var transform: Transform3D = nodes.get_node_property_value(node, property)
					return transform.origin
	return Vector3.ZERO
