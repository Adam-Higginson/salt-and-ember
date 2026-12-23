extends GameTestSuite
## Tests for the one smell rule on the test beach (#873): each animal goes to
## whatever smells strongest for how near it is.

const HERRING: Item = preload("res://data/items/herring.tres")
const GRILLED: Item = preload("res://data/test_beach/grilled_herring.tres")


func test_a_nose_only_finds_food_within_reach_of_its_smell() -> void:
	var smell: Smell = _food(HERRING, Vector3(0, 0, -5))

	assert_object(Smell.best_for(get_tree(), Vector3.ZERO)).is_same(smell)
	assert_object(Smell.best_for(get_tree(), Vector3(0, 0, smell.strength))).is_null()


func test_cooked_food_is_smelt_from_further_than_raw() -> void:
	assert_float(_food(GRILLED, Vector3.ZERO).strength) \
			.is_greater(_food(HERRING, Vector3.ZERO).strength)


func test_strong_food_further_off_beats_weak_food_nearby() -> void:
	_food(HERRING, Vector3(0, 0, -3))
	var grilled: Smell = _food(GRILLED, Vector3(0, 0, 5))

	assert_object(Smell.best_for(get_tree(), Vector3.ZERO)).is_same(grilled)


func test_the_nearer_of_two_alike_wins() -> void:
	_food(HERRING, Vector3(0, 0, -6))
	var near: Smell = _food(HERRING, Vector3(0, 0, 2))

	assert_object(Smell.best_for(get_tree(), Vector3.ZERO)).is_same(near)


func test_height_makes_no_difference_to_a_smell() -> void:
	var smell: Smell = _food(HERRING, Vector3(0, 30, 0))

	assert_object(Smell.best_for(get_tree(), Vector3.ZERO)).is_same(smell)


func test_eaten_food_smells_of_nothing() -> void:
	var smell: Smell = _food(HERRING, Vector3.ZERO)

	assert_object(smell.take().item).is_same(HERRING)

	assert_object(Smell.best_for(get_tree(), Vector3.ZERO)).is_null()


func _food(item: Item, at: Vector3) -> Smell:
	var holder: Node3D = Node3D.new()
	auto_free(holder)
	add_child(holder)
	holder.position = at
	return Smell.on(holder, ItemInstance.new(item))
