extends GameTestSuite
## Tests for holding up a gift without a chest (#152): the captain's frying
## pan. "@hold_up frying_pan" holds it over your head, "@put_away" lowers it
## and puts the camera back on the shot it had, and the camera for it never
## ends up through a wall.


func test_a_gift_is_held_up_without_a_chest() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	await physics_ticks(runner, 2)

	play_cutscene(conversation, player, "~ start\n@hold_up frying_pan\nnarrator: You got it!")
	await physics_ticks(runner, 80)

	assert_object(cues.treasure()).is_not_null()
	var turn: Node3D = cues.treasure().get_node(^"Turn") as Node3D
	var before: Basis = turn.global_basis
	var halo: Node3D = cues.treasure().get_node(^"Halo") as Node3D
	var glow: Basis = halo.global_basis
	await physics_ticks(runner, 45)
	assert_bool(turn.global_basis.is_equal_approx(before)).is_false()
	assert_bool(halo.global_basis.is_equal_approx(glow)).is_true()
	var model: CharacterModel = player.get_node(^"Model/Character") as CharacterModel
	assert_float(cues.treasure().global_position.y - model.held_point().y).is_greater(0.22)


# A talk can end on the very line that puts a thing away, and lets go of the heads
# that were watching its people: by then yours has to be watching one of them
# again, or it stays on them for good (#1062).
func test_your_head_goes_back_the_moment_a_thing_is_put_away() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var runner: GdUnitSceneRunner = setup[3]
	await physics_ticks(runner, 2)
	var model: CharacterModel = player.get_node(^"Model/Character") as CharacterModel
	var someone: Marker3D = new_marker(player.get_parent(), &"marks", "Someone", Transform3D())
	model.watch = someone
	model.turn_head(0.9)

	play_cutscene(conversation, player, "~ start\n@hold_up frying_pan\n@put_away")
	for tick: int in 300:
		if not conversation.is_active():
			break
		await physics_ticks(runner, 1)

	assert_bool(conversation.is_active()).is_false()
	assert_object(model.watch).is_same(someone)

	# And a talk letting go of it then has the last word on how far it's turned.
	model.turn_head(0.0, 0.3)
	await physics_ticks(runner, 60)
	assert_float(model.head_turn).is_equal_approx(0.0, 0.01)


func after_test() -> void:
	CharacterModel.packs_enabled = false


# Everything held up goes all the way round, clear of your hands, glad of it or not
# (Adam, 25 and 26 December 2026).
func test_a_prize_spins_all_the_way_round_out_of_your_hands() -> void:
	await _check_it_spins("")


func test_so_does_one_nobody_is_glad_of() -> void:
	await _check_it_spins(" uneasy")


func _check_it_spins(mood: String) -> void:
	CharacterModel.packs_enabled = true
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	await physics_ticks(runner, 2)
	# Quicker than in play, so the test doesn't hang on how fast it's tuned.
	cues.spin_turns = 0.5
	play_cutscene(conversation, player, "~ start\n@hold_up frying_pan%s\nnarrator: You got it!" % mood)
	await physics_ticks(runner, 60)

	var turn: Node3D = cues.treasure().get_node(^"Turn") as Node3D
	var last: Vector3 = turn.basis.x.slide(Vector3.UP)
	var turned: float = 0.0
	for step: int in 30:
		await physics_ticks(runner, 10)
		var now: Vector3 = turn.basis.x.slide(Vector3.UP)
		if now.length() < 0.01:
			now = turn.basis.y.slide(Vector3.UP)
		if last.length() < 0.01:
			last = now
		turned += last.signed_angle_to(now, Vector3.UP)
		last = now

	assert_float(absf(turned)).is_greater(TAU)


func test_cleaning_bag_gets_a_spinning_close_up() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	await physics_ticks(runner, 2)
	play_cutscene(conversation, player,
			"~ start\n@hold_up cleaning_bag close\nnarrator: You got it!\n@put_away")
	await physics_ticks(runner, 80)
	assert_bool(player.camera_rig.held_shot() is Camera3D).is_true()
	var turn: Node3D = cues.treasure().get_node(^"Turn") as Node3D
	var before: Basis = turn.global_basis
	await physics_ticks(runner, 45)
	assert_bool(turn.global_basis.is_equal_approx(before)).is_false()
	conversation.skip()
	await physics_ticks(runner, 5)
	assert_object(cues.treasure()).is_null()
	assert_object(player.camera_rig.held_shot()).is_null()


func test_putting_it_away_goes_back_to_the_shot_before() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	var before: Marker3D = new_marker(player.get_parent(), &"shots", "Before",
			Transform3D(Basis.IDENTITY, Vector3(0, 2, 4)))
	await physics_ticks(runner, 2)
	player.camera_rig.hold_shot(before, true)

	play_cutscene(conversation, player,
			"~ start\n@hold_up frying_pan\n@put_away\nnarrator: Anyway.")
	await physics_ticks(runner, 80)

	assert_object(cues.treasure()).is_null()
	assert_object(player.camera_rig.held_shot()).is_same(before)


func test_the_gift_camera_stops_short_of_a_wall() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	player.get_parent().add_child(static_box(Vector3(4, 4, 0.2), Vector3(0, 2, -1.5)))
	await physics_ticks(runner, 2)

	var at: Vector3 = cues.clear_of_walls(Vector3(0, 1.75, 0), Vector3(0, 1.75, -3))

	assert_float(at.z).is_greater(-1.4)


func test_nothing_in_the_way_leaves_the_camera_where_it_wants() -> void:
	var setup: Array = _build()
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	await physics_ticks(runner, 2)

	var at: Vector3 = cues.clear_of_walls(Vector3(0, 1.75, 0), Vector3(0, 1.75, -3))

	assert_object(at).is_equal(Vector3(0, 1.75, -3))


func test_the_gift_camera_passes_the_camera_s_copy_of_a_trunk() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	var lens: StaticBody3D = static_box(Vector3(4, 4, 0.2), Vector3(0, 2, -1.5))
	lens.collision_layer = TreePlanter.LENS_LAYER
	player.get_parent().add_child(lens)
	await physics_ticks(runner, 2)

	var at: Vector3 = cues.clear_of_walls(Vector3(0, 1.75, 0), Vector3(0, 1.75, -3))

	assert_object(at).is_equal(Vector3(0, 1.75, -3))


func test_the_gift_appears_in_your_hands() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var cues: ChestCues = setup[2]
	var runner: GdUnitSceneRunner = setup[3]
	await physics_ticks(runner, 2)

	play_cutscene(conversation, player, "~ start\n@hold_up frying_pan\nnarrator: You got it!")
	await physics_ticks(runner, 2)

	# Straight in the hands from the start: never flying in from elsewhere.
	assert_object(cues.treasure()).is_not_null()
	assert_float(cues.treasure().global_position.distance_to(cues.hands_point())) \
			.is_less(0.05)


func test_holding_it_up_you_look_at_the_camera_then_back() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var runner: GdUnitSceneRunner = setup[3]
	var model: CharacterModel = player.get_node("Model/Character") as CharacterModel
	await physics_ticks(runner, 2)

	play_cutscene(conversation, player, "~ start\n@hold_up frying_pan\nnarrator: You got it!")
	await physics_ticks(runner, 80)

	assert_object(model.watch).is_same(player.get_viewport().get_camera_3d())
	assert_float(model.head_turn).is_greater(0.5)

	conversation.stop()
	await physics_ticks(runner, 60)

	assert_object(model.watch).is_null()
	assert_float(model.head_turn).is_equal_approx(0.0, 0.01)


# Handed over a counter, the view from in front would be from inside the stall.
func test_a_thing_handed_over_a_counter_turns_you_round_for_the_camera() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var runner: GdUnitSceneRunner = setup[3]
	await physics_ticks(runner, 2)
	var counter: Vector3 = player.facing

	play_cutscene(conversation, player, "~ start\n@hold_up herring away\nnarrator: You got it!")
	await physics_ticks(runner, 80)

	var to_camera: Vector3 = player.camera_rig.held_shot().global_position - player.global_position
	assert_float(to_camera.dot(counter)).is_less(0.0)
	assert_float(player.facing.dot(counter)).is_less(0.0)


# Tom hands you a herring and then his net (#1029): neither is shown from inside his stall.
func test_two_things_from_the_same_person_are_both_shown_from_your_side() -> void:
	var setup: Array = _build()
	var player: Player3D = setup[0]
	var conversation: Conversation = setup[1]
	var runner: GdUnitSceneRunner = setup[3]
	var giver: Crewmate = (load("res://scenes/prototype/people/islander.tscn") as PackedScene) \
			.instantiate() as Crewmate
	player.get_parent().add_child(giver)
	giver.global_position = player.global_position + Vector3(0, 0, -2)
	await physics_ticks(runner, 2)
	for way: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		player.face_towards(player.global_position + way)
		play_cutscene(conversation, player,
				"~ start\nnarrator: Here.\n@hold_up herring away\nnarrator: You got it!")
		conversation._speaker = giver
		# As it is when the talk begins with them, facing either way.
		player.face_towards(player.global_position + way)
		while conversation.shown_text() != "You got it!":
			conversation.press()
			await physics_ticks(runner, 10)
		var to_camera: Vector3 = player.camera_rig.held_shot().global_position \
				- player.global_position
		assert_float(to_camera.z).is_greater(0.0)
		conversation.stop()
		await physics_ticks(runner, 4)


# Without this, a thing missing from the catalogue is only a warning, and the
# line plays with empty hands.
func test_everything_a_script_holds_up_can_be_found() -> void:
	var catalog: Catalog = Catalog.load_default()
	var found: int = 0
	for file: String in DirAccess.get_files_at("res://data/dialogue"):
		if not file.ends_with(".dlg"):
			continue
		for line: String in FileAccess.get_file_as_string("res://data/dialogue/" + file).split("\n"):
			var words: PackedStringArray = line.strip_edges().split(" ", false)
			if words.size() < 2 or words[0] != "@hold_up" or words[1] == "island_map":
				continue
			found += 1
			var id: StringName = StringName(words[1])
			assert_bool(catalog.find_item(id) != null or catalog.find_tool(id) != null) \
					.override_failure_message("%s holds up '%s', which isn't in the catalogue"
							% [file, id]).is_true()
	assert_int(found).is_greater(0)


# A player on a floor with a conversation and the chest cues. Returns
# [player, conversation, cues, runner].
func _build() -> Array:
	var player: Player3D = new_player_3d_on_floor()
	var conversation: Conversation = new_conversation(player)
	var cues: ChestCues = ChestCues.new()
	cues.player = player
	player.get_parent().add_child(cues)
	return [player, conversation, cues, scene_runner(player.get_parent())]
