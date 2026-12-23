extends GameTestSuite
## Tests for what distracts a creature (#873): its appetite decides, whatever
## kind of creature it is.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"

var _runner: GdUnitSceneRunner = null
var _crab: HungryCrab = null


func test_with_nothing_on_the_list_nothing_tempts_it() -> void:
	var fish: Smell = _lay(_food(&"fish", [Item.FoodKind.FISH]), Vector3(0, 0, 2))

	assert_object(Appetite.new().best(get_tree(), Vector3.ZERO, Vector3.INF)).is_null()
	assert_object(_likes([_kind(Item.FoodKind.FISH)]).best(get_tree(), Vector3.ZERO,
			Vector3.INF)).is_same(fish)


func test_it_takes_only_the_kinds_it_likes() -> void:
	var likes: Appetite = _likes([_kind(Item.FoodKind.SWEET)])

	assert_object(likes.taste_for(_food(&"cake", [Item.FoodKind.BREAD, Item.FoodKind.SWEET]))) \
			.is_not_null()
	assert_object(likes.taste_for(_food(&"fish", [Item.FoodKind.FISH]))).is_null()
	assert_object(likes.taste_for(_food(&"plate", []))).is_null()


func test_a_particular_food_counts_before_its_kind() -> void:
	var kipper: Item = _food(&"kipper", [Item.FoodKind.FISH])
	var hated: Temptation = Temptation.new()
	hated.food = kipper
	hated.pull = 0.0
	var likes: Appetite = _likes([_kind(Item.FoodKind.FISH), hated])

	assert_object(likes.taste_for(kipper)).is_null()
	assert_object(likes.taste_for(_food(&"cod", [Item.FoodKind.FISH]))).is_not_null()


func test_a_favourite_beats_nearer_food() -> void:
	var sweet: Temptation = _kind(Item.FoodKind.SWEET)
	sweet.pull = 3.0
	_lay(_food(&"fish", [Item.FoodKind.FISH]), Vector3(0, 0, 1))
	var honey: Smell = _lay(_food(&"honey", [Item.FoodKind.SWEET]), Vector3(0, 0, 6))

	assert_object(_likes([_kind(Item.FoodKind.FISH), sweet]).best(get_tree(), Vector3.ZERO,
			Vector3.INF)).is_same(honey)


func test_a_shy_creature_leaves_food_you_are_standing_by() -> void:
	var likes: Appetite = _likes([_kind(Item.FoodKind.FISH)])
	likes.shy_of_you = 3.0
	var fish: Smell = _lay(_food(&"fish", [Item.FoodKind.FISH]), Vector3.ZERO)

	assert_bool(likes.wants(fish, Vector3(0, 0, 2))).is_false()
	assert_bool(likes.wants(fish, Vector3(0, 0, 4))).is_true()


func test_it_turns_down_each_food_it_dislikes_once() -> void:
	var likes: Appetite = _likes([_kind(Item.FoodKind.FISH)])
	var spice: Smell = _lay(_food(&"spice", [Item.FoodKind.SPICY]), Vector3(0, 0, 3))
	var fish: Smell = _lay(_food(&"fish", [Item.FoodKind.FISH]), Vector3(0, 0, 2))
	spice.lying = true
	fish.lying = true
	var turned_down: Array[int] = []

	assert_object(likes.newly_refused(get_tree(), Vector3(0, 0, -40), turned_down)).is_null()
	assert_object(likes.newly_refused(get_tree(), Vector3.ZERO, turned_down)).is_same(spice)
	assert_object(likes.newly_refused(get_tree(), Vector3.ZERO, turned_down)).is_null()


func test_the_crab_eats_for_as_long_as_its_appetite_says() -> void:
	await _start_fed(0.5, false)
	assert_bool(_crab.is_eating()).is_true()

	await physics_ticks(_runner, 60)

	assert_bool(_crab.is_eating()).is_false()


func test_food_in_a_fight_works_only_on_a_creature_that_allows_it() -> void:
	await _start_fed(20.0, false, true)
	assert_bool(_crab.is_eating()).is_false()

	await _start_fed(20.0, true, true)
	assert_bool(_crab.is_eating()).is_true()


func _start_fed(seconds: float, in_a_fight: bool, fighting: bool = false) -> void:
	_runner = scene_runner(BEACH)
	var beach: TestBeach = _runner.scene() as TestBeach
	_crab = beach.crab
	var fish: Temptation = _kind(Item.FoodKind.FISH)
	fish.seconds = seconds
	_crab.appetite = _likes([fish])
	_crab.appetite.tempted_in_a_fight = in_a_fight
	await physics_ticks(_runner, 3)
	if fighting:
		beach.player.global_position = _crab.global_position + Vector3(0, 0.1, 4)
		_crab.mood = HungryCrab.Mood.FIGHTING
	Smell.lay(beach, _crab.global_position + Vector3(0, 0, 0.6),
			ItemInstance.new(TestBeach.HERRING))
	await physics_ticks(_runner, 20)


func _likes(what: Array[Temptation]) -> Appetite:
	var appetite: Appetite = Appetite.new()
	appetite.tempted_by = what
	return appetite


func _kind(kind: Item.FoodKind) -> Temptation:
	var temptation: Temptation = Temptation.new()
	temptation.kind = kind
	return temptation


func _food(id: StringName, kinds: Array[Item.FoodKind]) -> Item:
	var item: Item = Item.new()
	item.id = id
	item.food_kinds = kinds
	return item


func _lay(item: Item, at: Vector3) -> Smell:
	var holder: Node3D = Node3D.new()
	auto_free(holder)
	add_child(holder)
	holder.position = at
	return Smell.on(holder, ItemInstance.new(item))
