extends GameTestSuite
## Tests for the ship lost in the fog: what each part of the story allows, and
## that a voyage saved anywhere in it can be loaded and finished.

const SCENE: String = "res://scenes/prototype/ship/lost_ship.tscn"
## The story's own flags, in the order they come.
const STORY: Array[StringName] = [LostShip.ABOARD, &"ship_cabin_open", LostShip.KEY,
		&"ship_hatch_aft_open", LostShip.LAID, LostShip.FURNACE, LostShip.SPENT, LostShip.FAMISHED,
		LostShip.FED, LostShip.SEEN, LostShip.ENOUGH, LostShip.LIT, LostShip.AWAKE, LostShip.DONE]
const CATALOG: Catalog = preload("res://data/catalog.tres")


var _before: Dictionary


func before() -> void:
	_before = Game.dialogue.to_dict()


func after() -> void:
	Game.dialogue.restore(_before)


func before_test() -> void:
	_forget()


func after_test() -> void:
	LostShipKeeper.returning = {}
	_forget()


func test_each_part_of_the_story_allows_the_next_and_no_more() -> void:
	_reach(LostShip.KEY)
	var film: LostShip = await _aboard()

	# Before the furnace: the fog shut at the bow.
	assert_bool(film.furnace.enabled).is_true()
	assert_float(film.bow_fog.thickness).is_equal(1.0)
	assert_bool(film.relit.is_ready_to_light()).is_false()

	# Lit: it stays lit, and the stove is for cooking on. The fog's no thinner.
	_reach(LostShip.SPENT)
	assert_bool(film.furnace.enabled).is_false()
	assert_float(film.bow_fog.thickness).is_equal(1.0)
	assert_bool(film.relit.is_ready_to_light()).is_false()

	# Fed isn't enough: it's still shut until he has seen what's out there. Then he can
	# hold it off; the lamp waits until he believes he's enough.
	_reach(LostShip.FED)
	assert_float(film.bow_fog.thickness).is_equal(1.0)
	_reach(LostShip.SEEN)
	assert_float(film.bow_fog.thickness).is_equal(0.0)
	assert_bool(film.relit.is_ready_to_light()).is_false()
	_reach(LostShip.ENOUGH)
	assert_bool(film.relit.is_ready_to_light()).is_true()


func test_a_voyage_saved_partway_comes_back_as_it_was() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var stood: Vector3 = Vector3(1.4, 1.05, 2.6)
	film.player.global_position = stood
	film.player.reset_motion()
	# The blanket gone from the bunk, a pot half made and something in hand.
	Game.dialogue.set_flag(LostShip.BLANKET)
	film.pot.drop_in(&"chilli")
	film.player.arms.add(_some(&"chopped_onion"))
	var saved: Dictionary = film.keeper.capture()
	assert_str(String(film.keeper.where())).is_equal(String(SaveGame.LOST_SHIP))
	film.get_parent().free()
	_forget()

	LostShipKeeper.returning = saved
	LostShipKeeper.prepare()
	film = await _aboard()

	assert_bool(Game.dialogue.is_set(LostShip.FAMISHED)).is_true()
	assert_vector(film.player.global_position).is_equal_approx(stood, Vector3.ONE * 0.4)
	assert_array(film.pot.soup.inside()).contains_exactly([&"chilli"])
	assert_bool(film.pot.wants_lid()).is_true()
	assert_str(String(film.player.arms.top().item.id)).is_equal("chopped_onion")
	assert_bool((film.ship.get_node(^"Model/CaptainBlanket") as Node3D).visible).is_false()
	for lock: Lock in film.locks:
		assert_bool(lock.is_open).is_equal(Game.dialogue.is_set(lock.opened_flag))
	# And it can still be finished.
	_reach(LostShip.ENOUGH)
	assert_bool(film.relit.is_ready_to_light()).is_true()


func test_a_voyage_saved_with_the_key_or_just_fed_can_go_on() -> void:
	_reach(LostShip.KEY)
	var film: LostShip = await _aboard()
	assert_bool(film.furnace.enabled).is_true()
	film.get_parent().free()

	_reach(LostShip.FED)
	film = await _aboard()
	var spirit: LanternSpirit = film.player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.is_low()).is_false()
	# He's at the glass, and the bow opens once you've looked.
	assert_float(film.bow_fog.thickness).is_equal(1.0)
	_reach(LostShip.SEEN)
	assert_float(film.bow_fog.thickness).is_equal(0.0)


## You walk out into it: it's shut over the bow until you've lit her.
func test_the_fog_shuts_over_the_bow_again_until_she_is_lit() -> void:
	_reach(LostShip.SEEN)
	var film: LostShip = await _aboard()
	assert_float(film.sounds.storm.thickness).is_greater(film.seen_fog)
	var bow: Vector3 = (film.ship.get_node(^"Marks/OverTheBurner") as Node3D).global_position
	assert_bool(film.hold.holds(bow)).is_false()


## The crew's everyday chatter is for a ship that's at home. Here the captain's frozen and
## the lantern hasn't met him.
func test_nobody_chats_on_the_lost_ship() -> void:
	_reach(LostShip.FED)
	var film: LostShip = await _aboard()
	var chatter: Chatter = film.get_parent().get_node(^"Story/Chatter") as Chatter
	assert_array(chatter.remarks).is_empty()


func test_a_voyage_saved_after_the_relighting_finds_her_alight() -> void:
	_reach(LostShip.LIT)
	var film: LostShip = await _aboard()

	assert_float(film.relit.spread).is_equal_approx(1.0, 0.01)
	assert_float(film.captain.frost).is_equal(0.0)


func test_a_voyage_saved_at_the_end_finds_him_awake() -> void:
	_reach(LostShip.DONE)
	var film: LostShip = await _aboard()

	assert_bool(film.captain.is_awake).is_true()
	assert_float(film.captain.frost).is_equal(0.0)


## There's no getting it wrong: even hot water and chillies brings him round.
func test_the_oddest_thing_you_can_make_brings_him_round() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var mended: Array[bool] = []
	film.supper.mended.connect(func() -> void: mended.append(true))
	film.pot.restore({"inside": [&"chilli"], "done": true})
	film.player.toolbar.add(film.pot.bowlful())
	assert_bool(film.supper.set_down(film.player.arms)).is_true()
	assert_array(mended).is_not_empty()
	# What was put away goes at the end of the frame.
	await get_tree().process_frame
	await get_tree().process_frame


## Dropped in, lid on, and a bowl of it in your hands. If you lose the bowl there's more.
func test_from_the_pile_to_a_bowl() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var pot: SoupPot = film.pot
	pot.cook_seconds = 0.2
	assert_bool(pot.drop_in(&"tomato")).is_true()
	assert_bool(pot.drop_in(&"onion")).is_true()
	assert_bool(pot.wants_lid()).is_true()
	await pot.cover()

	assert_bool(pot.is_ready()).is_true()
	assert_bool(Game.dialogue.is_set(LostShip.MADE_SOUP)).is_true()
	var reach: Interactable3D = pot.get_node(^"Reach") as Interactable3D
	for again: int in 2:
		assert_str(reach.interact_prompt(film.player)).is_not_empty()
		reach.interact(film.player)
		for i: int in 900:
			if film.player.toolbar.has_item(&"bowl") and not pot.busy:
				break
			await get_tree().physics_frame
		var bowl: ItemInstance = film.player.toolbar.top()
		assert_array(_inside(bowl)).contains_exactly([&"tomato_soup"])
		# One at a time.
		assert_str(reach.interact_prompt(film.player)).is_empty()
		film.player.toolbar.take_top()
	# What was put away goes at the end of the frame.
	await get_tree().process_frame
	await get_tree().process_frame


## Nothing at the stove can be used before he's hungry, or once he's fed.
func test_the_food_is_only_for_when_hes_hungry() -> void:
	_reach(LostShip.FURNACE)
	var film: LostShip = await _aboard()
	assert_bool(film.pot.open).is_false()
	_reach(LostShip.FAMISHED)
	assert_bool(film.pot.open).is_true()
	_reach(LostShip.FED)
	assert_bool(film.pot.open).is_false()


## You can walk up to each thing on the stove and be offered it.
func test_everything_on_the_stove_can_be_reached() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	for food: String in ["Tomatoes", "Onion", "Chillies"]:
		var pile: Interactable3D = film.pot.get_node(food) as Interactable3D
		var lies: Vector3 = (pile.get_node(^"Spot1") as Node3D).global_position
		film.player.global_position = Vector3(lies.x, 1.05, pile.global_position.z - 0.45)
		film.player.reset_motion()
		film.player.face_towards(Vector3(lies.x, 1.05, pile.global_position.z))
		for i: int in 12:
			await get_tree().physics_frame
		var detector: InteractionDetector3D = film.player.get_node(^"InteractionDetector") \
				as InteractionDetector3D
		assert_object(detector.focused).override_failure_message("%s: from %s it's %s" % [food,
				film.player.global_position, detector.focused]).is_same(pile)


## Use takes the last thing back out, with nothing in your hand as well.
func test_food_comes_back_out_with_empty_hands() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	film.pot.drop_in(&"onion")
	var reach: Interactable3D = film.pot.get_node(^"Reach") as Interactable3D
	film.player.toolbar.select(11)
	film.player.global_position = Vector3(film.pot.global_position.x, 1.05,
			reach.global_position.z - 0.45)
	film.player.reset_motion()
	film.player.face_towards(reach.global_position)
	for i: int in 12:
		await get_tree().physics_frame
	var detector: InteractionDetector3D = film.player.get_node(^"InteractionDetector") \
			as InteractionDetector3D
	assert_object(film.player.toolbar.top()).is_null()
	assert_str(detector.tool_prompt()).is_not_empty()
	assert_bool(detector.try_use()).is_true()
	assert_array(film.pot.soup.inside()).is_empty()


func _some(id: StringName, quality: int = 3) -> ItemInstance:
	return ItemInstance.new(CATALOG.find_item(id), quality)


func _inside(vessel: ItemInstance) -> Array[StringName]:
	var ids: Array[StringName] = []
	for food: ItemInstance in vessel.contents.get_contents():
		ids.append(food.item.id)
	return ids


func _aboard() -> LostShip:
	var world: Node = (load(SCENE) as PackedScene).instantiate()
	add_child(world)
	auto_free(world)
	for i: int in 6:
		await get_tree().physics_frame
	return world.get_node(^"Director") as LostShip


# Sets every flag of the story up to and including [param last].
func _reach(last: StringName) -> void:
	for flag: StringName in STORY:
		if not Game.dialogue.is_set(flag):
			Game.dialogue.set_flag(flag)
		if flag == last:
			return


func _forget() -> void:
	Game.dialogue.reset()
