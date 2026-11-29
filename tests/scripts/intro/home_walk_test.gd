extends GameTestSuite
## Tests for walking the home island before you row out (#294): the title
## ends on you standing on the jetty, the lantern floats to your shoulder, the
## boat refuses until the evening's round is done, and then you row out.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null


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
	(root.get_node(^"LanternFlight") as LanternFlight).seconds = 0.8
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	_clear_the_round()


func after_test() -> void:
	Game.set_look(PlayerLook.Body.BOY)
	_clear_the_round()


func _clear_the_round() -> void:
	for flag: StringName in HomeWalk.ERRANDS:
		Game.dialogue.set_flag(flag, 0)


# Runs the title to the end: a button, the choice, the pull-back, the held
# view, and the swing into your own camera.
func _walk_ashore() -> void:
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func _do_the_round() -> void:
	for flag: StringName in HomeWalk.ERRANDS:
		Game.dialogue.set_flag(flag)


func test_a_new_game_walks_ashore_after_the_title() -> void:
	assert_bool(_walk.walks).is_true()
	assert_int(_walk.phase).is_equal(HomeWalk.Phase.ASHORE)
	# The title holds you still, the boat and your sibling too.
	assert_bool(_walk.player.controls_enabled).is_false()
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_bool((_world.get_node(^"Rowboat/Rower") as Node3D).visible).is_false()


func test_the_title_ends_on_you_standing_on_the_jetty() -> void:
	await _walk_ashore()
	var player: Player3D = _walk.player
	assert_bool(player.controls_enabled).is_true()
	assert_object(_world.get_viewport().get_camera_3d()).is_same(player.camera_rig.camera)
	assert_object(_world.title.get_node_or_null("TitleCamera")).is_null()
	# Held up by the deck, beside the boat.
	assert_float(player.global_position.y).is_equal_approx(1.1, 0.06)
	assert_float(player.global_position.distance_to(_world.boat.global_position)).is_less(6.0)
	# The boat waits for you and your sibling hasn't called.
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_str(_world.sibling.saying).is_equal("")
	assert_bool((_world.get_node(^"Screen/WalkHelp") as CanvasItem).visible).is_true()
	assert_bool((_world.get_node(^"Screen/Help") as CanvasItem).visible).is_false()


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
	assert_array(first).is_equal(HomeWalk.ERRANDS)
	assert_bool(_world.boat.controls_enabled).is_false()
	Game.dialogue.set_flag(&"home_fish")
	assert_array(_walk.missing()).is_equal([&"home_herbs", &"home_chain", &"home_stew"])
	assert_str(_walk.prompt()).is_equal("Get in the boat")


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
	assert_bool((_world.get_node(^"Screen/Help") as CanvasItem).visible).is_true()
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


func test_visiting_the_summit_stands_in_for_the_errands() -> void:
	await _walk_ashore()
	assert_bool(_walk.is_ready()).is_false()
	var summit: Node3D = _world.get_node(^"Island/Mooring") as Node3D
	place_player_3d(_runner, summit.global_position + Vector3(0.0, 0.5, 0.0))
	await physics_ticks(_runner, 3)
	assert_bool(_walk.at_summit()).is_true()
	# The stew is real now (#299), so the stand-in leaves it for you to make.
	assert_bool(_walk.is_ready()).is_false()
	assert_array(_walk.missing()).is_equal([&"home_stew"])
	Game.dialogue.set_flag(&"home_stew")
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
	var terrain: Terrain3D = _world.get_node(^"Island/Terrain/Terrain") as Terrain3D
	var spot: Vector3 = Vector3(30.0, 0.0, 40.0)
	var ground: float = terrain.data.get_height(spot)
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


func test_the_pull_back_ends_on_a_held_view_over_your_shoulder() -> void:
	_walk.hold_seconds = 3.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	assert_bool(await wait_for_signal(_world.title.started, 4.0)).is_true()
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
	# The lantern floats beside you in the picture.
	await physics_ticks(_runner, 120)
	var spirit: LanternSpirit = player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.visible).is_true()
	assert_float(spirit.global_position.z).is_less(player.global_position.z)


func test_the_lantern_talks_over_the_held_view_and_it_waits_for_him() -> void:
	_walk.view_talk = HomeWalk.VIEW_TALK
	_walk.hold_seconds = 0.2
	var talk: Conversation = _world.get_node(^"Story/Conversation") as Conversation
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_world.title.started, 4.0)
	await physics_ticks(_runner, 10)
	assert_bool(talk.is_active()).is_true()
	assert_bool(_walk.is_talking()).is_true()
	# Past the least hold he's still talking, so the view stays held, and the
	# talk doesn't let you move.
	await physics_ticks(_runner, 60)
	assert_bool(_walk.is_holding()).is_true()
	assert_bool(_walk.player.controls_enabled).is_false()
	# Each press moves a line on; at the end the camera swings to yours.
	var presses: int = 0
	while talk.is_active() and presses < 20:
		talk.press()
		talk.press()
		await physics_ticks(_runner, 2)
		presses += 1
	assert_bool(talk.is_active()).is_false()
	assert_bool(_walk.player.controls_enabled).is_false()
	assert_bool(await wait_for_signal(_walk.came_ashore, 4.0)).is_true()
	assert_bool(_walk.player.controls_enabled).is_true()


func test_the_lines_for_the_view_are_in_the_dialogue_files() -> void:
	var tree: DialogueTree = DialogueLibrary.find(HomeWalk.VIEW_TALK)
	assert_object(tree).is_not_null()
	assert_bool(tree.has_section(DialogueTree.START)).is_true()


func test_he_wakes_on_his_hook_then_flies_all_the_way_to_your_side() -> void:
	var bow: BowLantern = _world.get_node(^"Rowboat/BowPole/BowLantern") as BowLantern
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(_runner, 2)
	# Waking first: still on his hook.
	assert_bool(bow.is_flying()).is_false()
	assert_bool(bow.is_away).is_false()
	assert_bool(await wait_for_signal(bow.landed, 6.0)).is_true()
	var shoulder: Node3D = _walk.player.get_node(^"Shoulder") as Node3D
	assert_float(bow.face.global_position.distance_to(shoulder.global_position)).is_less(0.15)
	# Landing ends the title's pull-back.
	await physics_ticks(_runner, 1)
	assert_int(_world.title.phase).is_equal(HomeTitle.Phase.DONE)


func test_the_camera_follows_his_flight_without_whipping_round() -> void:
	(_world.get_node(^"LanternFlight") as LanternFlight).seconds = 5.5
	_walk.hold_seconds = 30.0
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	var last: Vector3 = -_world.get_viewport().get_camera_3d().global_basis.z
	var biggest_turn: float = 0.0
	var ticks: int = 0
	while _world.title.phase == HomeTitle.Phase.PULLING_BACK and ticks < 600:
		await physics_ticks(_runner, 1)
		ticks += 1
		var ahead: Vector3 = -_world.get_viewport().get_camera_3d().global_basis.z
		biggest_turn = maxf(biggest_turn, rad_to_deg(last.angle_to(ahead)))
		last = ahead
	assert_int(_world.title.phase).is_equal(HomeTitle.Phase.DONE)
	assert_float(biggest_turn).is_less(4.0)
	# It ends exactly on the view over your shoulder, which takes over.
	var view: Camera3D = _walk.get_node(^"ViewOverShoulder") as Camera3D
	assert_object(_world.get_viewport().get_camera_3d()).is_same(view)


func test_you_stand_on_the_jettys_planks() -> void:
	var jetty: Node3D = _world.get_node(^"Island/Jetty") as Node3D
	var shape: CollisionShape3D = jetty.get_node(^"Walkway/DeckShape") as CollisionShape3D
	var top: float = shape.position.y + (shape.shape as BoxShape3D).size.y / 2.0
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
