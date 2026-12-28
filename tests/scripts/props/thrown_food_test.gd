extends GameTestSuite
## Tests for thrown food on the test beach (#873): it moves as a real thing
## would, and only lies there to be eaten once it has stopped.

const HERRING: Item = preload("res://data/items/herring.tres")
const FROM: Vector3 = Vector3(100, 1.3, 0)

var _runner: GdUnitSceneRunner = null
var _world: Node3D = null


func test_it_flies_where_the_dots_said() -> void:
	await _start()
	var speed: Vector3 = ThrownFood.speed_to(FROM, FROM + Vector3(0, -1.3, -8), 0.6)
	var path: PackedVector3Array = ThrownFood.path(_world.get_world_3d(), FROM, speed)
	var food: ThrownFood = _throw(speed)

	await physics_ticks(_runner, 30)

	var nearest: float = INF
	for at: Vector3 in path:
		nearest = minf(nearest, at.distance_to(food.global_position))
	assert_float(nearest).is_less(0.15)
	assert_float(path[path.size() - 1].distance_to(FROM + Vector3(0, -1.3, -8))).is_less(0.3)


func test_a_wall_sends_it_back() -> void:
	await _start()
	_world.add_child(static_box(Vector3(6, 6, 0.4), FROM + Vector3(0, 0, -4)))
	var food: ThrownFood = _throw(Vector3(0, 3, -12))

	await _until_lying(food)

	assert_float(food.global_position.z).is_greater(FROM.z - 4.0)


func test_it_smells_and_can_be_picked_up_only_once_it_stops() -> void:
	await _start()
	var food: ThrownFood = _throw(Vector3(0, 3, -4))
	await physics_ticks(_runner, 10)
	assert_object(Smell.best_for(get_tree(), FROM)).is_null()

	await _until_lying(food)

	var smell: Smell = Smell.best_for(get_tree(), FROM)
	assert_object(smell).is_not_null()
	assert_bool(smell.lying).is_true()
	smell.take()
	await physics_ticks(_runner, 3)
	assert_bool(is_instance_valid(food)).is_false()


func test_it_falls_when_what_it_lies_on_goes() -> void:
	await _start()
	var shelf: StaticBody3D = static_box(Vector3(4, 1, 4), FROM + Vector3(0, -0.8, 0))
	_world.add_child(shelf)
	var food: ThrownFood = _throw(Vector3.ZERO)
	await _until_lying(food)
	var high: float = food.global_position.y

	shelf.free()
	food.sleeping = false
	await physics_ticks(_runner, 60)

	assert_float(food.global_position.y).is_less(high - 0.5)


func test_every_landing_type_first_touches_down_where_the_arc_said() -> void:
	await _start()
	# One of each way of landing, and a light one that the air slows.
	for id: String in ["herring", "onion", "bread", "lettuce", "firewood", "parsley"]:
		var what: ItemInstance = ItemInstance.new(load("res://data/items/%s.tres" % id) as Item)
		var speed: Vector3 = Vector3(0, 4, -7)
		var path: PackedVector3Array = ThrownFood.path(_world.get_world_3d(), FROM, speed, [],
				ThrownFood.FEEL.drag(what.item), ThrownFood.radius_of(_world, what))
		var food: ThrownFood = ThrownFood.throw(_world, FROM, speed, what)
		for i: int in 300:
			await physics_ticks(_runner, 1)
			if food.get_contact_count() > 0:
				break
		var miss: float = (food.global_position - path[path.size() - 1]).slide(Vector3.UP).length()
		assert_float(miss).override_failure_message("%s missed by %f" % [id, miss]).is_less(0.4)
		food.free()


func test_a_round_thing_rolls_further_than_a_limp_one() -> void:
	await _start()
	var onion: ItemInstance = ItemInstance.new(load("res://data/items/onion.tres") as Item)
	var round_one: ThrownFood = ThrownFood.throw(_world, FROM, Vector3(0, 3, -5), onion)
	var limp: ThrownFood = ThrownFood.throw(_world, FROM + Vector3(4, 0, 0), Vector3(0, 3, -5),
			ItemInstance.new(HERRING))

	await _until_lying(round_one)
	await _until_lying(limp)

	assert_float(round_one.global_position.z).is_less(limp.global_position.z - 0.8)


func _start() -> void:
	_world = Node3D.new()
	auto_free(_world)
	_runner = scene_runner(_world)
	_world.add_child(static_box(Vector3(60, 1, 60), Vector3(100, -0.5, 0)))
	await physics_ticks(_runner, 2)


func _throw(speed: Vector3) -> ThrownFood:
	return ThrownFood.throw(_world, FROM, speed, ItemInstance.new(HERRING))


func _until_lying(food: ThrownFood) -> void:
	for i: int in 500:
		if food.is_lying():
			return
		await physics_ticks(_runner, 1)
