extends GameTestSuite
## Tests for going over the rail at the top of a rope ladder (#993): the hands are
## handed to the clip as you start over, and with the kids' art the wrists stay
## ones a person could have. Without the art (CI) there are no hands to check.

const SCENE: String = "res://scenes/prototype/ship/lost_ship.tscn"
## The furthest a wrist may be bent, any way, in degrees.
const MOST_BENT: float = 80.0
## The hands come off the rungs over this much of the climb over: the clip's own after it.
const OFF_THE_RUNGS: float = 0.1

var _before: Dictionary


func before() -> void:
	_before = Game.dialogue.to_dict()


func after() -> void:
	Game.dialogue.restore(_before)


func after_test() -> void:
	CharacterModel.packs_enabled = false
	Game.set_look(PlayerLook.Body.BOY)


func test_the_boy_goes_over_the_rail_with_real_wrists() -> void:
	await _check_going_over(PlayerLook.Body.BOY)


func test_the_girl_goes_over_the_rail_with_real_wrists() -> void:
	await _check_going_over(PlayerLook.Body.GIRL)


func _check_going_over(look: PlayerLook.Body) -> void:
	Game.set_look(look)
	CharacterModel.packs_enabled = true
	Game.dialogue.reset()
	Game.dialogue.set_flag(LostShip.ABOARD)
	var world: Node = (load(SCENE) as PackedScene).instantiate()
	add_child(world)
	auto_free(world)
	for i: int in 10:
		await get_tree().physics_frame
	var climb: LadderClimb = (world.get_node(^"Director") as LostShip).climb
	var player: Player3D = (world.get_node(^"Director") as LostShip).player
	var model: CharacterModel = player.get_node(^"Model/Character") as CharacterModel
	if model.skeleton == null:
		return
	climb.hands_off = true
	climb.push = 1.0
	climb.start(player, 1000)
	var over: Array[bool] = [false]
	climb.topping_out.connect(func() -> void: over[0] = true)
	for tick: int in 300:
		if over[0]:
			break
		await get_tree().physics_frame
	assert_bool(over[0]).override_failure_message("never got to the top").is_true()
	# Nothing of the ladder's has hold of the hands: what they do now is the clip's.
	await get_tree().physics_frame
	for child: Node in model.skeleton.get_children():
		assert_bool(child is HandHold and not child.is_queued_for_deletion()).is_false()
	assert_bool(_moves_the_fingers(model, LadderClimb.OVER)) \
			.override_failure_message("Climb_Over leaves the fingers as the ladder had them").is_true()
	var skeleton: Skeleton3D = model.skeleton
	var worst: Array[float] = [0.0]
	var measure: Callable = func() -> void:
		if climb.is_climbing() and model.shown_at >= OFF_THE_RUNGS:
			for side: String in ["Left", "Right"]:
				worst[0] = maxf(worst[0], _wrist_bend(skeleton, side))
	skeleton.skeleton_updated.connect(measure)
	for tick: int in 300:
		if not climb.is_climbing():
			break
		await get_tree().physics_frame
	skeleton.skeleton_updated.disconnect(measure)

	assert_bool(climb.is_climbing()).is_false()
	assert_float(worst[0]).override_failure_message("a wrist bent %.0f degrees" % worst[0]) \
			.is_between(0.1, MOST_BENT)


func _moves_the_fingers(model: CharacterModel, clip: StringName) -> bool:
	for node: Node in model.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = node as AnimationPlayer
		# Under the library the model keeps its moves in.
		for named: String in player.get_animation_list():
			if named.get_file() != String(clip):
				continue
			var animation: Animation = player.get_animation(named)
			for track: int in animation.get_track_count():
				if animation.track_get_path(track).get_concatenated_subnames() == "LeftIndexProximal":
					return true
	return false


# How far the hand is from carrying on in the line of the forearm.
func _wrist_bend(skeleton: Skeleton3D, side: String) -> float:
	var elbow: Vector3 = _joint(skeleton, side + "LowerArm")
	var wrist: Vector3 = _joint(skeleton, side + "Hand")
	var knuckle: Vector3 = _joint(skeleton, side + "MiddleProximal")
	return rad_to_deg((wrist - elbow).angle_to(knuckle - wrist))


func _joint(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
