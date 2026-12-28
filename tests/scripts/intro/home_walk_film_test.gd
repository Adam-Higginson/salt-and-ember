extends HomeWalkSuite
## Tests for the film between the title and the walk ashore (#294): its shots,
## the lantern waking and talking over the view, and skipping any of it.

const BenchTurn: GDScript = preload("res://scripts/intro/bench_turn.gd")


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


func test_the_twins_are_solid_to_each_other_again_once_they_part_after_the_bench() -> void:
	var player: Player3D = _walk.player
	var twin: Crewmate = _walk.film_sibling.crewmate
	# Started part way through, as the jump points do: the title isn't needed.
	var talk: Conversation = _walk.conversation
	assert_bool(talk.play(HomeWalk.OPENING_FILM, player, &"check_bench_talk")).is_true()
	assert_array(player.get_collision_exceptions()).contains([twin])
	twin.global_position = player.global_position + Vector3(3.0, 0.0, 0.0)
	player.controls_enabled = true
	_walk._part_from_the_bench()
	assert_array(player.get_collision_exceptions()).contains([twin])
	talk.stop()
	# Still side by side when the film lets go: not yet, or they'd be thrown apart.
	player.controls_enabled = true
	twin.global_position = player.global_position + Vector3(0.4, 0.0, 0.0)
	_walk._part_from_the_bench()
	assert_array(player.get_collision_exceptions()).contains([twin])
	# Apart, but the film still has you: not yet either.
	twin.global_position = player.global_position + Vector3(3.0, 0.0, 0.0)
	player.controls_enabled = false
	_walk._part_from_the_bench()
	assert_array(player.get_collision_exceptions()).contains([twin])
	player.controls_enabled = true
	_walk._part_from_the_bench()
	assert_array(player.get_collision_exceptions()).not_contains([twin])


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
	assert_vector(twin.global_position).is_not_equal(_walk.film_seat.global_position)
	# The view opens on the way they have just gone, so there is somebody to
	# follow: ahead of you, not behind the camera (HomeWalk.film_way_on).
	var path: Marker3D = _walk.film_way_on
	var start: Vector3 = _walk.player.global_position
	var ahead: Vector3 = (path.global_position - start).slide(Vector3.UP).normalized()
	assert_float((-camera.global_basis.z).slide(Vector3.UP).normalized().dot(ahead)) \
			.is_greater(0.9)
	assert_float(_walk.player.facing.slide(Vector3.UP).normalized().dot(ahead)) \
			.is_greater(0.9)
	var was: float = start.distance_to(path.global_position)
	await walk(_runner, "move_up", 33)
	await physics_ticks(_runner, 15)
	assert_bool(_walk.player.is_on_floor()).is_true()
	assert_float(_walk.player.global_position.distance_to(path.global_position)) \
			.is_less(was - 0.5)


func test_skipping_the_opening_bells_keeps_the_rest_silent_without_finishing_the_sundown_errand() -> void:
	var tower: BellTower = _world.get_node(^"Finds/BellTower") as BellTower
	var strikes: Array[int] = []
	tower.sounded.connect(func(which: int) -> void: strikes.append(which))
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
	# And somebody whose work is at that rail would be standing in the same spot.
	var sol: Crewmate = _world.get_node(^"Islanders/Neighbours/Sol") as Crewmate
	sol.global_position = hill.global_position
	assert_bool(nell.is_present()).is_false()
	assert_bool(_walk.conversation.play(
			HomeWalk.OPENING_FILM, _walk.player, &"dinner_bell")).is_true()
	var waved: bool = false
	var in_the_way: bool = false
	var ticks: int = 0
	while ticks < 400 and (ticks < 4 or _walk.conversation.is_active()):
		waved = waved or (nell.is_present()
				and nell.global_position.distance_to(hill.global_position) < 0.5)
		in_the_way = in_the_way or (nell.is_present() and sol.is_present())
		await physics_ticks(_runner, 1)
		ticks += 1
	assert_bool(waved).is_true()
	assert_bool(in_the_way).is_false()
	_check_on_his_way(sol, hill)
	# Afterwards she is away again, and her animator is let go of the Call_Out
	# pose, so she can still talk and listen in her kitchen.
	assert_bool(nell.is_present()).is_false()
	var model: CharacterModel = nell.get_node(^"Model/Character") as CharacterModel
	assert_bool(model.is_directed()).is_false()

	# Skipped while she calls, he is still back on his round, and she is still away.
	_walk.conversation.stop()
	sol.global_position = hill.global_position
	assert_bool(_walk.conversation.play(
			HomeWalk.OPENING_FILM, _walk.player, &"dinner_bell")).is_true()
	await physics_ticks(_runner, 10)
	assert_bool(sol.is_present()).is_false()
	_walk.conversation.skip()
	await physics_ticks(_runner, 90)
	_check_on_his_way(sol, hill)
	assert_bool(nell.is_present()).is_false()


# About again, let go of by the film, and walking off from where it found him.
func _check_on_his_way(who: Crewmate, from: Node3D) -> void:
	assert_bool(who.is_present()).is_true()
	assert_bool(who.directed).is_false()
	assert_float(who.global_position.distance_to(from.global_position)).is_greater(0.5)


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


func test_holding_skip_gets_you_through_every_part_from_the_title_to_walking() -> void:
	# Set up as New Game does: the film on, and the menu's sweep in to the island
	# before it.
	OpeningFlow.default_beats()[0].prepare.call(_world)
	# In the tree, so it builds itself and is freed with the world.
	var menu: VoyageMenu = VoyageMenu.new()
	menu.visible = false
	_world.add_child(menu)
	_world.title.voyage_menu = menu
	_world.title.press()
	# The question waits for the name's sparks to clear.
	for i: int in 300:
		if _world.title.choice.is_open():
			break
		await physics_ticks(_runner, 1)
	_world.title.choice.choose(PlayerLook.Body.GIRL)
	var talk: Conversation = _walk.conversation
	Input.action_press(Conversation.SKIP_ACTION)
	await physics_ticks(_runner, 90)
	# The sweep is skipped, and the hold that did it has skipped nothing more.
	assert_int(_world.title.phase).is_equal(HomeTitle.Phase.DONE)
	assert_str(String(talk.section())).is_equal("credit")
	# Credit and legend; then the black and the film up to its question.
	for part: String in ["island_wide", "bench"]:
		await _hold_to_skip()
		assert_str(String(talk.section())).is_equal(part)
		assert_bool(_walk.player.controls_enabled).is_false()
	talk.press()
	await physics_ticks(_runner, 4)
	await _hold_to_skip()
	await physics_ticks(_runner, 120)
	assert_bool(talk.is_active()).is_false()
	assert_bool(_walk.player.controls_enabled).is_true()
	var twin: Crewmate = _world.get_node(^"Islanders/Twin") as Crewmate
	assert_bool((twin.get_node(^"Walker") as PersonWalker).is_leading).is_true()
	assert_bool((_world.get_node(^"Islanders/Neighbours/Nell") as Crewmate).is_present()) \
			.is_false()


# Lets go of the button, then holds it for long enough to skip one part.
func _hold_to_skip() -> void:
	Input.action_release(Conversation.SKIP_ACTION)
	await physics_ticks(_runner, 4)
	Input.action_press(Conversation.SKIP_ACTION)
	await physics_ticks(_runner, 80)
	Input.action_release(Conversation.SKIP_ACTION)
