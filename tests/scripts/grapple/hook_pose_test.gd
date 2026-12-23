extends GameTestSuite
## Tests how the launchers are held (#873): fixed in the hand, by a wrist that could do it.
## Needs the real twin, so it has nothing to check where the art isn't.

const BEACH: String = "res://scenes/prototype/islands/test_beach.tscn"
const TWIN: String = "res://assets/third_party/characters/twin_boy/approved/model.glb"

var _runner: GdUnitSceneRunner = null
# Where each launcher has been in its hand, the right first, and the furthest a wrist bent.
var _right: Array[Transform3D] = []
var _left: Array[Transform3D] = []
var _most_bent: float = 0.0


func test_a_launcher_never_moves_in_the_hand_and_no_wrist_bends_too_far() -> void:
	if not ResourceLoader.exists(TWIN):
		return
	CharacterModel.packs_enabled = true
	_runner = scene_runner(BEACH)
	var beach: TestBeach = _runner.scene() as TestBeach
	var player: Player3D = beach.player
	var hook: Grapple = beach.get_node("Grapple") as Grapple
	await _until(func() -> bool: return player.toolbar.has_tool(Grapple.TOOL.id))
	await _until(func() -> bool: return player.toolbar.selected_index == 0)
	for i: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_tool(i) == Grapple.TOOL:
			player.toolbar.select(i)
	player.global_position = Vector3(-2, 0.1, -6)
	player.reset_motion()
	await physics_ticks(_runner, 20)
	# After the launchers' own, and before the skeleton puts its bones back.
	var character: CharacterModel = player.get_node("Model/Character") as CharacterModel
	character.hands_placed.connect(_look.bind(character, hook))

	# At rest, sighting, firing, hauled along and hanging.
	_runner.simulate_action_press("interact")
	for i: int in 20:
		var way: Vector3 = Vector3(-7, 4, -13) - player.camera_rig.camera.global_position
		player.camera_rig.yaw = CameraRig.yaw_along(way)
		player.camera_rig.pitch = asin(way.normalized().y)
		await physics_ticks(_runner, 1)
	await press(_runner, "use_tool")
	await _until(func() -> bool: return hook.state == Grapple.State.HANGING)
	await physics_ticks(_runner, 30)

	assert_float(_most_bent).is_less(HookPose.WRIST + 0.02)
	for seats: Array[Transform3D] in [_right, _left]:
		assert_int(seats.size()).is_greater(60)
		var slipped: float = 0.0
		var turned: float = 0.0
		for seat: Transform3D in seats:
			slipped = maxf(slipped, seat.origin.distance_to(seats[0].origin))
			turned = maxf(turned, seat.basis.get_rotation_quaternion().angle_to(
					seats[0].basis.get_rotation_quaternion()))
		assert_float(slipped).is_less(0.002)
		assert_float(turned).is_less(0.02)


func _look(character: CharacterModel, hook: Grapple) -> void:
	var rig: Skeleton3D = character.skeleton
	var frame: Transform3D = rig.global_transform if Engine.is_in_physics_frame() \
			else rig.get_global_transform_interpolated()
	for node: Node in hook.get_children():
		var gun: HookLauncher = node as HookLauncher
		if gun == null:
			continue
		var side: String = "l" if gun.left else "r"
		var hand: Transform3D = rig.get_bone_global_pose(
				rig.find_bone(character.bone_name("hand_" + side)))
		var elbow: Vector3 = rig.get_bone_global_pose(
				rig.find_bone(character.bone_name("lowerarm_" + side))).origin
		var seat: Transform3D = (frame * hand).affine_inverse() * gun.global_transform
		if gun.left:
			_left.append(seat)
		else:
			_right.append(seat)
		_most_bent = maxf(_most_bent, hand.basis.y.angle_to(hand.origin - elbow))


func _until(ready: Callable) -> void:
	for i: int in 600:
		if ready.call():
			return
		await physics_ticks(_runner, 1)
	fail("It never happened")
