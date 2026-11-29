extends GameTestSuite
## Tests for RowerFigure's rowing (#278): the body follows the oars' stroke
## (forward at the catch, back at the finish, legs before body on the drive
## and body before legs on the recovery), twists into a turn, only breathes
## at rest, leans the greybox when the art is missing, and with the kids'
## art the hands stay on the handles and the handles clear of the face.

const BOAT_SCENE: String = "res://scenes/prototype/intro/rowboat.tscn"
const DRIVE: float = 0.45
const CATCH: float = 0.4
const FINISH: float = -0.2
const ROLL: float = 0.1
const BOB: float = 0.07


func after_test() -> void:
	CharacterModel.packs_enabled = false
	Game.set_look(PlayerLook.Body.BOY)


# --- The stroke, worked out ------------------------------------------------------


func test_forward_at_the_catch_and_back_at_the_finish() -> void:
	var at_catch: RowingStance = _stance_at(0.0)
	var at_finish: RowingStance = _stance_at(DRIVE)

	assert_float(at_catch.lean).is_equal_approx(CATCH, 0.001)
	assert_float(at_catch.legs).is_equal_approx(-1.0, 0.001)
	assert_float(at_finish.lean).is_equal_approx(FINISH, 0.001)
	assert_float(at_finish.legs).is_equal_approx(1.0, 0.001)
	# Round to the next catch, just the same.
	assert_float(_stance_at(0.999).lean).is_equal_approx(CATCH, 0.01)


func test_on_the_drive_the_legs_push_before_the_body_swings() -> void:
	var early: RowingStance = _stance_at(DRIVE * 0.3)

	var legs_done: float = inverse_lerp(-1.0, 1.0, early.legs)
	var body_done: float = inverse_lerp(CATCH, FINISH, early.lean)
	assert_float(legs_done).is_greater(body_done + 0.2)


func test_on_the_recovery_the_body_swings_before_the_knees_come_up() -> void:
	var midway: RowingStance = _stance_at(DRIVE + (1.0 - DRIVE) * 0.5)

	var body_done: float = inverse_lerp(FINISH, CATCH, midway.lean)
	var legs_done: float = inverse_lerp(1.0, -1.0, midway.legs)
	assert_float(body_done).is_greater(legs_done + 0.2)


func test_the_stroke_never_jumps() -> void:
	var was: RowingStance = _stance_at(0.0)
	for step: int in range(1, 201):
		var now: RowingStance = _stance_at(step / 200.0)
		assert_float(absf(now.lean - was.lean)).is_less(0.03)
		assert_float(absf(now.legs - was.legs)).is_less(0.08)
		was = now


func test_at_rest_it_only_breathes() -> void:
	for step: int in 40:
		var resting: RowingStance = RowerFigure.rest_stance(step * 0.1, 0.03, 3.6)
		assert_float(absf(resting.lean)).is_less_equal(0.03)
		assert_float(resting.legs).is_equal(0.0)


# --- In the boat -------------------------------------------------------------------


func test_the_lean_follows_the_oars() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await hold(runner, "move_up")
	# A stroke to settle in, then watch the next two.
	await physics_ticks(runner, roundi(boat.stroke_seconds * 60.0))
	var at_catch: Array[float] = []
	var at_finish: Array[float] = []
	for _tick: int in roundi(boat.stroke_seconds * 2.0 * 60.0):
		await physics_ticks(runner, 1)
		var phase: float = boat.stroke_phase()
		if phase > 0.97 or phase < 0.03:
			at_catch.append(rower.character.rowing.lean)
		elif absf(phase - boat.drive_share) < 0.04:
			at_finish.append(rower.character.rowing.lean)
	await release(runner, "move_up")

	assert_bool(at_catch.is_empty() or at_finish.is_empty()).is_false()
	for lean: float in at_catch:
		assert_float(lean).override_failure_message("leant %.2f at the catch" % lean) \
				.is_greater(deg_to_rad(11.0))
	for lean: float in at_finish:
		assert_float(lean).override_failure_message("leant %.2f at the finish" % lean) \
				.is_less(deg_to_rad(-5.0))


func test_resting_at_the_oars_it_sits_nearly_still() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	for _tick: int in 120:
		await physics_ticks(runner, 1)
		assert_float(absf(rower.character.rowing.lean)).is_less(deg_to_rad(3.0))
		assert_float(absf(rower.character.rowing.legs)).is_less(0.01)


func test_turning_twists_the_shoulders_towards_the_harder_oar() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())

	await walk(runner, "move_right", 90)
	# To starboard, pulling the port oar: the rower's right hand, facing aft.
	assert_float(rower.character.rowing.twist).is_greater(deg_to_rad(4.0))


func test_without_the_art_the_greybox_leans_with_the_stroke() -> void:
	var boat: Rowboat = _boat_in_world()
	var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
	var body: Node3D = rower.get_node("Body") as Node3D
	var runner: GdUnitSceneRunner = scene_runner(boat.get_parent())
	assert_object(rower.character.character).is_null()

	await hold(runner, "move_up")
	await physics_ticks(runner, roundi(boat.stroke_seconds * 60.0))
	var tilts: Array[float] = []
	for _tick: int in roundi(boat.stroke_seconds * 60.0):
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
	var arms: Dictionary[ArmReach, Node3D] = {
		model.skeleton.get_node("HoldUp_L") as ArmReach: rower.starboard_grip,
		model.skeleton.get_node("HoldUp_R") as ArmReach: rower.port_grip,
	}
	# How far along the oar from its grip, and how far off its shaft, a palm gets.
	var worst: Array[float] = [0.0, 0.0]
	var measure: Callable = func() -> void:
		for arm: ArmReach in arms:
			var palm: Vector3 = model.skeleton.global_transform * arm.palm(model.skeleton)
			var grip: Node3D = arms[arm]
			var axis: Vector3 = grip.get_parent_node_3d().global_basis.x.normalized()
			var off: Vector3 = palm - grip.global_position
			var along: float = off.dot(axis)
			worst[0] = maxf(worst[0], absf(along))
			worst[1] = maxf(worst[1], (off - axis * along).length())

	await hold(runner, "move_up")
	# Into the stroke first: the hands go to the handles as it starts.
	await physics_ticks(runner, 60)
	model.skeleton.skeleton_updated.connect(measure)
	await physics_ticks(runner, roundi(boat.stroke_seconds * 2.0 * 60.0))
	await release(runner, "move_up")
	model.skeleton.skeleton_updated.disconnect(measure)

	# The palm rides on top of a thick shaft (the grip lift, and the hand's own
	# reach), so the check is that it stays on the handle, not at one point.
	assert_float(worst[0]).override_failure_message("a hand slid %.3f m along its oar"
			% worst[0]).is_less(0.05)
	assert_float(worst[1]).override_failure_message("a hand was %.3f m off its shaft"
			% worst[1]).is_less(0.1)


func test_with_the_art_the_handles_stay_clear_of_the_boys_face() -> void:
	await _check_handles_clear(PlayerLook.Body.BOY)


func test_with_the_art_the_handles_stay_clear_of_the_girls_face() -> void:
	await _check_handles_clear(PlayerLook.Body.GIRL)


func test_with_the_art_the_girls_hands_stay_on_the_handles() -> void:
	Game.set_look(PlayerLook.Body.GIRL)
	await test_with_the_art_the_hands_stay_on_the_handles()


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
	await physics_ticks(runner, roundi(boat.stroke_seconds * 2.0 * 60.0))
	await hold(runner, "move_right")
	await physics_ticks(runner, roundi(boat.stroke_seconds * 2.0 * 60.0))
	await release(runner, "move_right")
	await release(runner, "move_up")
	await physics_ticks(runner, 120)
	skeleton.skeleton_updated.disconnect(measure)

	assert_float(closest[0]).override_failure_message("a handle came %.3f m from the head"
			% closest[0]).is_greater(0.15)
	assert_float(closest[1]).override_failure_message("a handle rose %.3f m above the chest"
			% closest[1]).is_less_equal(0.0)


func _stance_at(phase: float) -> RowingStance:
	return RowerFigure.stroke_stance(phase, DRIVE, CATCH, FINISH, ROLL, BOB)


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
