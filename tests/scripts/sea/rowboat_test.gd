extends GameTestSuite
## Tests for Rowboat: rowing ahead and astern, turning, gliding, riding the
## swell, a current taking the boat over, and the stroke keeping the rowing
## clip's time (#291).

const BOAT_SCENE: String = "res://scenes/prototype/intro/rowboat.tscn"
const SEA_SCENE: String = "res://scenes/prototype/weather/sea_surface.tscn"
const DUSK_SWELL: WaveSettings = preload("res://data/sea/dusk_swell.tres")


func test_rowing_ahead_moves_the_boat_forward() -> void:
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_up", 300)

	# The bow faces -Z. A stroke takes 2.7 seconds, and from a standstill it
	# takes a few to gather way: five seconds' rowing goes a couple of metres.
	assert_float(boat.position.z).is_less(-2.0)
	assert_float(absf(boat.position.x)).is_less(0.2)


func test_it_glides_on_after_you_stop_rowing() -> void:
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_up", 300)
	var speed_when_stopped: float = boat.velocity.length()
	var where_stopped: float = boat.position.z
	await physics_ticks(runner, 60)

	# Still moving ahead, but slowing.
	assert_float(boat.position.z).is_less(where_stopped - 0.5)
	assert_float(boat.velocity.length()).is_less(speed_when_stopped)
	assert_float(boat.velocity.length()).is_greater(0.0)


func test_backing_water_moves_it_astern() -> void:
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_down", 300)

	assert_float(boat.position.z).is_greater(0.5)


func test_turning_swings_the_bow_round() -> void:
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_right", 60)
	var to_starboard: float = boat.heading
	await walk(runner, "move_left", 120)

	# Turning right is clockwise from above: the heading goes down.
	assert_float(to_starboard).is_less(-0.3)
	assert_float(boat.heading).is_greater(to_starboard + 0.3)


func test_with_controls_off_the_stick_does_nothing() -> void:
	var boat: Rowboat = _boat_in_world()
	boat.controls_enabled = false
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_up", 60)

	assert_vector(boat.position).is_equal(Vector3.ZERO)
	assert_bool(boat.is_stroking()).is_false()


func test_capsizing_rolls_the_boat_over_on_top_of_the_swell() -> void:
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	await physics_ticks(runner, 3)
	# Level, its up is straight up.
	assert_float(boat.global_basis.y.dot(Vector3.UP)).is_greater(0.999)

	boat.capsize_roll = deg_to_rad(90.0)
	await physics_ticks(runner, 3)

	# On its side: its up is level, and the bow still points the same way.
	assert_float(absf(boat.global_basis.y.dot(Vector3.UP))).is_less(0.01)
	assert_float(boat.global_basis.z.dot(Vector3.BACK)).is_greater(0.99)


func test_letting_go_finishes_the_stroke_then_rests_the_oars() -> void:
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_up", 20)
	assert_bool(boat.is_stroking()).is_true()
	# Back round to where it rests: well within one more stroke.
	await physics_ticks(runner, roundi(boat.stroke.length * 60.0) + 10)

	assert_bool(boat.is_stroking()).is_false()
	assert_float(boat.stroke_time()).is_equal_approx(boat.stroke.rest, 0.0001)


func test_each_stroke_is_heard_once() -> void:
	var boat: Rowboat = _boat_in_world()
	var strokes: Array[int] = [0]
	boat.stroked.connect(func() -> void: strokes[0] += 1)
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	# From rest, the first catch is under a second away, then one a stroke:
	# two strokes and a second take in three.
	await walk(runner, "move_up", roundi((boat.stroke.length * 2.0 + 1.0) * 60.0))

	assert_int(strokes[0]).is_equal(3)


func test_the_blades_go_in_and_come_out_once_a_stroke() -> void:
	var boat: Rowboat = _boat_in_world()
	var events: Array[String] = []
	boat.blade_in.connect(func() -> void: events.append("in"))
	boat.blade_out.connect(func() -> void: events.append("out"))
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	# Two strokes and the third's drive, from rest.
	await walk(runner, "move_up", roundi((boat.stroke.length * 2.0 + 1.8) * 60.0))

	assert_array(events).is_equal(["in", "out", "in", "out", "in", "out"])


func test_the_boat_only_surges_while_the_blades_are_in() -> void:
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	var surged_out_of_the_water: int = 0
	var surged_in_it: int = 0

	await hold(runner, "move_up")
	for tick: int in roundi(boat.stroke.length * 2.0 * 60.0):
		var speed: float = -boat.velocity.y
		await physics_ticks(runner, 1)
		if -boat.velocity.y > speed + 0.0001:
			if boat.stroke.is_driving(boat.stroke_time()):
				surged_in_it += 1
			else:
				surged_out_of_the_water += 1
	await release(runner, "move_up")

	assert_int(surged_in_it).is_greater(20)
	# The tick the blades come out can still carry that tick's push.
	assert_int(surged_out_of_the_water).is_less_equal(2)


func test_the_oars_swing_exactly_with_the_stroke() -> void:
	var boat: Rowboat = _boat_in_world()
	var oar: Node3D = boat.get_node("OarStarboard") as Node3D
	var sweep: float = deg_to_rad(boat.oar_sweep_degrees)
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	await physics_ticks(runner, 1)

	for at: float in [0.0, 0.4, boat.stroke.finish, 1.5, boat.stroke.rest]:
		boat.set_stroke_time(at)
		# No easing behind it: the oar is where the stroke has it.
		# (Read back as angles from the oar's basis, to within a whisker.)
		assert_float(oar.rotation.y).is_equal_approx(boat.stroke.oar_angle(at, sweep), 0.001)
		assert_float(oar.rotation.z).is_equal_approx(-boat.stroke.oar_dip(at, sweep), 0.001)
	# Forward at the catch, back at the finish, about square at rest.
	boat.set_stroke_time(0.0)
	assert_float(oar.rotation.y).is_equal_approx(sweep, 0.01)
	boat.set_stroke_time(boat.stroke.finish)
	assert_float(oar.rotation.y).is_equal_approx(-sweep, 0.01)
	boat.set_stroke_time(boat.stroke.rest)
	assert_float(absf(oar.rotation.y)).is_less(deg_to_rad(2.0))


func test_at_full_takeover_the_current_carries_the_boat() -> void:
	# The water runs towards -X; the boat is pointing -Z and rowing hard.
	var current: SeaCurrent = _current(90.0, 3.0, 1.0)
	var boat: Rowboat = _boat_in_world(current)
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_up", 180)

	assert_float(boat.position.x).is_less(-6.0)
	# None of the rowing counted.
	assert_float(absf(boat.position.z)).is_less(0.5)


func test_at_full_takeover_the_oars_still_move() -> void:
	var boat: Rowboat = _boat_in_world(_current(90.0, 3.0, 1.0))
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await hold(runner, "move_up")
	await physics_ticks(runner, 20)

	assert_bool(boat.is_stroking()).is_true()
	assert_float(boat.stroke_time()).is_not_equal(boat.stroke.rest)
	await release(runner, "move_up")


func test_at_full_takeover_the_bow_swings_round_with_the_water() -> void:
	var boat: Rowboat = _boat_in_world(_current(90.0, 3.0, 1.0))
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await physics_ticks(runner, 600)

	# Running towards -X is a heading of a quarter turn.
	assert_float(boat.heading).is_equal_approx(PI / 2.0, 0.05)


func test_a_full_current_outruns_the_hardest_rowing() -> void:
	# Being swept away should feel like the sea taking over, so the current
	# at its full strength (as set up by default) must carry the boat clearly
	# faster than it can row itself.
	var boat: Rowboat = _boat_in_world()
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	await walk(runner, "move_up", 300)
	var cruising_from: float = boat.position.z
	await walk(runner, "move_up", 300)
	var cruising_speed: float = (cruising_from - boat.position.z) / 5.0

	var full_current: SeaCurrent = SeaCurrent.new()
	var current_speed: float = full_current.speed
	full_current.free()
	assert_float(current_speed).is_greater(cruising_speed * 1.15)


func test_the_current_takes_its_share_of_the_steering() -> void:
	var current: SeaCurrent = _current(0.0, 3.0, 0.0)
	var boat: Rowboat = _boat_in_world(current)

	assert_float(boat.own_share()).is_equal(1.0)
	current.takeover = 0.25
	assert_float(boat.own_share()).is_equal(0.75)
	current.takeover = 1.0
	assert_float(boat.own_share()).is_equal(0.0)


func test_half_taken_it_rows_less_far() -> void:
	var free_boat: Rowboat = _boat_in_world()
	var free_runner: GdUnitSceneRunner = scene_runner(free_boat.get_parent())
	await walk(free_runner, "move_up", 300)
	var free_distance: float = -free_boat.position.z

	# A current running across the boat's line, so it doesn't add to its way.
	var held_boat: Rowboat = _boat_in_world(_current(90.0, 0.0, 0.5))
	var held_runner: GdUnitSceneRunner = scene_runner(held_boat.get_parent())
	await walk(held_runner, "move_up", 300)

	assert_float(-held_boat.position.z).is_less(free_distance * 0.75)
	assert_float(-held_boat.position.z).is_greater(free_distance * 0.25)


func test_it_rides_on_the_sea() -> void:
	var boat: Rowboat = _boat_in_world(null, true)
	var sea: Sea = boat.get_parent().get_node("Sea") as Sea
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	for check: int in 4:
		await physics_ticks(runner, 30)
		assert_float(boat.global_position.y - boat.float_height).is_equal_approx(
				FloatOnSea.surface_height(sea, boat.global_position), 0.3)


func test_it_rides_the_peaked_dusk_swell() -> void:
	var boat: Rowboat = _boat_in_world(null, true)
	var sea: Sea = boat.get_parent().get_node("Sea") as Sea
	sea.settings = DUSK_SWELL
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	var limit: float = deg_to_rad(boat.max_tilt_degrees) + 0.001

	for check: int in 6:
		await physics_ticks(runner, 20)
		assert_float(boat.global_position.y - boat.float_height).is_equal_approx(
				FloatOnSea.surface_height(sea, boat.global_position), 0.3)
		assert_float(maxf(absf(boat.rotation.x), absf(boat.rotation.z))).is_less_equal(limit)


func test_it_never_tilts_past_its_limit() -> void:
	var boat: Rowboat = _boat_in_world(null, true)
	boat.max_tilt_degrees = 3.0
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	var limit: float = deg_to_rad(3.0) + 0.001
	var most: float = 0.0

	for tick: int in 120:
		await physics_ticks(runner, 1)
		most = maxf(most, maxf(absf(boat.rotation.x), absf(boat.rotation.z)))

	assert_float(most).is_less_equal(limit)
	# The night swell is rough enough to reach it.
	assert_float(most).is_greater(deg_to_rad(1.0))


func test_tilt_follows_the_heights_under_it() -> void:
	var half: Vector2 = Vector2(0.5, 1.5)
	var limit: float = deg_to_rad(30.0)

	var flat: Vector2 = Rowboat.tilt_from_heights(0.2, 0.2, 0.2, 0.2, half, limit)
	assert_vector(flat).is_equal(Vector2.ZERO)

	# The bow on a crest: it pitches up.
	var bow_up: Vector2 = Rowboat.tilt_from_heights(0.3, 0.0, 0.0, 0.0, half, limit)
	assert_float(bow_up.x).is_equal_approx(atan2(0.3, 3.0), 0.0001)
	assert_float(bow_up.y).is_equal(0.0)

	# The starboard side on a crest: it rolls to port, starboard side up.
	var starboard_up: Vector2 = Rowboat.tilt_from_heights(0.0, 0.0, 0.0, 0.2, half, limit)
	assert_float(starboard_up.y).is_equal_approx(atan2(0.2, 1.0), 0.0001)


func test_tilt_is_limited() -> void:
	var tilt: Vector2 = Rowboat.tilt_from_heights(5.0, -5.0, 5.0, -5.0, Vector2(0.5, 1.5), 0.1)

	assert_vector(tilt).is_equal(Vector2(0.1, -0.1))


func test_forward_and_starboard_are_square_to_each_other() -> void:
	var yaws: Array[float] = [0.0, 0.7, PI / 2.0, -2.0]
	for yaw: float in yaws:
		assert_float(Rowboat.forward_of(yaw).dot(Rowboat.right_of(yaw))).is_equal_approx(0.0, 0.0001)
	assert_vector(Rowboat.forward_of(0.0)).is_equal_approx(Vector2(0, -1), Vector2(0.0001, 0.0001))
	assert_vector(Rowboat.right_of(0.0)).is_equal_approx(Vector2(1, 0), Vector2(0.0001, 0.0001))


# A rowboat at the origin facing -Z, in a world freed after the test, with
# [param current] (if any) and a sea (if [param with_sea]) beside it.
func _boat_in_world(current: SeaCurrent = null, with_sea: bool = false) -> Rowboat:
	var world: Node3D = Node3D.new()
	auto_free(world)
	if current != null:
		world.add_child(current)
	if with_sea:
		var sea: Sea = (load(SEA_SCENE) as PackedScene).instantiate() as Sea
		sea.name = "Sea"
		world.add_child(sea)
	var boat: Rowboat = (load(BOAT_SCENE) as PackedScene).instantiate() as Rowboat
	boat.current = current
	world.add_child(boat)
	return boat


func _current(degrees: float, speed: float, takeover: float) -> SeaCurrent:
	var current: SeaCurrent = SeaCurrent.new()
	current.direction_degrees = degrees
	current.speed = speed
	current.takeover = takeover
	return current
