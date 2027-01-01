extends GameTestSuite
## People out of sight rest their bodies and nothing else (#1215), and are up again by the
## time they can be seen.

const ISLANDER: PackedScene = preload("res://scenes/prototype/people/islander_cast.tscn")
const FAR: float = UnseenPeople.NEAR + 20.0
const STEP: float = 0.1

var _rests: UnseenPeople
var _camera: Camera3D
var _person: Crewmate


func before_test() -> void:
	Game.dialogue.reset()
	_camera = auto_free(Camera3D.new())
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.position = Vector3(0.0, 1.5, 0.0)
	_camera.make_current()
	_person = auto_free(ISLANDER.instantiate())
	# Behind the camera, which looks along -Z.
	_person.position = Vector3(0.0, 0.0, FAR)
	add_child(_person)
	_rests = auto_free(UnseenPeople.new())
	add_child(_rests)
	_rests.set_process(false)


func test_a_body_out_of_sight_rests_and_wakes_in_the_frame_it_comes_into_view() -> void:
	_pass(UnseenPeople.SETTLED + 0.2)
	assert_bool(_rests.is_resting(_person)).is_true()
	assert_bool(_body_moves()).is_false()
	_camera.rotation.y = PI
	_rests._process(STEP)
	assert_bool(_rests.is_resting(_person)).is_false()
	assert_bool(_body_moves()).is_true()


func test_somebody_near_never_rests_even_out_of_view() -> void:
	_person.position.z = UnseenPeople.NEAR * 0.5
	_pass(3.0)
	assert_bool(_rests.is_resting(_person)).is_false()


func test_somebody_in_a_cutscene_never_rests() -> void:
	_pass(UnseenPeople.SETTLED + 0.2)
	_person.directed = true
	_rests._process(STEP)
	assert_bool(_rests.is_resting(_person)).is_false()
	assert_bool(_body_moves()).is_true()


func test_hands_picking_something_up_never_rest() -> void:
	var routine: Islander = _person.get_node(^"Routine") as Islander
	_pass(UnseenPeople.SETTLED + 0.2)
	routine._busy = true
	_rests._process(STEP)
	assert_bool(_rests.is_resting(_person)).is_false()
	routine._busy = false
	_pass(UnseenPeople.SETTLED + 0.2)
	assert_bool(_rests.is_resting(_person)).is_true()


func test_a_resting_body_stirs_to_keep_up() -> void:
	_pass(UnseenPeople.SETTLED + 0.2)
	var stirred: int = 0
	var still: int = 0
	for i: int in 40:
		_rests._process(STEP)
		if _body_moves():
			stirred += 1
		else:
			still += 1
	assert_int(stirred).is_greater(0)
	assert_int(still).is_greater(stirred)


func test_somebody_resting_dries_as_fast_as_anybody() -> void:
	var soaking: Soaking = (_person.get_node(^"Animator") as CrewAnimator).character.soaking
	_pass(UnseenPeople.SETTLED + 0.2)
	soaking.soaked = 1.0
	for i: int in ceili(24.0 / STEP):
		_rests._process(STEP)
		# Up, it goes on by itself, as the engine would have it.
		if soaking.can_process():
			soaking._process(STEP)
	_person.directed = true
	_rests._process(STEP)
	assert_float(soaking.soaked).is_equal_approx(1.0 - 24.0 / soaking.dry_seconds, 0.01)


func test_somebody_near_enough_for_their_prints_to_be_found_walks_in_full() -> void:
	_person.position.z = Treads.NEAR - 8.0
	_pass(UnseenPeople.SETTLED + 0.2)
	assert_bool(_rests.is_resting(_person)).is_true()
	_person.position.x += 0.1
	_rests._process(STEP)
	assert_bool(_rests.is_resting(_person)).is_false()


func test_going_into_a_house_and_out_again_leaves_nobody_frozen() -> void:
	var room: Node3D = auto_free(Node3D.new())
	room.position = Vector3(0.0, 0.0, -100.0)
	add_child(room)
	var house: IndoorRest = auto_free(IndoorRest.new())
	house.room = room
	add_child(house)
	house.set_process(false)
	var both: Callable = func(seconds: float) -> void:
		for i: int in ceili(seconds / STEP):
			_rests._process(STEP)
			house._process(STEP)
	# In, whether they were resting yet or not.
	for before: float in [0.3, UnseenPeople.SETTLED + 0.2]:
		both.call(before)
		_camera.position.z = -100.0
		both.call(2.0)
		assert_bool(_rests.is_resting(_person)).is_false()
		assert_bool(_body_moves()).is_false()
		_camera.position.z = 0.0
		both.call(UnseenPeople.SETTLED + 1.0)
		_camera.rotation.y = PI
		both.call(STEP)
		assert_bool(_body_moves()).is_true()
		_camera.rotation.y = 0.0


func test_their_walk_goes_on_while_the_body_rests() -> void:
	var walker: GroundWalker = _person.get_node(^"Walker") as GroundWalker
	_pass(UnseenPeople.SETTLED + 0.2)
	var from: Vector3 = _person.global_position
	assert_bool(walker.walk_to_point(from + Vector3(3.0, 0.0, 0.0))).is_true()
	for i: int in 60:
		await get_tree().physics_frame
	_rests._process(STEP)
	assert_bool(_rests.is_resting(_person)).is_true()
	assert_float(_person.global_position.x).is_greater(from.x + 0.3)


func test_freed_people_and_a_freed_keeper_leave_nobody_frozen() -> void:
	_pass(UnseenPeople.SETTLED + 0.2)
	assert_bool(_body_moves()).is_false()
	remove_child(_rests)
	assert_bool(_body_moves()).is_true()
	add_child(_rests)
	_pass(UnseenPeople.SETTLED + 0.2)
	_person.queue_free()
	await get_tree().process_frame
	_rests._process(STEP)


func test_a_hill_hides_what_is_behind_it_but_not_what_shows_over_it() -> void:
	# A ridge 10 m high across the way, between 20 and 30 m off.
	var land: Terrain3D = new_test_terrain(0.0, func(_x: float, z: float) -> float:
		return 10.0 if z > 20.0 and z < 30.0 else 0.0)
	var eye: Vector3 = Vector3(0.0, 2.0, 0.0)
	assert_bool(UnseenPeople.land_hides(land, eye, Vector3(0.0, 3.0, 50.0))).is_true()
	assert_bool(UnseenPeople.land_hides(land, eye, Vector3(0.0, 3.0, 12.0))).is_false()
	assert_bool(UnseenPeople.land_hides(land, eye, Vector3(0.0, 30.0, 50.0))).is_false()
	# From inside the hill (a cave), the ground overhead says nothing of the view out of it.
	assert_bool(UnseenPeople.land_hides(land, Vector3(0.0, 2.0, 25.0),
			Vector3(0.0, 3.0, 50.0))).is_false()


func _pass(seconds: float) -> void:
	for i: int in ceili(seconds / STEP):
		_rests._process(STEP)


func _body_moves() -> bool:
	return (_person.get_node(^"Model") as Node).can_process()
