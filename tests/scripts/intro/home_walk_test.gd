extends HomeWalkSuite
## Tests for walking the home island before you row out (#294): the title
## ends on you standing on the jetty, the lantern floats to your shoulder, the
## boat refuses until the evening's round is done, and then you row out.


func test_a_new_game_walks_ashore_after_the_title() -> void:
	assert_bool(_walk.walks).is_true()
	assert_int(_walk.phase).is_equal(HomeWalk.Phase.ASHORE)
	# The title holds you still, the boat and your sibling too.
	assert_bool(_walk.player.controls_enabled).is_false()
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_bool((_world.get_node(^"Rowboat/Rower") as Node3D).visible).is_false()


func test_resuming_the_night_keeps_discovered_doors_through_the_title() -> void:
	Game.dialogue.set_flag(&"home_night_rescue")
	Game.home_exploration.restore([], {"doors": ["saved_door"]})
	await _walk_ashore()
	var doors: Array = Game.home_exploration.discoveries()["doors"]
	assert_array(doors).contains(["saved_door"])
	Game.home_exploration.reset()


func test_the_title_ends_on_you_standing_on_the_jetty() -> void:
	await _walk_ashore()
	var player: Player3D = _walk.player
	assert_bool(player.controls_enabled).is_true()
	assert_object(_world.get_viewport().get_camera_3d()).is_same(player.camera_rig.camera)
	assert_object(_world.title.get_node_or_null("TitleCamera")).is_null()
	# The planks beside the boat slope down to 1.03 m at the sea end.
	assert_bool(player.is_on_floor()).is_true()
	assert_float(player.global_position.y).is_equal_approx(1.04, 0.04)
	assert_float(player.global_position.distance_to(_world.boat.global_position)).is_less(6.0)
	# The boat waits for you and your sibling hasn't called.
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_str(_world.sibling.saying).is_equal("")


# The user's call (8 December 2026): no text on screen telling you the controls,
# walking or rowing.
func test_there_is_no_controls_text() -> void:
	assert_object(_world.get_node_or_null(^"Screen/Help")).is_null()
	assert_object(_world.get_node_or_null(^"Screen/WalkHelp")).is_null()


func test_the_lantern_floats_off_his_pole_to_your_shoulder() -> void:
	await _walk_ashore()
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	assert_bool(bow.is_away).is_true()
	await physics_ticks(_runner, 240)
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.visible).is_true()
	assert_bool(bow.face.visible).is_false()
	assert_float(spirit.global_position.distance_to(_walk.player.global_position)).is_less(3.0)


func test_the_boat_says_not_yet_until_the_round_is_done() -> void:
	await _walk_ashore()
	var heard: Array[Array] = []
	_walk.refused.connect(func(left: Array[StringName]) -> void: heard.append(left))
	assert_bool(_walk.board()).is_false()
	assert_int(_walk.phase).is_equal(HomeWalk.Phase.ASHORE)
	assert_int(heard.size()).is_equal(1)
	var first: Array = heard[0]
	assert_array(first).contains_exactly_in_any_order(
			[&"follow", &"asked", &"fish", &"herbs", &"sundown", &"stew", &"chain", &"bells"])
	assert_bool(_world.boat.controls_enabled).is_false()
	Game.dialogue.set_flag(&"home_fish")
	assert_array(_walk.missing()).contains_exactly_in_any_order(
			[&"follow", &"asked", &"herbs", &"sundown", &"stew", &"chain", &"bells"])
	assert_str(_walk.prompt()).is_equal("Look at the boat")


# The lantern's voice on your shoulder, and everything he says from now on.
func _voice() -> Speaker:
	return _walk.player.get_node(^"LanternSpirit/Voice") as Speaker


# What he says when you're refused the boat, first line to last.
func _refusal() -> Array[String]:
	var voice: Speaker = _voice()
	voice.hush()
	# Read fast, so the whole answer is heard in a few ticks.
	voice.base_seconds = 0.05
	voice.seconds_per_letter = 0.0
	voice.pause_seconds = 0.0
	var heard: Array[String] = []
	var listen: Callable = func(line: String) -> void: heard.append(line)
	voice.said.connect(listen)
	assert_bool(_walk.board()).is_false()
	for _tick: int in 300:
		if not voice.is_busy():
			break
		await physics_ticks(_runner, 1)
	voice.said.disconnect(listen)
	return heard


func test_a_refusal_is_heard_even_while_he_is_talking() -> void:
	await _walk_ashore()
	_voice().say("Something else entirely, and at some length.")
	assert_bool(_voice().is_busy()).is_true()
	assert_bool(_walk.board()).is_false()
	assert_str(_voice().saying).is_equal("Not yet. We haven't finished the round.")


func test_the_refusal_names_the_next_step_to_do() -> void:
	await _walk_ashore()
	Game.dialogue.set_flag(&"home_at_nells")
	Game.dialogue.set_flag(&"home_asked")
	assert_array(await _refusal()).contains_exactly(["Not yet. We haven't finished the round.",
			"No fish yet. I can see Tom's awning down by the jetty."])
	Game.dialogue.set_flag(&"home_fish")
	Game.dialogue.set_flag(&"home_herbs")
	# Supper is now waiting on the bells, so the chain is what's left to do.
	assert_array(await _refusal()).contains_exactly(["Not yet. We haven't finished the round.",
			"We haven't said goodnight to the chain."])
	Game.dialogue.set_flag(&"home_chain")
	# Only the bells left: nothing to tell you to do.
	assert_array(await _refusal()).contains_exactly(["Not yet. We haven't finished the round."])
	Game.dialogue.set_flag(&"home_bells")
	assert_array(await _refusal()).contains_exactly(["Not yet. We haven't finished the round.",
			"The bells have gone. Stew, chain-tender!"])


func test_the_boat_takes_you_once_the_round_is_done() -> void:
	await _walk_ashore()
	_do_the_round()
	assert_str(_walk.prompt()).is_equal("Row out")
	assert_bool(_walk.board()).is_true()
	assert_int(_walk.phase).is_equal(HomeWalk.Phase.BOARDING)
	assert_bool(_walk.player.visible).is_false()
	assert_bool(await wait_for_signal(_walk.rowed_out)).is_true()
	assert_int(_walk.phase).is_equal(HomeWalk.Phase.ROWING)
	var rowing: Camera3D = _world.get_node(^"Camera") as Camera3D
	assert_bool(rowing.current).is_true()
	assert_bool(_world.boat.controls_enabled).is_true()
	assert_str(_world.sibling.saying).is_equal(_world.sibling_line)
	assert_bool((_world.get_node(^"Rowboat/Rower") as Node3D).visible).is_true()
	# Boarding twice does nothing.
	assert_bool(_walk.board()).is_false()


func test_the_lantern_goes_back_on_his_pole_when_you_row_out() -> void:
	await _walk_ashore()
	await physics_ticks(_runner, 240)
	_do_the_round()
	_walk.board()
	await wait_for_signal(_walk.rowed_out)
	await physics_ticks(_runner, 240)
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	assert_bool(bow.is_away).is_false()
	assert_bool(bow.face.visible).is_true()
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.visible).is_false()


func test_visiting_the_summit_no_longer_stands_in_for_anything() -> void:
	await _walk_ashore()
	# The fish, the herbs and the chain are the errand's own since #297.
	for flag: StringName in [&"home_fish", &"home_herbs", &"home_chain"]:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_false()
	var summit: Node3D = _world.get_node(^"Island/Mooring") as Node3D
	place_player_3d(_runner, summit.global_position + Vector3(0.0, 0.5, 0.0))
	await physics_ticks(_runner, 3)
	assert_bool(_walk.at_summit()).is_true()
	# The stew is real now (#299), so the stand-in leaves it for you to make.
	assert_bool(_walk.is_ready()).is_false()
	assert_array(_walk.missing()).contains_exactly_in_any_order(
			[&"follow", &"asked", &"sundown", &"bells", &"stew"])
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_bells", &"home_stew"]:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_true()


func test_each_errand_can_take_its_flag_out_of_the_stand_in() -> void:
	await _walk_ashore()
	_walk.stand_in_flags = [&"home_herbs"]
	var summit: Node3D = _world.get_node(^"Island/Mooring") as Node3D
	place_player_3d(_runner, summit.global_position + Vector3(0.0, 0.5, 0.0))
	await physics_ticks(_runner, 3)
	assert_bool(Game.dialogue.is_set(&"home_herbs")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_fish")).is_false()


func test_without_a_title_you_row_from_the_start_and_the_player_stays_out() -> void:
	var plain: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(plain)
	var runner: GdUnitSceneRunner = scene_runner(plain)
	var walk: HomeWalk = plain.get_node(^"Walk") as HomeWalk
	await physics_ticks(runner, 3)
	assert_bool(walk.walks).is_false()
	assert_int(walk.phase).is_equal(HomeWalk.Phase.ROWING)
	assert_bool(walk.player.visible).is_false()
	assert_bool(plain.boat.controls_enabled).is_true()
	assert_object(plain.get_viewport().get_camera_3d()).is_same(plain.get_node(^"Camera"))
	assert_bool(walk.board()).is_false()


func test_the_title_can_end_at_the_oars_instead() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	(root.get_node(^"Walk") as HomeWalk).walk_after_title = false
	auto_free(root)
	scene_runner(root)
	assert_bool((root.get_node(^"Walk") as HomeWalk).walks).is_false()


func test_the_island_ground_holds_you_up() -> void:
	await _walk_ashore()
	var terrain: Terrain3D = _world.get_node(^"Island/Terrain") as Terrain3D
	var spot: Vector3 = Vector3(30.0, 0.0, 40.0)
	var ground: float = GroundSnap.height_at(terrain, (spot).x, (spot).z)
	assert_float(ground).is_greater(1.0)
	place_player_3d(_runner, Vector3(spot.x, ground + 0.6, spot.z))
	await physics_ticks(_runner, 90)
	assert_float(_walk.player.global_position.y).is_equal_approx(ground, 0.5)


func test_a_cottage_is_solid() -> void:
	var cottage: Node3D = _world.get_node(^"Island/JettyCottage") as Node3D
	var wall: StaticBody3D = cottage.get_node(^"Walls") as StaticBody3D
	assert_object(wall).is_not_null()
	assert_object(wall.get_node(^"WallsShape")).is_not_null()


func test_you_can_walk_off_the_jetty_onto_the_land() -> void:
	await _walk_ashore()
	place_player_3d(_runner, Vector3(38.6, 1.4, 11.5))
	await physics_ticks(_runner, 20)
	# Camera-relative: the camera looks out to sea, so "down" walks landwards.
	await walk(_runner, "move_down", 120)
	assert_float(_walk.player.global_position.z).is_greater(15.0)
	assert_float(_walk.player.global_position.y).is_greater(1.4)


func test_the_three_gathering_points_are_in_soil_clear_of_tall_grass() -> void:
	var grass: IslandGrass = _world.get_node(^"Island/Grass") as IslandGrass
	var beds: Node = _world.get_node(^"Islanders/Beds")
	var herbs: Node = _world.get_node(^"Errand/Herbs")
	var crops: Array[String] = ["Thyme", "BeanShoots", "Parsley"]
	await physics_ticks(_runner, 3)
	for i: int in crops.size():
		var bed: MeshInstance3D = beds.get_node("Bed%d" % (i + 1)) as MeshInstance3D
		var herb: Node3D = herbs.get_node(crops[i]) as Node3D
		var point: Vector3 = bed.to_local(herb.global_position)
		var soil: AABB = bed.get_aabb()
		assert_float(point.x).is_between(soil.position.x, soil.end.x)
		assert_float(point.z).is_between(soil.position.z, soil.end.z)
		# In the planter on the slab: not under it, nor floating over its rim.
		var rim: float = GroundSnap.top(bed.get_node(^"Planter") as Node3D)
		assert_float(herb.global_position.y).is_between(bed.to_global(soil.end).y, rim)
		assert_float(grass.density(herb.global_position.x, herb.global_position.z)).is_zero()


func test_you_can_return_from_land_and_reach_the_outer_deck() -> void:
	await _walk_ashore()
	var player: Player3D = place_player_3d(_runner, Vector3(38.0, 1.9, 16.0))
	await physics_ticks(_runner, 20)
	await walk(_runner, "move_up", 120)
	assert_float(player.global_position.z).is_less(12.0)
	assert_float(player.global_position.y).is_between(1.0, 1.3)
	assert_bool(player.is_on_floor()).is_true()


func test_without_the_cutscene_it_ends_on_the_view_over_your_shoulder() -> void:
	_walk.hold_seconds = 3.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	# The title hands over at once, as you choose.
	assert_int(_world.title.phase).is_equal(HomeTitle.Phase.DONE)
	await physics_ticks(_runner, 5)
	assert_bool(_walk.is_holding()).is_true()
	var player: Player3D = _walk.player
	# You can't move yet, and the boat and your sibling still wait.
	assert_bool(player.controls_enabled).is_false()
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_bool(_walk.board()).is_false()
	# The view is behind you and to the left, looking out to sea over the
	# shoulder, with you in front of it.
	var camera: Camera3D = _world.get_viewport().get_camera_3d()
	var to_you: Vector3 = player.global_position - camera.global_position
	assert_float(to_you.z).is_less(-1.5)
	assert_float(camera.global_position.x).is_less(player.global_position.x)
	assert_float((-camera.global_basis.z).z).is_less(-0.9)
	# The lantern floats beside you in the picture: still the boat's lantern,
	# so nothing changes in the held shot.
	await physics_ticks(_runner, 120)
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	var spirit: LanternSpirit = player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(bow.face.visible).is_true()
	assert_bool(spirit.visible).is_false()
	assert_float(bow.face.global_position.z).is_less(player.global_position.z)


func test_both_sitting_marks_leave_room_for_the_player_in_front_of_the_rail() -> void:
	var bench: Node3D = _world.get_node(^"CliffBench") as Node3D
	var rail: CollisionShape3D = bench.get_node(^"Support/Rail") as CollisionShape3D
	var box: BoxShape3D = rail.shape as BoxShape3D
	assert_bool(bench.is_in_group(&"path_bench")).is_true()
	var seats: Array[Marker3D] = [_walk.film_start, _walk.film_seat]
	for seat: Marker3D in seats:
		var at: Vector3 = seat.global_position
		var local: Vector3 = rail.to_local(at)
		assert_float(local.z - box.size.z * 0.5).is_greater(0.4)
		assert_float(absf(local.x)).is_less(box.size.x * 0.5)
		assert_float(IslandPaths.nearest(get_tree(), at.x, at.z).x).is_greater(1.3)
	# Side by side in the middle of the bench (#865), each with a place of their own.
	# That is closer than two solid bodies fit: home_walk_film_test covers how they do.
	assert_float(seats[0].global_position.distance_to(seats[1].global_position)).is_greater(0.3)
	var middle: Vector3 = (seats[0].global_position + seats[1].global_position) * 0.5
	assert_float(absf(rail.to_local(middle).x)).is_less(0.05)
