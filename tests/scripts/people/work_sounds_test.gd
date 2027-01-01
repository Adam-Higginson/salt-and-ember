extends GameTestSuite
## The sound of somebody's work comes and goes with the clip they're playing.

const QUILL: String = "res://assets/audio/ship/stove_fire.ogg"


func test_the_sound_comes_and_goes_with_the_work() -> void:
	var who: Node3D = Node3D.new()
	auto_free(who)
	var animator: CrewAnimator = CrewAnimator.new()
	animator.name = "Animator"
	who.add_child(animator)
	var work: WorkSounds = WorkSounds.new()
	work.sounds = {&"Write": QUILL, &"Sleep": "res://assets/third_party/not_here.ogg"}
	who.add_child(work)
	add_child(who)
	animator.idle_animation = &"Write"
	await _hear()
	assert_str(work.playing()).is_equal(QUILL)
	animator.idle_animation = &"Idle"
	await _hear()
	assert_str(work.playing()).is_empty()
	# Without the sound pack they just work in silence.
	animator.idle_animation = &"Sleep"
	await _hear()
	assert_str(work.playing()).is_empty()


func test_a_moments_sound_is_heard_once_each_time() -> void:
	var work: WorkSounds = WorkSounds.new()
	work.once = {&"Receive": QUILL}
	work.once_at = {&"Receive": 3.0}
	auto_free(work)
	add_child(work)
	assert_bool(work.hear_moment(&"Receive", 2.9)).is_false()
	assert_bool(work.hear_moment(&"Receive", 3.1)).is_true()
	assert_bool(work.hear_moment(&"Receive", 3.2)).is_false()
	assert_bool(work.hear_moment(&"Idle", 4.0)).is_false()
	assert_bool(work.hear_moment(&"Receive", 3.1)).is_true()


func _hear() -> void:
	await get_tree().create_timer(WorkSounds.FADE * 2.0 + 0.2).timeout
