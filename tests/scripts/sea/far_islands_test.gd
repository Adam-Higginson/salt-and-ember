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
		assert_float(bounds.position.y).is_less_equal(-far.mist_depth + 0.01)
		# Nothing to land on or bump into.
		assert_int(island.find_children("*", "CollisionObject3D", true, false).size()).is_equal(0)


func test_every_edge_fades_out_into_the_haze() -> void:
	# From high up (the hero view, #276) the sea plane ends short of the
	# horizon, and an opaque foot under the waterline showed past it as a pale
	# box. Now nothing has a hard outline: the fringe over the skyline, the
	# bottom of the mist under the waterline and both ends are see-through.
	var far: FarIslands = _islands()
	for island: MeshInstance3D in far.islands():
		var arrays: Array = island.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var tops: Dictionary[float, float] = _tops(points)
		var half: float = island.get_aabb().size.x * 0.5
		for i: int in points.size():
			var point: Vector3 = points[i]
			var outline: bool = point.y < -0.01 or absf(point.x) > half - 0.01 \
					or is_equal_approx(point.y, tops[snappedf(point.x, 0.01)])
			if outline:
				assert_float(colours[i].a).override_failure_message("a hard edge at %s" % point) \
						.is_less_equal(0.001)
		# Under the skyline it's solid, so it reads as land, not glass.
		var middle: float = 0.0
		for i: int in points.size():
			if absf(points[i].x) < half * 0.5 and is_equal_approx(points[i].y, 0.0):
				middle = maxf(middle, colours[i].a)
		assert_float(middle).is_equal(1.0)


func test_their_skylines_have_no_sheer_drop() -> void:
	var far: FarIslands = _islands()
	for island: MeshInstance3D in far.islands():
		var points: PackedVector3Array = island.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var tops: Dictionary[float, float] = _tops(points)
		var along: Array[float] = []
		along.assign(tops.keys())
		along.sort()
		var steepest: float = 0.0
		for i: int in range(1, along.size()):
			var rise: float = absf(tops[along[i]] - tops[along[i - 1]])
			steepest = maxf(steepest, rise / (along[i] - along[i - 1]))
		# No steeper than about 60 degrees anywhere.
		assert_float(steepest).is_less(1.8)


# The highest point of the strip at each x (its fringe over the skyline).
func _tops(points: PackedVector3Array) -> Dictionary[float, float]:
	var tops: Dictionary[float, float] = {}
	for point: Vector3 in points:
		var key: float = snappedf(point.x, 0.01)
		var known: float = tops.get(key, -INF)
		tops[key] = maxf(known, point.y)
	return tops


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
