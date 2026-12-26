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

	# Before the furnace: no heat for the pan, the fog shut at the bow.
	assert_bool(film.hob.lit).is_false()
	assert_bool(film.furnace.enabled).is_true()
	assert_float(film.bow_fog.thickness).is_equal(1.0)
	assert_bool(film.relit.is_ready_to_light()).is_false()

	# Lit: it stays lit, and the stove is for cooking on. The fog's no thinner.
	_reach(LostShip.SPENT)
	assert_bool(film.hob.lit).is_true()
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
	film.hob.slot.get_item().contents.add_item(_some(&"rainwater"))
	film.player.arms.add(_some(&"chopped_onion"))
	var saved: Dictionary = film.keeper.capture()
	assert_str(String(film.keeper.where())).is_equal(String(SaveGame.LOST_SHIP))
	film.get_parent().free()
	_forget()

	LostShipKeeper.returning = saved
	LostShipKeeper.prepare()
	film = await _aboard()

	assert_bool(Game.dialogue.is_set(LostShip.FAMISHED)).is_true()
	assert_bool(film.hob.lit).is_true()
	assert_vector(film.player.global_position).is_equal_approx(stood, Vector3.ONE * 0.4)
	assert_array(_inside(film.hob.slot.get_item())).has_size(1)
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
	assert_bool(film.hob.lit).is_false()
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


## No mistake at the stove is for good: whatever is in the pot can be tipped away and
## the soup made after it.
func test_a_spoilt_pot_can_be_emptied_and_the_soup_still_made() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var pot: ItemInstance = film.hob.slot.get_item()
	# In water, nothing comes back out by hand.
	pot.contents.add_item(_some(&"rainwater"))
	while pot.contents.room() > 0:
		assert_bool(pot.contents.add_item(_some(&"chopped_chilli"))).is_true()
	while not pot.contents.get_active_reactions().is_empty():
		pot.contents.tick(0.5)  # the water comes to the boil first
	assert_str(String(LostShip.what_the_pot_wants(pot, true))).is_equal("pot_spoilt")

	(film.hob.get_node(^"Interactable") as Interactable3D).interact(film.player)
	assert_object(film.player.arms.top()).is_same(pot)
	(film.ship.get_node(^"SlopsBucket/Reach") as Interactable3D).use(film.player)
	assert_array(_inside(pot)).is_empty()

	var needs: Array[StringName] = [&"rainwater", &"diced_tomato", &"chopped_onion"]
	(film.hob.get_node(^"Interactable") as Interactable3D).use(film.player)
	assert_object(film.hob.slot.get_item()).is_same(pot)
	for food: StringName in needs:
		assert_bool(pot.contents.add_item(_some(food))).is_true()
	for i: int in 240:
		pot.contents.tick(0.5)
		if &"tomato_soup" in _inside(pot):
			break
	assert_array(_inside(pot)).contains([&"tomato_soup"])
	# What the hands and the hob put away is freed at the end of the frame.
	for i: int in 2:
		await get_tree().physics_frame


func test_soup_ladled_out_at_its_best_is_at_its_best() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var pot: ItemInstance = film.hob.slot.get_item()
	for food: StringName in [&"rainwater", &"diced_tomato", &"chopped_onion"]:
		pot.contents.add_item(_some(food, 2))
	_cook(pot, &"tomato_soup")
	assert_bool(Game.dialogue.is_set(LostShip.MADE_SOUP)).is_true()
	pot.contents.add_item(_some(&"chopped_chilli", 2))
	_cook(pot, &"spicy_tomato_soup")
	assert_array(pot.contents.get_golden_moments()).is_not_empty()

	# The hands take longer over it than the moment lasts.
	var bowl: ItemInstance = _some(&"bowl")
	film.player.arms.add(bowl)
	(film.hob.get_node(^"Interactable") as Interactable3D).use(film.player)
	for i: int in 900:
		await get_tree().physics_frame
		if not _inside(bowl).is_empty():
			break
	assert_array(_inside(bowl)).contains([&"spicy_tomato_soup"])
	# A star up on what went in.
	assert_int(bowl.contents.get_contents()[0].quality).is_equal(3)
	for i: int in 2:
		await get_tree().physics_frame


func test_the_pot_says_what_it_is_short_of() -> void:
	var pot: ItemInstance = _some(&"saucepan")
	assert_str(String(LostShip.what_the_pot_wants(pot, true))).is_equal("")
	pot.contents.add_item(_some(&"diced_tomato"))
	assert_str(String(LostShip.what_the_pot_wants(pot, true))).is_equal("pot_wants_water")
	# Without the recipe he can only say it isn't soup.
	assert_str(String(LostShip.what_the_pot_wants(pot, false))).is_equal("pot_wants_what")


func test_stuck_without_an_onion_he_knows_to_say_where_one_is() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	assert_bool(film.needs_onion()).is_true()
	film.player.arms.add(_some(&"onion"))
	assert_bool(film.needs_onion()).is_false()
	# Put down on the chopping board it is still an onion you have.
	film.player.arms.take_top()
	assert_bool(film.needs_onion()).is_true()
	var board: ItemInstance = film.chopping_board.slot.get_item()
	board.contents.add_item(_some(&"onion"))
	assert_bool(film.needs_onion()).is_false()
	# And in whatever you carry with it inside: a pot, or a bowl of the soup.
	board.contents.remove_item(board.contents.get_contents()[0])
	var pot: ItemInstance = _some(&"saucepan")
	pot.contents.add_item(_some(&"onion"))
	var bowl: ItemInstance = _some(&"bowl")
	bowl.contents.add_item(_some(&"tomato_soup"))
	for vessel: ItemInstance in [pot, bowl]:
		assert_bool(film.needs_onion()).is_true()
		film.player.arms.add(vessel)
		assert_bool(film.needs_onion()).is_false()
		film.player.arms.take_top()
	# Let what was taken away be freed before the test ends.
	await get_tree().process_frame
	await get_tree().process_frame


func test_each_way_to_an_onion_can_be_reached_and_neither_crowds_the_board() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var world: Node = film.get_parent()
	var board: Interactable3D = world.get_node(^"Board/Interactable") as Interactable3D
	var others: Array[Node3D] = [board,
			world.get_node(^"Stores/PepperJar/Interactable") as Interactable3D,
			world.get_node(^"WaterButt/Reach") as Node3D]
	for path: NodePath in [^"Stores/Onions/Interactable", ^"Stores/LooseOnions/Interactable"]:
		var onions: Interactable3D = world.get_node(path) as Interactable3D
		for other: Node3D in others:
			assert_bool(_box_of(onions).intersects(_box_of(other))) \
					.override_failure_message("%s and %s" % [path, other.get_parent().name]) \
					.is_false()


func test_facing_the_crate_of_onions_offers_one() -> void:
	_reach(LostShip.FAMISHED)
	var film: LostShip = await _aboard()
	var spot: Node3D = film.get_parent().get_node(^"Stores/LooseOnions") as Node3D
	film.player.global_position = Vector3(spot.global_position.x - 0.75, 1.05,
			spot.global_position.z)
	film.player.reset_motion()
	film.player.face_towards(spot.global_position)
	for i: int in 12:
		await get_tree().physics_frame
	var detector: InteractionDetector3D = film.player.find_children(
			"*", "InteractionDetector3D", true, false)[0] as InteractionDetector3D
	assert_object(detector.focused).override_failure_message("got %s from %s" % [
			"nothing" if detector.focused == null else String(detector.focused.get_parent().name),
			film.player.global_position]).is_same(spot.get_node(^"Interactable"))


func _box_of(reach: Node3D) -> AABB:
	var shape: CollisionShape3D = reach.get_node(^"Shape") as CollisionShape3D
	var size: Vector3 = (shape.shape as BoxShape3D).size
	return shape.global_transform * AABB(-size * 0.5, size)


func _some(id: StringName, quality: int = 3) -> ItemInstance:
	return ItemInstance.new(CATALOG.find_item(id), quality)


# Leaves [param pot] on the heat until there's [param food] in it, and not a moment more.
func _cook(pot: ItemInstance, food: StringName) -> void:
	for i: int in 2400:
		if food in _inside(pot):
			return
		pot.contents.tick(0.05)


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
