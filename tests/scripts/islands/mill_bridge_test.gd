extends GameTestSuite

const Surface = preload("res://scripts/player/step_surface.gd")
const HOME: PackedScene = preload("res://scenes/prototype/intro/home_waters.tscn")


func test_the_cottage_path_crosses_on_wood_in_both_directions() -> void:
	var home: HomeWaters = HOME.instantiate() as HomeWaters
	home.title.enabled = true
	auto_free(home)
	var runner: GdUnitSceneRunner = scene_runner(home)
	hold_islanders_still(home)
	var player: Player3D = (home.get_node(^"ShoreGuard") as ShoreGuard).player
	await physics_ticks(runner, 5)
	var east: Vector3 = Vector3(-7.12, 14.29, 31.77)
	var west: Vector3 = Vector3(-15.88, 14.29, 33.17)
	var crown: Vector3 = Vector3(-11.5, 15.115, 32.47)
	place_player_3d(runner, east + Vector3.UP * 0.1)
	await physics_ticks(runner, 20)
	var stones: PathStones = home.get_node(^"Island/Lines/Paths/ToCottage3/PathStones") as PathStones
	var ramps: Array[Node] = home.get_tree().get_nodes_in_group(&"path_landing")
	assert_int(ramps.size()).is_equal(2)
	for kind: String in ["Pebbles", "SteppingStones"]:
		for spot: Transform3D in stones.placed[kind]:
			assert_bool(PathStones.on_landing(spot.origin, ramps, 0.2)).is_false()
	player.controls_enabled = true
	for bank: Vector3 in [west, east]:
		assert_bool(await walk_to_3d(runner, player, crown, 150, 0.2)).is_true()
		assert_float(player.global_position.y).is_greater(15.0)
		assert_str(String(Surface.at(player, player.global_position))).is_equal("wood")
		assert_bool(await walk_to_3d(runner, player, bank, 150, 0.3)).is_true()


func test_dusk_brings_the_lights_and_crickets_up_together() -> void:
	var home: HomeWaters = HOME.instantiate() as HomeWaters
	home.title.enabled = true
	auto_free(home)
	var runner: GdUnitSceneRunner = scene_runner(home)
	var evening: EveningLight = home.get_node(^"EveningLight") as EveningLight
	var bridge: Node = home.get_node(^"Island/MillBridge")
	var cricket: SoundSpot = bridge.get_node(^"Cricket") as SoundSpot
	var lamp: Flicker = bridge.get_node(^"West/Light") as Flicker
	await physics_ticks(runner, 5)
	for step: int in [0, evening.dusk_step(), 0]:
		evening.snap_to(step)
		await physics_ticks(runner, 3)
		assert_bool(cricket.automatic).is_equal(step > 0)
		assert_bool(lamp.level > 0.0).is_equal(step > 0)
		assert_bool((bridge.get_node(^"Current") as SoundSpot).playing).is_true()
