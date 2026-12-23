extends GameTestSuite
## The Hollow's own place: nobody leaves the lamps, and its air goes home with nobody.

const PLACE: PackedScene = preload("res://hollow/drowned.tscn")


func test_nobody_walks_out_past_the_lamps() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var place: DrownedPlace = PLACE.instantiate() as DrownedPlace
	player.get_parent().add_child(place)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	place.enter(player)
	player.global_position = Vector3(DrownedPlace.RING + 6.0, 0.1, 0.0)
	await physics_ticks(runner, 2)
	assert_float(LockOn.flat_distance(player.global_position, place.global_position)) \
			.is_less_equal(DrownedPlace.EDGE + 0.01)


func test_the_air_is_only_borrowed() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var place: DrownedPlace = PLACE.instantiate() as DrownedPlace
	player.get_parent().add_child(place)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	place.enter(player)
	assert_object(player.camera_rig.camera.environment).is_same(place.air)
	var spirit: LanternSpirit = player.get_node("LanternSpirit") as LanternSpirit
	var focus: LockOn = player.get_node("LockOn") as LockOn
	assert_object(spirit.held).is_not_null()
	var far: float = focus.reach
	place.leave()
	assert_object(spirit.held).is_null()
	assert_float(focus.reach).is_less(far)
	assert_object(player.camera_rig.camera.environment).is_null()
