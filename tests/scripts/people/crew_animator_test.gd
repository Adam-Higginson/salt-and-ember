extends GameTestSuite
## Tests for a crewmate's animations following what's said: idle when nobody
## talks with them, talking through their own lines (taking the talking
## animations in turn), listening to others in their conversation and while
## you choose, and idle again at the end. The model's file is gitignored, so
## these never need it: a stand-in animation player takes its place.

const HERON: PackedScene = preload("res://scenes/prototype/people/heron.tscn")
const HERON_PERSON: Person = preload("res://data/people/heron.tres")
const LANTERN_PERSON: Person = preload("res://data/people/lantern.tres")

const IDLE: StringName = &"idle"
const TALK_A: StringName = &"talk_a"
const TALK_B: StringName = &"talk_b"
const LISTEN: StringName = &"listen"
const WALK: StringName = &"walk"


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_idles_when_nobody_talks_with_them() -> void:
	var animator: CrewAnimator = _animator()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.IDLE)
	assert_str(animator.animation).is_equal(IDLE)


func test_talks_through_their_own_line() -> void:
	var animator: CrewAnimator = _animator()
	animator.hear_line(HERON_PERSON)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.TALK)
	assert_str(animator.animation).is_equal(TALK_A)


func test_takes_the_talking_animations_in_turn_line_by_line() -> void:
	var animator: CrewAnimator = _animator()
	var seen: Array[StringName] = []
	for _line: int in 3:
		animator.hear_line(HERON_PERSON)
		seen.append(animator.animation)
	assert_array(seen).is_equal([TALK_A, TALK_B, TALK_A])


func test_listens_when_someone_else_speaks_in_their_conversation() -> void:
	var animator: CrewAnimator = _animator()
	animator.hear_line(HERON_PERSON)
	animator.hear_line(LANTERN_PERSON)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.LISTEN)
	assert_str(animator.animation).is_equal(LISTEN)
	# A line from nobody in particular is listened to as well.
	animator.hear_line(HERON_PERSON)
	animator.hear_line(null)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.LISTEN)


func test_ignores_conversations_they_arent_in() -> void:
	var animator: CrewAnimator = _animator()
	animator.hear_start(null)
	animator.hear_line(LANTERN_PERSON)
	animator.hear_choices()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.IDLE)


func test_listens_from_the_start_of_a_conversation_begun_with_them() -> void:
	var animator: CrewAnimator = _animator()
	animator.hear_start(animator.crewmate)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.LISTEN)


func test_waits_on_your_reply_then_idles_when_it_ends() -> void:
	var animator: CrewAnimator = _animator()
	animator.hear_line(HERON_PERSON)
	animator.hear_choices()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.LISTEN)
	animator.hear_end()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.IDLE)
	# A fresh conversation starts the talking animations from the first again.
	animator.hear_line(HERON_PERSON)
	assert_str(animator.animation).is_equal(TALK_A)


func test_plays_the_models_animations_and_loops_them() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	assert_str(player.current_animation).is_equal(IDLE)
	for clip: StringName in [IDLE, TALK_A, TALK_B, LISTEN]:
		assert_int(player.get_animation(clip).loop_mode).is_equal(Animation.LOOP_LINEAR)

	animator.hear_line(HERON_PERSON)
	assert_str(player.current_animation).is_equal(TALK_A)
	animator.hear_end()
	assert_str(player.current_animation).is_equal(IDLE)


func test_a_directed_pose_holds_against_the_talk_moods_until_released() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)

	assert_bool(animator.direct(LISTEN, &"hold")).is_true()
	animator.hear_line(HERON_PERSON)

	assert_bool(animator.is_directed()).is_true()
	assert_str(player.current_animation).is_equal(LISTEN)
	# Held, it doesn't loop; and once let go the clip loops as it did before.
	assert_int(player.get_animation(LISTEN).loop_mode).is_equal(Animation.LOOP_NONE)
	animator.release_pose()
	assert_int(player.get_animation(LISTEN).loop_mode).is_equal(Animation.LOOP_LINEAR)
	assert_str(player.current_animation).is_equal(TALK_A)


func test_a_directed_pose_played_once_hands_back_when_it_ends() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	player.get_animation(LISTEN).length = 0.1

	assert_bool(animator.direct(LISTEN)).is_true()
	assert_bool(animator.is_directed()).is_true()
	await get_tree().create_timer(0.3).timeout

	assert_bool(animator.is_directed()).is_false()
	assert_str(player.current_animation).is_equal(IDLE)


func test_directing_a_clip_the_model_hasnt_got_is_refused() -> void:
	var animator: CrewAnimator = _animator()
	_dress_with_stand_in(animator)

	assert_bool(animator.direct(&"nothing", &"loop")).is_false()
	assert_bool(animator.is_directed()).is_false()


func test_an_idle_chosen_later_loops_too() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	var extra: Animation = Animation.new()
	extra.length = 1.0
	player.get_animation_library(&"").add_animation(&"mend", extra)

	animator.set_idle(&"mend")

	assert_str(player.current_animation).is_equal("mend")
	assert_int(extra.loop_mode).is_equal(Animation.LOOP_LINEAR)


func test_a_job_on_the_knees_is_got_down_to_and_got_up_from() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	_add_kneeling_job(player)

	animator.set_idle(&"tend")
	assert_str(player.current_animation).is_equal("tend_Down")
	assert_bool(animator.is_down()).is_true()
	await get_tree().create_timer(0.3).timeout
	assert_str(player.current_animation).is_equal("tend")

	animator.set_idle(IDLE)
	assert_str(player.current_animation).is_equal("tend_Up")
	assert_bool(animator.is_directed()).is_true()
	await get_tree().create_timer(0.3).timeout
	assert_str(player.current_animation).is_equal(IDLE)
	assert_bool(animator.is_down()).is_false()


func test_they_get_off_their_knees_to_talk_and_go_down_again_after() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	_add_kneeling_job(player)
	animator.set_idle(&"tend")
	await get_tree().create_timer(0.3).timeout

	animator.hear_start(animator.crewmate)
	assert_str(player.current_animation).is_equal("tend_Up")
	await get_tree().create_timer(0.3).timeout
	assert_str(player.current_animation).is_equal(LISTEN)

	animator.hear_end()
	assert_str(player.current_animation).is_equal("tend_Down")


func test_somebody_in_a_seat_stays_in_it_to_talk() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	_add_seat(player)

	animator.set_idle(&"Sitting_Talking")
	assert_str(player.current_animation).is_equal("Sitting_Enter")
	await get_tree().create_timer(0.3).timeout
	animator.hear_start(animator.crewmate)
	assert_str(player.current_animation).is_equal("Sitting_Talking")
	assert_bool(animator.is_seated()).is_true()
	animator.hear_end()

	# Nor does the body swing round under them to face you.
	assert_bool(animator.crewmate.keeps_seat).is_true()

	animator.set_idle(IDLE)
	assert_str(player.current_animation).is_equal("Sitting_Exit")
	await get_tree().create_timer(0.3).timeout
	assert_bool(animator.is_seated()).is_false()
	assert_bool(animator.crewmate.keeps_seat).is_false()


func test_somebody_placed_in_a_seat_is_sitting_already() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	_add_seat(player)

	animator.set_idle(&"Sitting_Talking")
	animator.skip_getting_down()

	assert_str(player.current_animation).is_equal("Sitting_Talking")
	assert_bool(animator.is_seated()).is_true()
	assert_bool(animator.is_directed()).is_false()


func test_a_gesture_does_not_follow_somebody_to_where_they_are_put() -> void:
	var animator: CrewAnimator = _animator()
	_dress_with_stand_in(animator)
	animator.direct(IDLE, &"once")
	animator.start_standing(IDLE)
	# A cutscene's own pose is the cutscene's to let go.
	assert_bool(animator.is_directed()).is_true()
	animator.release_pose()

	animator._gesture = animator.pose_number() + 1
	animator.direct(IDLE, &"once")
	animator.start_standing(IDLE)
	assert_bool(animator.is_directed()).is_false()


func test_somebody_put_elsewhere_by_the_story_stands_there_at_once() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	_add_kneeling_job(player)
	animator.set_idle(&"tend")

	animator.start_standing(IDLE)

	assert_str(player.current_animation).is_equal(IDLE)
	assert_bool(animator.is_directed()).is_false()
	assert_bool(animator.is_down()).is_false()


func test_a_missing_animation_leaves_the_last_one_playing() -> void:
	var animator: CrewAnimator = _animator()
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	animator.listen_animation = &"not_in_the_file"
	animator.hear_line(HERON_PERSON)
	animator.hear_choices()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.LISTEN)
	assert_str(player.current_animation).is_equal(TALK_A)


func test_the_heron_talks_in_a_running_conversation_and_idles_after() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var heron: Crewmate = HERON.instantiate() as Crewmate
	heron.position = Vector3(0, 0, -1.2)
	player.get_parent().add_child(heron)
	var conversation: Conversation = new_conversation(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	var animator: CrewAnimator = heron.get_node("Animator") as CrewAnimator
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.IDLE)

	var tree: DialogueTree = DialogueScript.parse("heron: Aye.\nlantern: Hello!", &"test")
	assert_bool(conversation.begin_tree(tree, player, heron)).is_true()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.TALK)
	conversation.press()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.LISTEN)

	conversation.stop()
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.IDLE)


func test_walks_while_their_walker_moves_them() -> void:
	var animator: CrewAnimator = _animator()
	animator.walk_animation = WALK

	animator.hear_walking(true)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.WALK)
	assert_str(animator.animation).is_equal(WALK)

	animator.hear_walking(false)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.IDLE)


func test_the_walk_is_played_as_fast_as_the_ground_goes_by() -> void:
	var animator: CrewAnimator = _animator()
	animator.walk_animation = WALK
	animator.walk_covers = 2.0
	var walker: CrewWalker = CrewWalker.new()
	auto_free(walker)
	walker.speed = 1.0
	animator.walker = walker
	var player: AnimationPlayer = _dress_with_stand_in(animator)
	player.get_animation_library(&"").add_animation(WALK, Animation.new())

	animator.hear_walking(true)
	assert_float(player.get_playing_speed()).is_equal_approx(0.5, 0.001)
	animator.hear_walking(false)
	assert_float(player.get_playing_speed()).is_equal_approx(1.0, 0.001)


func test_a_line_said_on_the_move_is_walked_and_talked_once_they_stop() -> void:
	var animator: CrewAnimator = _animator()
	animator.walk_animation = WALK
	animator.hear_walking(true)

	animator.hear_line(HERON_PERSON)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.WALK)
	animator.hear_walking(false)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.TALK)

	animator.hear_end()
	animator.hear_walking(true)
	assert_int(animator.mood).is_equal(CrewAnimator.Mood.WALK)


func test_borrows_a_walk_from_a_file_missing_does_nothing() -> void:
	var animator: CrewAnimator = _animator()
	animator.walk_animation = WALK
	animator.walk_animation_from = "res://not/a/file.glb"
	var player: AnimationPlayer = _dress_with_stand_in(animator)

	assert_bool(player.has_animation(WALK)).is_false()


# An animator for the heron with stand-in animation names and no model yet.
func _animator() -> CrewAnimator:
	var crewmate: Crewmate = Crewmate.new()
	auto_free(crewmate)
	crewmate.person = HERON_PERSON
	var animator: CrewAnimator = CrewAnimator.new()
	auto_free(animator)
	animator.crewmate = crewmate
	animator.idle_animation = IDLE
	animator.talk_animations = [TALK_A, TALK_B]
	animator.listen_animation = LISTEN
	animator.blend_seconds = 0.0
	return animator


# A job done on the knees, with its ways down and up.
func _add_seat(player: AnimationPlayer) -> void:
	for clip: StringName in [&"Sitting_Talking", &"Sitting_Enter", &"Sitting_Exit"]:
		var animation: Animation = Animation.new()
		animation.length = 1.0 if clip == &"Sitting_Talking" else 0.1
		player.get_animation_library(&"").add_animation(clip, animation)


func _add_kneeling_job(player: AnimationPlayer) -> void:
	for clip: StringName in [&"tend", &"tend_Down", &"tend_Up"]:
		var animation: Animation = Animation.new()
		animation.length = 1.0 if clip == &"tend" else 0.1
		player.get_animation_library(&"").add_animation(clip, animation)


# Gives [param animator] a model holding an animation player with the
# stand-in animations, as the model's file would, and returns the player.
func _dress_with_stand_in(animator: CrewAnimator) -> AnimationPlayer:
	var model: ThirdPartyModel = ThirdPartyModel.new()
	auto_free(model)
	add_child(model)
	var body: Node3D = Node3D.new()
	var player: AnimationPlayer = AnimationPlayer.new()
	body.add_child(player)
	var library: AnimationLibrary = AnimationLibrary.new()
	for clip: StringName in [IDLE, TALK_A, TALK_B, LISTEN]:
		var animation: Animation = Animation.new()
		animation.length = 1.0
		library.add_animation(clip, animation)
	player.add_animation_library(&"", library)
	model.add_child(body)
	model.model = body
	animator.model = model
	add_child(animator)
	return player


func test_borrows_a_named_clip_from_a_missing_file_does_nothing() -> void:
	var animator: CrewAnimator = _animator()
	animator.borrowed = {&"Talk": "res://not/a/file.glb#Talk_with_Hands_Open"}
	var player: AnimationPlayer = _dress_with_stand_in(animator)

	assert_bool(player.has_animation(&"Talk")).is_false()
