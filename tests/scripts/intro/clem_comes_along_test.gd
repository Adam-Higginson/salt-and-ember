extends HomeKeeperSuite
## Clem comes with you for the supper things (#1036): what they're at follows the story in
## any order, they run on ahead and wait, they tell you each thing once, and a save picks
## it up again. And Gran's stew made just right is worth a heart.

const Shopping = preload("res://scripts/intro/shopping.gd")
const Part = ClemComesAlong.Part
const SPLIT: StringName = ClemComesAlong.SPLIT
const OFF: StringName = ClemComesAlong.OFF
const CRAB: StringName = ClemComesAlong.CRAB


func test_what_clem_is_at_follows_the_story_in_any_order() -> void:
	var out: Array[StringName] = [&"home_family_supper", &"home_shown_way"]
	_is_at([] as Array[StringName], Part.NONE)
	_is_at([&"home_family_supper"] as Array[StringName], Part.NONE)
	_is_at(out, Part.BEES)
	_is_at(_and(out, [Shopping.HERRING, Shopping.SPICE]), Part.BEES)
	_is_at(_and(out, [Shopping.THYME]), Part.FOUND)
	out = _and(out, [Shopping.THYME, SPLIT])
	_is_at(out, Part.TOMS)
	_is_at(_and(out, [OFF]), Part.AWAY)
	_is_at(_and(out, [OFF, Shopping.SPICE]), Part.TOMS)
	_is_at(_and(out, [Shopping.HERRING]), Part.BACK)
	_is_at(_and(out, [Shopping.HERRING, CRAB]), Part.BEACH)
	_is_at(_and(out, [Shopping.HERRING, Shopping.SPICE]), Part.HOME)
	for over: StringName in [&"home_supper_cut", &"home_bedtime"]:
		_is_at(_and(out, [over]), Part.NONE)


func test_the_way_between_two_places_goes_by_the_bend_only_if_it_must() -> void:
	var ways: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0), Vector3(20, 0, 0)]),
		PackedVector3Array([Vector3.ZERO, Vector3(0, 0, 10)]),
	]
	assert_array(ClemComesAlong.way_between(ways, Vector3(20, 0, 0), Vector3(5, 0, 0))) \
			.is_equal(PackedVector3Array([Vector3(20, 0, 0), Vector3(10, 0, 0), Vector3(5, 0, 0)]))
	assert_array(ClemComesAlong.way_between(ways, Vector3(5, 0, 0), Vector3(0, 0, 10))) \
			.is_equal(PackedVector3Array([Vector3(5, 0, 0), Vector3.ZERO, Vector3(0, 0, 10)]))


func test_clem_leads_and_waits_and_tells_you_one_thing_at_a_time() -> void:
	await open_at(ASKED, ^"NellsStepOut")
	twin().global_position = (_world.get_node(^"NellsStepTwin") as Node3D).global_position
	_check_the_ways()
	var talk: Conversation = Conversation.find(_world)
	var hives: Vector3 = _end_of("ToHives")
	# Off along the way, but never out of sight of somebody who doesn't follow.
	await ticks(420)
	var gap: float = twin().global_position.distance_to(player().global_position)
	assert_float(gap).is_between(ClemComesAlong.RESUME_AT, ClemComesAlong.WAIT_AT + 3.0)
	assert_str(String(twin().talk)).is_equal("supper_run")

	# With the thyme found, by the hives, they come to you.
	# Uphill of them, where a level line to you would run into the ground.
	await _put_both(hives, Vector3(1.5, 0.0, -4.5))
	Game.dialogue.set_flag(Shopping.THYME)
	var purse: int = Game.pockets.coins
	await _hear(talk, SPLIT)
	assert_int(Game.pockets.coins).is_equal(purse + 2)
	assert_int(Shopping.steps(Game.dialogue).size()).is_equal(2)

	# They set off for Tom's even if you stand in their way and don't move.
	var stood: Vector3 = twin().global_position
	var first: Vector3 = ClemComesAlong.way_between(_clem().ways(), stood,
			(_clem().get_node(^"Toms") as Node3D).global_position)[1]
	player().global_position = stood + (first - stood).normalized() + Vector3.UP * 0.3
	player().reset_motion()
	await ticks(180)
	assert_float(twin().global_position.distance_to(stood)).is_greater(3.0)

	# They run down to Tom's, and go on for the spice once he's said what he wants.
	var toms: Vector3 = (_clem().get_node(^"Toms") as Node3D).global_position
	await _put_both(toms, Vector3(1.5, 0.0, 0.0))
	assert_bool(Game.dialogue.is_set(OFF)).is_false()
	Game.dialogue.set_flag(&"home_tom_told")
	await _hear(talk, OFF)
	for i: int in 900:
		if not twin().is_present():
			break
		await ticks(1)
	assert_bool(twin().is_present()).is_false()
	await holds_together(INF)
	assert_bool(twin().is_present()).is_false()

	# The pots are in, and they're back without it.
	talk = Conversation.find(_world)
	Game.dialogue.set_flag(Shopping.HERRING)
	await ticks(30)
	assert_bool(twin().is_present()).is_true()
	await _hear(talk, CRAB)
	await ticks(30)
	assert_int(_clem().part).is_equal(Part.BEACH)
	assert_bool(await _is_walking_soon()).is_true()


func test_clem_comes_down_from_the_kitchen_after_loading_in_there() -> void:
	var flags: Array[StringName] = _and(ASKED, [Shopping.THYME, &"home_thyme_found",
			&"home_thyme_shown", SPLIT, OFF, &"home_tom_told", Shopping.HERRING])
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	twin().set_present(true)
	twin().global_position = (_world.get_node(
			^"NellsCottage/Marks/kitchen_table_end") as Node3D).global_position
	await save_and_return()
	player().global_position = (_clem().get_node(^"Toms") as Node3D).global_position \
			+ Vector3(0.0, 0.3, 1.0)
	player().reset_motion()
	await _stand_on_the_ground()
	# On the way at once: under the kitchen is only the sea.
	var beach: Curve3D = (_clem().get_node(^"ToBeach") as Path3D).curve
	var at: Vector3 = twin().global_position
	assert_float(beach.get_closest_point(at).distance_to(at)).is_less(ClemComesAlong.ON_THE_WAY)
	await _hear(Conversation.find(_world), CRAB)


func test_having_seen_tom_first_clem_leads_you_down_before_going_off() -> void:
	await open_at(_and(ASKED, [&"home_bees_told", &"home_tom_told", Shopping.THYME,
			&"home_thyme_found"]), ^"NellsStepOut")
	await _put_both(_end_of("ToHives"), Vector3(1.5, 0.0, -4.5))
	await _hear(Conversation.find(_world), SPLIT)
	await ticks(90)
	assert_bool(Game.dialogue.is_set(OFF)).is_false()

	# Out where the pots are, they stay on dry land; come back within earshot and they say.
	var waits: Vector3 = _clem()._place_for(_clem().part)
	var pot: Vector3 = (_world.find_child("Pot1", true, false) as Node3D).global_position
	var out: Vector3 = ((pot - waits) * Vector3(1.0, 0.0, 1.0)).normalized()
	await _put_both(waits, out * 11.0 + Vector3.UP * 0.5)
	await ticks(120)
	assert_float(twin().global_position.y).is_greater(waits.y - 0.5)
	assert_bool(Game.dialogue.is_set(OFF)).is_false()
	await _put_both(twin().global_position, out * 4.0)
	await _hear(Conversation.find(_world), OFF)


func test_a_save_keeps_clem_where_they_had_got_to() -> void:
	await open_at(_and(ASKED, [&"home_bees_told"]), ^"NellsStepOut")
	twin().global_position = (_world.get_node(^"NellsStepTwin") as Node3D).global_position
	await ticks(240)
	var got_to: Vector3 = twin().global_position
	assert_float(got_to.distance_to(_end_of("ToHives"))).is_greater(10.0)
	await save_and_return()
	await ticks(30)
	assert_float(twin().global_position.distance_to(got_to)).is_less(3.0)


func test_nell_tells_you_the_rest_if_you_never_met_clem_with_the_thyme() -> void:
	var flags: Array[StringName] = ASKED.duplicate()
	flags.append_array([&"home_bees_told", Shopping.THYME, &"home_thyme_found",
			&"home_thyme_shown"] as Array[StringName])
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	var talk: Conversation = Conversation.find(_world)
	var purse: int = Game.pockets.coins
	for time: int in 2:
		assert_bool(nell().start_talking(player())).is_true()
		await _read_out(talk)
		assert_bool(Game.dialogue.is_set(SPLIT)).is_true()
		assert_int(Game.pockets.coins).is_equal(purse + 2)

	# Or nobody met you until you had everything: the coins come with the knife.
	for flag: StringName in [SPLIT, &"home_supper_money"]:
		Game.dialogue.clear(flag)
	for flag: StringName in [Shopping.HERRING, Shopping.SPICE]:
		Game.dialogue.set_flag(flag)
	assert_bool(nell().start_talking(player())).is_true()
	await _read_out(talk)
	assert_bool(Game.dialogue.is_set(&"has_chefs_knife")).is_true()
	assert_bool(Game.dialogue.is_set(SPLIT)).is_true()
	assert_int(Game.pockets.coins).is_equal(purse + 4)


func test_clem_stays_away_while_you_call_in_at_nells() -> void:
	var flags: Array[StringName] = _and(ASKED, [&"home_journal_asked", &"home_cottage_visit",
			&"home_bees_told", Shopping.THYME, &"home_thyme_found", SPLIT,
			&"home_supper_money", &"home_tom_told", OFF])
	await open_at(flags, ^"NellsStepOut")
	assert_bool(twin().is_present()).is_false()
	await _go_in()
	assert_bool(twin().is_present()).is_false()
	var talk: Conversation = Conversation.find(_world)
	var speakers: Array[StringName] = []
	var heard: Callable = func(speaker: Person) -> void:
		# Nobody, for the narrator.
		if speaker != null:
			speakers.append(speaker.id)
	talk.line_said.connect(heard)
	assert_bool(nell().start_talking(player())).is_true()
	await _read_out(talk)
	assert_bool(Game.dialogue.is_set(&"home_thyme_shown")).is_true()
	assert_array(speakers).contains([&"nell"]).not_contains([&"twin"])
	assert_bool(talk.play(&"out_of_nells", player())).is_true()
	await _read_out(talk)
	await _settle()
	assert_int(_clem().part).is_equal(Part.AWAY)
	assert_bool(twin().is_present()).is_false()


func test_a_perfect_stew_is_worth_a_heart_and_a_save_keeps_it() -> void:
	var flags: Array[StringName] = FED.duplicate()
	await open_at(flags, ^"NellsStepOut")
	var hearts: Hearts = duellist_of(player()).hearts
	var most: int = hearts.max_halves
	for stars: int in WarmStew.STARS:
		Game.dialogue.set_flag(&"home_stew_stars", stars)
		assert_bool(WarmStew.warm(player())).is_false()
	hearts.hurt(1)
	Game.dialogue.set_flag(&"home_stew_stars", WarmStew.STARS)
	for time: int in 2:
		assert_bool(WarmStew.warm(player())).is_true()
		assert_int(hearts.max_halves).is_equal(most + Hearts.HALVES_PER_HEART)
	assert_int(hearts.halves).is_equal(hearts.max_halves - 1)
	await save_and_return()
	hearts = duellist_of(player()).hearts
	assert_int(hearts.max_halves).is_equal(most + Hearts.HALVES_PER_HEART)
	assert_int(hearts.halves).is_equal(hearts.max_halves - 1)


# Every way is on the ground, with nothing standing in it.
func _check_the_ways() -> void:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.25
	body.height = 1.2
	var people: Array[RID] = [player().get_rid()]
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		people.append((node as CollisionObject3D).get_rid())
	# Mara's fire is too low for the body below to feel.
	var fire: Vector3 = (_world.find_child("MarasFire", true, false) as Node3D).global_position
	var hives: Curve3D = (_clem().get_node(^"ToHives") as Path3D).curve
	assert_float(hives.get_closest_point(fire).distance_to(fire)).is_greater(1.0)
	for label: String in ["ToHives", "ToBeach", "ToNells"]:
		var line: Curve3D = (_clem().get_node(label) as Path3D).curve
		for step: int in int(line.get_baked_length() / 0.5):
			var at: Vector3 = line.sample_baked(step * 0.5)
			var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
					at + Vector3.UP * 1.2, at + Vector3.DOWN * 2.5, 0xFFFFFFFF, people))
			assert_dict(down).override_failure_message("No ground on %s at %s" % [label, at]) \
					.is_not_empty()
			if down.is_empty():
				continue
			var ground: Vector3 = down["position"]
			var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			query.shape = body
			query.exclude = people
			query.transform = Transform3D(Basis(), ground + Vector3.UP * 0.95)
			assert_array(space.intersect_shape(query, 1)).override_failure_message(
					"Something stands on %s at %s" % [label, ground]).is_empty()


func _clem() -> ClemComesAlong:
	return _world.get_node(^"ClemComesAlong") as ClemComesAlong


func _end_of(label: String) -> Vector3:
	var points: PackedVector3Array = ActorCues.route_points(_clem().get_node(label) as Path3D)
	return points[-1]


func _is_at(flags: Array[StringName], part: ClemComesAlong.Part) -> void:
	var state: DialogueState = DialogueState.new()
	for flag: StringName in flags:
		state.set_flag(flag)
	assert_int(ClemComesAlong.part_of(state)).override_failure_message(
			"With %s" % [flags]).is_equal(part)


func _and(flags: Array[StringName], more: Array[StringName]) -> Array[StringName]:
	var all: Array[StringName] = flags.duplicate()
	all.append_array(more)
	return all


# Clem at [param spot] and you a little way off, on the ground.
func _put_both(spot: Vector3, off: Vector3) -> void:
	twin().set_present(true)
	twin().global_position = spot
	twin().reset_physics_interpolation()
	player().global_position = spot + off + Vector3.UP * 0.3
	player().reset_motion()
	await _stand_on_the_ground()
	await _settle()


# Waits for Clem to come and say their piece, and reads it to the end.
func _hear(talk: Conversation, flag: StringName) -> void:
	for i: int in 1500:
		if talk.is_active():
			break
		await ticks(1)
	assert_bool(talk.is_active()).override_failure_message("Clem never came over").is_true()
	await _read_out(talk)
	assert_bool(Game.dialogue.is_set(flag)).is_true()


func _read_out(talk: Conversation) -> void:
	for i: int in 900:
		if not talk.is_active():
			break
		if talk.is_waiting_for_player():
			talk.press()
		await ticks(1)
	assert_bool(talk.is_active()).is_false()


func _is_walking_soon() -> bool:
	for i: int in 120:
		if (twin().get_node(^"Walker") as GroundWalker).is_walking:
			return true
		await ticks(1)
	return false
