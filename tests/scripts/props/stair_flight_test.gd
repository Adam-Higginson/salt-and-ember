extends GameTestSuite
## Tests for [StairFlight]: it reads any even flight's steps from what's drawn,
## and the ones in the game still match the stairs they're on.

const CellarStairs = preload("res://scripts/night/cellar_stairs.gd")
const Cellar = preload("res://scripts/night/night_cellar.gd")
const NELLS_TREAD: String = "res://scenes/prototype/dressing/stair_step.tscn"


func test_it_measures_the_steps_and_stops_at_the_landing() -> void:
	var stairs: Node3D = Node3D.new()
	auto_free(stairs)
	add_child(stairs)
	_box(stairs, 0.0, 2.0, 0.0)
	for i: int in 6:
		_box(stairs, -1.0 - 0.3 * i, 0.3, 0.2 * (i + 1))
	# A landing, and then a bench on it that is no part of the stairs.
	_box(stairs, -2.8, 3.0, 1.4)
	_box(stairs, -4.0, 0.5, 1.8)
	var flight: StairFlight = StairFlight.new()
	stairs.add_child(flight)
	flight.position.z = -0.8
	assert_bool(flight.fit()).is_true()
	assert_float(flight.position.z).is_equal_approx(-1.0, 0.02)
	assert_int(flight.steps).is_equal(6)
	assert_float(flight.step_height).is_equal_approx(0.2, 0.005)
	assert_float(flight.step_depth).is_equal_approx(0.3, 0.005)
	assert_float(flight.first_height).is_equal_approx(0.2, 0.005)
	assert_float(flight.landing_height).is_equal_approx(1.4, 0.005)


# Three landings behind the house were a step short: the middle of the flight ran
# down the gap between two of their planks. A fourth was as high as what stood on it.
func test_a_landing_is_found_between_its_planks_and_under_what_stands_on_it() -> void:
	var stairs: Node3D = Node3D.new()
	auto_free(stairs)
	add_child(stairs)
	_box(stairs, 0.0, 2.0, 0.0)
	for i: int in 6:
		_box(stairs, -1.0 - 0.3 * i, 0.3, 0.2 * (i + 1))
	for side: float in [-1.0, 1.0]:
		_box(stairs, -2.8, 3.0, 1.3, side * 0.52)
	_box(stairs, -3.4, 2.4, 1.34)
	var flight: StairFlight = StairFlight.new()
	stairs.add_child(flight)
	flight.position.z = -1.0
	assert_bool(flight.fit()).is_true()
	assert_int(flight.steps).is_equal(6)
	assert_float(flight.landing_height).is_equal_approx(1.3, 0.005)


func test_it_holds_whoever_is_on_the_stairs_and_nobody_above_or_beside_them() -> void:
	var flight: StairFlight = StairFlight.new()
	auto_free(flight)
	add_child(flight)
	flight.rotation.y = 1.0
	flight.position = Vector3(3, 1, 2)
	var middle: Vector3 = Vector3(0, 0, -flight.run() * 0.5)
	middle.y = flight.line_at(middle)
	assert_object(StairFlight.at(get_tree(), flight.to_global(middle))).is_same(flight)
	for off: Vector3 in [Vector3.UP * 2.0, Vector3.DOWN * 1.0, Vector3.RIGHT * flight.width]:
		assert_object(StairFlight.at(get_tree(), flight.to_global(middle + off))).is_null()


func test_every_flight_in_the_game_matches_its_steps() -> void:
	var places: Array[String] = ["res://scenes/props/home/back_landing.tscn",
			"res://scenes/prototype/deck/upper_deck.tscn"]
	# Nell's treads are bought art, which not everyone has.
	if _has_real_art():
		places.append("res://scenes/prototype/intro/nells_kitchen.tscn")
	for path: String in places:
		var place: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		auto_free(place)
		place.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(place)
		var found: int = 0
		for node: Node in place.find_children("*", "Node3D", true, false):
			var flight: StairFlight = node as StairFlight
			if flight != null:
				found += 1
				_check(flight, path)
		assert_int(found).is_greater(0)
		remove_child(place)


func test_the_cellar_stairs_match_their_model() -> void:
	var stairs: CellarStairs = CellarStairs.new()
	auto_free(stairs)
	add_child(stairs)
	stairs.lay_treads()
	var flight: StairFlight = stairs.get_child(0) as StairFlight
	# Only where the model goes: fitting the whole night needs the cottage.
	var model: PackedScene = load("res://assets/placeholder/night/cellar.glb") as PackedScene
	var room: Node3D = model.instantiate() as Node3D
	room.position = Cellar.PLACE
	room.rotation.y = -PI * 0.5
	stairs.add_child(room)
	# The kitchen floor is a little above the top of the model.
	_check(flight, "the cellar", 0.045)


func test_ship_stairs_lay_their_own_treads() -> void:
	var stairs: Stairs = Stairs.new()
	auto_free(stairs)
	stairs.steps = 9
	add_child(stairs)
	for index: int in stairs.steps:
		var box: AABB = stairs.step_box(index)
		var on: Vector3 = stairs.to_global(Vector3(0.0, box.end.y, box.get_center().z))
		var flight: StairFlight = StairFlight.at(get_tree(), on)
		assert_object(flight).is_not_null()
		assert_float(flight.top_at(flight.to_local(on))).is_equal_approx(box.end.y, 0.001)


func _has_real_art() -> bool:
	for path: String in ResourceLoader.get_dependencies(NELLS_TREAD):
		if "third_party" in path and not ResourceLoader.exists(path.get_slice("::", 2)):
			return false
	return true


func _check(flight: StairFlight, path: String, slack: float = 0.03) -> void:
	var drawn: Dictionary[StringName, float] = flight.measure()
	var named: String = "%s in %s" % [flight.get_path(), path]
	assert_bool(drawn.is_empty()).override_failure_message("No steps at " + named).is_false()
	if drawn.is_empty():
		return
	assert_int(int(drawn[&"steps"])).override_failure_message(
			"%s has %d steps, not %d" % [named, int(drawn[&"steps"]), flight.steps]) \
			.is_equal(flight.steps)
	# No tread further out than would show, at the bottom or the top.
	var set_as: Dictionary[StringName, float] = {&"start": 0.0,
			&"first_height": flight.first_height, &"landing_height": flight.landing_height}
	for key: StringName in set_as:
		var set_to: float = set_as[key]
		assert_float(drawn[key]).override_failure_message("%s: %s is %.3f, not %.3f"
				% [named, key, drawn[key], set_to]).is_equal_approx(set_to, slack)
	assert_float(drawn[&"step_depth"] * flight.steps).is_equal_approx(flight.run(), 0.06)


func _box(into: Node3D, front: float, deep: float, top: float, across: float = 0.0) -> void:
	var piece: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.0, 0.1, deep)
	piece.mesh = box
	piece.position = Vector3(across, top - 0.05, front - deep * 0.5)
	into.add_child(piece)
