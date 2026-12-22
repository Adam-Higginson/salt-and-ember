extends GameTestSuite
## Tests for walking the home island before you row out (#294): the title
## ends on you standing on the jetty, the lantern floats to your shoulder, the
## boat refuses until the evening's round is done, and then you row out.

const BenchTurn: GDScript = preload("res://scripts/intro/bench_turn.gd")
const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
# What the errand's stages before the boat wait for, in the quest's own words.
const ROUND: Array[StringName] = [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs",
		&"home_chain", &"home_bells", &"home_stew"]

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null


var _stages_before_test: Array[QuestStage] = []
var _unticked_in_test: Array[Quest] = []


func before_test() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	root.title.settle_seconds = 0.1
	root.title.pullback_seconds = 0.4
	root.title.lettering_fade = 0.05
	var walk: HomeWalk = root.get_node(^"Walk") as HomeWalk
	walk.boarding_seconds = 0.3
	walk.hold_seconds = 0.5
	# The lantern's talk over the view has its own test; the rest don't wait for it.
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	walk.wake_seconds = 0.2
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	_clear_the_round()


func after_test() -> void:
	for quest: Quest in _unticked_in_test:
		quest.holds_the_boat = true
	_unticked_in_test = []
	if not _stages_before_test.is_empty():
		(Game.quests.find(&"home_errand") as Quest).stages = _stages_before_test
		_stages_before_test = []
	Game.set_look(PlayerLook.Body.BOY)
	_clear_the_round()


func _clear_the_round() -> void:
	Game.dialogue.reset()


# Runs the title to the end: a button, the choice, the pull-back, the held
# view, and the swing into your own camera.
func _walk_ashore() -> void:
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func _do_the_round() -> void:
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)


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
		assert_bool(soil.grow(0.02).has_point(point)).is_true()
		assert_float(point.y).is_equal_approx(soil.end.y, 0.025)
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
	assert_float(seats[0].global_position.distance_to(seats[1].global_position)).is_greater(0.8)


func test_the_bench_turn_releases_the_sibling_on_a_skip() -> void:
	var sibling: CrewAnimator = _walk.film_sibling
	assert_object(sibling.crewmate).is_same(_world.get_node(^"Islanders/Twin"))
	assert_object(_walk.film_seat).is_same(_world.get_node(^"CinematicMarks/cine_lookout_twin"))
	var rig: Skeleton3D = Skeleton3D.new()
	_world.add_child(rig)
	var turn: BenchTurn = BenchTurn.new()
	turn.actor = sibling.crewmate
	turn.walker = sibling.walker
	turn.model = sibling.character
	sibling.walker.stop()
	sibling.crewmate.directed = true
	rig.add_child(turn)
	assert_bool(turn._turning()).is_true()
	sibling.crewmate.directed = false
	turn._process(0.01)
	assert_bool(turn.active).is_false()
	assert_bool(turn.is_queued_for_deletion()).is_true()


func test_skipping_the_director_cut_gives_control_facing_the_cottage_path() -> void:
	var home: FlowBeat = OpeningFlow.default_beats()[0]
	home.prepare.call(_world)
	# The fixture changes the route after _ready. Exercise the same preparation
	# with a tiny carpet, leaving a manually paused layer alone.
	var near: IslandGrass = _world.get_node(^"Island/Grass") as IslandGrass
	var far: IslandGrass = _world.get_node(^"Island/FarGrass") as IslandGrass
	far.set_process(false)
	near.fade_gone = 1.0
	IslandGrass.grows_by_itself = true
	_walk._prepare_film_grass()
	IslandGrass.grows_by_itself = false
	assert_bool(near.is_processing()).is_false()
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.GIRL)
	await physics_ticks(_runner, 12)
	assert_bool(_walk.is_talking()).is_true()
	assert_bool(_walk.player.controls_enabled).is_false()
	var tower: BellTower = _world.get_node(^"Finds/BellTower") as BellTower
	# The first skip is only of the legend (#851): the film is still to come.
	_walk.conversation.skip()
	await physics_ticks(_runner, 2)
	assert_str(String(_walk.conversation.section())).is_equal("island_wide")
	assert_bool(_walk.conversation.is_skipping()).is_false()
	_walk.conversation.skip()
	await physics_ticks(_runner, 2)
	assert_bool(tower.is_ringing()).is_false()
	await physics_ticks(_runner, 128)
	# Holding Tab no longer carries the film to its end. The bench asks a real
	# question now, and a choice is yours to make even when skipping
	# (conversation.gd:472), so the skip stops there with your feet still held.
	assert_str(String(_walk.conversation.section())).is_equal("bench")
	assert_bool(_walk.conversation.is_skipping()).is_false()
	assert_bool(_walk.conversation.is_active()).is_true()
	assert_bool(_walk.player.controls_enabled).is_false()
	# Answer it, and a second hold takes the rest: the lone "Stand up" later on
	# is not a choice, so that one is still made for you.
	_walk.conversation.press()
	await physics_ticks(_runner, 2)
	_walk.conversation.skip()
	await physics_ticks(_runner, 8)
	await physics_ticks(_runner, 120)
	assert_bool(near.is_processing()).is_true()
	assert_bool(far.is_processing()).is_false()
	var camera: Camera3D = _walk.player.camera_rig.camera
	assert_object(_world.get_viewport().get_camera_3d()).is_same(camera)
	assert_bool(_walk.player.controls_enabled).is_true()
	assert_bool(_walk.is_holding()).is_false()
	assert_bool(_walk.player.is_on_floor()).is_true()
	assert_bool(_walk.is_ready()).is_false()
	assert_bool(_walk.lantern.face.is_visible_in_tree()).is_false()
	# A skip must leave the companion's first appearance to the family tune.
	assert_bool((_walk.player.get_node(^"LanternSpirit") as Node3D).is_visible_in_tree()).is_false()
	assert_bool(Game.dialogue.is_set(&"home_first_watch")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_lantern_awake")).is_false()
	var stage: QuestStage = Game.quests.current_stage(&"home_errand")
	assert_object(stage).is_not_null()
	if stage != null:
		assert_str(String(stage.hint_target)).is_equal("twin")
	var twin: Crewmate = _world.get_node(^"Islanders/Twin") as Crewmate
	# A skip hands over with them off the bench and out of shot, leading you to
	# Nell's: the film's @lead holds them until you reach her step (NellsStep).
	assert_bool(twin.directed).is_true()
	#
	# This used to ask that they were within a stride of you. That held only
	# because @send twin home did nothing at all -- walking "home" wants a
	# CrewStation and an islander hasn't got one -- so the twin never moved.
	# Where exactly a skip leaves them is staging, so it isn't a rule here.
	assert_bool(camera.is_position_in_frustum(twin.head.global_position)).is_false()
	assert_vector(twin.global_position).is_not_equal(_walk.film_seat.global_position)
	# Forward follows the twin now: from the seat towards the cottage path,
	# the way they have just gone (HomeWalk._film_look_direction). It used to
	# be a fixed uphill vector that pointed away from them.
	var path: Marker3D = _world.get_node(^"CinematicMarks/cine_path") as Marker3D
	var start: Vector3 = _walk.player.global_position
	var was: float = start.distance_to(path.global_position)
	await walk(_runner, "move_up", 33)
	await physics_ticks(_runner, 15)
	assert_bool(_walk.player.is_on_floor()).is_true()
	assert_float(_walk.player.global_position.distance_to(path.global_position)) \
			.is_less(was - 0.5)


func test_the_opening_bell_sounds_once_without_finishing_the_sundown_errand() -> void:
	var tower: BellTower = _world.get_node(^"Finds/BellTower") as BellTower
	var strikes: Array[int] = []
	tower.struck.connect(func(index: int) -> void: strikes.append(index))
	var talk: Conversation = _walk.conversation
	assert_bool(talk.play(HomeWalk.OPENING_FILM, _walk.player, &"evening_bell")).is_true()
	await physics_ticks(_runner, 45)
	talk.skip()
	await physics_ticks(_runner, 2)
	assert_array(strikes).is_equal([0])
	assert_bool(Game.dialogue.is_set(&"home_bells")).is_false()


# Starts the cutscene, played fast, with the title done.
func _play_the_wake_up() -> void:
	_walk.view_talk = HomeWalk.VIEW_TALK
	_walk.hold_seconds = 0.2
	(_world.get_node(^"Clips") as AnimationPlayer).speed_scale = 4.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(_runner, 2)


# Presses Interact until the cutscene's over (or a long while passes).
func _talk_to_the_end(talk: Conversation) -> void:
	var ticks: int = 0
	while talk.is_active() and ticks < 900:
		talk.press()
		talk.press()
		await physics_ticks(_runner, 5)
		ticks += 5


func test_the_title_hands_over_to_the_cutscene_without_a_jump() -> void:
	_world.title.press()
	await physics_ticks(_runner, 2)
	var title_view: Transform3D = _world.get_viewport().get_camera_3d().global_transform
	_walk.view_talk = HomeWalk.VIEW_TALK
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(_runner, 1)
	assert_int(_world.title.phase).is_equal(HomeTitle.Phase.DONE)
	var opening: Camera3D = _world.get_node(^"Rowboat/OnTheHook") as Camera3D
	assert_object(_world.get_viewport().get_camera_3d()).is_same(opening)
	await physics_ticks(_runner, 5)
	assert_bool(opening.global_transform.is_equal_approx(title_view)).is_true()


func test_the_cutscene_cuts_through_its_shots_in_order() -> void:
	await _play_the_wake_up()
	var seen: Array[String] = []
	var ticks: int = 0
	var clips: AnimationPlayer = _world.get_node(^"Clips") as AnimationPlayer
	while ticks < 600 and (ticks < 10 or clips.is_playing()):
		var name_now: String = String(_world.get_viewport().get_camera_3d().name)
		if seen.is_empty() or seen.back() != name_now:
			seen.append(name_now)
		await physics_ticks(_runner, 1)
		ticks += 1
	assert_array(seen).is_equal(["OnTheHook", "FromTheBoat", "DownTheJetty",
			"OverYourShoulder"])


func test_the_call_to_supper_shows_nell_on_the_hill_then_puts_her_away() -> void:
	# Nell is out of sight on the island except in her kitchen (#761), so the cut
	# to her calling is of an empty hillside unless the script shows her first.
	var nell: Crewmate = _world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	var hill: Marker3D = _world.get_node(^"CinematicMarks/cine_hill_call") as Marker3D
	assert_bool(nell.is_present()).is_false()
	assert_bool(_walk.conversation.play(
			HomeWalk.OPENING_FILM, _walk.player, &"dinner_bell")).is_true()
	var waved: bool = false
	var ticks: int = 0
	while ticks < 400 and (ticks < 4 or _walk.conversation.is_active()):
		waved = waved or (nell.is_present()
				and nell.global_position.distance_to(hill.global_position) < 0.5)
		await physics_ticks(_runner, 1)
		ticks += 1
	assert_bool(waved).is_true()
	# Afterwards she is away again, and her animator is let go of the Call_Out
	# pose, so she can still talk and listen in her kitchen.
	assert_bool(nell.is_present()).is_false()
	var model: CharacterModel = nell.get_node(^"Model/Character") as CharacterModel
	assert_bool(model.is_directed()).is_false()


func test_he_wakes_on_his_hook_then_flies_all_the_way_to_your_side() -> void:
	await _play_the_wake_up()
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	# Waking first: still on his hook.
	assert_bool(bow.is_away).is_false()
	var clips: AnimationPlayer = _world.get_node(^"Clips") as AnimationPlayer
	var flew: bool = false
	var ticks: int = 0
	while ticks < 600 and (ticks < 10 or clips.is_playing()):
		flew = flew or bow.is_following()
		await physics_ticks(_runner, 1)
		ticks += 1
	assert_bool(flew).is_true()
	assert_bool(bow.is_following()).is_false()
	await physics_ticks(_runner, 120)
	var shoulder: Node3D = _walk.player.get_node(^"Shoulder") as Node3D
	# He's beside you, grown to the walking lantern's size, so the walking
	# lantern can take over unseen when the view lets go.
	assert_float(bow.face.global_position.distance_to(shoulder.global_position)).is_less(0.2)
	assert_float(bow.face.scale.x).is_equal_approx(bow.walking_scale, 0.02)


func test_the_lantern_talks_over_the_held_view_and_it_waits_for_him() -> void:
	await _play_the_wake_up()
	var talk: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	assert_bool(talk.is_active()).is_true()
	assert_bool(_walk.is_talking()).is_true()
	# The errand is given by the cue at the end of the talk (#327).
	assert_bool(Game.quests.is_started(&"home_errand")).is_false()
	await physics_ticks(_runner, 60)
	assert_bool(_walk.is_holding()).is_true()
	assert_bool(_walk.player.controls_enabled).is_false()
	await _talk_to_the_end(talk)
	assert_bool(talk.is_active()).is_false()
	assert_bool(Game.quests.is_started(&"home_errand")).is_true()
	assert_bool(await wait_for_signal(_walk.came_ashore, 4.0)).is_true()
	assert_bool(_walk.player.controls_enabled).is_true()
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.visible).is_true()


func test_skipping_the_cutscene_still_lands_you_ashore_with_him() -> void:
	await _play_the_wake_up()
	var talk: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	await physics_ticks(_runner, 20)
	talk.skip()
	await _talk_to_the_end(talk)
	# Skipped, the @quest cue still happens.
	assert_bool(Game.quests.is_started(&"home_errand")).is_true()
	assert_bool(await wait_for_signal(_walk.came_ashore, 4.0)).is_true()
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	assert_bool(bow.is_following()).is_false()
	await physics_ticks(_runner, 120)
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.visible).is_true()


func test_the_stand_in_ball_is_hidden_in_the_game() -> void:
	var stand_in: Node3D = _world.get_node(^"LanternFlight/Along/StandIn") as Node3D
	assert_bool(stand_in.visible).is_false()


func test_the_lines_for_the_view_are_in_the_dialogue_files() -> void:
	var tree: DialogueTree = DialogueLibrary.find(HomeWalk.VIEW_TALK)
	assert_object(tree).is_not_null()
	assert_bool(tree.has_section(DialogueTree.START)).is_true()


func test_you_stand_on_the_jettys_planks() -> void:
	var jetty: Node3D = _world.get_node(^"Island/Jetty") as Node3D
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			jetty.to_global(Vector3(0, 1.8, 0)), jetty.global_position)
	var hit: Dictionary = jetty.get_world_3d().direct_space_state.intersect_ray(query)
	assert_object(hit.get("collider")).is_same(jetty.get_node(^"Walkway"))
	if hit.is_empty():
		return
	var contact: Vector3 = hit.position
	var top: float = jetty.to_local(contact).y
	# The model, if the art is here; otherwise the greybox deck.
	var planks: float = _plank_height(jetty)
	if is_nan(planks):
		var deck: MeshInstance3D = jetty.get_node(^"Deck") as MeshInstance3D
		planks = deck.position.y + (deck.mesh as BoxMesh).size.y / 2.0
	assert_float(top).is_equal_approx(planks, 0.06)


# The height of the jetty model's planks in the middle of the deck, in the
# jetty's space, or NAN without the model.
func _plank_height(jetty: Node3D) -> float:
	var model: Node3D = jetty.get_node_or_null(^"Model") as Node3D
	if model == null:
		return NAN
	var best: float = -INF
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = node as MeshInstance3D
		if not mesh_node.is_visible_in_tree() or mesh_node.mesh == null:
			continue
		var faces: PackedVector3Array = mesh_node.mesh.get_faces()
		var into_jetty: Transform3D = jetty.global_transform.affine_inverse() \
				* mesh_node.global_transform
		for i: int in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0.0, 10.0, 0.0),
					Vector3.DOWN, into_jetty * faces[i], into_jetty * faces[i + 1],
					into_jetty * faces[i + 2])
			if hit != null:
				var spot: Vector3 = hit
				best = maxf(best, spot.y)
	return best if best > -INF else NAN


func test_ending_the_talk_early_still_holds_you_until_the_view_lets_go() -> void:
	await _play_the_wake_up()
	_walk.hold_seconds = 60.0
	var talk: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	talk.skip()
	await _talk_to_the_end(talk)
	await physics_ticks(_runner, 5)
	assert_bool(talk.is_active()).is_false()
	assert_bool(_walk.is_holding()).is_true()
	assert_bool(_walk.player.controls_enabled).is_false()


func test_the_walking_lantern_takes_over_only_once_the_view_lets_go() -> void:
	await _play_the_wake_up()
	var talk: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	var swapped_while_held: bool = false
	var ticks: int = 0
	while talk.is_active() and ticks < 900:
		swapped_while_held = swapped_while_held or spirit.visible
		talk.press()
		await physics_ticks(_runner, 5)
		ticks += 5
	assert_bool(swapped_while_held).is_false()
	assert_bool(await wait_for_signal(_walk.came_ashore, 6.0)).is_true()
	assert_bool(spirit.visible).is_true()
	assert_bool(bow.face.visible).is_false()


func test_back_on_his_pole_he_is_his_own_size_again() -> void:
	await _walk_ashore()
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	var size_on_pole: Vector3 = Vector3.ONE
	bow.grow_to_walking(0.05)
	await physics_ticks(_runner, 10)
	_do_the_round()
	_walk.board()
	await wait_for_signal(_walk.rowed_out)
	await physics_ticks(_runner, 300)
	assert_bool(bow.is_away).is_false()
	assert_vector(bow.face.scale).is_equal_approx(size_on_pole, Vector3.ONE * 0.01)


# --- The gate is the quest's (#460) ---------------------------------------------

func test_the_gate_as_shipped_has_nothing_wrong_with_it() -> void:
	assert_array(_walk.gate_problems()).is_empty()


func test_the_boat_waits_for_supper_the_chain_and_the_bells_only() -> void:
	var holding: Array[StringName] = []
	for quest: Quest in Game.quests.all():
		if quest.holds_the_boat:
			holding.append(quest.id)
	assert_array(holding).contains_exactly_in_any_order(
			[&"home_errand", &"home_chain_round", &"home_before_bells"])


func test_a_gate_naming_no_quest_is_reported_and_opens_the_boat() -> void:
	for quest: Quest in Game.quests.all():
		if quest.holds_the_boat:
			_unticked_in_test.append(quest)
			quest.holds_the_boat = false
	assert_int(_walk.gate_problems().size()).is_equal(1)
	assert_bool(_walk.is_ready()).is_true()


func test_a_stage_only_boarding_can_do_is_reported_and_does_not_block() -> void:
	var late: QuestStage = QuestStage.new()
	late.id = &"late"
	late.done_when = "home_at_buoy"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.append(late)
	_restage(stages)
	assert_int(_walk.gate_problems().size()).is_equal(1)
	assert_str(_walk.gate_problems()[0]).contains("board first")
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_true()


func test_a_stage_that_only_mentions_a_boarding_flag_still_holds_the_boat() -> void:
	var early: QuestStage = QuestStage.new()
	early.id = &"early"
	early.done_when = "home_lamp_lit and not home_rowed_out"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.append(early)
	_restage(stages)
	assert_array(_walk.gate_problems()).is_empty()
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_array(_walk.missing()).is_equal([&"early"])


func test_a_half_made_stage_is_reported_and_does_not_block_the_boat() -> void:
	var half: QuestStage = QuestStage.new()
	half.id = &"half"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.insert(stages.size() - 1, half)
	_restage(stages)
	assert_int(_walk.gate_problems().size()).is_equal(1)
	assert_str(_walk.gate_problems()[0]).contains("half")
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_true()


# Edits the shared quest's stages for a test and puts them back after.
func _restage(stages: Array[QuestStage]) -> void:
	var quest: Quest = Game.quests.find(&"home_errand")
	if _stages_before_test.is_empty():
		_stages_before_test = quest.stages.duplicate()
	quest.stages = stages


func test_the_boat_follows_the_quest_when_a_stage_is_removed() -> void:
	# What deleting the herbs stage in the Quest panel does.
	var kept: Array[QuestStage] = []
	for stage: QuestStage in (Game.quests.find(&"home_errand") as Quest).stages:
		if stage.id != &"herbs":
			kept.append(stage)
	_restage(kept)
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_chain", &"home_bells",
			&"home_stew"]:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_true()


func test_the_boat_waits_when_a_stage_is_added_ahead_of_it() -> void:
	var extra: QuestStage = QuestStage.new()
	extra.id = &"lamp"
	extra.done_when = "home_lamp_lit"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.insert(stages.size() - 1, extra)
	_restage(stages)
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_array(_walk.missing()).is_equal([&"lamp"])


# A stand-in clip lets the public checkout exercise the schedule without private art.
func _starback_with_clip() -> Starback:
	var body: Node3D = Node3D.new()
	var animator: AnimationPlayer = AnimationPlayer.new()
	animator.name = "AnimationPlayer"
	body.add_child(animator)
	animator.owner = body
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"pass", Animation.new())
	animator.add_animation_library(&"", library)
	var whale: Starback = _world.get_node(^"Starback") as Starback
	whale._model = PackedScene.new()
	assert_int(whale._model.pack(body)).is_equal(OK)
	body.free()
	whale.set_physics_process(true)
	return whale


func test_starback_respects_story_control_and_rests_after_an_interruption() -> void:
	var whale: Starback = _starback_with_clip()
	whale.preview_now = true
	await physics_ticks(_runner, 2)
	assert_object(whale._passage).is_null()
	await _walk_ashore()
	whale.preview_now = true
	await physics_ticks(_runner, 2)
	assert_object(whale._passage).is_not_null()
	_walk.player.controls_enabled = false
	await physics_ticks(_runner, 2)
	assert_object(whale._passage).is_null()
	assert_float(whale._wait).is_greater(0.0)
	_walk.player.controls_enabled = true
	await physics_ticks(_runner, 3)
	assert_object(whale._passage).is_null()


func test_starback_waits_for_a_route_in_reach_and_finishes_without_taking_control() -> void:
	var whale: Starback = _starback_with_clip()
	await _walk_ashore()
	whale.distance = 1.0
	whale._wait = 0.0
	await physics_ticks(_runner, 3)
	assert_object(whale._passage).is_null()
	var route: Marker3D = Marker3D.new()
	whale.add_child(route)
	var camera: Camera3D = _world.get_viewport().get_camera_3d()
	route.global_position = camera.global_position - camera.global_basis.z * 2.0 - Vector3.UP
	whale.distance = 5.0
	whale._wait = 0.0
	await physics_ticks(_runner, 3)
	assert_object(whale._passage).is_not_null()
	await physics_ticks(_runner, 65)
	assert_object(whale._passage).is_null()
	assert_bool(_walk.player.controls_enabled).is_true()
	assert_object(_world.get_viewport().get_camera_3d()).is_same(camera)
