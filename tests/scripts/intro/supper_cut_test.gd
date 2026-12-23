extends GameTestSuite
## Tests for how Nell's supper reads the cook (#772): the stew's stars follow
## the cut and the moment, nothing else; the pot feels like a hob; hand-overs
## keep the quality they always had.

const Supper = preload("res://scripts/intro/family_supper.gd")
const HERRING: Item = preload("res://data/items/herring.tres")
const FILLET: Item = preload("res://data/items/herring_fillet.tres")
const THYME: Item = preload("res://data/items/thyme.tres")
const FIRE: Element = preload("res://data/elements/fire.tres")
const STEW: Reaction = preload("res://data/reactions/family_stew.tres")


func test_the_stew_follows_the_cut_when_caught() -> void:
	var last: int = 0
	for cut: int in [1, 2, 3]:
		var stars: int = _stew(cut, true).quality
		assert_int(stars).is_greater_equal(last)
		last = stars
	assert_int(_stew(3, true).quality).is_greater(_stew(1, true).quality)


func test_serving_on_time_is_never_worse_than_late() -> void:
	for cut: int in [1, 2, 3]:
		assert_int(_stew(cut, true).quality).is_greater_equal(_stew(cut, false).quality)
	assert_int(_stew(2, true).quality).is_greater(_stew(2, false).quality)


func test_only_the_named_ingredients_set_the_stew() -> void:
	# Name the fillet and a poor thyme or a rich stock cannot pull the cut off course.
	assert_array(STEW.quality_from).contains_exactly([FILLET])
	var plain: ItemInstance = _stew(2, true, ItemInstance.MIN_QUALITY)
	var fine: ItemInstance = _stew(2, true, ItemInstance.MAX_QUALITY)
	assert_int(plain.quality).is_equal(fine.quality)


func test_an_empty_list_averages_everything_as_before() -> void:
	var reaction: Reaction = Reaction.new()
	assert_array(reaction.quality_from).is_empty()
	assert_int(reaction.result_quality([3, 1, 1], 2)).is_equal(2)


func test_the_golden_catch_uses_the_same_filtered_cut() -> void:
	var pan: ItemInstance = _cooked(1, ItemInstance.MAX_QUALITY)
	var moment: GoldenMoment = pan.contents.get_golden_moments()[0]
	assert_array(moment.input_qualities).contains_exactly([1])


func test_the_pot_feels_like_a_hob_without_one() -> void:
	var world: Node3D = Node3D.new()
	auto_free(world)
	var camera: Camera3D = Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0, 1.5, 2)
	var pan: ItemInstance = Supper.make_saucepan()
	var feel: PanFeel = PanFeel.new()
	world.add_child(feel)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	feel.follow_pot(pan, FIRE)
	pan.contents.add_item(ItemInstance.new(FILLET, 3))
	pan.contents.add_item(ItemInstance.new(THYME))
	await physics_ticks(runner, 3)
	assert_bool((feel.get_node("Steam") as CPUParticles3D).emitting).is_true()
	assert_bool(feel.is_bubble_up()).is_true()

	pan.contents.tick(STEW.amount)
	await physics_ticks(runner, 3)
	assert_object(feel.moment()).is_not_null()
	assert_str((feel.bubble().face() as CookBubble).text).is_equal("Now!")

	pan.contents.remove_element(FIRE)
	await physics_ticks(runner, 3)
	assert_str((feel.bubble().face() as CookBubble).text).contains("★★★")


func test_hand_overs_keep_their_default_quality() -> void:
	assert_int(ShopStock.new().quality).is_equal(ItemInstance.MIN_QUALITY)
	assert_int(GiveItemAction.new().quality).is_equal(ItemInstance.MIN_QUALITY)
	var shop: ShopSession = ShopSession.new(load("res://data/shops/general_store.tres") as Shop,
			DialogueState.new(), Pockets.new())
	var player: Player3D = new_player_3d_on_floor()
	shop.player = player
	shop.pockets.earn(5)
	shop.buy(&"loaf")
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = player.toolbar.get_item(index)
		if held != null and held.item.id == &"loaf":
			assert_int(held.quality).is_equal(ItemInstance.MIN_QUALITY)
	shop.close()


func test_toms_herring_can_reach_three_stars_whichever_way_it_arrives() -> void:
	var fish: Shop = load("res://data/shops/fishmonger.tres") as Shop
	assert_int(fish.row_for(&"herring").quality).is_greater(ItemInstance.MIN_QUALITY)
	var errand: Quest = load("res://data/quests/home_errand.tres") as Quest
	var given: Array[GiveItemAction] = []
	for stage: QuestStage in errand.stages:
		for action: QuestAction in stage.on_done:
			if action is GiveItemAction and (action as GiveItemAction).item == &"herring":
				given.append(action)
	assert_int(given.size()).is_greater(0)
	for action: GiveItemAction in given:
		assert_int(action.quality).is_greater(ItemInstance.MIN_QUALITY)


# A stew from a fillet of [param cut] stars, caught or missed.
func _stew(cut: int, caught: bool, thyme: int = ItemInstance.MIN_QUALITY) -> ItemInstance:
	var pan: ItemInstance = _cooked(cut, thyme)
	if caught:
		pan.contents.remove_element(FIRE)
	else:
		pan.contents.tick(pan.item.golden_window + 0.1)
	return pan.contents.get_contents()[0]


# Nell's pot with the fillet and thyme in, cooked to its golden moment.
func _cooked(cut: int, thyme: int) -> ItemInstance:
	var pan: ItemInstance = Supper.make_saucepan()
	pan.contents.add_item(ItemInstance.new(FILLET, cut))
	pan.contents.add_item(ItemInstance.new(THYME, thyme))
	pan.contents.tick(STEW.amount)
	return pan


func test_the_table_uses_nells_herring_and_leaves_yours() -> void:
	var player: Player3D = new_player_3d_on_floor()
	player.toolbar.add(ItemInstance.new(HERRING))
	var supper: Supper = Supper.new()
	auto_free(supper)
	supper._player = player
	assert_int(supper._nells_herring().quality).is_greater(ItemInstance.MIN_QUALITY)
	assert_bool(player.toolbar.has_item(HERRING.id)).is_true()


func test_a_herring_rebuilt_after_a_reload_keeps_toms_stars() -> void:
	var fish: Shop = load("res://data/shops/fishmonger.tres") as Shop
	var supper: Supper = Supper.new()
	auto_free(supper)
	assert_int(supper._handed_over_quality(load("res://data/items/herring.tres") as Item)) \
			.is_equal(fish.row_for(&"herring").quality)
	assert_int(supper._handed_over_quality(THYME)).is_equal(ItemInstance.MIN_QUALITY)
