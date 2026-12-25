extends HomeKeeperSuite
## Nell and Clem start at the knife like anybody else (#949), though a cutscene is
## what put them where they are.


func test_nell_and_clem_start_at_the_knife_in_her_kitchen() -> void:
	await open_at(SHOPPED, ^"NellsCottage/Marks/kitchen_player", true)
	for person: Crewmate in [nell(), twin()]:
		var seen: Array[Commotion.Kind] = await _swing_beside(person)
		assert_array(seen).override_failure_message("%s took no notice" % person.name) \
				.contains_exactly([Commotion.Kind.KNIFE])


func test_they_start_at_the_knife_and_look_up_at_a_hit_while_supper_is_on() -> void:
	# As it is once Nell has given you the knife: she goes between board and
	# range, and Clem has the bread down.
	var flags: Array[StringName] = SHOPPED.duplicate()
	flags.append(&"home_journal_asked")
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	for person: Crewmate in [twin(), nell()]:
		var seen: Array[Commotion.Kind] = await _swing_beside(person)
		assert_array(seen).override_failure_message("%s took no notice" % person.name) \
				.contains_exactly([Commotion.Kind.KNIFE])
		# A hit gives no warning, and they still look round from their work.
		var model: CharacterModel = (person.get_node(^"Animator") as CrewAnimator).character
		Onlooker.of(person).react(Commotion.Kind.STRUCK, null, false)
		if model != null:
			assert_object(model.watch).is_same(player())
			await ticks(10)
			assert_object(model.watch).is_same(player())
		await ticks(400)


func test_nell_starts_at_the_knife_on_the_quay_at_bedtime() -> void:
	var flags: Array[StringName] = FED.duplicate()
	flags.append_array(WOOD)
	flags.append_array([&"home_wood_entered", &"find_twins_flag", &"home_quay_heard",
			&"home_bedtime"] as Array[StringName])
	await open_at(flags, ^"Islanders/Spots/CottageDoor")
	assert_bool(nell().is_present()).is_true()
	assert_array(await _swing_beside(nell())).contains_exactly([Commotion.Kind.KNIFE])


# Swings it a step in front of them, and says what they made of it and that
# somebody cried out.
func _swing_beside(person: Crewmate) -> Array[Commotion.Kind]:
	var onlooker: Onlooker = Onlooker.of(person)
	var seen: Array[Commotion.Kind] = []
	var note: Callable = func(kind: Commotion.Kind) -> void: seen.append(kind)
	onlooker.reacted.connect(note)
	var came_from: Vector3 = player().global_position
	player().global_position = person.global_position - person.global_basis.z * 1.1
	player().reset_motion()
	await ticks(2)
	Commotion.swing(get_tree(), player().global_position)
	await ticks(20)
	# One speaks at a time, so standing together either of them may have the line.
	assert_bool(Onlooker.anybody_speaking(get_tree())) \
			.override_failure_message("nobody spoke up beside %s" % person.name).is_true()
	onlooker.reacted.disconnect(note)
	# Out of reach of whatever story waits where they stand.
	player().global_position = came_from
	player().reset_motion()
	# Long enough for them to have finished, so the next has the say.
	await ticks(400)
	return seen
