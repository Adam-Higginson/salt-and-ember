extends GameTestSuite
## Tests for CharacterModel: the player built from pack files when they're
## there, the greybox when they aren't, the head cut off a whole body, the
## animations copied over without stretching our proportions, the pose
## following what the player does, the knife and pan in the character's
## hands, and a new look when who you are changes.
##
## Built from small stand-ins in tests/fixtures/character/ (the real packs
## aren't in the repo): an outfit with the pack skeleton's key bones, a head,
## hair and an animation file with one short animation per pose.

const Feet = preload("res://scripts/art/grounded_feet.gd")
const FIXTURES: String = "res://tests/fixtures/character/"


func after_test() -> void:
	CharacterModel.packs_enabled = false
	Game.set_look(PlayerLook.Body.BOY)


# --- Leaving the scene -----------------------------------------------------------


func test_the_hands_are_left_alone_once_the_character_has_left_the_tree() -> void:
	# A skeleton can still say it has moved after its scene has been taken out
	# of the tree (starting a moment from the running game does this, #350),
	# and asking where a node outside the tree is prints an error.
	var model: CharacterModel = auto_free(CharacterModel.new())
	var skeleton: Skeleton3D = auto_free(Skeleton3D.new())
	skeleton.add_bone("hand")
	model.skeleton = skeleton
	var hand: Node3D = auto_free(Node3D.new())
	model._hand_bones[hand] = 0
	model._hand_fixes[hand] = Basis.IDENTITY

	await assert_error(model._place_hands).is_success()


# --- Building it -----------------------------------------------------------------


func test_a_packs_head_shuts_its_eyes_by_hiding_the_eyeballs() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())
	var eyes: MeshInstance3D = model.skeleton.get_node("Eyes") as MeshInstance3D

	model.eyes_shut = true
	assert_bool(eyes.visible).is_false()
	model.eyes_shut = false
	assert_bool(eyes.visible).is_true()


func test_the_body_uses_idle_animation_processing() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())

	var animator: AnimationPlayer = model.character.find_children("*", "AnimationPlayer",
			true, false)[0] as AnimationPlayer
	assert_int(animator.callback_mode_process) \
			.is_equal(AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE)


func test_the_lamp_hangs_from_the_belt_of_whoever_is_dressed() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())
	await get_tree().process_frame
	var lamp: BeltLamp = get_tree().get_first_node_in_group(BeltLamp.GROUP) as BeltLamp
	assert_object(model.belt).is_not_null()
	assert_object(lamp.get_parent()).is_same(model.belt)
	assert_vector(lamp.position).is_equal(lamp.at_hip)

	# Dressed again, it moves to the new body before the old one goes.
	model.dress()
	await get_tree().process_frame
	assert_object(lamp.get_parent()).is_same(model.belt)

	CharacterModel.packs_enabled = false
	model.dress()
	await get_tree().process_frame
	assert_object(lamp.get_parent()).is_same(model.get_parent())
	assert_vector(lamp.position).is_equal(lamp.on_greybox)


func test_parts_given_to_it_win_over_who_you_are() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.boy = null
	model.parts_override = _parts()
	scene_runner(player.get_parent())

	assert_object(model.character).is_not_null()

func test_without_the_pack_files_the_greybox_stays() -> void:
	CharacterModel.packs_enabled = true
	var player: Player3D = new_player_3d_on_floor()
	var model: CharacterModel = _model(player)
	var missing: CharacterParts = _parts()
	missing.outfit = "res://assets/third_party/not_here.gltf"
	model.boy = missing
	scene_runner(player.get_parent())

	assert_object(model.character).is_null()
	for stand_in: VisualInstance3D in model.stand_ins:
		assert_bool(stand_in.visible).is_true()


func test_with_packs_turned_off_the_greybox_stays() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var model: CharacterModel = _model(player)
	model.boy = _parts()
	scene_runner(player.get_parent())

	assert_object(model.character).is_null()


func test_with_the_files_the_character_replaces_the_greybox() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())

	assert_object(model.character).is_not_null()
	assert_object(model.skeleton).is_not_null()
	for stand_in: VisualInstance3D in model.stand_ins:
		assert_bool(stand_in.visible).is_false()
	# The head and hair are on the outfit's skeleton.
	for part: String in ["Head", "Eyes", "Hair"]:
		assert_object(model.skeleton.get_node_or_null(part)).override_failure_message(
				"no %s on the skeleton" % part).is_not_null()
	assert_object(model.right_hand).is_not_null()
	assert_object(model.left_hand).is_not_null()


func test_it_is_younger_a_bigger_head_on_a_shorter_body() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())

	var head: int = model.skeleton.find_bone("Head")
	assert_vector(model.skeleton.get_bone_pose_scale(head)) \
			.is_equal_approx(Vector3.ONE * model.head_scale, Vector3.ONE * 0.001)
	assert_vector(model.character.scale) \
			.is_equal_approx(Vector3.ONE * model.body_scale, Vector3.ONE * 0.001)


func test_a_new_look_rebuilds_the_character() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var girl: CharacterParts = _parts()
	girl.hair = ""
	model.girl = girl
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	assert_object(model.skeleton.get_node_or_null("Hair")).is_not_null()

	Game.set_look(PlayerLook.Body.GIRL)
	await physics_ticks(runner, 2)

	assert_object(model.character).is_not_null()
	assert_object(model.skeleton.get_node_or_null("Hair")).is_null()


# --- Moving ----------------------------------------------------------------------

func test_it_stands_idle_then_walks_when_you_walk() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	assert_int(model.pose).is_equal(CharacterModel.Pose.IDLE)

	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 6)

	assert_int(model.pose).is_equal(CharacterModel.Pose.WALK)
	runner.simulate_action_release("move_up")


func test_given_a_pose_to_hold_it_holds_it_still_whatever_you_do() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	# Someone asleep: held at the start of an animation, not idling.
	model.held_animation = &"Walk"
	model.held_at = 0.0
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var animator: AnimationPlayer = model.character.find_children("*", "AnimationPlayer",
			true, false)[0] as AnimationPlayer
	assert_str(animator.assigned_animation).ends_with("Walk")
	assert_bool(animator.is_playing()).is_false()

	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 6)
	runner.simulate_action_release("move_up")

	assert_float(animator.current_animation_position).is_equal(0.0)
	assert_bool(animator.is_playing()).is_false()


func test_a_pose_held_for_a_picture_holds_the_hair_still_too() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var springs: HairSprings = _hair_on(model)

	assert_bool(model.hold(&"Walk", 0.3)).is_true()

	assert_bool(springs.active).is_false()


func test_the_hair_swings_again_once_a_held_character_moves_on() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var springs: HairSprings = _hair_on(model)
	model.hold(&"Walk", 0.3)

	model.play(CharacterModel.Pose.WALK)

	assert_bool(springs.active).is_true()


func test_a_film_joined_part_way_puts_the_hair_back_at_rest() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var springs: HairSprings = _hair_on(model)
	var frame: Node3D = springs.get_node("Frame") as Node3D
	springs._process(1.0 / 60.0)
	# A small step, which the hair would otherwise lag behind.
	player.global_position += Vector3(0.3, 0.0, 0.0)

	model.direct(&"Walk")
	model.settle_direct(0.3)
	springs._process(1.0 / 60.0)

	assert_vector(frame.global_position).is_equal_approx(model.skeleton.global_position,
			Vector3.ONE * 0.0001)
	assert_bool(springs.active).is_true()


func test_quick_walking_is_a_run_and_slow_walking_a_walk() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	player.speed = 5.0
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))).is_equal("Jog_Fwd")
	player.speed = 2.0
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))).is_equal("Walk")


func test_a_sprint_has_its_own_run_once_they_are_up_to_speed() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn",
			FIXTURES + "sprint.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var flat_out: float = player.speed * player.sprint_factor

	player.travel = Vector3(0.0, 0.0, -flat_out)
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))) \
			.override_failure_message("Not holding sprint, so it is a run.").is_equal("Jog_Fwd")

	runner.simulate_action_press("sprint")
	await await_idle_frame()
	player.travel = Vector3(0.0, 0.0, -flat_out)
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))).is_equal("Sprint")
	assert_float(model.stride_speed()).is_greater(model._run_stride_speed)
	player.travel = Vector3(0.0, 0.0, -player.speed * 1.05)
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))) \
			.override_failure_message("Still picking up speed.").is_equal("Jog_Fwd")
	# Whoever has no sprint of their own runs faster, as before.
	model._sprint_stride_speed = 0.0
	player.travel = Vector3(0.0, 0.0, -flat_out)
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))).is_equal("Jog_Fwd")
	runner.simulate_action_release("sprint")
	await await_idle_frame()


func test_a_change_of_pace_carries_on_with_the_same_foot_down() -> void:
	# It used to start the next clip from its beginning, whichever foot was down.
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	model.set_process(false)
	model._foot_down[&"Walk"] = 0.1
	model._foot_down[&"Jog_Fwd"] = 0.8

	player.speed = 2.0
	model.play(CharacterModel.Pose.WALK)
	model._animator.seek(0.4 * model._animator.current_animation_length)
	player.speed = 5.0
	model.play(CharacterModel.Pose.WALK)

	assert_str(String(model._animator.current_animation)).ends_with("Jog_Fwd")
	# 0.3 of a cycle after the left foot was down, in both.
	assert_float(model.step_cycle()).is_equal_approx(0.1, 0.02)


func test_a_running_jump_leads_with_the_free_leg_and_lands_running_on_it() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn",
			FIXTURES + "leap.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	model.set_process(false)
	model._foot_down[&"Jog_Fwd"] = 0.8
	player.speed = 5.0
	player.jumping = true

	for left_down: bool in [true, false]:
		model.play(CharacterModel.Pose.WALK)
		model._animator.seek((0.8 if left_down else 0.3) * model._animator.current_animation_length)
		assert_bool(model._leap(5.0)).is_true()
		assert_str(String(model.current_clip())).is_equal("Leap_Right" if left_down else "Leap_Left")
		model.play(CharacterModel.Pose.WALK)
		# The foot that led is about to take the weight.
		var takes_it: float = 0.3 if left_down else 0.8
		assert_float(wrapf(takes_it - model.step_cycle(), -0.5, 0.5)).is_between(0.0, 0.2)
	assert_bool(model._leap(0.0)).is_true()
	assert_str(String(model.current_clip())).is_equal("Leap_Up")


# Straightening up after a blow takes longer than the stumble does, but never from the player.
func test_getting_over_a_blow_gives_way_the_moment_they_move_off() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	model.set_process(false)
	var moves: AnimationLibrary = model._animator.get_animation_library(CharacterModel.LIBRARY)
	for clip: StringName in [&"Hit_Chest", &"Get_Up"]:
		var made: Animation = Animation.new()
		made.length = 0.7
		moves.add_animation(clip, made)

		player.travel = Vector3.ZERO
		model.act(clip, 0.0, 0.0, 0.7, CharacterModel.Pose.HURT)
		model._process(0.01)
		assert_str(String(model.current_clip())).is_equal(String(clip))
		player.travel = Vector3.FORWARD * player.speed
		model._process(0.01)
		assert_int(model.pose).is_equal(CharacterModel.Pose.WALK)


# The clip is made for one height of ledge, and moving off once they are up never waits for the end of it.
func test_getting_up_a_ledge_suits_its_height_and_gives_way_at_the_top() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	model.set_process(false)
	var moves: AnimationLibrary = model._animator.get_animation_library(CharacterModel.LIBRARY)
	for clip: StringName in CharacterModel.LEDGES:
		assert_str(String(model.ledge_clip(CharacterModel.LEDGES[clip] + 0.05))).is_equal(String(clip))
		var made: Animation = Animation.new()
		made.length = 0.6
		moves.add_animation(clip, made)

		player.travel = Vector3.ZERO
		player.mantle_started.emit(Player3D.MANTLE_SECONDS,
				player.global_position + Vector3.UP * CharacterModel.LEDGES[clip])
		assert_str(String(model.current_clip())).is_equal(String(clip))
		player.travel = Vector3.FORWARD * player.speed
		model._process(Player3D.MANTLE_SECONDS * 0.5)
		assert_str(String(model.current_clip())).is_equal(String(clip))
		model._process(Player3D.MANTLE_SECONDS * 0.5)
		model._process(0.01)
		assert_int(model.pose).is_equal(CharacterModel.Pose.WALK)


# They used to hang in the last pose of the jump, all the way down.
func test_they_keep_moving_until_there_is_ground_and_land_low_only_if_they_stay() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn",
			FIXTURES + "leap.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	model.set_process(false)
	var moves: AnimationLibrary = model._animator.get_animation_library(CharacterModel.LIBRARY)
	for clip: StringName in [CharacterModel.FALLING, CharacterModel.LANDING]:
		var made: Animation = Animation.new()
		made.length = 0.6
		made.loop_mode = Animation.LOOP_LINEAR if clip == CharacterModel.FALLING \
				else Animation.LOOP_NONE
		moves.add_animation(clip, made)

	# Off an edge, and at the end of a jump with no ground under it.
	assert_bool(model._leap(0.0)).is_true()
	assert_str(String(model.current_clip())).is_equal(String(CharacterModel.FALLING))
	player.jumping = true
	assert_bool(model._leap(0.0)).is_true()
	model._airborne = true
	model._animator.stop()
	model._process(0.01)
	assert_str(String(model.current_clip())).is_equal(String(CharacterModel.FALLING))

	model._on_landed(0.5, Vector3.ZERO)
	assert_str(String(model.current_clip())).is_not_equal(String(CharacterModel.LANDING))
	model._on_landed(CharacterModel.LONG_DROP, Vector3.ZERO)
	assert_str(String(model.current_clip())).is_equal(String(CharacterModel.LANDING))
	assert_int(model.pose).is_equal(CharacterModel.Pose.RECOVER)

	# A cut begun in the air is still landing its blow: the crouch doesn't take its place.
	model.act(model.strike_animation, 0.0, 0.0, 0.5, CharacterModel.Pose.STRIKE)
	model._on_landed(CharacterModel.LONG_DROP, Vector3.ZERO)
	assert_str(String(model.current_clip())).is_equal(String(model.strike_animation))
	assert_int(model.pose).is_equal(CharacterModel.Pose.STRIKE)


func test_someone_else_walking_quickly_runs_too() -> void:
	# Clem leading you at a run played their walk, sped up: only the player ran.
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn", FIXTURES + "jog.tscn"])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	model.player = null
	model.walks = true

	model.walking_speed = model.run_from + 0.8
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))).is_equal("Jog_Fwd")
	model.walking_speed = model.run_from - 1.9
	assert_str(String(model.animation_for(CharacterModel.Pose.WALK))).is_equal("Walk")
	model.walks = false
	model.walking_speed = model.run_from + 0.8
	assert_bool(model.is_running()).is_false()


func test_a_hit_interrupts_the_swing_and_its_pending_recovery() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	var duel: Duellist = duellist_of(player)
	duel.strike()
	await physics_ticks(runner, 2)
	assert_int(model.pose).is_equal(CharacterModel.Pose.STRIKE)
	duel.receive_hit(1, Vector3.FORWARD)
	assert_int(model.pose).is_equal(CharacterModel.Pose.IDLE)
	assert_bool(duel.is_striking()).is_false()
	await physics_ticks(runner, 16)
	assert_int(model.pose).is_not_equal(CharacterModel.Pose.RECOVER)


func test_a_strike_plays_the_strike() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	duellist_of(player).strike()
	await physics_ticks(runner, 2)

	assert_int(model.pose).is_equal(CharacterModel.Pose.STRIKE)


func test_the_walk_plays_as_fast_as_the_feet_must_go() -> void:
	# Made for 1 m/s: walking at 2 plays it twice as fast, at 0.5 half.
	assert_float(CharacterModel.walk_playback(2.0, 1.0)).is_equal_approx(2.0, 0.001)
	assert_float(CharacterModel.walk_playback(0.5, 1.0)).is_equal_approx(0.5, 0.001)
	# Within limits, and normal speed when the walk's speed isn't known.
	assert_float(CharacterModel.walk_playback(20.0, 1.0)).is_equal_approx(4.0, 0.001)
	assert_float(CharacterModel.walk_playback(2.0, 0.0)).is_equal_approx(1.0, 0.001)


func test_you_jog_at_the_same_pace_aboard_and_ashore() -> void:
	var anywhere: Player3D = (load("res://scenes/prototype/player.tscn") as PackedScene) \
			.instantiate() as Player3D
	auto_free(anywhere)
	var model: CharacterModel = _model(anywhere)
	for path: String in [
		"res://scenes/prototype/sea.tscn",
		"res://scenes/prototype/islands/cove.tscn",
		"res://scenes/prototype/islands/duel_arena.tscn",
	]:
		var scene: Node = (load(path) as PackedScene).instantiate()
		auto_free(scene)
		var player: Player3D = scene.find_child("Player", true, false) as Player3D
		assert_object(player).override_failure_message(path).is_not_null()
		assert_float(player.speed).override_failure_message(path).is_equal(anywhere.speed)
	# Quick enough to be a jog, not a walk.
	assert_float(anywhere.speed).is_greater_equal(model.run_from)


func test_the_pose_is_a_strike_or_parry_first_then_walking() -> void:
	assert_int(CharacterModel.pose_for(false, false, false)).is_equal(CharacterModel.Pose.IDLE)
	assert_int(CharacterModel.pose_for(true, false, false)).is_equal(CharacterModel.Pose.WALK)
	assert_int(CharacterModel.pose_for(true, false, true)).is_equal(CharacterModel.Pose.PARRY)
	assert_int(CharacterModel.pose_for(true, true, true)).is_equal(CharacterModel.Pose.STRIKE)
	assert_int(CharacterModel.pose_for(true, false, false, true)) \
			.is_equal(CharacterModel.Pose.CHARGE)
	assert_int(CharacterModel.pose_for(true, true, false, true)) \
			.is_equal(CharacterModel.Pose.STRIKE)


func test_a_backflip_turns_the_body_head_over_heels_and_back_upright() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	assert_bool(player.dodge(Dodge.BACKFLIP, Vector3.BACK)).is_true()
	await physics_ticks(runner, 14)
	assert_float(model.character.rotation.x).is_less(-2.0)
	await physics_ticks(runner, 30)

	assert_float(model.character.rotation.x).is_equal(0.0)
	assert_float(model.character.position.z).is_equal_approx(0.0, 0.001)


func test_the_knees_give_when_a_dodge_lands_and_not_before() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	assert_bool(player.dodge(Dodge.BACKFLIP, Vector3.BACK)).is_true()
	var gave: bool = false
	for tick: int in 60:
		await physics_ticks(runner, 1)
		if model._landing_left > 0.0:
			gave = true
			assert_bool(player.is_dodging()).is_false()
			assert_bool(player.is_on_floor()).is_true()
			break
	assert_bool(gave).override_failure_message("They landed with stiff legs.").is_true()


func test_a_cut_plays_for_its_own_time_then_gives_way() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	duellist_of(player).strike()
	await physics_ticks(runner, 2)
	assert_bool(model.is_acting()).is_true()
	await physics_ticks(runner, int(Duellist.CHOP.seconds * 60.0) + 2)

	assert_bool(model.is_acting()).is_false()
	assert_int(model.pose).is_not_equal(CharacterModel.Pose.STRIKE)


func test_animations_turn_our_bones_without_stretching_them() -> void:
	var moves: Node = (load(FIXTURES + "moves.tscn") as PackedScene).instantiate()
	auto_free(moves)
	var source: Animation = (moves.get_node("AnimationPlayer") as AnimationPlayer) \
			.get_animation(&"Idle")

	var copy: Animation = CharacterModel.retarget(source, NodePath("Body/Skeleton3D"))

	var kept: Array[String] = []
	for track: int in copy.get_track_count():
		kept.append("%s %d" % [copy.track_get_path(track), copy.track_get_type(track)])
	# The head's turn and the pelvis's sway stay, on our skeleton; the hand's
	# move (which would stretch the arm) and the head's scale go.
	assert_array(kept).contains_exactly_in_any_order([
		"Body/Skeleton3D:Head %d" % Animation.TYPE_ROTATION_3D,
		"Body/Skeleton3D:pelvis %d" % Animation.TYPE_POSITION_3D,
	])


func test_the_hips_move_by_our_height_so_feet_stay_on_the_floor() -> void:
	var source: Animation = Animation.new()
	var hips: int = source.add_track(Animation.TYPE_POSITION_3D)
	source.track_set_path(hips, NodePath("Armature/Skeleton3D:pelvis"))
	source.position_track_insert_key(hips, 0.0, Vector3(0.1, 0.9, 0.0))

	# Our hips stand 1.1 times as high as the animated skeleton's.
	var copy: Animation = CharacterModel.retarget(source, NodePath("Skeleton3D"), 1.1)

	var at: Vector3 = copy.track_get_key_value(0, 0)
	assert_vector(at).is_equal_approx(Vector3(0.11, 0.99, 0.0), Vector3.ONE * 0.0001)


func test_its_feet_are_planted_on_the_floor() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await physics_ticks(runner, 5)

	# The stand-in animation drops the hips 10 cm, which would sink the
	# feet; the character is lifted to keep the soles on the floor.
	assert_float(model.sole_height()).is_equal_approx(0.0, 0.005)
	assert_float(model.character.position.y).is_greater(0.05)


func test_only_the_head_is_cut_from_a_whole_body() -> void:
	var skin: Skin = Skin.new()
	skin.add_named_bind(&"pelvis", Transform3D.IDENTITY)
	skin.add_named_bind(&"Head", Transform3D.IDENTITY)
	# Two triangles: the first moved by the pelvis (bind 0), the second by
	# the head (bind 1), each corner fully by its one bone.
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0),
			Vector3(0, 1, 0), Vector3(0, 2, 0), Vector3(1, 2, 0), Vector3(0, 3, 0)])
	var bones: PackedInt32Array = []
	var weights: PackedFloat32Array = []
	for vertex: int in 6:
		bones.append_array([0 if vertex < 3 else 1, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 3, 4, 5])
	var body: ArrayMesh = ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var head: ArrayMesh = CharacterModel.cut_out(body, skin, CharacterModel.HEAD_BONES)

	var kept: PackedInt32Array = head.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	assert_array(Array(kept)).is_equal([3, 4, 5])


# --- Knife and pan ---------------------------------------------------------------

func test_the_knife_and_pan_go_in_the_characters_hands() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())

	var knife: Node3D = player.find_child("Knife", true, false) as Node3D
	var pan: Node3D = player.find_child("Pan", true, false) as Node3D
	assert_object(knife.get_parent()).is_same(model.right_hand)
	assert_object(pan.get_parent()).is_same(model.left_hand)


# A scene that takes both hands (pouring from the pot) puts the knife away, and
# gives it back after (#1061).
func test_the_knife_is_put_away_while_both_hands_are_taken() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	if model.skeleton == null:
		return
	await physics_ticks(runner, 5)
	var knife: Node3D = player.find_child("Knife", true, false) as Node3D
	assert_bool(knife.visible).is_true()

	var where: Marker3D = Marker3D.new()
	player.add_child(where)
	var holds: Array[HandHold] = [HandHold.take(model, true, where),
			HandHold.take(model, false, where)]
	await runner.simulate_frames(3)
	assert_bool(knife.visible).is_false()

	for hold: HandHold in holds:
		hold.queue_free()
	await runner.simulate_frames(3)
	assert_bool(knife.visible).is_true()


# A hand is put where the wrist is drawn. If the body it hangs from then moved it
# along again, the knife would trail out of the fist on the run.
func test_what_a_hand_holds_is_not_moved_again_with_the_running_body() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())

	# The twins' own bodies are whole ones, whose hands are made like this.
	var hand: Node3D = model._whole_hand("Probe")
	var lies: Vector3 = hand.global_position
	player.global_position += Vector3.FORWARD
	assert_vector(hand.global_position).is_equal_approx(lies, Vector3.ONE * 0.0001)
	assert_bool(hand.is_physics_interpolated()).is_false()


func test_without_a_character_they_stay_with_the_greybox() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())

	assert_object(player.get_node_or_null("Model/Knife")).is_not_null()
	assert_object(player.get_node_or_null("Model/Pan")).is_not_null()


func test_losing_the_character_puts_them_back_with_the_greybox() -> void:
	var player: Player3D = _new_dressed_player()
	var model: CharacterModel = _model(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var girl: CharacterParts = _parts()
	girl.outfit = "res://assets/third_party/not_here.gltf"
	model.girl = girl

	Game.set_look(PlayerLook.Body.GIRL)
	await physics_ticks(runner, 2)

	assert_object(model.character).is_null()
	assert_object(player.get_node_or_null("Model/Knife")).is_not_null()
	assert_object(player.get_node_or_null("Model/Pan")).is_not_null()


# --- The real looks --------------------------------------------------------------

func test_the_boy_and_girl_wear_the_peasant_outfit() -> void:
	var boy: CharacterParts = load("res://data/characters/boy.tres") as CharacterParts
	var girl: CharacterParts = load("res://data/characters/girl.tres") as CharacterParts

	assert_str(boy.outfit).ends_with("Outfits/Male_Peasant.gltf")
	assert_str(girl.outfit).ends_with("Outfits/Female_Peasant.gltf")
	for parts: CharacterParts in [boy, girl] as Array[CharacterParts]:
		for path: String in parts.files():
			assert_str(path).starts_with("res://assets/third_party/")


func test_the_intros_castaway_is_the_same_character_as_the_player() -> void:
	var castaway: Node = (load("res://scenes/prototype/intro/castaway.tscn") as PackedScene) \
			.instantiate()
	auto_free(castaway)
	var player: Node = (load("res://scenes/prototype/player.tscn") as PackedScene).instantiate()
	auto_free(player)
	var theirs: CharacterModel = castaway.get_node("Character") as CharacterModel
	var ours: CharacterModel = player.get_node("Model/Character") as CharacterModel

	assert_object(theirs.boy).is_same(ours.boy)
	assert_object(theirs.girl).is_same(ours.girl)
	assert_array(Array(theirs.animation_files)).is_equal(Array(ours.animation_files))
	# Treading water, rather than standing.
	assert_str(String(theirs.idle_animation)).is_equal("Swim_Idle")
	assert_int(theirs.stand_ins.size()).is_equal(5)


# A player whose character is built from the stand-in files.
func _new_dressed_player() -> Player3D:
	CharacterModel.packs_enabled = true
	var player: Player3D = new_player_3d_on_floor()
	var model: CharacterModel = _model(player)
	model.boy = _parts()
	model.animation_files = PackedStringArray([FIXTURES + "moves.tscn"])
	return player


# The stand-in parts.
func _parts() -> CharacterParts:
	var parts: CharacterParts = CharacterParts.new()
	parts.outfit = FIXTURES + "outfit.tscn"
	parts.head_from = FIXTURES + "head.tscn"
	parts.hair = FIXTURES + "hair.tscn"
	parts.eyebrows = ""
	return parts


func _model(player: Player3D) -> CharacterModel:
	return player.get_node("Model/Character") as CharacterModel


# Hair springs on [param model]'s skeleton, as a whole character with hair
# locks has them (the stand-in parts have none of their own), stepped by the
# test itself.
func _hair_on(model: CharacterModel) -> HairSprings:
	var springs: HairSprings = HairSprings.new()
	springs.name = "HairSprings"
	model.skeleton.add_child(springs)
	springs.set_process(false)
	springs.configure([] as Array[HairChain], [] as Array[PackedInt32Array], 0, Vector3.ZERO, 0.0)
	return springs


# --- A whole character (the Meshy boy, #172) ---------------------------------------

func test_a_whole_character_has_its_own_names_for_the_bones_we_ask_for() -> void:
	assert_str(CharacterModel.whole_bone("hand_r")).is_equal("RightHand")
	assert_str(CharacterModel.whole_bone("lowerarm_l")).is_equal("LeftForeArm")
	assert_str(CharacterModel.whole_bone("ball_l")).is_equal("LeftToeBase")
	assert_str(CharacterModel.whole_bone("pelvis")).is_equal("Hips")
	# A bone both call the same keeps its name.
	assert_str(CharacterModel.whole_bone("Head")).is_equal("Head")


func test_a_whole_character_s_strikes_play_once_and_everything_else_loops() -> void:
	for strike: StringName in [&"Sword_Regular_A", &"Sword_Heavy_Combo", &"Roll"]:
		assert_bool(CharacterModel.plays_once(strike)).override_failure_message(
				String(strike)).is_true()
	for held: StringName in [&"Idle", &"Walk", &"Jog_Fwd", &"Sword_Idle", &"Idle_Shield"]:
		assert_bool(CharacterModel.plays_once(held)).override_failure_message(
				String(held)).is_false()


func test_the_boy_has_a_clip_for_every_move_the_player_makes() -> void:
	# The real resource: every animation the model plays by default has a
	# file to play it from, and every clip it names is one of those.
	var boy: CharacterParts = load("res://data/characters/boy.tres") as CharacterParts
	var model: CharacterModel = CharacterModel.new()
	auto_free(model)
	for move: StringName in [model.idle_animation, model.walk_animation, model.run_animation,
			model.strike_animation, model.parry_animation, model.charge_animation,
			model.hold_up_animation]:
		assert_bool(boy.whole_clips.has(move)).override_failure_message(String(move)).is_true()
	for named: StringName in boy.whole_clip_names:
		assert_bool(boy.whole_clips.has(named)).override_failure_message(String(named)).is_true()


func test_a_still_clip_holds_every_track_at_one_moment_of_the_clip() -> void:
	var clip: Animation = Animation.new()
	clip.length = 2.0
	var turn: int = clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(turn, NodePath("Skeleton:upperarm_l"))
	clip.rotation_track_insert_key(turn, 0.0, Quaternion.IDENTITY)
	clip.rotation_track_insert_key(turn, 2.0, Quaternion(Vector3.FORWARD, PI / 2.0))
	var move: int = clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(move, NodePath("Skeleton:pelvis"))
	clip.position_track_insert_key(move, 0.0, Vector3.ZERO)
	clip.position_track_insert_key(move, 2.0, Vector3(0, 2, 0))

	var still: Animation = CharacterModel.still_of(clip, 1.0)

	assert_int(still.get_track_count()).is_equal(2)
	assert_int(still.track_get_key_count(0)).is_equal(1)
	assert_str(String(still.track_get_path(0))).is_equal("Skeleton:upperarm_l")
	var halfway: Quaternion = Quaternion(Vector3.FORWARD, PI / 4.0)
	assert_bool(still.rotation_track_interpolate(0, 0.05).is_equal_approx(halfway)).is_true()
	assert_bool(still.position_track_interpolate(1, 0.05).is_equal_approx(Vector3(0, 1, 0))) \
			.is_true()
	assert_int(still.loop_mode).is_equal(Animation.LOOP_LINEAR)


func test_a_whole_character_wears_its_outfit_unless_undressed() -> void:
	var boy: CharacterParts = load("res://data/characters/boy.tres") as CharacterParts

	assert_object(CharacterModel.outfit_for(boy, false)).is_same(boy.whole_outfit)
	assert_object(CharacterModel.outfit_for(boy, true)).is_null()


func test_you_go_into_the_sea_as_the_twin_you_play() -> void:
	# The real scenes: dressed as you were at the oars (#812).
	for path: String in ["res://scenes/prototype/intro/underwater.tscn",
			"res://scenes/prototype/intro/grave.tscn"]:
		var scene: Node = (load(path) as PackedScene).instantiate()
		auto_free(scene)
		var found: Array[Node] = scene.find_children("*", "CharacterModel", true, false)
		assert_array(found).override_failure_message(path).is_not_empty()
		for model: Node in found:
			assert_bool((model as CharacterModel).undressed).override_failure_message(path).is_false()
			assert_str((model as CharacterModel).boy.resource_path).is_equal(
					"res://data/characters/cast/twin_boy.tres")
			assert_str((model as CharacterModel).girl.resource_path).is_equal(
					"res://data/characters/cast/twin_girl.tres")


# --- The kids (#278) -----------------------------------------------------------------

func test_the_player_castaway_and_rowboat_are_the_approved_twins() -> void:
	for path: String in ["res://scenes/prototype/player.tscn",
			"res://scenes/prototype/intro/castaway.tscn",
			"res://scenes/prototype/intro/rowboat.tscn"]:
		var scene: Node = (load(path) as PackedScene).instantiate()
		auto_free(scene)
		var model: CharacterModel = scene.find_children("*", "CharacterModel", true, false)[0] \
				as CharacterModel
		assert_str(model.boy.resource_path).override_failure_message(path) \
				.is_equal("res://data/characters/cast/twin_boy.tres")
		assert_str(model.girl.resource_path).is_equal("res://data/characters/cast/twin_girl.tres")


func test_the_twins_keep_the_sea_coat() -> void:
	for path: String in ["res://data/characters/cast/twin_boy.tres",
			"res://data/characters/cast/twin_girl.tres"]:
		var twin: CharacterParts = load(path) as CharacterParts
		assert_bool(twin.whole_wardrobe.has(&"sea")).override_failure_message(path).is_true()


func _twin_art_here(model: CharacterModel) -> bool:
	var parts: CharacterParts = model.boy if Game.look == PlayerLook.Body.BOY else model.girl
	return parts.is_whole()


# With the art there the player's twin shows a character with a moving face;
# without it (CI) the layered kid or greybox shows and there is no face.
func test_the_player_finds_a_face_with_the_art_and_none_without() -> void:
	CharacterModel.packs_enabled = true
	var player: Player3D = new_player_3d_on_floor()
	var model: CharacterModel = _model(player)
	scene_runner(player.get_parent())
	if _twin_art_here(model):
		var face: FacePerformer = FacePerformer.of(player)
		assert_object(face).is_not_null()
		assert_int(face.set_mood(&"smile", 1.0, 0.0)).is_not_equal(FaceMoods.Support.NONE)
	else:
		assert_object(FacePerformer.of(player)).is_null()


# The character shader counts any bind from 64 up on a twin's body as hair on
# the head, as its mask of face bones ends there. The shader itself can't be
# run here; this holds what it takes for granted, where the art is.
func test_past_the_shaders_face_mask_a_twin_has_only_hair() -> void:
	CharacterModel.packs_enabled = true
	for look: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		Game.set_look(look)
		var player: Player3D = new_player_3d_on_floor()
		var model: CharacterModel = _model(player)
		scene_runner(player.get_parent())
		if not _twin_art_here(model):
			continue
		var past: int = 0
		for node: Node in model.skeleton.find_children("*", "MeshInstance3D", true, false):
			var skin: Skin = (node as MeshInstance3D).skin
			if skin == null:
				continue
			for bind: int in range(64, skin.get_bind_count()):
				past += 1
				assert_str(String(skin.get_bind_name(bind))).starts_with(HairRig.BONE_PREFIX)
		# The hair is rigged and does reach past the mask.
		assert_int(past).is_greater(0)


func test_only_a_character_that_asks_has_its_sun_shadow_pushed() -> void:
	var model: CharacterModel = auto_free(CharacterModel.new())
	var mesh: MeshInstance3D = auto_free(MeshInstance3D.new())
	mesh.mesh = BoxMesh.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://shaders/stylised_character.gdshader") as Shader
	mesh.set_surface_override_material(0, material)

	model._push_sun_shadow(mesh, 0.0)
	assert_that(material.get_shader_parameter(&"sun_shadow_push")).is_null()
	model._push_sun_shadow(mesh, 0.25)
	assert_float(material.get_shader_parameter(&"sun_shadow_push")).is_equal(0.25)


func test_the_kids_change_outfit_by_name() -> void:
	var boy: CharacterParts = load("res://data/characters/kid_boy.tres") as CharacterParts

	assert_object(CharacterModel.outfit_for(boy, false)).is_same(boy.whole_outfit)
	assert_object(CharacterModel.outfit_for(boy, false, &"sea")).is_same(boy.whole_wardrobe[&"sea"])
	assert_object(CharacterModel.outfit_for(boy, true, &"sea")).is_null()


func test_an_outfit_of_layers_is_worn_on_the_body() -> void:
	var parts: CharacterParts = CharacterParts.new()
	parts.whole = "res://assets/third_party/meshy/kid_boy/rig/rigged_character.glb"
	var layers: CharacterOutfit = CharacterOutfit.new()
	layers.top = "res://assets/third_party/meshy/kid_boy/layers/linen_shirt.glb"

	assert_str(CharacterModel.model_for(parts, layers)).is_equal(parts.whole)
	assert_object(CharacterModel.pieces_for(layers)).is_same(layers)
	# Undressed, the body as it was made.
	assert_str(CharacterModel.model_for(parts, null)).is_equal(parts.whole)
	assert_object(CharacterModel.pieces_for(null)).is_null()


func test_an_outfit_that_is_a_model_of_its_own_is_drawn_instead_of_the_body() -> void:
	var parts: CharacterParts = CharacterParts.new()
	parts.whole = "res://assets/third_party/meshy/kid_boy/rig/rigged_character.glb"
	var dressed: CharacterOutfit = CharacterOutfit.new()
	dressed.model = FIXTURES + "outfit.tscn"
	dressed.top = "res://assets/third_party/meshy/kid_boy/layers/linen_shirt.glb"

	assert_str(CharacterModel.model_for(parts, dressed)).is_equal(dressed.model)
	assert_object(CharacterModel.pieces_for(dressed)).override_failure_message(
			"no pieces on a dressed model").is_null()

	# Its file missing (a fresh clone): its pieces on the body instead.
	dressed.model = "res://assets/third_party/meshy/nobody/dressed.glb"
	assert_str(CharacterModel.model_for(parts, dressed)).is_equal(parts.whole)
	assert_object(CharacterModel.pieces_for(dressed)).is_same(dressed)


# A whole character whose head has blend shapes gets a ShapeFace, though its
# skeleton only arrives when the model has dressed (#415).
func test_a_whole_character_with_face_shapes_gets_a_face() -> void:
	var path: String = "user://shaped_whole_%d.tscn" % OS.get_process_id()
	var scene: PackedScene = load(FIXTURES + "outfit.tscn") as PackedScene
	var body: Node3D = scene.instantiate() as Node3D
	var rig: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_blend_shape(ShapeFace.BLINK_SHAPE)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [arrays.duplicate()])
	var head: MeshInstance3D = MeshInstance3D.new()
	head.name = "ShapedHead"
	head.mesh = mesh
	rig.add_child(head)
	head.owner = body
	var packed: PackedScene = PackedScene.new()
	packed.pack(body)
	body.free()
	assert_int(ResourceSaver.save(packed, path)).is_equal(OK)
	CharacterModel.packs_enabled = true
	var player: Player3D = new_player_3d_on_floor()
	var model: CharacterModel = _model(player)
	var kid: CharacterParts = CharacterParts.new()
	kid.whole = path
	model.boy = kid
	scene_runner(player.get_parent())

	assert_object(model.skeleton).is_not_null()
	assert_object(model.get_node_or_null("Face") as ShapeFace).is_not_null()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# The twins are whole characters, so this is the way the player's lamp hangs.
func test_the_lamp_follows_a_whole_characters_hips() -> void:
	var path: String = "user://belted_whole_%d.tscn" % OS.get_process_id()
	var body: Node3D = (load(FIXTURES + "outfit.tscn") as PackedScene).instantiate() as Node3D
	var rig: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	rig.set_bone_name(rig.find_bone("pelvis"), CharacterModel.whole_bone("pelvis"))
	var packed: PackedScene = PackedScene.new()
	packed.pack(body)
	body.free()
	assert_int(ResourceSaver.save(packed, path)).is_equal(OK)
	CharacterModel.packs_enabled = true
	var player: Player3D = new_player_3d_on_floor()
	var model: CharacterModel = _model(player)
	var kid: CharacterParts = CharacterParts.new()
	kid.whole = path
	model.boy = kid
	scene_runner(player.get_parent())
	await get_tree().process_frame
	var lamp: BeltLamp = get_tree().get_first_node_in_group(BeltLamp.GROUP) as BeltLamp
	assert_object(model.belt).is_not_null()
	assert_object(lamp.get_parent()).is_same(model.belt)

	var hips: int = model.skeleton.find_bone(CharacterModel.whole_bone("pelvis"))
	assert_int(hips).is_not_equal(-1)
	model._place_hands()
	var before: Vector3 = model.belt.global_position
	model.skeleton.set_bone_pose_position(hips,
			model.skeleton.get_bone_pose_position(hips) + Vector3.UP * 0.2)
	model._place_hands()
	assert_float(model.belt.global_position.distance_to(before)).is_greater(0.05)

	# Moved and turned in one go, as the lamp scene at the gate does: the lamp is where it
	# hangs on you now, though the belt is only brought along as you're next drawn (#1102).
	var turning: Node3D = player.get_node("Model") as Node3D
	var hangs: Vector3 = turning.global_transform.affine_inverse() * lamp.glass_at()
	player.global_position += Vector3(3.0, 0.0, 1.0)
	turning.rotate_y(2.0)
	assert_vector(turning.global_transform.affine_inverse() * lamp.glass_at()) \
			.is_equal_approx(hangs, Vector3.ONE * 0.001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_without_the_kids_art_the_greybox_stays() -> void:
	CharacterModel.packs_enabled = true
	var player: Player3D = new_player_3d_on_floor()
	var model: CharacterModel = _model(player)
	var kid: CharacterParts = (load("res://data/characters/kid_girl.tres") as CharacterParts) \
			.duplicate() as CharacterParts
	kid.whole = "res://assets/third_party/meshy/nobody/rigged_character.glb"
	kid.outfit = "res://assets/third_party/not_here.gltf"
	model.boy = kid
	scene_runner(player.get_parent())

	assert_object(model.character).is_null()
	for stand_in: VisualInstance3D in model.stand_ins:
		assert_bool(stand_in.visible).is_true()


func test_loose_hair_is_marked_with_no_red() -> void:
	var points: PackedVector3Array = [Vector3(0.1, 1.0, 0.0), Vector3(0.5, 1.0, 0.0),
			Vector3(0.1, 1.2, 0.0)]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var body: ArrayMesh = ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var marked: ArrayMesh = CharacterModel.mark_loose_hair(body,
			AABB(Vector3(0.0, 0.9, -0.1), Vector3(0.2, 0.2, 0.2)))

	var colours: PackedColorArray = marked.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_float(colours[0].r).is_equal(0.0)
	assert_float(colours[1].r).override_failure_message("outside, across").is_equal(1.0)
	assert_float(colours[2].r).override_failure_message("outside, above").is_equal(1.0)
	assert_int(marked.get_surface_count()).is_equal(1)


func test_the_twins_keep_their_face_in_the_sea_coat() -> void:
	CharacterModel.packs_enabled = true
	for path: String in ["res://data/characters/cast/twin_boy.tres",
			"res://data/characters/cast/twin_girl.tres"]:
		var parts: CharacterParts = load(path) as CharacterParts
		if not parts.is_whole():
			continue
		var model: CharacterModel = auto_free(CharacterModel.new())
		model.parts_override = parts
		model.outfit_name = &"sea"
		add_child(model)
		var face: FacePerformer = FacePerformer.of(model)
		assert_object(face).override_failure_message(path).is_not_null()
		assert_int(face.set_mood(&"smile", 1.0, 0.0)).is_not_equal(FaceMoods.Support.NONE)


func test_marking_loose_hair_keeps_the_face_shapes() -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0.1, 1.0, 0.0), Vector3(0.5, 1.0, 0.0),
			Vector3(0.1, 1.2, 0.0)])
	var body: ArrayMesh = ArrayMesh.new()
	body.add_blend_shape(ShapeFace.BLINK_SHAPE)
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [arrays.duplicate()])

	var marked: ArrayMesh = CharacterModel.mark_loose_hair(body, AABB(Vector3.ZERO, Vector3.ONE))

	assert_int(marked.get_blend_shape_count()).is_equal(1)
	assert_str(marked.get_blend_shape_name(0)).is_equal(ShapeFace.BLINK_SHAPE)


func test_the_girl_tucks_her_braid_into_the_sea_coat() -> void:
	var girl: CharacterParts = load("res://data/characters/kid_girl.tres") as CharacterParts
	var boy: CharacterParts = load("res://data/characters/kid_boy.tres") as CharacterParts

	assert_bool(girl.whole_loose_hair.has_volume()).is_true()
	# Over her shoulder, below her head.
	assert_float(girl.whole_loose_hair.end.y).is_less(PlayerLook.HEIGHT * 0.85)
	assert_bool(boy.whole_loose_hair.has_volume()).is_false()
	assert_bool(girl.whole_wardrobe[&"sea"].tucks_hair).is_true()


# --- Finger bones for the kids (#290) -----------------------------------------------

const KID_FINGER_MODELS: PackedStringArray = [
	"res://assets/third_party/meshy/kid_boy_everyday/rig/rigged_character_fingers.glb",
	"res://assets/third_party/meshy/kid_girl_everyday/rig/rigged_character_fingers.glb",
	"res://assets/third_party/meshy/kid_boy/rig/rigged_character_fingers.glb",
	"res://assets/third_party/meshy/kid_girl/rig/rigged_character_fingers.glb",
]


func test_every_finger_has_a_bone_name_the_humanoid_knows() -> void:
	var humanoid: SkeletonProfileHumanoid = SkeletonProfileHumanoid.new()
	var names: Array[String] = []
	for bone: int in humanoid.bone_size:
		names.append(String(humanoid.get_bone_name(bone)))

	assert_int(CharacterModel.PROFILE_FINGERS.size()).is_equal(30)
	for pack_name: String in CharacterModel.PROFILE_FINGERS:
		var profile_name: String = CharacterModel.PROFILE_FINGERS[pack_name]
		assert_bool(names.has(profile_name)).override_failure_message(profile_name).is_true()


func test_a_stiff_hand_closes_further_and_leaves_the_other_and_the_thumb_alone() -> void:
	var clip: Animation = Animation.new()
	for joint: String in ["RightMiddleProximal", "LeftMiddleProximal", "RightThumbProximal"]:
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Rig:" + joint))
		clip.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)

	CharacterModel.bring_fingers_in(clip, Vector2(0.0, 16.0))

	var turns: Array[float] = []
	for track: int in clip.get_track_count():
		var turn: Quaternion = clip.track_get_key_value(track, 0)
		turns.append(rad_to_deg(turn.get_angle()))
	assert_float(turns[0]).is_equal_approx(16.0, 0.1)
	assert_float(turns[1]).is_equal_approx(0.0, 0.1)
	assert_float(turns[2]).is_equal_approx(0.0, 0.1)


func test_the_kids_wear_models_with_fingers_in_every_outfit() -> void:
	for path: String in ["res://data/characters/kid_boy.tres", "res://data/characters/kid_girl.tres"]:
		var kid: CharacterParts = load(path) as CharacterParts
		assert_str(kid.whole).override_failure_message(path).ends_with("_fingers.glb")


func test_the_kids_everyday_outfits_use_the_models_with_fingers() -> void:
	for path: String in ["res://data/art/outfits/kid_boy_everyday.tres",
			"res://data/art/outfits/kid_girl_everyday.tres"]:
		var outfit: CharacterOutfit = load(path) as CharacterOutfit
		assert_str(outfit.model).override_failure_message(path).ends_with("_fingers.glb")


func test_the_kids_have_all_thirty_finger_bones_when_the_art_is_here() -> void:
	for path: String in KID_FINGER_MODELS:
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path) as PackedScene
		var model: Node = auto_free(scene.instantiate())
		add_child(model)
		var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0] \
				as Skeleton3D
		for profile_name: String in CharacterModel.PROFILE_FINGERS.values():
			assert_int(skeleton.find_bone(profile_name)).override_failure_message(
					path + " " + profile_name).is_greater_equal(0)


func test_a_kid_s_hand_closes_on_its_own_finger_bones_when_the_art_is_here() -> void:
	var path: String = KID_FINGER_MODELS[0]
	if not ResourceLoader.exists(path):
		return
	var scene: PackedScene = load(path) as PackedScene
	var model: Node = auto_free(scene.instantiate())
	add_child(model)
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0] \
			as Skeleton3D
	var index: int = skeleton.find_bone("RightIndexIntermediate")
	var before: Quaternion = skeleton.get_bone_pose_rotation(index)

	ArmReach.close_hand(skeleton, "_r", 0.6, 0.4, CharacterModel.FINGER_CURL_AXIS,
			CharacterModel.THUMB_CURL_AXIS, CharacterModel.PROFILE_FINGERS)

	assert_float(before.angle_to(skeleton.get_bone_pose_rotation(index))) \
			.is_equal_approx(0.6, 0.001)


func test_without_the_art_a_whole_character_still_builds_without_fingers() -> void:
	var model: CharacterModel = auto_free(CharacterModel.new())
	add_child(model)

	assert_bool(model._has_fingers).is_false()


func test_both_hands_close_the_same_on_the_oars_when_the_art_is_here() -> void:
	if not ResourceLoader.exists(KID_FINGER_MODELS[2]):
		return
	# A full grip, and the looser one the oars use (finger_grip).
	for share: float in [1.0, 0.5]:
		var bent: Dictionary[String, float] = await _bend_rowing(share)
		for side: String in ["Left", "Right"]:
			assert_float(bent.get(side, -1.0)).override_failure_message("%s %f at %f" % [side,
					bent.get(side, -1.0), share]).is_equal_approx(
					CharacterModel.FINGER_CURL * share, 0.05)


# Rows a boy with a grip on two markers and returns how far each hand's index
# fingers bend from rest, read as the skeleton finishes posing.
func _bend_rowing(finger_share: float) -> Dictionary[String, float]:
	CharacterModel.packs_enabled = true
	var kid: CharacterModel = auto_free(CharacterModel.new())
	kid.parts_override = load("res://data/characters/kid_boy.tres") as CharacterParts
	add_child(kid)
	var left: Node3D = auto_free(Node3D.new())
	var right: Node3D = auto_free(Node3D.new())
	add_child(left)
	add_child(right)
	left.position = Vector3(-0.2, 0.93, -0.56)
	right.position = Vector3(0.2, 0.93, -0.56)
	kid.grip_left = left
	kid.grip_right = right
	kid.finger_grip = finger_share
	kid.grip = 1.0
	var runner: GdUnitSceneRunner = scene_runner(kid)
	await physics_ticks(runner, 6)
	assert_bool(kid._has_fingers).is_true()

	var bent: Dictionary[String, float] = {}
	kid.skeleton.skeleton_updated.connect(func() -> void:
		for side: String in ["Left", "Right"]:
			var index: int = kid.skeleton.find_bone(side + "IndexIntermediate")
			var rest: Quaternion = kid.skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
			bent[side] = rest.angle_to(kid.skeleton.get_bone_pose_rotation(index)))
	await physics_ticks(runner, 4)
	return bent


func test_combat_and_idle_release_the_spine_joints_the_other_clip_animates() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	var rest: Quaternion = Quaternion(Vector3.RIGHT, 0.11)
	for joint: String in ["Spine", "Chest", "UpperChest"]:
		var bone: int = rig.add_bone(joint)
		rig.set_bone_rest(bone, Transform3D(Basis(rest), Vector3.ZERO))
	for missing: String in ["Spine", "UpperChest"]:
		var clip: Animation = Animation.new()
		var authored: Quaternion = Quaternion(Vector3.RIGHT, -0.6)
		for joint: String in ["Spine", "Chest", "UpperChest"]:
			if joint != missing:
				var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(track, NodePath("Body/Rig:" + joint))
				clip.rotation_track_insert_key(track, 0.0, authored)
		CharacterModel.complete_spine(clip, rig)
		CharacterModel.complete_spine(clip, rig)
		assert_int(clip.get_track_count()).is_equal(3)
		for track: int in clip.get_track_count():
			var joint: String = clip.track_get_path(track).get_concatenated_subnames()
			var expected: Quaternion = rest if joint == missing else authored
			assert_float(clip.rotation_track_interpolate(track, 0.5).angle_to(expected)) \
					.is_less(0.001)


func test_hips_that_sway_leave_the_feet_where_they_stand() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	add_child(rig)
	auto_free(rig)
	rig.set_bone_rest(rig.add_bone("Hips"), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0)))
	var stands: Animation = Animation.new()
	stands.length = 1.0
	for side: String in ["Left", "Right"]:
		var parent: int = 0
		var at: Vector3 = Vector3(0.1 if side == "Left" else -0.1, 0.0, 0.0)
		for part: String in ["UpperLeg", "LowerLeg", "Foot"]:
			var bone: int = rig.add_bone(side + part)
			rig.set_bone_parent(bone, parent)
			rig.set_bone_rest(bone, Transform3D(Basis.IDENTITY, at))
			parent = bone
			at = Vector3(0.0, -0.42, 0.0)
	rig.reset_bone_poses()
	for bone: int in rig.get_bone_count():
		var track: int = stands.add_track(Animation.TYPE_ROTATION_3D)
		stands.track_set_path(track, NodePath(".:" + rig.get_bone_name(bone)))
		# Knees a little bent, as people stand.
		var bent: float = -0.1 if rig.get_bone_name(bone).ends_with("UpperLeg") \
				else 0.2 if rig.get_bone_name(bone).ends_with("LowerLeg") else 0.0
		stands.rotation_track_insert_key(track, 0.0, Quaternion(Vector3.RIGHT, bent))
	var sways: Animation = Animation.new()
	sways.length = 1.0
	var moved: int = sways.add_track(Animation.TYPE_POSITION_3D)
	sways.track_set_path(moved, NodePath(".:Hips"))
	sways.position_track_insert_key(moved, 0.0, Vector3(0.0, 0.9, 0.0))
	sways.position_track_insert_key(moved, 1.0, Vector3(0.05, 0.8, -0.07))
	var sway: Array[Transform3D] = CharacterModel._hip_sway(sways)
	CharacterModel._stand_under(sways, stands)
	CharacterModel._sway_over(sways, sway, rig)
	var feet: Array[Vector3] = []
	var hips: Array[Vector3] = []
	for time: float in [0.0, 0.5, 1.0]:
		for track: int in sways.get_track_count():
			var bone: int = rig.find_bone(sways.track_get_path(track).get_concatenated_subnames())
			if sways.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				rig.set_bone_pose_rotation(bone, sways.rotation_track_interpolate(track, time))
			else:
				rig.set_bone_pose_position(bone, sways.position_track_interpolate(track, time))
		hips.append(rig.get_bone_global_pose(0).origin)
		for foot: String in ["LeftFoot", "RightFoot"]:
			feet.append(rig.get_bone_global_pose(rig.find_bone(foot)).origin)
	assert_float(hips[2].distance_to(hips[0])).is_greater(0.08)
	for i: int in feet.size():
		assert_float(feet[i].distance_to(feet[i % 2])).is_less(0.004)


func test_a_borrowed_clip_folds_the_thumb_less_and_leaves_the_fingers() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	var rest: Quaternion = Quaternion(Vector3.RIGHT, 0.3)
	var clip: Animation = Animation.new()
	for joint: String in ["LeftThumbDistal", "LeftIndexProximal"]:
		rig.set_bone_rest(rig.add_bone(joint), Transform3D(Basis(rest), Vector3.ZERO))
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Body/Rig:" + joint))
		clip.rotation_track_insert_key(track, 0.0, rest * Quaternion(Vector3.UP, 1.5))
	CharacterModel.ease_thumbs(clip, rig)
	assert_float(rest.angle_to(clip.rotation_track_interpolate(0, 0.0))) \
			.is_equal_approx(1.5 * CharacterModel.THUMB_SHARE, 0.001)
	assert_float(rest.angle_to(clip.rotation_track_interpolate(1, 0.0))).is_equal_approx(1.5, 0.001)


# On a made-up body, so it is checked without the art too.
func test_a_whole_characters_borrowed_clips_are_fitted_as_they_are_brought_in() -> void:
	var body_path: String = "user://fitted_body_%d.tscn" % OS.get_process_id()
	var clips_path: String = "user://fitted_clips_%d.tscn" % OS.get_process_id()
	var body: Node3D = (load(FIXTURES + "outfit.tscn") as PackedScene).instantiate() as Node3D
	var rig: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for joint: String in ["Spine", "Chest", "LeftThumbDistal"]:
		rig.add_bone(joint)
	_save_scene(body, body_path)
	var clip: Animation = Animation.new()
	for joint: String in ["Chest", "LeftThumbDistal"]:
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Rig:" + joint))
		clip.rotation_track_insert_key(track, 0.0, Quaternion(Vector3.UP, 1.0))
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"Nod", clip)
	var held: Node = Node.new()
	var player: AnimationPlayer = AnimationPlayer.new()
	player.add_animation_library(&"", library)
	held.add_child(player)
	player.owner = held
	_save_scene(held, clips_path)
	var parts: CharacterParts = CharacterParts.new()
	parts.whole = body_path
	parts.whole_clips = {&"Nod": clips_path}
	CharacterModel.packs_enabled = true
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = parts
	auto_free(person)
	add_child(person)
	await get_tree().process_frame

	var fitted: Animation = (person.find_children("*", "AnimationPlayer", true, false)[0]
			as AnimationPlayer).get_animation("%s/Nod" % CharacterModel.LIBRARY)
	var turns: Dictionary[String, float] = {}
	for track: int in fitted.get_track_count():
		if fitted.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			turns[fitted.track_get_path(track).get_concatenated_subnames()] = \
					fitted.rotation_track_interpolate(track, 0.0).get_angle()
	assert_dict(turns).contains_keys(["Spine"])
	assert_float(turns["LeftThumbDistal"]).is_equal_approx(CharacterModel.THUMB_SHARE, 0.001)
	assert_float(turns["Chest"]).is_equal_approx(1.0, 0.001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(body_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(clips_path))


# The clips are shared by people of every width (#1006): a broad body opens an arm that hangs
# beside it, and leaves one that is held up.
func test_a_broad_persons_hanging_arm_opens_outward_and_a_raised_one_stays() -> void:
	for side: String in ["Left", "Right"]:
		var out: float = 1.0 if side == "Left" else -1.0
		var rig: Skeleton3D = _arm_rig(side)
		var hanging: Animation = _arm_clip(side, Quaternion.IDENTITY)
		CharacterModel.open_arm(hanging, rig, side, Vector3(20.0, 0.0, 0.0))
		_pose_from(rig, hanging)
		var hand: Vector3 = _joint_at(rig, side + "Hand") - _joint_at(rig, side + "UpperArm")
		assert_float(hand.x * out).is_equal_approx(0.5 * sin(deg_to_rad(20.0)), 0.001)
		assert_float(hand.z).is_equal_approx(0.0, 0.001)

		var elbow: Animation = _arm_clip(side, Quaternion.IDENTITY)
		CharacterModel.open_arm(elbow, rig, side, Vector3(0.0, 0.0, 20.0))
		_pose_from(rig, elbow)
		var shoulder: Vector3 = _joint_at(rig, side + "UpperArm")
		assert_float(_joint_at(rig, side + "LowerArm").x - shoulder.x).is_equal_approx(0.0, 0.001)
		assert_float((_joint_at(rig, side + "Hand").x - shoulder.x) * out).is_greater(0.05)

		# The clip's own bend at the elbow is kept, and swings outward with the arm's roll.
		var bent: Animation = _arm_clip(side, Quaternion.IDENTITY)
		var fore: int = bent.add_track(Animation.TYPE_ROTATION_3D)
		bent.track_set_path(fore, NodePath("Rig:" + side + "LowerArm"))
		bent.rotation_track_insert_key(fore, 0.0, Quaternion(Vector3.RIGHT, -1.2))
		_pose_from(rig, bent)
		var folded: float = _joint_at(rig, side + "Hand").distance_to(_joint_at(rig, side + "UpperArm"))
		CharacterModel.open_arm(bent, rig, side, Vector3(0.0, 30.0, 0.0))
		_pose_from(rig, bent)
		var swung: Vector3 = _joint_at(rig, side + "Hand") - _joint_at(rig, side + "UpperArm")
		assert_float(swung.length()).is_equal_approx(folded, 0.001)
		assert_float(swung.x * out).is_greater(0.05)

		var raised: Animation = _arm_clip(side, Quaternion(Vector3.RIGHT, -PI * 0.6))
		_pose_from(rig, raised)
		var before: Vector3 = _joint_at(rig, side + "Hand")
		CharacterModel.open_arm(raised, rig, side, Vector3(20.0, 10.0, 20.0))
		_pose_from(rig, raised)
		assert_vector(_joint_at(rig, side + "Hand")).is_equal_approx(before, Vector3.ONE * 0.001)


# The room written in a person's cast file reaches their clips: that clip, that arm, once.
func test_a_persons_own_arm_room_opens_only_the_arms_and_clips_it_names() -> void:
	var body_path: String = "user://room_body_%d.tscn" % OS.get_process_id()
	var clips_path: String = "user://room_clips_%d.tscn" % OS.get_process_id()
	var body: Node3D = (load(FIXTURES + "outfit.tscn") as PackedScene).instantiate() as Node3D
	var rig: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var chest: int = rig.add_bone("Chest")
	for side: String in ["Left", "Right"]:
		var above: int = chest
		for joint: String in ["Shoulder", "UpperArm", "LowerArm"]:
			var bone: int = rig.add_bone(side + joint)
			rig.set_bone_parent(bone, above)
			rig.set_bone_rest(bone, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.25, 0.0)))
			above = bone
	_save_scene(body, body_path)
	var library: AnimationLibrary = AnimationLibrary.new()
	for move: StringName in [&"Stroll", &"Nod"]:
		var clip: Animation = Animation.new()
		for side: String in ["Left", "Right"]:
			var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("Rig:" + side + "UpperArm"))
			clip.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
		library.add_animation(move, clip)
	var held: Node = Node.new()
	var player: AnimationPlayer = AnimationPlayer.new()
	player.add_animation_library(&"", library)
	held.add_child(player)
	player.owner = held
	_save_scene(held, clips_path)
	var parts: CharacterParts = CharacterParts.new()
	parts.whole = body_path
	parts.whole_clips = {&"Stroll": clips_path, &"Nod": clips_path}
	parts.whole_clip_names = {&"Stroll": "Stroll", &"Nod": "Nod"}
	parts.left_arm_room = {&"Stroll": Vector3(20.0, 0.0, 0.0)}
	parts.right_arm_room = {&"Nod": Vector3(10.0, 0.0, 0.0)}
	CharacterModel.packs_enabled = true
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = parts
	auto_free(person)
	add_child(person)
	await get_tree().process_frame

	var animator: AnimationPlayer = person.find_children("*", "AnimationPlayer", true, false)[0] \
			as AnimationPlayer
	var turns: Dictionary[String, float] = {}
	for move: String in ["Stroll", "Nod"]:
		var fitted: Animation = animator.get_animation("%s/%s" % [CharacterModel.LIBRARY, move])
		for track: int in fitted.get_track_count():
			var joint: String = fitted.track_get_path(track).get_concatenated_subnames()
			if joint.ends_with("UpperArm") and fitted.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				var turn: Quaternion = fitted.rotation_track_interpolate(track, 0.0)
				turns[move + joint] = rad_to_deg(turn.get_angle()) * signf(turn.z)
	assert_float(turns["StrollLeftUpperArm"]).is_equal_approx(20.0, 0.1)
	assert_float(turns["StrollRightUpperArm"]).is_equal_approx(0.0, 0.1)
	assert_float(turns["NodLeftUpperArm"]).is_equal_approx(0.0, 0.1)
	assert_float(turns["NodRightUpperArm"]).is_equal_approx(-10.0, 0.1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(body_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(clips_path))


# A chest, a shoulder turned as real ones are, and an arm that hangs straight down at rest.
func _arm_rig(side: String) -> Skeleton3D:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	add_child(rig)
	var lean: Basis = Basis(Vector3.FORWARD, 1.3 if side == "Left" else -1.3)
	var rests: Dictionary[String, Transform3D] = {
		"Chest": Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0.0, 1.2, 0.0)),
		side + "Shoulder": Transform3D(Basis(Vector3.RIGHT, -0.3) * lean, Vector3.ZERO),
		side + "UpperArm": Transform3D(lean.inverse(), Vector3.ZERO),
		side + "LowerArm": Transform3D(Basis.IDENTITY, Vector3(0.0, -0.25, 0.0)),
		side + "Hand": Transform3D(Basis.IDENTITY, Vector3(0.0, -0.25, 0.0)),
	}
	for joint: String in rests:
		var bone: int = rig.add_bone(joint)
		rig.set_bone_parent(bone, bone - 1)
		rig.set_bone_rest(bone, rests[joint])
	rig.reset_bone_poses()
	return rig


# Only the upper arm has a track: the import drops a joint that never leaves its rest.
func _arm_clip(side: String, turn: Quaternion) -> Animation:
	var rest: Quaternion = _arm_rig(side).get_bone_rest(2).basis.get_rotation_quaternion()
	var clip: Animation = Animation.new()
	var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, NodePath("Rig:" + side + "UpperArm"))
	var lean: Quaternion = rest.inverse()
	clip.rotation_track_insert_key(track, 0.0, lean.inverse() * turn * lean * rest)
	return clip


# The seated clips were made with the feet twice as wide as the knees (#1006). Bringing them in
# mustn't lift them or turn them.
func test_seated_feet_come_in_under_the_knees_and_stay_on_the_floor() -> void:
	var rig: Skeleton3D = _leg_rig()
	var sat: Animation = _leg_clip([PI * 0.5, PI * 0.5])
	_pose_from(rig, sat)
	var before: Dictionary[String, Transform3D] = _feet(rig)
	CharacterModel.tuck_feet(sat, rig, 0.2, 0.0)
	for at: float in [0.0, 0.5, 1.0]:
		_pose_from(rig, sat, at)
		var after: Dictionary[String, Transform3D] = _feet(rig)
		assert_float(after["Left"].origin.x - after["Right"].origin.x).is_equal_approx(0.2, 0.001)
		for side: String in ["Left", "Right"]:
			assert_float(after[side].origin.y).is_equal_approx(before[side].origin.y, 0.001)
			assert_bool(after[side].basis.is_equal_approx(before[side].basis)).is_true()


# Sitting down: each foot moves by the same step on every frame, so one that was planted still is.
func test_feet_that_are_planted_while_someone_sits_down_do_not_slide() -> void:
	var rig: Skeleton3D = _leg_rig()
	var clip: Animation = _leg_clip([0.3, PI * 0.5])
	var before: Array[Vector3] = []
	for at: float in [0.0, 0.5, 1.0]:
		_pose_from(rig, clip, at)
		before.append(_feet(rig)["Left"].origin)
	CharacterModel.tuck_feet(clip, rig, 0.2, 1.0)
	var steps: Array[Vector3] = []
	for i: int in 3:
		_pose_from(rig, clip, i * 0.5)
		steps.append(_feet(rig)["Left"].origin - before[i])
	assert_float(steps[2].x).is_less(-0.02)
	assert_vector(steps[0]).is_equal_approx(steps[2], Vector3.ONE * 0.002)
	assert_vector(steps[1]).is_equal_approx(steps[2], Vector3.ONE * 0.002)


# A foot that has to end up somewhere else gets there through the air, never along the floor. The
# hips go back as they go down, over a foot that stays where it is.
func test_a_foot_that_changes_place_as_someone_sits_down_is_lifted_there() -> void:
	var rig: Skeleton3D = _leg_rig()
	rig.motion_scale = 0.8
	var clip: Animation = _leg_clip([0.1, PI * 0.5])
	var before: Array[Vector3] = []
	for frame: int in 31:
		_pose_from(rig, clip, frame / 30.0)
		before.append(_feet(rig)["Left"].origin)
	var hips: int = clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(hips, NodePath("Rig:Hips"))
	for i: int in 2:
		var back: float = before[0].z - before[i * 30].z
		clip.position_track_insert_key(hips, i, Vector3(0.0, 0.8, back) / rig.motion_scale)
	CharacterModel.tuck_feet(clip, rig, 0.2, 1.0, _leg_clip([0.1, 0.1]))
	for frame: int in 31:
		_pose_from(rig, clip, frame / 30.0)
		var foot: Vector3 = _feet(rig)["Left"].origin
		var gone: float = before[frame].x - foot.x
		if gone > 0.003 and gone < 0.057:
			assert_float(foot.y - before[frame].y).is_greater(0.005)
	assert_vector(_feet(rig)["Left"].origin).is_equal_approx(
			before[30] + Vector3.LEFT * 0.06, Vector3.ONE * 0.001)


# When the clip itself moves a foot, to sit down (1) or to arrive (-1), the foot changes places
# during that move and at no other time.
func test_a_foot_the_clip_already_moves_changes_place_only_as_it_moves() -> void:
	for seated_at: float in [1.0, -1.0]:
		var rig: Skeleton3D = _leg_rig()
		var clip: Animation = _leg_clip([0.8, PI * 0.5])
		# Still for the first half, and again at the end.
		for track: int in clip.get_track_count():
			clip.track_insert_key(track, 0.5, clip.track_get_key_value(track, 0))
			clip.track_insert_key(track, 0.8, clip.track_get_key_value(track, 2))
		var before: Array[Vector3] = []
		for frame: int in 31:
			_pose_from(rig, clip, frame / 30.0)
			before.append(_feet(rig)["Left"].origin)
		CharacterModel.tuck_feet(clip, rig, 0.2, seated_at, _leg_clip([0.1, 0.1]))
		for frame: int in 31:
			_pose_from(rig, clip, frame / 30.0)
			var foot: Vector3 = _feet(rig)["Left"].origin
			assert_float(foot.y).is_equal_approx(before[frame].y, 0.001)
			if frame <= 15:
				assert_float(foot.x).is_equal_approx(before[frame].x, 0.001)
			elif frame >= 24:
				assert_float(foot.x).is_equal_approx(before[frame].x - 0.06, 0.001)


# The stance in a person's cast file reaches their seated clips and no others, and they stand up
# into the feet they stand with.
func test_a_persons_seated_feet_fit_the_seated_clips_and_meet_their_standing_ones() -> void:
	var body_path: String = "user://feet_body_%d.tscn" % OS.get_process_id()
	var clips_path: String = "user://feet_clips_%d.tscn" % OS.get_process_id()
	var body: Node3D = (load(FIXTURES + "outfit.tscn") as PackedScene).instantiate() as Node3D
	_add_legs(body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
	_save_scene(body, body_path)
	var made: Dictionary[StringName, Animation] = {
		&"Idle": _leg_clip([0.1, 0.1]), &"Wave": _leg_clip([PI * 0.5, PI * 0.5]),
		&"Sitting_Idle": _leg_clip([PI * 0.5, PI * 0.5]),
		&"Sitting_Enter": _leg_clip([0.1, PI * 0.5], 0.15),
		&"Sitting_Exit": _leg_clip([PI * 0.5, 0.1], 0.15),
		&"Bench_Rest": _leg_clip([PI * 0.5, PI * 0.5]),
		&"Arrive_Sit_Thigh": _leg_clip([0.1, PI * 0.5]),
		&"Arrive_Sit_Lap": _leg_clip([0.1, PI * 0.5]),
		&"Sitting_Exit_Lap": _leg_clip([PI * 0.5, 0.1], 0.15),
	}
	var library: AnimationLibrary = AnimationLibrary.new()
	var parts: CharacterParts = CharacterParts.new()
	for move: StringName in made:
		library.add_animation(move, made[move])
		parts.whole_clips[move] = clips_path
		parts.whole_clip_names[move] = String(move)
	var held: Node = Node.new()
	var player: AnimationPlayer = AnimationPlayer.new()
	player.add_animation_library(&"", library)
	held.add_child(player)
	player.owner = held
	_save_scene(held, clips_path)
	parts.whole = body_path
	parts.seated_feet = 0.2
	CharacterModel.packs_enabled = true
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = parts
	auto_free(person)
	add_child(person)
	await get_tree().process_frame

	var animator: AnimationPlayer = person.find_children("*", "AnimationPlayer", true, false)[0] \
			as AnimationPlayer
	var standing: float = _feet_apart(animator, "Idle", 0.0)
	assert_float(standing).is_equal_approx(0.32, 0.001)
	assert_float(_feet_apart(animator, "Wave", 0.0)).is_equal_approx(0.32, 0.001)
	assert_float(_feet_apart(animator, "Sitting_Idle", 0.5)).is_equal_approx(0.2, 0.001)
	assert_float(_feet_apart(animator, "Bench_Rest", 0.5)).is_equal_approx(0.2, 0.001)
	assert_float(_feet_apart(animator, "Arrive_Sit_Thigh", 0.0)).is_equal_approx(0.32, 0.001)
	assert_float(_feet_apart(animator, "Arrive_Sit_Thigh", 1.0)).is_equal_approx(0.2, 0.001)
	assert_float(_feet_apart(animator, "Sitting_Enter", 0.0)).is_equal_approx(standing, 0.001)
	assert_float(_feet_apart(animator, "Sitting_Enter", 1.0)).is_equal_approx(0.2, 0.001)
	assert_float(_feet_apart(animator, "Sitting_Exit", 0.0)).is_equal_approx(0.2, 0.001)
	assert_float(_feet_apart(animator, "Sitting_Exit", 1.0)).is_equal_approx(standing, 0.001)
	# A clip fitted to a twin's own trousers sits as the one it was fitted from does (#1068).
	assert_float(_feet_apart(animator, "Arrive_Sit_Lap", 0.0)).is_equal_approx(0.32, 0.001)
	assert_float(_feet_apart(animator, "Arrive_Sit_Lap", 1.0)).is_equal_approx(0.2, 0.001)
	assert_float(_feet_apart(animator, "Sitting_Exit_Lap", 0.0)).is_equal_approx(0.2, 0.001)
	assert_float(_feet_apart(animator, "Sitting_Exit_Lap", 1.0)).is_equal_approx(standing, 0.001)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(body_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(clips_path))


func _feet_apart(animator: AnimationPlayer, move: String, at: float) -> float:
	var rig: Skeleton3D = _leg_rig()
	_pose_from(rig, animator.get_animation("%s/%s" % [CharacterModel.LIBRARY, move]), at)
	var feet: Dictionary[String, Transform3D] = _feet(rig)
	return feet["Left"].origin.x - feet["Right"].origin.x


# Hips, and two legs that splay outward from the hip to the foot.
func _leg_rig() -> Skeleton3D:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	add_child(rig)
	_add_legs(rig)
	return rig


func _add_legs(rig: Skeleton3D) -> void:
	var hips: int = rig.find_bone("Hips")
	if hips < 0:
		hips = rig.add_bone("Hips")
	rig.set_bone_rest(hips, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.8, 0.0)))
	for side: String in ["Left", "Right"]:
		var out: float = 1.0 if side == "Left" else -1.0
		var above: int = hips
		var places: Dictionary[String, Vector3] = {"UpperLeg": Vector3(0.08 * out, 0.0, 0.0),
				"LowerLeg": Vector3(0.03 * out, -0.4, 0.0), "Foot": Vector3(0.05 * out, -0.4, 0.0)}
		for joint: String in places:
			var bone: int = rig.add_bone(side + joint)
			rig.set_bone_parent(bone, above)
			rig.set_bone_rest(bone, Transform3D(Basis.IDENTITY, places[joint]))
			above = bone
	rig.reset_bone_poses()


# Both thighs raised by these angles, start to end, with the shins hanging back down. With a
# [param lean], the hips tip sideways by that much at the end that is standing.
func _leg_clip(raised: Array[float], lean: float = 0.0) -> Animation:
	var clip: Animation = Animation.new()
	clip.length = 1.0
	if lean != 0.0:
		var hips: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(hips, NodePath("Rig:Hips"))
		for i: int in 2:
			var tip: float = lean if raised[i] < 1.0 else 0.0
			clip.rotation_track_insert_key(hips, i, Quaternion(Vector3.BACK, tip))
	for side: String in ["Left", "Right"]:
		for joint: String in ["UpperLeg", "LowerLeg"]:
			var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("Rig:" + side + joint))
			for i: int in 2:
				var turn: float = -raised[i] if joint == "UpperLeg" else raised[i]
				clip.rotation_track_insert_key(track, i, Quaternion(Vector3.RIGHT, turn))
	return clip


func _feet(rig: Skeleton3D) -> Dictionary[String, Transform3D]:
	return {"Left": rig.get_bone_global_pose(rig.find_bone("LeftFoot")),
			"Right": rig.get_bone_global_pose(rig.find_bone("RightFoot"))}


func _pose_from(rig: Skeleton3D, clip: Animation, at: float = 0.0) -> void:
	rig.reset_bone_poses()
	for track: int in clip.get_track_count():
		var joint: String = clip.track_get_path(track).get_concatenated_subnames()
		rig.set_bone_pose_rotation(rig.find_bone(joint), clip.rotation_track_interpolate(track, at))


func _joint_at(rig: Skeleton3D, joint: String) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(joint)).origin


func _save_scene(node: Node, path: String) -> void:
	var packed: PackedScene = PackedScene.new()
	packed.pack(node)
	node.free()
	assert_int(ResourceSaver.save(packed, path)).is_equal(OK)


# Needs the real art: nothing to check in CI. A clip that leaves the back unsaid keeps the bend of
# whichever clip came before it (#1006).
func test_every_clip_says_how_the_back_is_for_people_who_are_not_the_player() -> void:
	CharacterModel.packs_enabled = true
	for path: String in ["res://data/characters/cast/twin_girl.tres",
			"res://data/characters/cast/bell_ringer.tres"]:
		var parts: CharacterParts = load(path) as CharacterParts
		if not parts.is_whole():
			continue
		var person: CharacterModel = CharacterModel.new()
		person.parts_override = parts
		auto_free(person)
		add_child(person)
		await get_tree().process_frame
		var animator: AnimationPlayer = person.find_children(
				"*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		for move: StringName in animator.get_animation_list():
			var said: PackedStringArray = PackedStringArray()
			var clip: Animation = animator.get_animation(move)
			for track: int in clip.get_track_count():
				said.append(clip.track_get_path(track).get_concatenated_subnames())
			if said.has("Chest"):
				assert_bool(said.has("Spine")).override_failure_message(
						"%s: %s leaves the spine as it finds it" % [path, move]).is_true()


# A shape made on one hand puts another's thumb through its fingers.
func test_each_twin_closes_hands_of_their_own_on_the_knife_and_the_pan() -> void:
	var boy: CharacterParts = load("res://data/characters/cast/twin_boy.tres")
	var girl: CharacterParts = load("res://data/characters/cast/twin_girl.tres")
	assert_str(boy.knife_hand).is_not_equal(girl.knife_hand)
	assert_str(boy.pan_hand).is_not_equal(girl.pan_hand)
	assert_str(boy.board_hand).is_not_equal(girl.board_hand)
	for parts: CharacterParts in [boy, girl]:
		var hands: Dictionary[StringName, String] = {
			parts.knife_hand: "Right", parts.board_hand: "Right", parts.pan_hand: "Left"}
		for shape_name: StringName in hands:
			assert_bool(ArmReach.LAYERS.has_animation(shape_name)).is_true()
			var shape: Animation = ArmReach.LAYERS.get_animation(shape_name)
			for finger: String in ["Index", "Middle", "Ring", "Little", "Thumb"]:
				assert_int(shape.find_track(NodePath("Skeleton3D:%s%sDistal"
						% [hands[shape_name], finger]),
						Animation.TYPE_ROTATION_3D)).is_greater_equal(0)


func test_layered_motion_leaves_feet_and_gameplay_root_to_the_base_clip() -> void:
	for key: StringName in ArmReach.LAYERS.get_animation_list():
		var clip: Animation = ArmReach.LAYERS.get_animation(key)
		for track: int in clip.get_track_count():
			var joint: String = clip.track_get_path(track).get_concatenated_subnames()
			assert_bool(joint in ["Hips", "Root"] or joint.ends_with("Leg")
					or joint.ends_with("Foot") or joint.ends_with("Toes")).is_false()
			assert_int(clip.track_get_type(track)).is_equal(Animation.TYPE_ROTATION_3D)
			if key in [&"walk", &"run", &"run_knife", &"sprint_knife"]:
				var start: Quaternion = clip.rotation_track_interpolate(track, 0.0)
				assert_float(start.angle_to(clip.rotation_track_interpolate(track, 1.0))) \
						.is_less(0.001)


func test_sidehops_mirror_the_chest_but_keep_the_arms_open() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	add_child(rig)
	var chest: int = rig.add_bone("Chest")
	var arm: int = rig.add_bone("LeftUpperArm")
	var layer: CharacterModel.PlayablePosture = CharacterModel.PlayablePosture.new()
	rig.add_child(layer)
	layer.sample(&"hop", 0.0, 1.0)
	layer.blend_motion(0.5)
	layer._apply_motion(rig)
	var lean: float = rig.get_bone_pose_rotation(chest).z
	var spread: Quaternion = rig.get_bone_pose_rotation(arm)
	rig.reset_bone_poses()
	layer.begin_frame()
	layer.sample(&"hop", 0.0, -1.0)
	layer.blend_motion(0.5)
	layer._apply_motion(rig)
	assert_float(absf(lean)).is_greater(0.01)
	assert_float(rig.get_bone_pose_rotation(chest).z).is_equal_approx(-lean, 0.001)
	assert_float(rig.get_bone_pose_rotation(arm).angle_to(spread)).is_less(0.001)


func test_interrupting_a_strike_releases_the_layer_before_a_story_pose() -> void:
	var rig: Skeleton3D = Skeleton3D.new()
	auto_free(rig)
	add_child(rig)
	var joint: int = rig.add_bone("Chest")
	var layer: CharacterModel.PlayablePosture = CharacterModel.PlayablePosture.new()
	rig.add_child(layer)
	layer.begin_frame()
	layer.sample(&"cut_a", 0.5)
	layer.blend_motion(0.016)
	layer._apply_motion(rig)
	assert_float(rig.get_bone_pose_rotation(joint).angle_to(Quaternion.IDENTITY)).is_greater(0.01)
	rig.reset_bone_poses()
	layer.begin_frame()
	layer.clear_motion()
	layer._apply_motion(rig)
	assert_float(rig.get_bone_pose_rotation(joint).angle_to(Quaternion.IDENTITY)).is_less(0.001)


func test_posture_preserves_upright_and_backward_poses_and_limits_correction() -> void:
	assert_float(CharacterModel.PlayablePosture.correction(-0.5)).is_zero()
	assert_float(CharacterModel.PlayablePosture.correction(PI)).is_zero()
	assert_float(CharacterModel.PlayablePosture.correction(0.0)).is_zero()
	assert_float(CharacterModel.PlayablePosture.correction(0.2)).is_equal_approx(0.12, 0.001)
	assert_float(CharacterModel.PlayablePosture.correction(1.3)).is_less(0.6)


func test_stride_reacts_to_grade_only_along_the_run() -> void:
	var bank: Vector3 = Vector3(0, 1, 0.5).normalized()
	var run: Vector3 = Vector3.FORWARD * 4.0
	assert_float(CharacterModel.slope_stride(run, bank)).is_between(0.85, 0.95)
	assert_float(CharacterModel.slope_stride(-run, bank)).is_between(1.05, 1.11)
	assert_float(CharacterModel.slope_stride(Vector3.RIGHT * 4.0, bank)).is_equal(1.0)
	assert_float(CharacterModel.slope_stride(Vector3.ZERO, bank)).is_equal(1.0)


func test_pivot_prefers_the_outside_foot_without_catching_a_swinging_leg() -> void:
	assert_int(Feet.support_foot(1, [0.9, 0.8])).is_equal(1)
	assert_int(Feet.support_foot(1, [0.9, 0.1])).is_equal(0)
	assert_int(Feet.support_foot(0, [0.1, 0.1])).is_equal(-1)


func test_reversal_loads_the_outside_boot_then_releases_it() -> void:
	for angle: float in [-2.8, 2.8]:
		var stride: CharacterModel.StrideChange = CharacterModel.StrideChange.new()
		stride.advance(0.02, Vector3.FORWARD * 5.0, Vector3.FORWARD, 0.0, 3.0)
		assert_int(stride.outside_foot()).is_equal(-1)
		stride.advance(0.05, Vector3.ZERO, Vector3.BACK, angle, 3.0)
		assert_int(stride.outside_foot()).is_equal(1 if angle > 0.0 else 0)
		stride.advance(0.16, Vector3.BACK * 4.0, Vector3.BACK, 0.0, 3.0)
		assert_int(stride.outside_foot()).is_equal(-1)


func test_running_reversal_keeps_its_stride_through_zero_speed() -> void:
	var stride: CharacterModel.StrideChange = CharacterModel.StrideChange.new()
	stride.advance(0.02, Vector3.FORWARD * 5.0, Vector3.FORWARD, 0.0, 3.0)
	stride.advance(0.02, Vector3.ZERO, Vector3.BACK, -2.8, 3.0)
	assert_bool(stride.pivoting()).is_true()
	stride.advance(0.06, Vector3.BACK * 2.0, Vector3.BACK, -0.5, 3.0)
	assert_bool(stride.pivoting()).is_true()
	stride.advance(0.15, Vector3.BACK * 5.0, Vector3.BACK, 0.0, 3.0)
	assert_bool(stride.pivoting()).is_false()


func test_stopping_only_brakes_once_and_a_reset_clears_momentum() -> void:
	var stride: CharacterModel.StrideChange = CharacterModel.StrideChange.new()
	stride.advance(0.02, Vector3.RIGHT * 4.0, Vector3.RIGHT, 0.0, 3.0)
	assert_int(stride.kind).is_equal(CharacterModel.StrideChange.Kind.PUSH)
	stride.advance(0.02, Vector3.RIGHT * 3.5, Vector3.ZERO, 0.0, 3.0)
	assert_int(stride.kind).is_equal(CharacterModel.StrideChange.Kind.BRAKE)
	stride.advance(0.25, Vector3.ZERO, Vector3.ZERO, 0.0, 3.0)
	assert_int(stride.kind).is_equal(CharacterModel.StrideChange.Kind.NONE)
	stride.advance(0.02, Vector3.LEFT * 4.0, Vector3.LEFT, 0.0, 3.0)
	stride.reset()
	stride.advance(0.02, Vector3.ZERO, Vector3.ZERO, 0.0, 3.0)
	assert_int(stride.kind).is_equal(CharacterModel.StrideChange.Kind.NONE)


func test_a_running_landing_resumes_the_stride_without_a_second_push() -> void:
	var stride: CharacterModel.StrideChange = CharacterModel.StrideChange.new()
	stride.reset(true)
	stride.advance(0.016, Vector3.FORWARD * 4.0, Vector3.FORWARD, 0.0, 3.0)
	assert_int(stride.kind).is_equal(CharacterModel.StrideChange.Kind.NONE)


# --- Turning the head ------------------------------------------------------


func test_a_head_given_no_time_turns_at_once() -> void:
	var model: CharacterModel = auto_free(CharacterModel.new())

	model.turn_head(0.7)

	assert_float(model.head_turn).is_equal_approx(0.7, 0.001)


func test_a_head_given_time_eases_towards_the_turn_instead_of_jumping() -> void:
	var model: CharacterModel = auto_free(CharacterModel.new())

	model.turn_head(0.8, 0.5)

	assert_float(model.head_turn).is_equal_approx(0.0, 0.001)
	model._process(0.1)
	var early: float = model.head_turn
	assert_float(early).is_greater(0.0)
	assert_float(early).is_less(0.8)
	model._process(0.15)
	# Easing in and out, so the middle of the turn moves faster than its start.
	assert_float(model.head_turn - early).is_greater(early)
	model._process(0.3)
	assert_float(model.head_turn).is_equal_approx(0.8, 0.001)


func test_a_head_turned_again_part_way_carries_on_from_where_it_is() -> void:
	var model: CharacterModel = auto_free(CharacterModel.new())
	model.turn_head(1.0, 0.5)
	model._process(0.25)
	var part_way: float = model.head_turn

	model.turn_head(0.0, 0.5)

	assert_float(model.head_turn).is_equal_approx(part_way, 0.001)
	model._process(0.5)
	assert_float(model.head_turn).is_equal_approx(0.0, 0.001)


func test_hand_rest_offsets_only_the_forearms_and_preserves_the_idle_motion() -> void:
	var idle: Animation = Animation.new()
	var change: Quaternion = Quaternion(Vector3.FORWARD, 0.16)
	for bone: String in ["LeftLowerArm", "RightLowerArm", "LeftHand"]:
		var track: int = idle.add_track(Animation.TYPE_ROTATION_3D)
		idle.track_set_path(track, NodePath("Body:" + bone))
		idle.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
		idle.rotation_track_insert_key(track, 1.0, change)
	CharacterModel._rest_hands(idle, 12.0)
	for track: int in 3:
		var start: Quaternion = idle.track_get_key_value(track, 0)
		var end: Quaternion = idle.track_get_key_value(track, 1)
		var angle: float = 12.0 if track < 2 else 0.0
		assert_float(rad_to_deg(start.get_angle())).is_equal_approx(angle, 0.01)
		assert_bool((end * start.inverse()).is_equal_approx(change)).is_true()


func test_hair_held_from_one_place_to_the_next_is_not_made_again() -> void:
	var made: Array[int] = [0]
	var make: Callable = func() -> ArrayMesh:
		made[0] += 1
		return ArrayMesh.new()
	var body: ArrayMesh = ArrayMesh.new()
	var made_from: Array = [body.get_instance_id(), &"a test's hair"]
	var worn: ArrayMesh = CharacterModel._shared_hair(made_from, make)
	var held: Array[Resource] = CharacterModel.hair_about()
	assert_bool(held.has(worn) and held.has(body)).is_true()
	# Whoever wore it has gone.
	worn = null
	worn = CharacterModel._shared_hair(made_from, make)
	assert_int(made[0]).is_equal(1)
	worn = null
	held.clear()
	assert_object(CharacterModel._shared_hair(made_from, make)).is_not_null()
	assert_int(made[0]).is_equal(2)


# --- Fingers ----------------------------------------------------------------------


func test_after_a_clip_that_closes_the_fingers_one_without_them_ends_relaxed() -> void:
	var model: CharacterModel = _model_with_hands()
	var joint: int = model.skeleton.find_bone("RightMiddleIntermediate")
	var animator: AnimationPlayer = model._animator
	animator.play("moves/fist")
	animator.advance(0.0)
	model._ease_fingers(1.0)
	assert_float(_bent(model, joint)).is_equal_approx(1.4, 0.01)

	animator.play("moves/stand", 0.0)
	animator.advance(0.0)
	var relaxed: float = deg_to_rad(ArmReach.RESTING_CURL["middle"].y) * CharacterModel.RELAXED_GRIP
	var before: float = 1.4
	for frame: int in 60:
		model._ease_fingers(1.0 / 60.0)
		# The skeleton undoes a modifier's work after drawing: so does this.
		var eased: Quaternion = model.skeleton.get_bone_pose_rotation(joint)
		model._chop_arm._process_modification()
		var shown: float = _bent(model, joint)
		model.skeleton.set_bone_pose_rotation(joint, eased)
		# Never opening flat on the way, nor closing again.
		assert_float(shown).is_between(relaxed - 0.01, before + 0.01)
		before = shown
	assert_float(before).is_equal_approx(relaxed, 0.01)


func test_a_finger_on_its_way_through_its_rest_is_not_curled_up_for_that_frame() -> void:
	var model: CharacterModel = _model_with_hands()
	var joint: int = model.skeleton.find_bone("RightMiddleIntermediate")
	var animator: AnimationPlayer = model._animator
	# From bent back a little to bent in, at rest half way.
	var wag: Animation = Animation.new()
	var track: int = wag.add_track(Animation.TYPE_ROTATION_3D)
	wag.track_set_path(track, NodePath("Rig:RightMiddleIntermediate"))
	wag.rotation_track_insert_key(track, 0.0, Quaternion(Vector3.RIGHT, -0.3))
	wag.rotation_track_insert_key(track, 1.0, Quaternion(Vector3.RIGHT, 0.3))
	wag.length = 1.0
	animator.get_animation_library(&"moves").add_animation(&"wag", wag)
	animator.play("moves/wag")
	for at: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		animator.seek(at, true)
		model._ease_fingers(1.0 / 60.0)
		model._chop_arm._process_modification()
		assert_float(_bent(model, joint)).override_failure_message("at %.2f s" % at) \
				.is_equal_approx(absf(at - 0.5) * 0.6, 0.02)


func test_a_resting_hand_goes_into_and_out_of_a_clip_with_fingers_without_a_jump() -> void:
	var model: CharacterModel = _model_with_hands()
	var joint: int = model.skeleton.find_bone("RightMiddleIntermediate")
	var animator: AnimationPlayer = model._animator
	# Fingers the clip has nearly straight: further from the resting curl than from rest.
	var straight: Animation = Animation.new()
	var track: int = straight.add_track(Animation.TYPE_ROTATION_3D)
	straight.track_set_path(track, NodePath("Rig:RightMiddleIntermediate"))
	straight.rotation_track_insert_key(track, 0.0, Quaternion(Vector3.RIGHT, 0.03))
	animator.get_animation_library(&"moves").add_animation(&"straight", straight)
	animator.play("moves/stand")
	animator.advance(0.0)
	model._ease_fingers(1.0)
	model._chop_arm._process_modification()
	var before: float = _bent(model, joint)
	assert_float(before).is_equal_approx(deg_to_rad(ArmReach.RESTING_CURL["middle"].y), 0.01)
	model.skeleton.set_bone_pose_rotation(joint, Quaternion.IDENTITY)

	for clip: String in ["moves/straight", "moves/stand"]:
		animator.play(clip, 0.0)
		for frame: int in 60:
			animator.advance(1.0 / 60.0)
			model._ease_fingers(1.0 / 60.0)
			var eased: Quaternion = model.skeleton.get_bone_pose_rotation(joint)
			model._chop_arm._process_modification()
			var shown: float = _bent(model, joint)
			model.skeleton.set_bone_pose_rotation(joint, eased)
			assert_float(absf(shown - before)).override_failure_message(
					"%s, frame %d: from %.2f to %.2f" % [clip, frame, before, shown]).is_less(0.13)
			before = shown
		assert_float(before).is_equal_approx(0.03 if clip == "moves/straight"
				else deg_to_rad(ArmReach.RESTING_CURL["middle"].y), 0.02)


func test_a_held_knife_stays_gripped_when_a_scene_takes_control() -> void:
	var model: CharacterModel = _model_with_hands()
	var player: Player3D = model.player
	model._duellist.knife.visible = true
	player.controls_enabled = false
	var joint: int = model.skeleton.find_bone("RightIndexProximal")

	model._shape_hands(1.0)
	model._chop_arm._process_modification()
	var knife: Animation = ArmReach.LAYERS.get_animation(&"knife")
	var track: int = -1
	for i: int in knife.get_track_count():
		if knife.track_get_path(i).get_concatenated_subnames() == "RightIndexProximal":
			track = i
	assert_float(model.skeleton.get_bone_pose_rotation(joint).angle_to(
			knife.rotation_track_interpolate(track, 0.0))).is_less(0.01)

	# A scene's clip that moves the hand itself has it instead.
	model._animator.play("moves/fist", 0.0)
	model._animator.advance(0.0)
	model._shape_hands(1.0)
	model._chop_arm._process_modification()
	assert_float(_bent(model, model.skeleton.find_bone("RightMiddleIntermediate"))) \
			.is_equal_approx(1.4, 0.01)


func test_an_empty_hand_is_a_runners_only_while_they_run() -> void:
	# The loose resting hand used to be laid over the run's fists, so they never showed (#1006).
	var model: CharacterModel = _model_with_hands()
	var animator: AnimationPlayer = model._animator
	animator.get_animation_library(&"moves").add_animation(model.run_animation,
			animator.get_animation(&"moves/fist"))
	var joint: int = model.skeleton.find_bone("LeftMiddleIntermediate")
	# A real finger's rest has a turn of its own, about another axis than it bends on.
	var rest: Quaternion = Quaternion(Vector3.BACK, 0.6)
	model.skeleton.set_bone_rest(joint, Transform3D(Basis(rest)))
	var shown: Callable = func(clip: String, seconds: float) -> float:
		animator.play(clip, 0.0)
		animator.advance(0.0)
		var fist: Quaternion = model.skeleton.get_bone_pose_rotation(joint)
		model._shape_hands(seconds)
		model._arm._process_modification()
		var off: float = model.skeleton.get_bone_pose_rotation(joint).angle_to(fist)
		model.skeleton.set_bone_pose_rotation(joint, fist)
		return off

	# How far the finger is from where the clip has it.
	var loose: float = shown.call("moves/fist", 1.0)
	assert_float(loose).is_greater(0.2)
	# It closes over a few frames, not all at once.
	var first: float = shown.call("moves/" + model.run_animation, 1.0 / 60.0)
	assert_float(first).is_between(0.1, loose)
	var run: float = shown.call("moves/" + model.run_animation, 1.0)
	assert_float(run).is_less(0.01)
	var after: float = shown.call("moves/fist", 1.0)
	assert_float(after).is_equal_approx(loose, 0.01)


func test_getting_up_is_left_with_no_fingers_of_its_own() -> void:
	var clip: Animation = Animation.new()
	for bone: String in ["Hips", "LeftMiddleProximal", "RightThumbDistal", "RightHand"]:
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Rig:" + bone))
	CharacterModel.drop_fingers(clip)
	assert_int(clip.get_track_count()).is_equal(2)
	assert_str(String(clip.track_get_path(1))).is_equal("Rig:RightHand")


func test_the_left_hand_rests_closed_again_once_it_lets_go() -> void:
	var model: CharacterModel = _model_with_hands()
	model._relax_left_hand(false)
	model.grip = 1.0
	model.grip = 0.0
	assert_float(model._arm.relaxed_grip).is_equal(CharacterModel.RELAXED_GRIP)


func test_a_gripping_right_hand_is_not_curled_again_as_the_clip_changes() -> void:
	var model: CharacterModel = _model_with_hands()
	var joint: int = model.skeleton.find_bone("RightMiddleIntermediate")
	for side: int in 2:
		var lift: ArmReach = ArmReach.new()
		model.skeleton.add_child(lift)
		model._lifts.append(lift)
	model.grip_right = auto_free(Node3D.new())
	add_child(model.grip_right)
	model.grip = 1.0
	model._aim_grips()
	# Half way from a clip that shapes the fingers to one that leaves them alone.
	model._resting[joint] = 0.5
	var closed: Quaternion = Quaternion(Vector3.RIGHT, 1.0)
	model.skeleton.set_bone_pose_rotation(joint, closed)
	model._chop_arm._process_modification()
	assert_float(_bent(model, joint)).is_equal_approx(1.0, 0.001)
	model.grip = 0.0
	assert_float(model._chop_arm.relaxed_grip).is_equal(CharacterModel.RELAXED_GRIP)


# A character model wired to a made-up pair of hands, with a clip that closes
# them ("fist") and one with no finger tracks ("stand"), for a player standing
# by. No art needed.
func _model_with_hands() -> CharacterModel:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())
	var model: CharacterModel = auto_free(CharacterModel.new())
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)
	var rig: Skeleton3D = Skeleton3D.new()
	rig.name = "Rig"
	root.add_child(rig)
	for side: String in ["Left", "Right"]:
		var hand: int = rig.add_bone(side + "Hand")
		for bone_called: String in CharacterModel.PROFILE_FINGERS.values():
			if bone_called.begins_with(side):
				var bone: int = rig.add_bone(bone_called)
				rig.set_bone_parent(bone, hand)
				model._finger_joints.append(bone)
	rig.reset_bone_poses()
	var animator: AnimationPlayer = AnimationPlayer.new()
	root.add_child(animator)
	var moves: AnimationLibrary = AnimationLibrary.new()
	var fist: Animation = Animation.new()
	for bone_called: String in ["LeftMiddleIntermediate", "RightMiddleIntermediate"]:
		var curled: int = fist.add_track(Animation.TYPE_ROTATION_3D)
		fist.track_set_path(curled, NodePath("Rig:" + bone_called))
		fist.rotation_track_insert_key(curled, 0.0, Quaternion(Vector3.RIGHT, 1.4))
	moves.add_animation(&"fist", fist)
	moves.add_animation(&"stand", Animation.new())
	animator.add_animation_library(&"moves", moves)
	model.skeleton = rig
	model.player = player
	model._duellist = player.get_node(^"Duellist") as Duellist
	model._animator = animator
	model._has_fingers = true
	model._whole_bones = CharacterModel.PROFILE_FINGERS
	for held: String in ["_arm", "_chop_arm"]:
		var arm: ArmReach = ArmReach.new()
		rig.add_child(arm)
		arm.side = "_l" if held == "_arm" else "_r"
		model._give_fingers(arm, CharacterModel.RELAXED_GRIP)
		model.set(held, arm)
	return model


func _bent(model: CharacterModel, joint: int) -> float:
	return model.skeleton.get_bone_pose_rotation(joint).angle_to(Quaternion.IDENTITY)



func test_a_clip_made_on_their_own_hands_keeps_its_grip() -> void:
	var clips: String = "res://assets/third_party/characters/"
	assert_bool(CharacterModel.is_own_handed(clips + "watch/clips/bram/Write.glb")).is_true()
	assert_bool(CharacterModel.is_own_handed(clips + "nell/clips/approved/Idle.glb")).is_true()
	assert_bool(CharacterModel.is_own_handed(clips + "watch_bram/Talk.glb")).is_false()


func test_a_mug_on_the_bench_is_not_taken_for_the_twins_leaning_together() -> void:
	for clip: String in ["Bench_Drink", "Bench_Drink_Down", "Bench_Drink_Up"] as Array[String]:
		assert_bool(CharacterModel._is_twins_bench(clip)).is_false()
	for clip: String in ["Bench_Nudge", "Bench_Breath"] as Array[String]:
		assert_bool(CharacterModel._is_twins_bench(clip)).is_true()
