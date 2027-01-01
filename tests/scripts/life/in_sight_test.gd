extends GameTestSuite
## Wildlife out of sight rests, and nothing the player can see or is near does (#1215).

const FAR: float = InSight.NEAR + 30.0
const STEP: float = 1.0 / 60.0
const NO_BOAT: Vector3 = Vector3(500.0, 0.0, 500.0)

var _camera: Camera3D
var _asker: Node3D


func before_test() -> void:
	_camera = auto_free(Camera3D.new())
	add_child(_camera)
	_camera.make_current()
	_asker = auto_free(Node3D.new())
	add_child(_asker)


func test_behind_the_camera_is_out_of_sight_and_in_front_is_not() -> void:
	assert_float(InSight.share(_asker, Vector3(0, 0, FAR), 1.0)).is_equal(0.0)
	assert_float(InSight.share(_asker, Vector3(0, 0, -FAR), 1.0)).is_greater(0.0)


func test_anything_near_counts_in_full_even_behind_you() -> void:
	assert_float(InSight.share(_asker, Vector3(0, 0, InSight.NEAR - 1.0), 1.0)).is_equal(INF)


func test_something_big_shows_when_only_its_edge_does() -> void:
	# Its middle is behind the camera and its edge reaches past it.
	assert_float(InSight.share(_asker, Vector3(0, 0, FAR), 4.0 * FAR)).is_equal(INF)


func test_farther_is_smaller_and_moves_less_often() -> void:
	var near: float = InSight.share(_asker, Vector3(0, 0, -FAR), 1.0)
	var far: float = InSight.share(_asker, Vector3(0, 0, -FAR * 6.0), 1.0)
	assert_float(far).is_less(near)
	assert_float(InSight.gap(far)).is_greater_equal(InSight.gap(near))
	assert_float(InSight.gap(INF)).is_equal(0.0)


func test_a_telescope_brings_it_back_to_full() -> void:
	_camera.fov = 4.0
	assert_float(InSight.gap(InSight.share(_asker, Vector3(0, 0, -FAR), 1.0))).is_equal(0.0)


func test_a_gull_out_of_sight_still_flies_its_round() -> void:
	var gull: Gull = auto_free(Gull.new())
	add_child(gull)
	var middle: Vector2 = Vector2(0.0, 150.0)
	gull.circle(middle, 12.0, 20.0, 0.0)
	var from: Vector3 = gull.position
	var wind: WindModel = WindModel.new()
	var travelled: float = 0.0
	for i: int in 600:
		gull.live(STEP, NO_BOAT, wind)
		travelled += gull.position.distance_to(from)
		from = gull.position
		assert_float(Vector2(from.x, from.z).distance_to(middle)).is_less(30.0)
	assert_float(travelled).is_greater(Gull.FLY_SPEED * 5.0)


func test_somebody_bone_dry_still_gets_wet_in_the_sea_and_the_rain() -> void:
	var body: Node3D = auto_free(Node3D.new())
	add_child(body)
	var soaking: Soaking = Soaking.new()
	body.add_child(soaking)
	soaking._process(STEP)
	assert_bool(soaking._is_dry()).is_true()
	soaking.wade(0.5)
	assert_bool(soaking._is_dry()).is_false()
	soaking.dipped = 0.0
	soaking._rain = 1.0
	soaking._under_roof = false
	assert_bool(soaking._is_dry()).is_false()


func test_a_thief_out_of_sight_still_steals_what_is_left_lying() -> void:
	var ground: Node3D = auto_free(Node3D.new())
	add_child(ground)
	var thief: ThiefGull = auto_free(ThiefGull.new())
	add_child(thief)
	thief.circle(Vector2(0.0, 150.0), 6.0, 8.0, 0.0)
	var tasty: Item = Item.new()
	tasty.food_kinds = [Item.FoodKind.FISH]
	var meal: Node3D = Node3D.new()
	ground.add_child(meal)
	meal.global_position = Vector3(3.0, 0.0, 150.0)
	var smell: Smell = Smell.on(meal, ItemInstance.new(tasty))
	smell.lying = true
	smell.age = 100.0
	var wind: WindModel = WindModel.new()
	for i: int in 1200:
		thief.live(STEP, NO_BOAT, wind)
		if thief.prize != null:
			break
	assert_object(thief.prize).is_not_null()


func test_something_silent_and_shadowless_rests_as_soon_as_it_leaves_the_picture() -> void:
	var behind: Vector3 = Vector3(0, 0, InSight.NEAR * 0.5)
	assert_float(InSight.share(_asker, behind, 0.2, 0.0)).is_equal(0.0)
	assert_float(InSight.share(_asker, -behind, 0.2, 0.0)).is_greater(0.0)


func test_a_lamp_hangs_still_behind_you_and_swings_once_you_turn_to_it() -> void:
	var swing: Swinging = auto_free(Swinging.new())
	swing.swing_degrees = 20.0
	swing.period = 2.0
	swing.position = Vector3(0, 0, FAR)
	add_child(swing)
	var hung: Vector3 = swing.rotation
	for i: int in 30:
		swing._physics_process(STEP)
	assert_vector(swing.rotation).is_equal(hung)
	_camera.rotation.y = PI
	# A cut is answered at the next frame.
	await get_tree().process_frame
	await get_tree().process_frame
	# In the very first tick, or it would be seen to jump.
	swing._physics_process(STEP)
	assert_float(swing.rotation.distance_to(swing.angle_at(swing._time))).is_less(0.001)
	assert_float(swing.rotation.distance_to(hung)).is_greater(0.01)


func test_an_empty_boat_behind_you_still_ends_up_on_the_water() -> void:
	var sea: Sea = auto_free((load("res://scenes/prototype/weather/sea_surface.tscn") as PackedScene) \
			.instantiate() as Sea)
	add_child(sea)
	sea.set_process(false)
	var boat: Rowboat = auto_free((load("res://scenes/prototype/intro/rowboat.tscn") as PackedScene) \
			.instantiate() as Rowboat)
	boat.controls_enabled = false
	boat.position = Vector3(0, 0, FAR * 2.0)
	add_child(boat)
	boat.ride()
	var level: float = boat.global_position.y
	boat.global_position.y = level + 3.0
	for i: int in 30:
		boat._physics_process(STEP)
	assert_float(boat.global_position.y).is_equal_approx(level, 0.01)


func test_water_running_far_off_is_left_alone_and_heard_again_when_you_come_back() -> void:
	var sound: WaterSound = auto_free(WaterSound.new())
	add_child(sound)
	var line: PackedVector3Array = [Vector3(0, 0, -5), Vector3(0, 0, 5)]
	sound.follow(line, [0.0, 0.0], 0.0)
	_camera.position = Vector3(0, 0, 4)
	sound._process(STEP)
	assert_vector(sound.global_position).is_equal(line[1])
	_camera.position = Vector3(0, 0, -300)
	sound._process(STEP)
	assert_vector(sound.global_position).is_equal(line[1])
	_camera.position = Vector3(0, 0, -6)
	sound._process(STEP)
	assert_vector(sound.global_position).is_equal(line[0])
