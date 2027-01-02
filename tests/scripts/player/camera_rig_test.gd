extends GameTestSuite
## Tests for CameraRig: orbiting, pitch limits, following the player, the
## spring arm pulling in when something is in the way, zooming, and gliding
## to and from a camera zone's fixed shot.

const NEAR: Vector3 = Vector3(0.05, 0.05, 0.05)


func test_guide_only_assists_a_moving_player_and_respects_manual_orbit() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var start: float = rig.yaw
	rig.follow_heading(Vector3.RIGHT, 0.1)
	assert_float(rig.yaw).is_equal(start)
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 12)
	rig.follow_heading(Vector3.RIGHT, 0.1)
	assert_float(rig.yaw).is_not_equal(start)
	rig.orbit(25.0, 0.0)
	var chosen: float = rig.yaw
	rig.follow_heading(Vector3.RIGHT, 0.1)
	assert_float(rig.yaw).is_equal(chosen)
	runner.simulate_action_release("move_up")


func test_the_view_squares_up_to_a_doorway_and_the_stick_still_means_what_it_did() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var going: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, rig.yaw)
	var way: Vector3 = going.rotated(Vector3.UP, deg_to_rad(35.0))
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 12)
	rig.look_through(-way)
	await physics_ticks(runner, 40)
	# Whichever way the line was given, they look the way through it that they half were already.
	var looks: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, rig.yaw)
	assert_float(looks.angle_to(way)).is_less(0.05)
	assert_float(player.travel.normalized().angle_to(going)).is_less(0.05)
	rig.orbit(60.0, 0.0)
	var chosen: float = rig.yaw
	rig.look_through(way)
	await physics_ticks(runner, 10)
	assert_float(rig.yaw).is_equal_approx(chosen, 0.02)
	runner.simulate_action_release("move_up")


func test_sprint_opens_the_view_then_restores_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var start: float = rig.camera.fov
	runner.simulate_action_press("sprint")
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 30)
	assert_float(rig.camera.fov).is_greater(start + 1.0)
	assert_float(rig.global_position.z).is_less(player.global_position.z)
	runner.simulate_action_release("move_up")
	runner.simulate_action_release("sprint")
	await physics_ticks(runner, 55)
	assert_float(rig.camera.fov).is_equal_approx(start, 0.1)


func test_pitch_stops_at_its_limits() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	scene_runner(rig.get_parent().get_parent())

	rig.orbit(0.0, -500.0)
	assert_float(rad_to_deg(rig.pitch)).is_equal_approx(CameraRig.PITCH_MIN_DEGREES, 0.01)

	rig.orbit(0.0, 500.0)
	assert_float(rad_to_deg(rig.pitch)).is_equal_approx(CameraRig.PITCH_MAX_DEGREES, 0.01)


func test_orbit_turns_left_for_positive_yaw() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	scene_runner(rig.get_parent().get_parent())

	rig.orbit(30.0, 0.0)

	assert_float(rad_to_deg(rig.yaw)).is_equal_approx(30.0, 0.01)


func test_yaw_wraps_round_instead_of_growing() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	scene_runner(rig.get_parent().get_parent())

	rig.orbit(270.0, 0.0)

	assert_float(rad_to_deg(rig.yaw)).is_equal_approx(-90.0, 0.01)


func test_right_stick_right_turns_the_camera_right() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())

	await walk(runner, "camera_right", 20)

	# Turning right (clockwise seen from above) is a negative yaw.
	assert_float(rig.yaw).is_less(-0.1)


func test_right_stick_up_tilts_the_camera_up() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	var start: float = rig.pitch

	await walk(runner, "camera_up", 10)

	assert_float(rig.pitch).is_greater(start)


func test_follows_the_player() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	place_player_3d(runner, Vector3(5, 0, -3))

	await physics_ticks(runner, 5)

	var expected: Vector3 = player.global_position + Vector3.UP * rig.height
	assert_vector(rig.global_position).is_equal_approx(expected, Vector3(0.05, 0.05, 0.05))


func test_the_arm_is_full_length_in_open_space() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var arm: SpringArm3D = rig.get_node("Pitch/SpringArm3D") as SpringArm3D
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())

	await physics_ticks(runner, 5)

	assert_float(arm.get_hit_length()).is_equal_approx(arm.spring_length, 0.01)


func test_the_wheel_zooms_out_and_in() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	var start: float = rig.zoom

	await press(runner, "zoom_out")
	assert_float(rig.zoom).is_equal_approx(start + rig.zoom_step, 0.001)

	await press(runner, "zoom_in")
	await press(runner, "zoom_in")
	assert_float(rig.zoom).is_equal_approx(start - rig.zoom_step, 0.001)


func test_a_controller_steps_out_through_the_zooms_and_back_to_the_nearest() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	rig.zoom = rig.zoom_stops[0]

	await press(runner, "camera_zoom")
	assert_float(rig.zoom).is_greater(rig.zoom_stops[0])

	rig.zoom = rig.zoom_max
	await press(runner, "camera_zoom")
	assert_float(rig.zoom).is_equal_approx(rig.zoom_stops[0], 0.001)


func test_zoom_stays_within_its_limits() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	scene_runner(rig.get_parent().get_parent())

	rig.zoom = 100.0
	assert_float(rig.zoom).is_equal(rig.zoom_max)
	rig.zoom = -3.0
	assert_float(rig.zoom).is_equal(rig.zoom_min)


func test_the_arm_eases_to_the_zoom() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var arm: SpringArm3D = rig.get_node("Pitch/SpringArm3D") as SpringArm3D
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())

	rig.zoom = rig.zoom_max
	await physics_ticks(runner, 60)

	assert_float(arm.spring_length).is_equal_approx(rig.zoom_max, 0.05)


func test_the_view_turns_with_a_turning_ship() -> void:
	# A tight loop sailed fast, so the ship turns a long way in two seconds.
	var rig_nodes: Array[Node3D] = new_moored_ship_with_player(Vector3(0, 5.35, 11))
	var ship: Ship = rig_nodes[0] as Ship
	var player: Player3D = rig_nodes[1] as Player3D
	var k: float = 0.5523 * 15.0
	var loop: Curve3D = Curve3D.new()
	loop.add_point(Vector3.ZERO, Vector3(0, 0, k), Vector3(0, 0, -k))
	loop.add_point(Vector3(-15, 0, -15), Vector3(k, 0, 0), Vector3(-k, 0, 0))
	loop.add_point(Vector3(-30, 0, 0), Vector3(0, 0, -k), Vector3(0, 0, k))
	loop.add_point(Vector3(-15, 0, 15), Vector3(-k, 0, 0), Vector3(k, 0, 0))
	loop.add_point(Vector3.ZERO, Vector3(0, 0, k), Vector3(0, 0, -k))
	ship.route.curve = loop
	ship.loop_route = true
	ship.speed = 10.0
	var rig: CameraRig = _rig_of(player)
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())
	await physics_ticks(runner, 10)
	var before: float = angle_difference(CameraRig.yaw_of(ship.global_basis), rig.yaw)

	ship.set_sail()
	await physics_ticks(runner, 120)
	await get_tree().process_frame

	var turned: float = absf(angle_difference(CameraRig.yaw_of(ship.global_basis), 0.0))
	assert_float(turned).is_greater(0.5)
	var after: float = angle_difference(CameraRig.yaw_of(ship.global_basis), rig.yaw)
	# The view kept its angle to the deck (within a few degrees).
	assert_float(absf(angle_difference(before, after))).is_less(deg_to_rad(5.0))


func test_the_arm_pulls_in_when_something_is_in_the_way() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var arm: SpringArm3D = rig.get_node("Pitch/SpringArm3D") as SpringArm3D
	# A wall 2 m behind the player, between it and the camera (which sits
	# behind along +Z at yaw 0).
	var wall: StaticBody3D = static_box(Vector3(10, 10, 0.5), Vector3(0, 2, 2))
	player.get_parent().add_child(wall)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await physics_ticks(runner, 5)

	assert_float(arm.get_hit_length()).is_less(2.5)


func test_the_arm_stops_at_a_thick_trunk_only_while_asked_to() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var arm: SpringArm3D = rig.get_node("Pitch/SpringArm3D") as SpringArm3D
	var trunk: StaticBody3D = static_box(Vector3(10, 10, 0.5), Vector3(0, 2, 1))
	trunk.collision_layer = TreePlanter.LENS_LAYER
	player.get_parent().add_child(trunk)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	assert_float(arm.get_hit_length()).is_greater(1.5)

	rig.stop_at_trunks(true)
	await physics_ticks(runner, 5)
	assert_float(arm.get_hit_length()).is_less(1.0)

	rig.stop_at_trunks(false)
	await physics_ticks(runner, 5)
	assert_float(arm.get_hit_length()).is_greater(1.5)


func test_running_up_to_a_wall_never_flips_the_arm_out_through_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var arm: SpringArm3D = rig.get_node("Pitch/SpringArm3D") as SpringArm3D
	# Run at the camera, at a wall behind it: as you stop, the look-ahead is
	# still leaning the arm's pivot into the wall.
	var face: float = 2.5
	player.get_parent().add_child(static_box(Vector3(30, 8, 0.3), Vector3(0, 4, face + 0.15)))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 10)
	var longest: float = 0.0
	var at_wall: int = 0

	runner.simulate_action_press("move_down")
	for i: int in 90:
		await physics_ticks(runner, 1)
		if player.global_position.z > face - 0.5:
			at_wall += 1
			longest = maxf(longest, arm.get_hit_length())
	runner.simulate_action_release("move_down")

	assert_int(at_wall).is_greater(20)
	assert_float(longest).is_less(0.8)


func test_the_lantern_spirit_goes_before_he_can_cross_the_lens() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var spirit: LanternSpirit = player.get_node("LanternSpirit") as LanternSpirit
	var spot: Marker3D = Marker3D.new()
	player.get_parent().add_child(spot)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 10)
	var mesh: GeometryInstance3D = spirit.get_node("Body").find_children("*",
			"GeometryInstance3D", true, false)[0] as GeometryInstance3D
	var own: float = mesh.transparency

	spot.global_position = _camera_of(rig).global_position
	spirit.hold_at(spot, true)
	await physics_ticks(runner, 20)
	assert_float(mesh.transparency).is_equal(1.0)

	spot.global_position += Vector3(4, 0, 0)
	spirit.hold_at(spot, true)
	await physics_ticks(runner, 20)
	assert_float(mesh.transparency).is_equal(own)


# --- Camera zones -------------------------------------------------------------

func test_glides_to_the_shot_in_a_zone() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var zone: CameraZone = _add_far_zone(rig)
	rig.blend_seconds = 0.2
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	await physics_ticks(runner, 2)

	rig.enter_zone(zone)
	await physics_ticks(runner, 30)

	assert_float(rig.blend).is_equal(1.0)
	assert_vector(_camera_of(rig).global_position).is_equal_approx(
			zone.shot.global_position, NEAR)
	assert_float(CameraRig.yaw_of(_camera_of(rig).global_basis)).is_equal_approx(
			PI / 2.0, 0.01)


func test_glides_back_to_the_free_camera_after_leaving() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var zone: CameraZone = _add_far_zone(rig)
	rig.blend_seconds = 0.2
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	rig.enter_zone(zone)
	await physics_ticks(runner, 30)

	rig.leave_zone(zone)
	await physics_ticks(runner, 30)

	assert_object(rig.active_zone).is_null()
	assert_float(rig.blend).is_equal(0.0)
	var free_spot: Marker3D = rig.get_node("Pitch/SpringArm3D/FreeSpot") as Marker3D
	assert_vector(_camera_of(rig).global_position).is_equal_approx(
			free_spot.global_position, NEAR)


func test_leaving_half_way_glides_back_from_there() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var zone: CameraZone = _add_far_zone(rig)
	rig.blend_seconds = 2.0
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	rig.enter_zone(zone)
	await physics_ticks(runner, 30)
	var part_way: float = rig.blend
	assert_float(part_way).is_between(0.05, 0.95)

	rig.leave_zone(zone)
	await physics_ticks(runner, 5)

	# Heading back down from where it was, not jumping to either end.
	assert_float(rig.blend).is_less(part_way)
	assert_float(rig.blend).is_greater(0.0)


func test_leaving_an_inner_zone_returns_to_the_outer_one() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var outer: CameraZone = _add_far_zone(rig)
	var inner: CameraZone = _add_far_zone(rig)
	scene_runner(rig.get_parent().get_parent())

	rig.enter_zone(outer)
	rig.enter_zone(inner)
	assert_object(rig.active_zone).is_same(inner)

	rig.leave_zone(inner)
	assert_object(rig.active_zone).is_same(outer)

	rig.leave_zone(outer)
	assert_object(rig.active_zone).is_null()


func test_the_camera_cant_be_turned_in_a_zone() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	rig.enter_zone(_add_far_zone(rig))

	await walk(runner, "camera_right", 20)

	assert_float(rig.yaw).is_equal(0.0)


func test_view_yaw_is_the_free_yaw_outside_zones() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())

	rig.yaw = 1.0
	await physics_ticks(runner, 2)

	assert_float(rig.view_yaw).is_equal_approx(1.0, 0.001)


func test_view_yaw_is_the_shot_yaw_in_a_zone() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var zone: CameraZone = _add_far_zone(rig)
	rig.blend_seconds = 0.0
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	rig.yaw = 1.0

	rig.enter_zone(zone)
	await physics_ticks(runner, 2)

	assert_float(rig.view_yaw).is_equal_approx(PI / 2.0, 0.001)


func test_yaw_of_reads_the_turn_and_ignores_tilt() -> void:
	assert_float(CameraRig.yaw_of(Basis.IDENTITY)).is_equal_approx(0.0, 0.001)
	assert_float(CameraRig.yaw_of(Basis(Vector3.UP, 1.0))).is_equal_approx(1.0, 0.001)
	# Turned 1 radian, then tilted 30° down.
	var tilted: Basis = Basis.from_euler(Vector3(deg_to_rad(-30.0), 1.0, 0.0))
	assert_float(CameraRig.yaw_of(tilted)).is_equal_approx(1.0, 0.001)
	# Looking straight down with the top of the view towards -X: the same
	# yaw as looking along -X, a quarter turn left.
	var down: Basis = Basis.looking_at(Vector3.DOWN, Vector3.LEFT)
	assert_float(CameraRig.yaw_of(down)).is_equal_approx(PI / 2.0, 0.001)


func test_blend_curve_runs_from_free_to_the_shot() -> void:
	assert_float(CameraRig.blend_curve(0.0)).is_equal_approx(0.0, 0.001)
	assert_float(CameraRig.blend_curve(1.0)).is_equal_approx(1.0, 0.001)
	# Always moving towards the shot, never back.
	var last: float = 0.0
	for i: int in range(1, 11):
		var now: float = CameraRig.blend_curve(i / 10.0)
		assert_float(now).is_greater_equal(last)
		last = now


# --- Lock-on -------------------------------------------------------------------

func test_yaw_along_a_direction_looks_that_way() -> void:
	assert_float(CameraRig.yaw_along(Vector3.FORWARD)).is_equal_approx(0.0, 0.001)
	assert_float(CameraRig.yaw_along(Vector3.LEFT)).is_equal_approx(PI / 2.0, 0.001)
	assert_float(CameraRig.yaw_along(Vector3.RIGHT)).is_equal_approx(-PI / 2.0, 0.001)
	# Any up or down in it is ignored.
	assert_float(CameraRig.yaw_along(Vector3(-1, 5, 0))).is_equal_approx(PI / 2.0, 0.001)


func test_look_along_turns_the_camera_at_once() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	scene_runner(rig.get_parent().get_parent())

	rig.look_along(Vector3.LEFT)
	assert_float(rig.yaw).is_equal_approx(PI / 2.0, 0.001)

	# No direction to look along: nothing changes.
	rig.look_along(Vector3.UP)
	assert_float(rig.yaw).is_equal_approx(PI / 2.0, 0.001)


func test_a_locked_camera_ignores_the_mouse() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var target: Node3D = Node3D.new()
	target.position = Vector3(0, 0, -4)
	player.get_parent().add_child(target)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	rig.look_target = target
	await physics_ticks(runner, 60)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(200, 0)

	rig._unhandled_input(motion)
	await physics_ticks(runner, 2)

	assert_bool(rig.is_locked()).is_true()
	assert_float(rig.yaw).is_equal_approx(deg_to_rad(rig.lock_side_degrees), 0.02)


func test_a_fixed_shot_wins_over_lock_on() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var zone: CameraZone = _add_far_zone(rig)
	var target: Node3D = Node3D.new()
	target.position = Vector3(4, 0, 0)
	player.get_parent().add_child(target)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	rig.enter_zone(zone)
	rig.look_target = target
	await physics_ticks(runner, 60)

	# The free camera underneath hasn't swung round to the target.
	assert_float(rig.yaw).is_equal_approx(0.0, 0.01)


func test_the_camera_sits_close_at_a_kid_s_shoulders() -> void:
	# The player's own scene: set for a kid (#278).
	var player: Node = (load("res://scenes/prototype/player.tscn") as PackedScene).instantiate()
	auto_free(player)
	var rig: CameraRig = player.get_node("CameraRig") as CameraRig
	var arm: SpringArm3D = player.get_node("CameraRig/Pitch/SpringArm3D") as SpringArm3D

	assert_float(rig.height / PlayerLook.HEIGHT).is_between(0.78, 0.88)
	assert_float(arm.spring_length).is_equal_approx(2.0, 0.001)


func test_the_fade_runs_from_solid_to_gone_between_its_two_distances() -> void:
	assert_float(CameraRig.fade_amount(2.0, 1.0, 0.5)).is_equal(0.0)
	assert_float(CameraRig.fade_amount(1.0, 1.0, 0.5)).is_equal(0.0)
	assert_float(CameraRig.fade_amount(0.75, 1.0, 0.5)).is_equal_approx(0.5, 0.001)
	assert_float(CameraRig.fade_amount(0.5, 1.0, 0.5)).is_equal(1.0)
	assert_float(CameraRig.fade_amount(0.0, 1.0, 0.5)).is_equal(1.0)
	# A start no further than the end is a plain cut.
	assert_float(CameraRig.fade_amount(0.4, 0.0, 0.0)).is_equal(0.0)


func test_the_least_lift_that_is_long_enough_wins() -> void:
	var lengths: Array[float] = [0.2, 0.9, 1.6, 2.0]
	assert_int(CameraRig.first_clear(lengths, 1.2, 1.0)).is_equal(2)
	assert_int(CameraRig.first_clear(lengths, 0.1, 1.0)).is_equal(0)
	# None long enough: the longest, if it gets the camera clear of the fade.
	assert_int(CameraRig.first_clear(lengths, 5.0, 1.0)).is_equal(3)
	# Not even that: stay level rather than swing up for nothing.
	var cramped: Array[float] = [0.2, 0.4, 0.6]
	assert_int(CameraRig.first_clear(cramped, 1.2, 1.0)).is_equal(0)


# Where the arm is long enough the camera must be exactly what it was before
# #467. Each view is taken twice, with the lift and fade switched off and on,
# at several tilts and zooms, up to looking up where the floor clips the arm.
func test_where_the_arm_is_long_enough_the_camera_is_exactly_as_it_was() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var comfort: float = rig.lift_comfort
	for view: Vector2 in [Vector2(-12, 2.0), Vector2(-70, 9.0), Vector2(-30, 1.2),
			Vector2(0, 5.0), Vector2(15, 9.0)]:
		var seen: Array[Transform3D] = []
		for on: bool in [false, true]:
			rig.lift_comfort = comfort if on else 0.0
			rig.pitch = deg_to_rad(view.x)
			rig.zoom = view.y
			await physics_ticks(runner, 60)
			seen.append(_camera_of(rig).global_transform)

		assert_float(rig.lift).is_equal(0.0)
		assert_vector(seen[1].origin).is_equal_approx(seen[0].origin, NEAR * 0.02)
		assert_vector(seen[1].basis.z).is_equal_approx(seen[0].basis.z, NEAR * 0.02)
		assert_float(_body_of(player).transparency).is_equal(0.0)


func test_looking_right_down_with_a_wall_behind_never_rolls_the_camera_over() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	player.get_parent().add_child(static_box(Vector3(6, 8, 0.2), Vector3(0, 4, 0.55)))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	rig.pitch = deg_to_rad(CameraRig.PITCH_MIN_DEGREES)

	await physics_ticks(runner, 40)

	assert_float(rad_to_deg(rig.pitch - rig.lift)) \
			.is_greater_equal(CameraRig.PITCH_MIN_DEGREES - 0.01)
	assert_float(_camera_of(rig).global_basis.y.y).is_greater(0.0)


func test_a_low_wall_behind_makes_the_camera_rise_over_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	player.get_parent().add_child(static_box(Vector3(6, 1.5, 0.2), Vector3(0, 0.75, 0.7)))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)

	assert_float(rig.lift).is_greater(0.1)
	var head: Vector3 = rig.global_position
	assert_float(_camera_of(rig).global_position.distance_to(head)) \
			.is_greater_equal(rig.lift_comfort - 0.05)
	assert_float(_camera_of(rig).global_position.y).is_greater(1.5)
	assert_float(_body_of(player).transparency).is_equal(0.0)


func test_a_wall_hard_against_your_back_fades_you_and_gives_you_back() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var wall: StaticBody3D = static_box(Vector3(6, 8, 0.2), Vector3(0, 4, 0.55))
	player.get_parent().add_child(wall)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)

	assert_float(_camera_of(rig).global_position.distance_to(rig.global_position)) \
			.is_less(rig.fade_start)
	assert_float(_body_of(player).transparency).is_greater(0.0)

	wall.free()
	await physics_ticks(runner, 30)

	assert_float(_body_of(player).transparency).is_equal(0.0)


func test_a_rig_that_cuts_aside_never_shows_half_a_player() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	rig.cuts_aside = true
	var wall: StaticBody3D = static_box(Vector3(6, 8, 0.2), Vector3(0, 4, 0.55))
	player.get_parent().add_child(wall)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var was_gone: bool = false
	for tick: int in 70:
		if tick == 40:
			wall.free()
		await physics_ticks(runner, 1)
		var amount: float = _body_of(player).transparency
		was_gone = was_gone or amount == 1.0
		assert_bool(amount == 0.0 or amount == 1.0) \
				.override_failure_message("half gone, %.2f, on tick %d" % [amount, tick]).is_true()

	assert_bool(was_gone).is_true()
	assert_float(_body_of(player).transparency).is_equal(0.0)


func test_first_person_clears_the_body_and_restores_it_after_reading() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var eyes: Marker3D = Marker3D.new()
	player.add_child(eyes)
	eyes.position.y = PlayerLook.HEIGHT - 0.15
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 10)
	rig.hold_shot(eyes, false, true)
	await physics_ticks(runner, 45)
	assert_float(_body_of(player).transparency).is_equal(1.0)
	rig.release_shot()
	await physics_ticks(runner, 45)
	assert_float(_body_of(player).transparency).is_equal(0.0)


func test_someone_standing_behind_you_is_no_wall() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var person: Crewmate = _person_at(player, Vector3(0, 0, 1.0))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await physics_ticks(runner, 40)

	var arm: SpringArm3D = rig.get_node("Pitch/SpringArm3D") as SpringArm3D
	assert_float(arm.get_hit_length()).is_equal_approx(arm.spring_length, 0.01)
	assert_float(rig.lift).is_equal(0.0)
	assert_float(_body_of(player).transparency).is_equal(0.0)
	assert_object(person).is_not_null()


func test_someone_between_you_and_the_camera_steps_out_of_the_picture() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var person: Crewmate = _person_at(player, Vector3(0, 0, 0.8))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)
	var mesh: MeshInstance3D = person.get_node("Model").find_children("*", "MeshInstance3D",
			true, false)[0] as MeshInstance3D

	assert_float(mesh.transparency).is_equal(1.0)

	# Turned round, they're beyond you, not in the way.
	rig.yaw = PI
	await physics_ticks(runner, 10)

	assert_float(mesh.transparency).is_equal(0.0)


func test_a_person_the_camera_is_inside_fades_and_comes_back() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	# The free camera sits about 2 m behind at these settings.
	var person: Crewmate = _person_at(player, Vector3(0, 0, 1.95))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)
	var meshes: Array[Node] = person.get_node("Model").find_children("*", "MeshInstance3D",
			true, false)

	assert_array(meshes).is_not_empty()
	assert_float((meshes[0] as MeshInstance3D).transparency).is_greater(0.5)

	rig.yaw = PI
	await physics_ticks(runner, 10)

	assert_float((meshes[0] as MeshInstance3D).transparency).is_equal(0.0)


func test_tilting_down_while_raised_never_rolls_the_camera_over() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	player.get_parent().add_child(static_box(Vector3(6, 1.5, 0.2), Vector3(0, 0.75, 0.7)))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)
	assert_float(rig.lift).is_greater(0.1)

	rig.orbit(0.0, -500.0)
	await physics_ticks(runner, 2)

	assert_float(rad_to_deg(rig.pitch - rig.lift)) \
			.is_greater_equal(CameraRig.PITCH_MIN_DEGREES - 0.01)


func test_locked_on_the_camera_is_never_lifted_or_faded() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	player.get_parent().add_child(static_box(Vector3(6, 8, 0.2), Vector3(0, 4, 0.55)))
	var target: Marker3D = Marker3D.new()
	target.position = Vector3(0, 1, -4)
	player.get_parent().add_child(target)
	rig.look_target = target
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await physics_ticks(runner, 40)

	assert_float(rig.lift).is_equal(0.0)
	assert_float(_body_of(player).transparency).is_equal(0.0)


func test_a_low_bank_can_hide_the_player_even_with_the_arm_clear() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var shore: ShoreGuard = ShoreGuard.new()
	player.get_parent().add_child(shore)
	player.shore = shore
	var bank: StaticBody3D = static_box(Vector3(4, 1.05, 0.2), Vector3(0, 0.525, 0.9))
	player.get_parent().add_child(bank)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	rig.pitch = 0.0
	await physics_ticks(runner, 40)
	assert_float(rig.lift).is_greater(0.1)
	assert_float(rig.pitch).is_equal(0.0)
	rig.orbit(180.0, 0.0)
	await physics_ticks(runner, 120)
	assert_float(rig.lift).is_less(0.1)


func test_under_a_roof_the_camera_never_rises() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	player.get_parent().add_child(static_box(Vector3(6, 1.5, 0.2), Vector3(0, 0.75, 0.7)))
	player.get_parent().add_child(static_box(Vector3(6, 0.2, 6), Vector3(0, 2.8, 0)))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await physics_ticks(runner, 40)

	assert_float(rig.lift).is_equal(0.0)


func test_nothing_is_faded_while_another_camera_is_on_screen() -> void:
	var player: Player3D = new_player_3d_on_floor()
	player.get_parent().add_child(static_box(Vector3(6, 8, 0.2), Vector3(0, 4, 0.55)))
	var other: Camera3D = Camera3D.new()
	player.get_parent().add_child(other)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)
	assert_float(_body_of(player).transparency).is_greater(0.0)

	other.make_current()
	await physics_ticks(runner, 3)

	assert_float(_body_of(player).transparency).is_equal(0.0)


func test_switching_the_player_off_gives_back_what_was_faded() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var person: Crewmate = _person_at(player, Vector3(0, 0, 0.8))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)
	var mesh: MeshInstance3D = person.get_node("Model").find_children("*", "MeshInstance3D",
			true, false)[0] as MeshInstance3D
	assert_float(mesh.transparency).is_greater(0.0)

	player.process_mode = Node.PROCESS_MODE_DISABLED

	assert_float(mesh.transparency).is_equal(0.0)
	assert_object(rig).is_not_null()


func test_the_lift_settles_back_slowly_once_clear() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var wall: StaticBody3D = static_box(Vector3(6, 1.5, 0.2), Vector3(0, 0.75, 0.7))
	player.get_parent().add_child(wall)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 40)
	var raised: float = rig.lift

	wall.free()
	await physics_ticks(runner, 6)

	# Still most of the way up: a stair's next ledge doesn't bob the view.
	assert_float(rig.lift).is_greater(raised * 0.75)
	assert_float(rig.lift).is_less(raised)


func test_a_cutscene_shot_never_fades_the_player() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	player.get_parent().add_child(static_box(Vector3(6, 8, 0.2), Vector3(0, 4, 0.55)))
	var shot: Marker3D = Marker3D.new()
	shot.position = Vector3(0, 1.5, -0.4)
	player.get_parent().add_child(shot)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	rig.hold_shot(shot, true)
	await physics_ticks(runner, 40)

	assert_float(_body_of(player).transparency).is_equal(0.0)


# --- A shot's own lens settings ----------------------------------------------

func test_a_held_camera_shot_lends_the_rig_its_attributes() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var shot: Camera3D = _add_shot_camera(rig)
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	await physics_ticks(runner, 2)

	rig.hold_shot(shot, true)
	await physics_ticks(runner, 2)

	# Depth of field lives on the attributes, so a shot that sets them has to
	# have them reach the camera that is actually drawing.
	assert_object(_camera_of(rig).attributes).is_same(shot.attributes)


func test_the_rig_takes_its_own_attributes_back_when_the_shot_ends() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var shot: Camera3D = _add_shot_camera(rig)
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	var own: CameraAttributes = _camera_of(rig).attributes
	rig.hold_shot(shot, true)
	await physics_ticks(runner, 2)

	rig.release_shot(true)
	await physics_ticks(runner, 2)

	assert_object(_camera_of(rig).attributes).is_same(own)


func test_a_shot_without_attributes_leaves_the_rigs_own_alone() -> void:
	var rig: CameraRig = _rig_of(new_player_3d_on_floor())
	var shot: Camera3D = _add_shot_camera(rig)
	shot.attributes = null
	var runner: GdUnitSceneRunner = scene_runner(rig.get_parent().get_parent())
	var own: CameraAttributes = _camera_of(rig).attributes

	rig.hold_shot(shot, true)
	await physics_ticks(runner, 2)

	assert_object(_camera_of(rig).attributes).is_same(own)


func _rig_of(player: Player3D) -> CameraRig:
	return player.get_node("CameraRig") as CameraRig


func _camera_of(rig: CameraRig) -> Camera3D:
	return rig.get_node("Camera3D") as Camera3D


# A Camera3D shot 4 m up with depth of field of its own, as a cinematic shot
# authored in the editor has.
func _add_shot_camera(rig: CameraRig) -> Camera3D:
	var shot: Camera3D = Camera3D.new()
	shot.name = "TestShot"
	shot.attributes = CameraAttributesPractical.new()
	rig.get_parent().get_parent().add_child(shot)
	shot.position = Vector3(0, 4, 0)
	return shot


# A zone far from the player, so only direct enter_zone calls use it. Its
# shot is 3 m up, turned a quarter turn left (looking along -X).
func _add_far_zone(rig: CameraRig) -> CameraZone:
	var shot: Transform3D = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 3, 0))
	var zone: CameraZone = new_camera_zone(Vector3(2, 2, 2), Vector3(15, 1, 15), shot)
	rig.get_parent().get_parent().add_child(zone)
	return zone


func _body_of(player: Player3D) -> GeometryInstance3D:
	return player.get_node("Model/Body") as GeometryInstance3D


func _person_at(player: Player3D, at: Vector3) -> Crewmate:
	var scene: PackedScene = load("res://scenes/prototype/people/islander.tscn") as PackedScene
	var person: Crewmate = scene.instantiate() as Crewmate
	person.position = at
	player.get_parent().add_child(person)
	return person


func test_a_giant_between_you_and_the_camera_thins_instead_of_squashing_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var rig: CameraRig = _rig_of(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	var giant: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var bulk: CapsuleShape3D = CapsuleShape3D.new()
	bulk.radius = 0.6
	bulk.height = 3.0
	shape.shape = bulk
	shape.position.y = 1.5
	giant.add_child(shape)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = CapsuleMesh.new()
	giant.add_child(body)
	giant.add_to_group(CameraRig.LOOKED_PAST)
	player.get_parent().add_child(giant)
	var open_reach: float = rig.camera.global_position.distance_to(player.global_position)
	var back: Vector3 = (rig.camera.global_position - player.global_position).slide(Vector3.UP)
	giant.global_position = player.global_position + back * 0.5
	await physics_ticks(runner, 40)
	assert_float(rig.camera.global_position.distance_to(player.global_position)) \
			.is_equal_approx(open_reach, 0.4)
	assert_float(body.transparency).is_greater(0.5)
	giant.global_position = player.global_position - back * 2.0
	await physics_ticks(runner, 40)
	assert_float(body.transparency).is_equal_approx(0.0, 0.01)
