extends GameTestSuite
## Tests for the game data: res://data/catalog.tres and the item, element and
## reaction files it lists. The expected values mirror the Cooking section
## (docs/gdd/crew-cooking-storage.md) and the old MVP menu section, so if
## either changes, update both deliberately.

## Items with no reaction producing them: what the shop and the kitchen provide.
const RAW: Array[String] = [
	"lettuce", "tomato", "onion", "bread", "cheese", "chopping_board", "plate", "herring",
	"frying_pan", "saucepan", "bowl", "rainwater", "mackerel", "crab_meat", "milk", "chocolate",
]

var _catalog: Catalog


func before_test() -> void:
	_catalog = Catalog.load_default()


# --- Contents -------------------------------------------------------------

func test_catalog_has_the_mvp_items() -> void:
	var ids: Array[StringName] = []
	for item: Item in _catalog.items:
		ids.append(item.id)
	assert_array(ids).contains_exactly_in_any_order([
		&"lettuce", &"tomato", &"onion", &"bread", &"cheese",
		&"chopped_lettuce", &"sliced_tomato", &"diced_tomato",
		&"garden_salad", &"tomato_soup", &"grilled_cheese",
		&"chopping_board", &"plate", &"herring", &"herring_fillet", &"frying_pan",
		&"pan_fried_herring", &"saucepan", &"bowl", &"rainwater", &"boiling_water",
		&"chopped_onion", &"mackerel", &"mackerel_fillet", &"pan_fried_mackerel",
		&"crab_meat", &"pan_seared_crab", &"chilli", &"chopped_chilli", &"spicy_tomato_soup",
		&"fish_stock", &"family_stew", &"thyme", &"parsley", &"bean_shoots", &"old_woodland_key",
		&"milk", &"chocolate", &"hot_chocolate",
		&"lamp", &"brass_lantern", &"spice_packet", &"heather",
		&"captains_key", &"firewood",
		&"bay_coin", &"crab_button", &"wax", &"meadow_honey", &"pitch", &"resin",
		&"blackberries", &"sea_glass", &"amber_bee", &"glass_float", &"bait_pinch",
		&"brass_compass", &"tide_glass", &"moon_shell", &"tide_shell",
		&"sea_kale", &"ember_egg", &"ember_eggs", &"honeyed_milk",
	])


func test_cut_is_an_instant_element() -> void:
	var cut: Element = _catalog.find_element(&"cut")
	assert_object(cut).is_not_null()
	assert_int(cut.kind).is_equal(Element.Kind.INSTANT)


func test_knife_is_a_tool_that_cuts() -> void:
	var knife: HandTool = _catalog.find_tool(&"chefs_knife")
	assert_object(knife).is_not_null()
	assert_object(knife.element).is_same(_catalog.find_element(&"cut"))


func test_find_tool_returns_null_for_unknown_id() -> void:
	assert_object(_catalog.find_tool(&"spatula")).is_null()


func test_chopping_reactions_match_design_doc() -> void:
	_assert_reaction(&"chop_lettuce", [&"lettuce"], [&"chopping_board"], &"cut", 3,
		&"chopped_lettuce", 3)
	_assert_reaction(&"slice_tomato", [&"tomato"], [&"chopping_board"], &"cut", 2,
		&"sliced_tomato", 3)
	_assert_reaction(&"dice_tomato", [&"sliced_tomato"], [&"chopping_board"], &"cut", 3,
		&"diced_tomato", 3)


func test_garden_salad_reactions_match_design_doc() -> void:
	_assert_reaction(&"garden_salad", [&"chopped_lettuce", &"sliced_tomato"], [&"plate"], &"", 0,
		&"garden_salad", 3)
	_assert_reaction(&"garden_salad_shortcut", [&"lettuce", &"tomato"], [&"plate"], &"", 0,
		&"garden_salad", 1)


func test_herring_reactions_match_design_doc() -> void:
	_assert_reaction(&"fillet_herring", [&"herring"], [&"chopping_board"], &"cut", 3,
		&"herring_fillet", 3)
	_assert_reaction(&"fry_herring", [&"herring_fillet"], [&"frying_pan"], &"fire", 6,
		&"pan_fried_herring", 3)
	_assert_reaction(&"fry_whole_herring", [&"herring"], [&"frying_pan"], &"fire", 9,
		&"pan_fried_herring", 1)


func test_mackerel_reactions_match_the_herrings() -> void:
	_assert_reaction(&"fillet_mackerel", [&"mackerel"], [&"chopping_board"], &"cut", 3,
		&"mackerel_fillet", 3)
	_assert_reaction(&"fry_mackerel", [&"mackerel_fillet"], [&"frying_pan"], &"fire", 6,
		&"pan_fried_mackerel", 3)
	_assert_reaction(&"fry_whole_mackerel", [&"mackerel"], [&"frying_pan"], &"fire", 9,
		&"pan_fried_mackerel", 1)


func test_crab_reaction_matches_design_doc() -> void:
	_assert_reaction(&"sear_crab", [&"crab_meat"], [&"frying_pan"], &"fire", 5,
		&"pan_seared_crab", 3)


func test_tomato_soup_reactions_match_design_doc() -> void:
	_assert_reaction(&"chop_onion", [&"onion"], [&"chopping_board"], &"cut", 3, &"chopped_onion",
		3)
	_assert_reaction(&"boil_water", [&"rainwater"], [&"saucepan"], &"fire", 4, &"boiling_water",
		3)
	_assert_reaction(&"tomato_soup", [&"diced_tomato", &"chopped_onion", &"boiling_water"],
		[&"saucepan"], &"fire", 8, &"tomato_soup", 3)
	_assert_reaction(&"tomato_soup_shortcut", [&"diced_tomato", &"chopped_onion", &"rainwater"],
		[&"saucepan"], &"fire", 12, &"tomato_soup", 1)


func test_storage_kinds_match_design_doc() -> void:
	var fridge: Array[StringName] = [
		&"lettuce", &"tomato", &"cheese", &"chopped_lettuce", &"sliced_tomato",
		&"diced_tomato", &"garden_salad", &"grilled_cheese", &"herring", &"herring_fillet",
		&"pan_fried_herring", &"chopped_onion", &"mackerel", &"mackerel_fillet",
		&"pan_fried_mackerel", &"crab_meat", &"pan_seared_crab", &"chopped_chilli",
		&"ember_egg",
	]
	var cupboard: Array[StringName] = [&"onion", &"bread", &"chilli", &"meadow_honey"]
	for item: Item in _catalog.items:
		var expected: Item.StorageKind = Item.StorageKind.NONE
		if item.id in fridge:
			expected = Item.StorageKind.FRIDGE
		elif item.id in cupboard:
			expected = Item.StorageKind.CUPBOARD
		assert_int(item.storage).override_failure_message(
			"%s should be stored in %s" % [item.id, Item.StorageKind.keys()[expected]]
		).is_equal(expected)


# --- Townsfolk -------------------------------------------------------------------
# The cast mirrors the Customers section of docs/gdd/README.md.

func test_catalog_has_the_six_townsfolk() -> void:
	var ids: Array[StringName] = []
	for person: Person in _catalog.people:
		ids.append(person.id)
	assert_array(ids).contains_exactly_in_any_order([
		&"bram", &"wren", &"milo", &"pip", &"isla", &"hazel",
	])


func test_find_person_returns_null_for_unknown_id() -> void:
	assert_object(_catalog.find_person(&"nobody")).is_null()


func test_townsfolk_tastes_and_patience_match_design_doc() -> void:
	_assert_person(&"bram", 90.0, [&"grilled_cheese"], [&"tomato_soup"], [&"garden_salad"])
	_assert_person(&"wren", 180.0, [&"tomato_soup"], [&"garden_salad"], [])
	_assert_person(&"milo", 90.0, [&"grilled_cheese"], [&"garden_salad"], [])
	_assert_person(&"pip", 120.0, [&"garden_salad"], [&"grilled_cheese"], [&"tomato_soup"])
	_assert_person(&"isla", 120.0, [&"garden_salad"], [&"tomato_soup"], [])
	_assert_person(&"hazel", 150.0, [&"tomato_soup"], [&"garden_salad"], [&"grilled_cheese"])


func test_townsfolk_are_complete() -> void:
	var colors: Array[Color] = []
	for person: Person in _catalog.people:
		assert_str(person.display_name).override_failure_message(
			"%s has no name" % person.id).is_not_empty()
		assert_float(person.patience_seconds).is_greater(0.0)
		assert_bool(colors.has(person.color)).override_failure_message(
			"%s shares a colour with someone else" % person.id).is_false()
		colors.append(person.color)


func test_townsfolk_tastes_use_catalog_items() -> void:
	for person: Person in _catalog.people:
		for dish: Item in person.loved + person.liked + person.disliked:
			assert_bool(_catalog.items.has(dish)).override_failure_message(
				"%s's tastes use an item that isn't in the catalog" % person.id).is_true()


func test_someone_can_order_from_the_game_menu() -> void:
	var menu: Menu = Menu.load_default()
	var can_order: int = 0
	for person: Person in _catalog.people:
		if person.can_order_from(menu):
			can_order += 1
	assert_int(can_order).is_greater(0)


# --- Tracing dishes back to raw items ------------------------------------------

func test_garden_salad_traces_back_to_raw_ingredients() -> void:
	# Every path to a salad bottoms out in raw items, through the proper chain
	# and the shortcut.
	var paths: Array[Array] = _raw_paths("garden_salad", [])
	var expected: Array[Array] = [
		["chopping_board", "lettuce", "plate", "tomato"],
		["lettuce", "plate", "tomato"],
	]
	assert_array(paths).contains_exactly_in_any_order(expected)


func test_garden_salad_quality_through_each_path() -> void:
	# Proper: lettuce★ and tomato★ chopped to ★★ each, plated to ★★★.
	var plate: VesselContents = _play_proper_salad()
	assert_int(plate.get_contents()[0].quality).is_equal(3)
	# Shortcut: whole ★ lettuce and tomato on a plate give a ★ salad.
	var shortcut: VesselContents = _vessel(&"plate", 3)
	shortcut.add_item(ItemInstance.new(_item(&"lettuce")))
	shortcut.add_item(ItemInstance.new(_item(&"tomato")))
	assert_object(shortcut.get_contents()[0].item).is_same(_item(&"garden_salad"))
	assert_int(shortcut.get_contents()[0].quality).is_equal(1)


# --- Consistency -----------------------------------------------------------

func test_ids_are_unique_within_each_kind() -> void:
	# An item and the reaction that makes it may share a name (garden_salad).
	var item_ids: Array[StringName] = []
	for item: Item in _catalog.items:
		item_ids.append(item.id)
	var element_ids: Array[StringName] = []
	for element: Element in _catalog.elements:
		element_ids.append(element.id)
	var reaction_ids: Array[StringName] = []
	for reaction: Reaction in _catalog.reactions:
		reaction_ids.append(reaction.id)
	for ids: Array[StringName] in [item_ids, element_ids, reaction_ids]:
		assert_array(_duplicates(ids)).override_failure_message(
			"Duplicate ids: %s" % [_duplicates(ids)]
		).is_empty()


func test_everything_is_complete() -> void:
	for item: Item in _catalog.items:
		assert_str(String(item.id)).is_not_empty()
		assert_str(item.display_name).override_failure_message(
			"%s has no name" % item.id
		).is_not_empty()
	for element: Element in _catalog.elements:
		assert_str(String(element.id)).is_not_empty()
		assert_str(element.display_name).is_not_empty()


func test_reactions_only_use_catalog_entries() -> void:
	# Same instances, not copies: reactions must link to the shared files.
	for reaction: Reaction in _catalog.reactions:
		for item: Item in reaction.consumes + reaction.requires + [reaction.result]:
			assert_bool(_catalog.items.has(item)).override_failure_message(
				"%s uses %s, which isn't in the catalog" % [reaction.id, str(item.id) if item else "nothing"]
			).is_true()
		for element: Element in reaction.elements:
			assert_bool(_catalog.elements.has(element)).override_failure_message(
				"%s uses an element that isn't in the catalog" % reaction.id
			).is_true()


func test_reactions_are_well_formed() -> void:
	for reaction: Reaction in _catalog.reactions:
		var message: String = "Reaction %s: " % reaction.id
		assert_array(reaction.consumes).override_failure_message(
			message + "consumes nothing"
		).is_not_empty()
		assert_array(reaction.requires).override_failure_message(
			message + "has no vessel"
		).is_not_empty()
		assert_int(reaction.quality).is_between(1, 3)
		if reaction.is_immediate():
			assert_float(reaction.amount).override_failure_message(
				message + "is immediate but has an amount"
			).is_equal(0.0)
		else:
			assert_float(reaction.amount).override_failure_message(
				message + "needs a positive amount"
			).is_greater(0.0)


func test_no_two_reactions_have_identical_inputs() -> void:
	var seen: Dictionary[String, StringName] = {}
	for reaction: Reaction in _catalog.reactions:
		var key: String = _inputs_key(reaction)
		assert_bool(seen.has(key)).override_failure_message(
			"%s and %s have identical inputs" % [reaction.id, seen.get(key, &"")]
		).is_false()
		seen[key] = reaction.id


# --- Helpers -------------------------------------------------------------------

func _assert_reaction(
	id: StringName, consumes: Array[StringName], requires: Array[StringName],
	element: StringName, amount: float, result: StringName, quality: int
) -> void:
	var reaction: Reaction = _find_reaction(id)
	assert_object(reaction).override_failure_message("No reaction with id %s" % id).is_not_null()
	if reaction == null:
		return
	assert_array(_ids(reaction.consumes)).contains_exactly_in_any_order(consumes)
	assert_array(_ids(reaction.requires)).contains_exactly_in_any_order(requires)
	var driver: Element = reaction.driving_element()
	assert_str(String(driver.id) if driver else "").is_equal(String(element))
	assert_float(reaction.amount).is_equal(amount)
	assert_str(String(reaction.result.id)).is_equal(String(result))
	assert_int(reaction.quality).is_equal(quality)


func _assert_person(
	id: StringName, patience: float, loved: Array[StringName], liked: Array[StringName],
	disliked: Array[StringName]
) -> void:
	var person: Person = _catalog.find_person(id)
	assert_object(person).override_failure_message("No person with id %s" % id).is_not_null()
	if person == null:
		return
	assert_float(person.patience_seconds).is_equal(patience)
	assert_array(_ids(person.loved)).contains_exactly_in_any_order(loved)
	assert_array(_ids(person.liked)).contains_exactly_in_any_order(liked)
	assert_array(_ids(person.disliked)).contains_exactly_in_any_order(disliked)


# Every set of raw items that can make [param id], each sorted. A path is the
# union of the raw items along the way (vessels included).
func _raw_paths(id: String, visiting: Array[String]) -> Array[Array]:
	if RAW.has(id):
		return [[id]]
	var paths: Array[Array] = []
	if visiting.has(id):
		return paths  # A loop: no way to make it from raw items this way.
	for reaction: Reaction in _catalog.reactions:
		if String(reaction.result.id) != id:
			continue
		var combined: Array[Array] = [[]]
		for input: Item in reaction.consumes + reaction.requires:
			var deeper: Array[String] = visiting.duplicate()
			deeper.append(id)
			var options: Array[Array] = _raw_paths(String(input.id), deeper)
			var next: Array[Array] = []
			for partial: Array in combined:
				for option: Array in options:
					next.append(_union(partial, option))
			combined = next
		for path: Array in combined:
			if not paths.has(path):
				paths.append(path)
	return paths


func _union(a: Array, b: Array) -> Array:
	var result: Array = a.duplicate()
	for value: Variant in b:
		if not result.has(value):
			result.append(value)
	result.sort()
	return result


func _play_proper_salad() -> VesselContents:
	var cut: Element = _catalog.find_element(&"cut")
	var board: VesselContents = _vessel(&"chopping_board", 1)
	var plate: VesselContents = _vessel(&"plate", 3)
	for raw: StringName in [&"lettuce", &"tomato"]:
		board.add_item(ItemInstance.new(_item(raw)))
		# Cut until it's the prepared version the salad needs.
		var steps: int = 3 if raw == &"lettuce" else 2
		for i: int in steps:
			board.add_element(cut)
		var prepared: ItemInstance = board.get_contents()[0]
		board.remove_item(prepared)
		plate.add_item(prepared)
	assert_int(plate.get_contents().size()).is_equal(1)
	assert_object(plate.get_contents()[0].item).is_same(_item(&"garden_salad"))
	return plate


func _vessel(id: StringName, capacity: int) -> VesselContents:
	return VesselContents.new(_item(id), _catalog.reactions, capacity)


func _item(id: StringName) -> Item:
	return _catalog.find_item(id)


func _find_reaction(id: StringName) -> Reaction:
	for reaction: Reaction in _catalog.reactions:
		if reaction.id == id:
			return reaction
	return null


func _duplicates(ids: Array[StringName]) -> Array[StringName]:
	var duplicates: Array[StringName] = []
	for id: StringName in ids:
		if ids.count(id) > 1 and not duplicates.has(id):
			duplicates.append(id)
	return duplicates


func _ids(items: Array[Item]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for item: Item in items:
		ids.append(item.id)
	return ids


func _inputs_key(reaction: Reaction) -> String:
	var consumes: Array[StringName] = _ids(reaction.consumes)
	var requires: Array[StringName] = _ids(reaction.requires)
	consumes.sort()
	requires.sort()
	var elements: Array[String] = []
	for element: Element in reaction.elements:
		elements.append(String(element.id))
	elements.sort()
	return "%s|%s|%s" % [consumes, requires, elements]


func test_grans_stew_requires_stock_and_gives_credit_for_serving_on_gold() -> void:
	var pan: Item = _catalog.find_item(&"saucepan")
	var heat: Element = _catalog.find_element(&"fire")
	var stock: Item = _catalog.find_item(&"fish_stock")
	var empty: VesselContents = ItemInstance.new(pan).contents
	empty.add_element(heat)
	empty.add_item(ItemInstance.new(_catalog.find_item(&"herring_fillet")))
	empty.add_item(ItemInstance.new(_catalog.find_item(&"thyme")))
	empty.tick(8.0)
	assert_int(empty.get_contents().size()).is_equal(2)
	for caught: bool in [true, false]:
		var pot: VesselContents = ItemInstance.new(pan).contents
		pot.add_element(heat)
		pot.add_item(ItemInstance.new(_catalog.find_item(&"boiling_water"), 2))
		pot.add_item(ItemInstance.new(_catalog.find_item(&"herring"), 2))
		pot.tick(8.0)
		pot.remove_element(heat)
		assert_object(pot.get_contents()[0].item).is_same(stock)
		assert_int(pot.get_contents()[0].quality).is_equal(3)
		# Only the fillet's cut sets the stew (Reaction.quality_from): a ★★ fillet.
		pot.add_item(ItemInstance.new(_catalog.find_item(&"herring_fillet"), 2))
		pot.add_item(ItemInstance.new(_catalog.find_item(&"thyme")))
		pot.add_element(heat)
		pot.tick(5.0)
		assert_int(pot.get_golden_moments().size()).is_equal(1)
		if not caught:
			pot.tick(pan.golden_window)
		pot.remove_element(heat)
		assert_int(pot.get_contents().size()).is_equal(1)
		assert_object(pot.get_contents()[0].item).is_same(_catalog.find_item(&"family_stew"))
		assert_int(pot.get_contents()[0].quality).is_equal(3 if caught else 2)
