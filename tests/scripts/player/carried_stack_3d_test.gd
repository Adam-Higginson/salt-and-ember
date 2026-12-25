extends GameTestSuite
## Tests for CarriedStack3D: a model of the carried item, rebuilt when the
## arms change, held in the hand and never floated over the head (#206).

const TOMATO: Item = preload("res://data/items/tomato.tres")
const PLATE: Item = preload("res://data/items/plate.tres")


func test_shows_nothing_with_empty_arms() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())

	assert_int(_stack(player).get_child_count()).is_equal(0)


func test_switching_from_pan_to_plate_releases_the_handle() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	# A pan of food is carried in the hands; an empty one goes on the back.
	var pan: ItemInstance = ItemInstance.new(preload("res://data/items/frying_pan.tres"))
	pan.contents.add_item(ItemInstance.new(TOMATO))
	player.arms.add(pan)
	assert_bool(_stack(player).has_handle()).is_true()
	player.arms.add(ItemInstance.new(PLATE))
	assert_bool(_stack(player).has_handle()).is_false()


func test_shows_the_carried_item() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())

	player.arms.add(ItemInstance.new(TOMATO))

	assert_int(_stack(player).get_child_count()).is_equal(1)


func test_clears_when_the_item_is_put_down() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	player.arms.add(ItemInstance.new(TOMATO))

	player.arms.take_top()

	assert_int(_stack(player).get_child_count()).is_equal(0)


func test_a_carried_plate_shows_its_food() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	var plate: ItemInstance = ItemInstance.new(PLATE)
	plate.contents.add_item(ItemInstance.new(TOMATO))

	player.arms.add(plate)

	var model: Node3D = _stack(player).get_child(0) as Node3D
	assert_object(model.find_child("Food0", true, false)).is_not_null()


func test_nothing_floats_over_the_head() -> void:
	# The greybox body has no hands to hold it: the item isn't shown at all,
	# rather than hovering over the hero's head as it used to (#206).
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.arms.add(ItemInstance.new(TOMATO))

	await physics_ticks(runner, 3)

	assert_object(_stack(player).held_in()).is_null()
	assert_bool(_stack(player).visible).is_false()


func test_carrying_in_front_takes_both_hands_and_putting_it_away_frees_them() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	var body: CharacterModel = player.get_node("Model/Character") as CharacterModel
	var stack: CarriedStack3D = _stack(player)

	stack._hold_in_front(true)
	assert_object(body.grip_left).is_not_null()
	assert_object(body.grip_right).is_not_null()
	assert_object(body.grip_left).is_not_same(body.grip_right)

	stack._hold_in_front(false)
	assert_object(body.grip_left).is_null()
	assert_object(body.grip_right).is_null()
	assert_float(body.grip).is_zero()


func _stack(player: Player3D) -> CarriedStack3D:
	return player.get_node("CarriedStack") as CarriedStack3D


func test_a_model_still_being_read_comes_to_the_hand_when_its_in() -> void:
	const FILE: String = "res://tests/fixtures/box_model.tscn"
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	var stack: CarriedStack3D = _stack(player)
	player.arms.add(ItemInstance.new(PLATE))
	var parcel: Item = Item.new()
	parcel.id = &"parcel"
	parcel.model_path = FILE
	ThirdPartyModel.reads_at_once = false
	ThirdPartyModel._loaded.erase(FILE)

	player.arms.add(ItemInstance.new(parcel))
	# The plate is gone straight away, and nothing wrong is shown in its place.
	assert_object(stack.shown()).is_null()
	var from: int = Time.get_ticks_msec()
	while stack.shown() == null and Time.get_ticks_msec() - from < 10000:
		await get_tree().process_frame

	assert_object(stack.shown()).is_not_null()
	assert_bool(stack.shown().has_node("Food/Model")).is_true()
	ThirdPartyModel.reads_at_once = true
