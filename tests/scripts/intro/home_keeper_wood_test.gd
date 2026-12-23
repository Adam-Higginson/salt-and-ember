extends HomeKeeperSuite
## Saving in Shrine Wood (#878): on the path before the Stumpback, and after it on
## the way to the hideout. Never in the fight.

const Ambush = preload("res://scripts/intro/woodland_ambush.gd")
const LEFT: NodePath = ^"ShrineWood/WoodGate"


func test_the_path_before_the_stumpback() -> void:
	var flags: Array[StringName] = _in_the_wood()
	await open_at(flags, LEFT, false, Vector3(1.6, 0.3, 4.0))
	await holds_together()


func test_after_the_stumpback() -> void:
	var flags: Array[StringName] = _in_the_wood()
	flags.append_array([&"home_driftseeds", &"home_stumpback_defeated",
			&"home_briar_cleared"] as Array[StringName])
	await open_at(flags, LEFT, false, Vector3(1.6, 0.3, 4.0))
	await holds_together(14.0)
	# In a duel there's no saving.
	var ambush: Node = _world.get_node(^"Islanders/Lookout/Ambush")
	ambush.set(&"beat", 3)
	assert_str(keeper().why_not()).is_equal(HomeKeeper.NOT_NOW)
	ambush.set(&"beat", 0)


func test_a_lost_duel_is_gone_back_to_and_not_walked_to_again() -> void:
	use_test_saves()
	erase_test_save()
	await open_at(_in_the_wood(), LEFT, false, Vector3(1.6, 0.3, 4.0))
	Game.set_hero_name("Ola")
	VoyageSlots.begin(1)
	var ambush: Ambush = _ambush()
	assert_int(_autosaves()).is_equal(0)
	# Even after losing here before: an older save may have been gone back to.
	Ambush.lost = true
	await _walk_into_it()
	assert_int(_autosaves()).is_equal(1)
	assert_int(ambush.beat).is_equal(Ambush.Beat.DUEL)

	var save: Dictionary = _through_a_file(SaveGame.read())
	_leave()
	Game.new_game()
	HomeKeeper.returning = save
	Ambush.lost = true
	var cover: VoyageCover = VoyageCover.raise(get_tree())
	cover.begin_loading()
	await _open(Callable())
	ambush = _ambush()
	VoyageSlots.being_played = true
	await _until_it_starts(ambush)
	# Set up under the cover, with no film, and nothing moves until it can be seen.
	assert_int(ambush.beat).is_equal(Ambush.Beat.DUEL)
	assert_bool(Ambush.lost).is_false()
	assert_int(_autosaves()).is_equal(1)
	var phase: Stumpback.Phase = ambush.enemy.phase
	var at: Vector3 = ambush.enemy.global_position
	await ticks(150)
	assert_int(ambush.enemy.phase).is_equal(phase)
	assert_vector(ambush.enemy.global_position).is_equal(at)
	cover.free()
	await ticks(150)
	assert_bool(ambush.enemy.phase == phase and ambush.enemy.global_position == at).is_false()
	erase_test_save()


func _ambush() -> Ambush:
	return _world.get_node(^"Islanders/Lookout/Ambush") as Ambush


func _walk_into_it() -> void:
	# On the ground before the voyage counts as played, so nothing is saved mid-air.
	VoyageSlots.being_played = false
	player().global_position = _ambush().centre + Vector3(0, 0.6, 10.0)
	await _stand_on_the_ground()
	await ticks(10)
	VoyageSlots.being_played = true
	player().global_position += Vector3(0, 0.1, -3.0)
	await _until_it_starts(_ambush())


func _until_it_starts(ambush: Ambush) -> void:
	for tick: int in 240:
		if ambush.beat in [Ambush.Beat.FILM, Ambush.Beat.DUEL]:
			return
		await ticks(1)


func _autosaves() -> int:
	var count: int = 0
	for number: int in range(1, VoyageSlots.HOLDS[VoyageSlots.Kind.AUTO] + 1):
		if SaveGame.state(VoyageSlots.file_of(1, VoyageSlots.Kind.AUTO, number)) \
				== SaveGame.State.READY:
			count += 1
	return count


func _in_the_wood() -> Array[StringName]:
	var flags: Array[StringName] = FED.duplicate()
	flags.append(&"quest.home_sail.started")
	flags.append_array(WOOD)
	flags.append_array([&"home_lamp_lit", &"home_wood_entered"] as Array[StringName])
	return flags
