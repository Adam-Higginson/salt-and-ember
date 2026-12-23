class_name HomeKeeperSuite
extends GameTestSuite
## What the suites that save partway through the evening at home share: opening
## the island at a point of the story, and going back to a save of it in a fresh
## one, as Continue does.

const SCENE: PackedScene = preload("res://scenes/prototype/intro/home_waters.tscn")

## The evening's steps, each with all that comes before it. Only flags the evening
## really sets: home_asked, for one, belongs to the older chapter.
const TO_NELL: Array[StringName] = [&"quest.home_errand.started"]
const ASKED: Array[StringName] = [&"quest.home_errand.started", &"home_at_nells",
		&"home_journal", &"home_journal_shared", &"home_island_map",
		&"home_family_supper", &"home_shown_way"]
const SHOPPED: Array[StringName] = [&"quest.home_errand.started", &"home_at_nells",
		&"home_journal", &"home_journal_shared", &"home_island_map",
		&"home_family_supper", &"home_shown_way", &"home_supper_thyme", &"home_thyme_found",
		&"home_thyme_shown", &"shop.fishmonger.met", &"shop.general_store.met",
		&"has_chefs_knife"]
const FED: Array[StringName] = [&"quest.home_errand.started", &"home_at_nells",
		&"home_journal", &"home_journal_shared", &"home_island_map",
		&"home_family_supper", &"home_shown_way", &"has_chefs_knife", &"home_supper_served",
		&"home_lamp"]
const WOOD: Array[StringName] = [&"find_hideout_spyglass", &"home_lamp_errand",
		&"home_wood_trip"]

var _world: HomeWaters = null


func after_test() -> void:
	_leave()
	HomeKeeper.returning = {}
	VoyageSlots.being_played = false
	Game.new_game()


## Opens the island with [param flags] set, the player free to move at
## [param offset] from [param mark], a node of the island.
func open_at(flags: Array[StringName], mark: NodePath, indoors: bool = false,
		offset: Vector3 = Vector3.ZERO) -> void:
	Game.new_game()
	if &"home_wood_entered" in flags:
		Game.pockets.restore({"wood_unlocked": true})
	Game.quests.quietly(func() -> void:
		Game.dialogue.set_flag(&"home_first_watch")
		for flag: StringName in flags:
			Game.dialogue.set_flag(flag))
	# Just the story, so the props are as they'd be on coming to this point.
	HomeKeeper.returning = {}
	await _open(func(world: HomeWaters) -> void:
		world.walk.first_watch = true
		world.walk.hand_over_seconds = 0.0
		world.begin_at_opening(true))
	if indoors:
		await _go_in()
	var spot: Node3D = _world.get_node(mark) as Node3D
	player().global_position = spot.to_global(offset) + Vector3.UP * 0.1
	player().reset_motion()
	if not indoors:
		await _stand_on_the_ground()
	await _settle()


## Saves here, forgets everything and goes back to the save.
func save_and_return() -> Dictionary:
	var save: Dictionary = _through_a_file(keeper().capture())
	_leave()
	Game.new_game()
	HomeKeeper.returning = save
	await _open(Callable())
	await _settle()
	return save


## Saves and goes back, and checks that nothing the evening needs has changed:
## the quests, what's on offer everywhere, what you carry, and Clem near where
## they were.
func holds_together(clem_within: float = 9.0) -> void:
	assert_str(keeper().why_not()).is_empty()
	var before: Dictionary[String, String] = offers()
	var clem: Vector3 = twin().global_position
	var talks: Array[StringName] = [twin().talk, nell().talk]
	var at: Vector3 = player().global_position
	var stages: Array[String] = quests()
	var carried: Dictionary = player().toolbar.to_dict()
	await save_and_return()
	assert_array(quests()).is_equal(stages)
	var after: Dictionary[String, String] = offers()
	for path: String in before:
		assert_str(after.get(path, "gone")).override_failure_message("%s said '%s', now '%s'"
				% [path, before[path], after.get(path, "gone")]).is_equal(before[path])
	for path: String in after:
		assert_bool(before.has(path)).override_failure_message(
				"%s is new: '%s'" % [path, after[path]]).is_true()
	assert_dict(player().toolbar.to_dict()).is_equal(carried)
	assert_float(player().global_position.distance_to(at)).is_less(0.2)
	assert_float(twin().global_position.distance_to(clem)).is_less(clem_within)
	assert_array([twin().talk, nell().talk]).is_equal(talks)
	assert_bool(player().controls_enabled).is_true()
	assert_str(keeper().why_not()).is_empty()


func quests() -> Array[String]:
	var found: Array[String] = []
	for quest: Quest in Game.quests.all():
		found.append(Game.quests.status(quest.id))
	return found


## Everything the island offers the player now, by where it is.
func offers() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for node: Node in _world.find_children("*", "Interactable3D", true, false):
		var spot: Interactable3D = node as Interactable3D
		# Whoever walks about, and what isn't on show, aren't on offer here.
		if not spot.enabled or not spot.is_visible_in_tree() or not spot.can_process():
			continue
		var says: String = ""
		if spot.describe_interact.is_valid():
			says += str(spot.describe_interact.call(player()))
		if spot.describe_use.is_valid():
			says += "/" + str(spot.describe_use.call(player()))
		found[String(_world.get_path_to(spot))] = says
	return found


func player() -> Player3D:
	return _world.walk.player


func nell() -> Crewmate:
	return _world.get_node(^"Islanders/Neighbours/Nell") as Crewmate


func keeper() -> HomeKeeper:
	return _world.get_node(^"Keeper") as HomeKeeper


func twin() -> Crewmate:
	return _world.get_node(^"Islanders/Twin") as Crewmate


func give(id: String, quality: int = 1) -> void:
	player().toolbar.add(ItemInstance.from_dict({"id": id, "quality": quality}))


func ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _open(prepare: Callable) -> void:
	_world = SCENE.instantiate() as HomeWaters
	(OpeningFlow.default_beats(true)[0]).prepare.call(_world)
	if prepare.is_valid():
		prepare.call(_world)
	_world.title.settle_seconds = 0.05
	_world.title.pullback_seconds = 0.05
	add_child(_world)
	hold_islanders_still(_world)
	assert_bool(await wait_for_signal(_world.walk.came_ashore, 12.0)).is_true()


# Through Nell's door, so everyone in there is as they'd be.
func _go_in() -> void:
	var talk: Conversation = Conversation.find(_world)
	assert_bool(talk.play(&"into_nells", player())).is_true()
	while talk.is_active():
		await get_tree().physics_frame


# The spot is near a mark, and the ground there slopes.
func _stand_on_the_ground() -> void:
	await ticks(3)
	var at: Vector3 = player().global_position
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 3.0, at + Vector3.DOWN * 12.0, player().collision_mask,
			[player().get_rid()])
	var hit: Dictionary = player().get_world_3d().direct_space_state.intersect_ray(ray)
	assert_dict(hit).is_not_empty()
	if not hit.is_empty():
		var ground: Vector3 = hit["position"]
		player().global_position = ground + Vector3.UP * 0.05
		player().reset_motion()


func _settle() -> void:
	await ticks(HomeKeeper.SETTLE_TICKS + 6)


func _leave() -> void:
	if _world != null:
		remove_child(_world)
		_world.free()
		_world = null


# As a real save goes: numbers come back from the file as decimals.
func _through_a_file(data: Dictionary) -> Dictionary:
	SaveGame.write(data, SaveGame.EVENING)
	return SaveGame.read()
