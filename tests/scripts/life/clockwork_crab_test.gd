extends GameTestSuite
## Tests for Jo's clockwork crab and strong bait (#908): what a real crab makes of them, and
## that the toy always comes back.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const TOY: Item = preload("res://data/items/clockwork_crab.tres")
const TIN: Item = preload("res://data/items/strong_bait.tres")

var _runner: GdUnitSceneRunner = null
var _crab: HungryCrab = null
var _player: Player3D = null


func test_a_crab_follows_the_toy_but_never_eats_it() -> void:
	await _start()
	var begin: Vector3 = _crab.global_position
	var toy: ClockworkCrab = ClockworkCrab.wind_up(_runner.scene(), begin + Vector3(0, 0.05, 1.5),
			Vector3.BACK, ItemInstance.new(TOY))
	assert_bool(toy.is_busy()).is_true()

	await physics_ticks(_runner, 420)

	assert_bool(is_instance_valid(toy)).is_true()
	assert_bool(_crab.is_eating()).is_false()
	assert_float(_crab.global_position.distance_to(begin)).is_greater(1.5)


func test_run_down_it_lies_there_to_be_picked_up() -> void:
	await _start()
	var toy: ClockworkCrab = ClockworkCrab.wind_up(_runner.scene(),
			_player.global_position + Vector3(0, 0.05, 1), Vector3.BACK, ItemInstance.new(TOY))
	var found: Array[Pickup3D] = []
	toy.ran_down.connect(func(lying: Pickup3D) -> void: found.append(lying))
	toy.left = 0.1

	await physics_ticks(_runner, 12)

	assert_int(found.size()).is_equal(1)
	assert_str(String(found[0].item.item.id)).is_equal("clockwork_crab")
	assert_bool(is_instance_valid(toy)).is_false()


func test_a_wall_turns_it_round() -> void:
	await _start()
	var at: Vector3 = _player.global_position + Vector3(0, 0.05, 1)
	var wall: StaticBody3D = static_box(Vector3(6, 2, 0.4), at + Vector3(0, 1, 1.5))
	_runner.scene().add_child(wall)
	var toy: ClockworkCrab = ClockworkCrab.wind_up(_runner.scene(), at, Vector3.BACK,
			ItemInstance.new(TOY))

	await physics_ticks(_runner, 300)

	assert_float(toy.global_position.z).is_less(wall.global_position.z)
	assert_float(toy.velocity.slide(Vector3.UP).length()).is_greater(0.3)


func test_the_tin_holds_three_pinches_and_a_save_remembers_how_many_are_left() -> void:
	await _start()
	var thrower: Thrower = _runner.find_child("Thrower") as Thrower
	_player.toolbar.add(ItemInstance.new(TIN))
	for index: int in Toolbar.SLOT_COUNT:
		var held: ItemInstance = _player.toolbar.get_item(index)
		if held != null and held.item.id == TIN.id:
			_player.toolbar.select(index)
	await physics_ticks(_runner, 3)
	for left: int in [2, 1]:
		var pinch: ThrownFood = thrower.throw()
		assert_str(String(pinch.item.item.id)).is_equal("bait_pinch")
		assert_int(_player.toolbar.top().helpings_left()).is_equal(left)
		var kept: ItemInstance = ItemInstance.from_dict(_player.toolbar.top().to_dict())
		assert_int(kept.helpings_left()).is_equal(left)
	thrower.throw()
	assert_object(_player.toolbar.top()).is_null()


func test_strong_bait_keeps_a_crab_longer_than_a_fish() -> void:
	var likes: Appetite = load("res://data/appetites/crab.tres") as Appetite
	var fish: Temptation = likes.taste_for(load("res://data/items/herring.tres") as Item)
	var bait: Temptation = likes.taste_for(TIN.helping)
	assert_float(bait.seconds).is_greater(fish.seconds)
	var bees: Appetite = load("res://data/appetites/bees.tres") as Appetite
	assert_object(bees.taste_for(TIN.helping)).is_null()


func _start() -> void:
	_runner = scene_runner(BEACH)
	_crab = _runner.scene().get_node("Crab") as HungryCrab
	_player = _runner.find_child("Player") as Player3D
	await physics_ticks(_runner, 5)
