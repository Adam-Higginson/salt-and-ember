extends GameTestSuite
## Tests for FarIslands (#275): a few faint islands far out on the horizon,
## half-lost in home waters' haze, sunk at the foot, and never reachable.

const SCENE: String = "res://scenes/prototype/weather/far_islands.tscn"
const HOME_DUSK: Environment = preload("res://data/art/environments/home_dusk.tres")
## Nearer than this and they'd be inside home waters' own reach (its
## far_radius plus the fog closing in, 220 m) and look like somewhere to go.
const MIN_DISTANCE: float = 500.0
## The home waters camera's far plane: they must be drawn.
const CAMERA_FAR: float = 1200.0


func _islands(follow: bool = false) -> FarIslands:
	var far: FarIslands = (load(SCENE) as PackedScene).instantiate() as FarIslands
	far.follow_camera = follow
	add_child(far)
	auto_free(far)
	return far


## How much of the haze covers something [param metres] away at the
## water's height, as home waters' fog draws it (exponential fog).
func _haze_at(metres: float) -> float:
	return 1.0 - exp(-HOME_DUSK.fog_density * metres)


func _flat_distance(island: MeshInstance3D, from: Vector3) -> float:
	var at: Vector3 = island.global_position - from
	return Vector2(at.x, at.z).length()


func test_there_are_a_few_far_islands() -> void:
	var far: FarIslands = _islands()
	assert_int(far.islands().size()).is_between(3, 5)


func test_they_stand_far_out_and_are_drawn() -> void:
	var far: FarIslands = _islands()
	for island: MeshInstance3D in far.islands():
		var metres: float = _flat_distance(island, far.global_position)
		assert_float(metres).is_greater(MIN_DISTANCE)
		var half_width: float = island.get_aabb().size.x * 0.5
		assert_float(metres + half_width).is_less(CAMERA_FAR)


func test_they_are_half_lost_in_the_haze() -> void:
	var far: FarIslands = _islands()
	for island: MeshInstance3D in far.islands():
		var haze: float = _haze_at(_flat_distance(island, far.global_position))
		assert_float(haze).is_between(0.4, 0.85)


func test_each_is_low_with_its_foot_under_the_sea() -> void:
	var far: FarIslands = _islands()
	for island: MeshInstance3D in far.islands():
		var bounds: AABB = island.get_aabb()
		assert_float(far.height_of(island)).is_between(far.height_range.x * 0.5, far.height_range.y * 1.2)
		assert_float(bounds.position.y).is_less_equal(-far.foot_depth + 0.01)
		# Nothing to land on or bump into.
		assert_int(island.find_children("*", "CollisionObject3D", true, false).size()).is_equal(0)


func test_they_can_never_be_reached() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	var far: FarIslands = _islands(true)
	await get_tree().process_frame
	var before: Array[float] = []
	for island: MeshInstance3D in far.islands():
		before.append(_flat_distance(island, camera.global_position))
	# Row (well, jump) 300 m towards the first one: it's still as far away.
	var first: MeshInstance3D = far.islands()[0]
	var toward: Vector3 = (first.global_position - camera.global_position)
	toward.y = 0.0
	camera.global_position += toward.normalized() * 300.0
	await get_tree().process_frame
	var index: int = 0
	for island: MeshInstance3D in far.islands():
		assert_float(_flat_distance(island, camera.global_position)).is_equal_approx(before[index], 0.01)
		index += 1


func test_the_same_seed_gives_the_same_islands() -> void:
	var one: FarIslands = _islands()
	var two: FarIslands = _islands()
	var other: FarIslands = _islands()
	other.seed_value = 9
	other.build()
	for index: int in one.islands().size():
		var a: MeshInstance3D = one.islands()[index]
		var b: MeshInstance3D = two.islands()[index]
		var c: MeshInstance3D = other.islands()[index]
		assert_vector(a.position).is_equal_approx(b.position, Vector3.ONE * 0.001)
		assert_float(a.get_aabb().size.y).is_equal_approx(b.get_aabb().size.y, 0.001)
		assert_bool(a.get_aabb().is_equal_approx(c.get_aabb())).is_false()


func test_compass_bearings_point_the_right_way() -> void:
	assert_vector(FarIslands.direction_of(0.0)).is_equal_approx(Vector3.FORWARD, Vector3.ONE * 0.0001)
	assert_vector(FarIslands.direction_of(90.0)).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.0001)
	assert_vector(FarIslands.direction_of(180.0)).is_equal_approx(Vector3.BACK, Vector3.ONE * 0.0001)


func test_home_waters_has_them() -> void:
	var home: PackedScene = load("res://scenes/prototype/intro/home_waters.tscn") as PackedScene
	var state: SceneState = home.get_state()
	var found: bool = false
	for index: int in state.get_node_count():
		if state.get_node_name(index) == &"FarIslands":
			found = true
	assert_bool(found).is_true()
