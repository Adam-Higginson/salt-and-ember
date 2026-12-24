extends GameTestSuite
## Tests for RowerFigure's rowing (#291): the kid shows the rowing clip at
## the boat's stroke time, twists into a turn, only breathes at rest, leans
## the greybox when the art is missing, and with the kids' art the IK keeps
## the palms on the handles and the handles clear of the face.

const BOAT_SCENE: String = "res://scenes/prototype/intro/rowboat.tscn"


func after_test() -> void:
	CharacterModel.packs_enabled = false
	Game.set_look(PlayerLook.Body.BOY)


# --- In the boat -------------------------------------------------------------------


func test_the_kid_shows_the_clip_where_the_boat_is_in_its_stroke() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await hold(runner, "move_up")
	for _tick: int in 120:
		await physics_ticks(runner, 1)
		assert_str(String(rower.character.shown_clip)).is_equal(String(boat.stroke.clip))
		assert_float(rower.character.shown_at).is_equal_approx(boat.stroke_time(), 0.0001)
	await release(runner, "move_up")


func test_resting_at_the_oars_it_holds_the_rest_of_the_stroke() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await physics_ticks(runner, 60)

	assert_float(rower.character.shown_at).is_equal_approx(boat.stroke.rest, 0.0001)


func test_turning_twists_the_shoulders_towards_the_harder_oar() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_right", 90)
	# To starboard, pulling the port oar: the rower's right hand, facing aft.
	assert_float(rower._twist).is_greater(deg_to_rad(4.0))


func test_standing_up_lets_go_of_the_oars() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	await physics_ticks(runner, 5)
	assert_bool(rower.rig().active).is_true()

	rower.stand_up()
	await physics_ticks(runner, 5)

	assert_bool(rower.rig().active).is_false()
	assert_str(String(rower.character.shown_clip)).is_empty()
	rower.sit_down()
	assert_bool(rower.rig().active).is_true()


func test_without_the_art_the_greybox_leans_with_the_stroke() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var body: Node3D = rower.get_node("Body") as Node3D
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	assert_object(rower.character.character).is_null()

	await hold(runner, "move_up")
	await physics_ticks(runner, roundi(boat.stroke.length * 60.0))
	var tilts: Array[float] = []
	for _tick: int in roundi(boat.stroke.length * 60.0):
		await physics_ticks(runner, 1)
		tilts.append(body.rotation.x)
	await release(runner, "move_up")

	# Forward (toward the stern, +Z) at the catch and back at the finish.
	assert_float(tilts.max()).is_greater(deg_to_rad(11.0))
	assert_float(tilts.min()).is_less(deg_to_rad(-5.0))
	assert_bool(body.visible).is_true()


func test_with_the_art_the_hands_stay_on_the_handles() -> void:
	CharacterModel.packs_enabled = true
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	var model: CharacterModel = rower.character
	# The kids' art is gitignored: without it (CI) there's nothing to hold on.
	if model.skeleton == null:
		return
	var rig: RowingRig = rower.rig()
	assert_int(rig.hands().size()).is_equal(2)
	assert_object(rig.legs()).is_not_null()
	# Furthest a palm got from its handle, and a foot from its brace, once
	# the skeleton was posed (the IK done).
	var worst: Array[float] = [0.0, 0.0]
	var measure: Callable = func() -> void:
		for side: int in 2:
			worst[0] = maxf(worst[0], rig.palm_miss(side))
			worst[1] = maxf(worst[1], rig.foot_miss(side))

	await physics_ticks(runner, 10)
	model.skeleton.skeleton_updated.connect(measure)
	await hold(runner, "move_up")
	await physics_ticks(runner, roundi(boat.stroke.length * 2.0 * 60.0))
	await release(runner, "move_up")
	model.skeleton.skeleton_updated.disconnect(measure)

	assert_float(worst[0]).override_failure_message("a palm was %.3f m off its handle"
			% worst[0]).is_less(0.01)
	assert_float(worst[1]).override_failure_message("a foot was %.3f m off its brace"
			% worst[1]).is_less(0.01)


func test_with_the_art_the_handles_stay_clear_of_the_boys_face() -> void:
	await _check_handles_clear(PlayerLook.Body.BOY)


func test_with_the_art_the_handles_stay_clear_of_the_girls_face() -> void:
	await _check_handles_clear(PlayerLook.Body.GIRL)


func test_with_the_art_the_girls_hands_stay_on_the_handles() -> void:
	Game.set_look(PlayerLook.Body.GIRL)
	await test_with_the_art_the_hands_stay_on_the_handles()


func test_with_the_art_the_boys_fingers_go_round_the_handles() -> void:
	await _check_hands_wrap(PlayerLook.Body.BOY)


func test_with_the_art_the_girls_fingers_go_round_the_handles() -> void:
	await _check_hands_wrap(PlayerLook.Body.GIRL)


# Rests, rows and turns both ways as [param look], and checks every fingertip and
# thumb tip lies on its handle, past the middle of it from the palm on top, with
# the wrists no further bent than a real one goes.
func _check_hands_wrap(look: PlayerLook.Body) -> void:
	Game.set_look(look)
	CharacterModel.packs_enabled = true
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	var skeleton: Skeleton3D = rower.character.skeleton
	if skeleton == null:
		return
	var rig: RowingRig = rower.rig()
	# Nearest and furthest a tip got from its handle's middle line, the least it
	# went round it from on top (degrees), and the worst bend of a wrist.
	var worst: Array[float] = [9.0, 0.0, 180.0, 0.0]
	var measure: Callable = func() -> void:
		for side: int in 2:
			var named: String = "Left" if side == 0 else "Right"
			var grip: Transform3D = rig.grips[side].global_transform
			var along: Vector3 = grip.basis.y.normalized()
			var above: Vector3 = Vector3.UP.slide(along).normalized()
			for finger: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
				var last: Transform3D = skeleton.global_transform \
						* _pose(skeleton, named + finger + "Distal")
				var tip: Vector3 = last.origin + last.basis.y.normalized() * 0.014
				var off: Vector3 = (tip - grip.origin).slide(along)
				worst[0] = minf(worst[0], off.length())
				worst[1] = maxf(worst[1], off.length())
				worst[2] = minf(worst[2], rad_to_deg(off.angle_to(above)))
			var hand: Transform3D = _pose(skeleton, named + "Hand")
			var forearm: Vector3 = hand.origin - _pose(skeleton, named + "LowerArm").origin
			worst[3] = maxf(worst[3], rad_to_deg(forearm.angle_to(hand.basis.y)))

	await physics_ticks(runner, 30)
	skeleton.skeleton_updated.connect(measure)
	await physics_ticks(runner, 5)
	await hold(runner, "move_up")
	await physics_ticks(runner, roundi(boat.stroke.length * 2.0 * 60.0))
	for turn: String in ["move_right", "move_left"]:
		await hold(runner, turn)
		await physics_ticks(runner, roundi(boat.stroke.length * 60.0))
		await release(runner, turn)
	await release(runner, "move_up")
	skeleton.skeleton_updated.disconnect(measure)

	assert_float(worst[0]).override_failure_message("a tip was %.3f m from a handle's middle: in it"
			% worst[0]).is_greater(rower.handle_radius * 0.8)
	assert_float(worst[1]).override_failure_message("a tip was %.3f m from a handle's middle: off it"
			% worst[1]).is_less(rower.handle_radius + 0.025)
	assert_float(worst[2]).override_failure_message("a tip went only %.0f degrees round a handle"
			% worst[2]).is_greater(75.0)
	assert_float(worst[3]).override_failure_message("a wrist bent %.0f degrees" % worst[3]) \
			.is_less(45.0)


# Where [param bone] is posed, in [param skeleton]'s own space.
func _pose(skeleton: Skeleton3D, bone: String) -> Transform3D:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone))


# Rests, rows, turns hard and rests again as [param look], and checks the
# handles' ends never come within 15 cm of the head or face, nor above the
# chest. Without the art (CI) there's nothing to check.
func _check_handles_clear(look: PlayerLook.Body) -> void:
	Game.set_look(look)
	CharacterModel.packs_enabled = true
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	var skeleton: Skeleton3D = rower.character.skeleton
	if skeleton == null:
		return
	var ends: Array[Node3D] = [boat.get_node("OarStarboard/Oar/HandleEnd") as Node3D,
			boat.get_node("OarPort/Oar/HandleEnd") as Node3D]
	# Nearest a handle's end came to the head or face, and furthest above the chest.
	var closest: Array[float] = [9.0, -9.0]
	var measure: Callable = func() -> void:
		var to_world: Transform3D = skeleton.global_transform
		var chest: Vector3 = to_world * _joint(skeleton, "UpperChest")
		for end: Node3D in ends:
			# The middle of the head (its bone's joint is at the neck), and the face.
			var middle: Vector3 = (_joint(skeleton, "Head") + _joint(skeleton, "head_end")) * 0.5
			for at: Vector3 in [to_world * middle, to_world * _joint(skeleton, "headfront")]:
				closest[0] = minf(closest[0], end.global_position.distance_to(at))
			closest[1] = maxf(closest[1], end.global_position.y - chest.y)
	skeleton.skeleton_updated.connect(measure)

	# Resting, two strokes, a hard turn while rowing, then resting again.
	await physics_ticks(runner, 30)
	await hold(runner, "move_up")
	await physics_ticks(runner, roundi(boat.stroke.length * 2.0 * 60.0))
	await hold(runner, "move_right")
	await physics_ticks(runner, roundi(boat.stroke.length * 2.0 * 60.0))
	await release(runner, "move_right")
	await release(runner, "move_up")
	await physics_ticks(runner, 120)
	skeleton.skeleton_updated.disconnect(measure)

	assert_float(closest[0]).override_failure_message("a handle came %.3f m from the head"
			% closest[0]).is_greater(0.15)
	assert_float(closest[1]).override_failure_message("a handle rose %.3f m above the chest"
			% closest[1]).is_less_equal(0.0)


# Where [param bone] is in [param skeleton]'s own space, or the origin if
# it's missing.
func _joint(skeleton: Skeleton3D, bone: String) -> Vector3:
	var index: int = skeleton.find_bone(bone)
	return skeleton.get_bone_global_pose(index).origin if index >= 0 else Vector3.ZERO


# A rowboat at the origin facing -Z, in a world freed after the test.
func _boat_in_world() -> Rowboat:
	var world: Node3D = Node3D.new()
	auto_free(world)
	var boat: Rowboat = (load(BOAT_SCENE) as PackedScene).instantiate() as Rowboat
	world.add_child(boat)
	return boat
