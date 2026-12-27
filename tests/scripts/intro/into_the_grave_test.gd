extends GameTestSuite
## Tests for IntoTheGrave (#230): it waits to be begun, you and the lantern go
## into the sea together, the swim is yours, he comes and gets you, skipping never costs you a part you play before you've had
## the chance, and it ends once, on the white, with the end of the Prologue.

const SCENE: PackedScene = preload("res://scenes/prototype/intro/into_the_grave.tscn")

var _runner: GdUnitSceneRunner = null
var _beat: IntoTheGrave = null


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Input.action_release(&"skip_cutscene")
	Input.action_release(&"interact")
	Game.dialogue.reset()


func test_it_waits_to_be_begun_when_told_to() -> void:
	_start(false)
	await physics_ticks(_runner, 5)

	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.WAITING)
	assert_bool(_beat.begin()).is_true()
	assert_bool(_beat.begin()).is_false()
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.DRIFT)


func test_you_wear_what_you_were_rowing_in() -> void:
	_start(false)
	var rower: CharacterModel = _beat.boat.get_node(^"Rower").find_children("*",
			"CharacterModel", true, false)[0] as CharacterModel
	var you: CharacterModel = _beat.get_node(^"You/Character") as CharacterModel
	assert_str(String(you.outfit_name)).is_equal(String(rower.outfit_name))


func test_you_both_go_into_the_sea_together_and_then_you_swim() -> void:
	_start()
	var you: Node3D = _beat.get_node(^"You") as Node3D
	assert_bool(await _play_until(IntoTheGrave.Beat.CAPSIZE)).is_true()
	assert_float(you.global_position.y).is_greater(-0.5)
	var in_at: Array[int] = [-1, -1]
	for tick: int in 1200:
		if you.global_position.y < -0.8 and in_at[0] < 0:
			in_at[0] = tick
		if _beat.lantern.global_position.y < -0.8 and in_at[1] < 0:
			in_at[1] = tick
		if _beat.beat != IntoTheGrave.Beat.CAPSIZE:
			break
		_carry_on()
		await physics_ticks(_runner, 1)

	assert_array(in_at).not_contains([-1])
	# Neither goes in after the other.
	assert_int(absi(in_at[0] - in_at[1])).is_less_equal(12)
	assert_bool(_beat.is_swimming()).is_true()
	assert_bool(_beat.under).is_true()
	assert_bool(_beat.prompt.is_prompting).is_true()


func test_a_slow_reader_outlasts_the_sounds_and_still_goes_on() -> void:
	_start()
	var left: int = 0
	for tick: int in 6000:
		if _beat.beat == IntoTheGrave.Beat.CAPSIZE:
			break
		# Every passing sound is over long before its line is read. The sea goes round and round.
		for sound: AudioStreamPlayer in _beat._sounds.duplicate():
			if not _goes_round(sound):
				sound.finished.emit()
				left += int(_beat._sounds.has(sound))
		_carry_on()
		await physics_ticks(_runner, 1)

	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.CAPSIZE)
	assert_int(left).is_equal(0)


func _goes_round(sound: AudioStreamPlayer) -> bool:
	var stream: AudioStreamOggVorbis = sound.stream as AudioStreamOggVorbis
	return stream != null and stream.loop


func test_skipping_while_you_are_out_of_sight_gives_you_back() -> void:
	_start()
	var parts: Array[Node] = _beat.get_node(^"You").find_children("*", "VisualInstance3D", true, false)
	var was: Array[int] = []
	for part: Node in parts:
		was.append((part as VisualInstance3D).layers)
	var first: VisualInstance3D = parts[0] as VisualInstance3D
	var hidden: bool = false
	for tick: int in 2400:
		if first.layers == 0:
			hidden = true
			break
		_carry_on()
		await physics_ticks(_runner, 1)
	assert_bool(hidden).is_true()

	_beat.skip()
	await physics_ticks(_runner, 60)

	for i: int in parts.size():
		assert_int((parts[i] as VisualInstance3D).layers).is_equal(was[i])


func test_he_says_each_thing_once_and_in_order() -> void:
	_start()
	var said: Array[StringName] = []
	_beat.conversation.line_said.connect(func(_speaker: Person) -> void:
		var section: StringName = _beat.conversation.section()
		if said.is_empty() or said.back() != section:
			said.append(section))
	assert_bool(await _play_until(IntoTheGrave.Beat.DONE)).is_true()

	var tree: DialogueTree = DialogueLibrary.find(IntoTheGrave.LINES)
	assert_array(tree.errors).is_empty()
	for section: StringName in said:
		assert_int(said.count(section)).is_equal(1)
	# Nothing's spoken that isn't in the script, and nothing in it is left out.
	var written: Array[StringName] = []
	var section: StringName = &""
	for line: String in FileAccess.get_file_as_string(
			"res://data/dialogue/into_the_grave.dlg").split("\n"):
		if line.begins_with("~ "):
			section = StringName(line.trim_prefix("~ ").strip_edges())
		elif line.begins_with("lantern: ") and not written.has(section):
			written.append(section)
	assert_array(said).is_equal(written)


func test_whatever_you_say_to_him_he_answers_and_the_film_goes_on() -> void:
	# The last reply to each question, where the other tests give the first.
	_start()
	var asked: int = 0
	for tick: int in 6000:
		if _beat.beat == IntoTheGrave.Beat.CAPSIZE:
			break
		if _beat.conversation.choices_waiting() > 0:
			asked += 1
			assert_bool(_beat.conversation.choice_texts().size() > 1).is_true()
			_beat.conversation.move_choice(-1)
		_carry_on()
		await physics_ticks(_runner, 1)
	assert_int(asked).is_greater(0)
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.CAPSIZE)


func test_nothing_waits_for_what_you_shout_as_you_go_over() -> void:
	_start()
	assert_bool(await _play_until(IntoTheGrave.Beat.CAPSIZE)).is_true()
	# Nobody presses anything.
	for tick: int in 1200:
		if _beat.conversation.section() == &"let_go":
			break
		await physics_ticks(_runner, 1)
	assert_str(String(_beat.conversation.section())).is_equal("let_go")
	assert_bool(_beat.under).is_true()


func test_he_takes_you_down_and_tells_you_to_let_go_before_you_swim_up() -> void:
	_start()
	var you: Node3D = _beat.get_node(^"You") as Node3D
	var asked_at: Array[float] = []
	_beat.conversation.line_said.connect(func(_speaker: Person) -> void:
		if _beat.conversation.section() == &"let_go":
			asked_at.append(you.global_position.distance_to(_beat.lantern.global_position)))
	assert_bool(await _play_until(IntoTheGrave.Beat.SWIM)).is_true()
	# He asks while you've still got him, and by the swim he's gone from you.
	assert_array(asked_at).is_not_empty()
	for apart: float in asked_at:
		assert_float(apart).is_less(3.0)
	assert_float(you.global_position.distance_to(_beat.lantern.global_position)).is_greater(3.0)
	var depth: float = you.global_position.y
	assert_float(depth).is_less(-15.0)
	assert_float(_beat.lantern.global_position.y).is_less(depth)
	await physics_ticks(_runner, 120)
	assert_float(you.global_position.y).is_greater(depth)


func test_the_film_goes_on_when_your_time_is_up_and_throws_you_back_down() -> void:
	_start()
	await physics_ticks(_runner, 5)
	_beat.skip()
	var swim: GraveSwim = _beat.get_node(^"Swim") as GraveSwim
	swim.seconds = 1.0
	# You don't touch a thing.
	for tick: int in 600:
		if _beat.conversation.is_active():
			break
		await physics_ticks(_runner, 1)
	assert_bool(swim.swimming).is_false()
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.RESCUE)
	assert_str(String(_beat.conversation.section())).is_equal("found")
	assert_float((_beat.get_node(^"You") as Node3D).global_position.y).is_less(-10.0)


func test_the_words_for_swimming_go_when_your_time_is_up() -> void:
	_start()
	await physics_ticks(_runner, 5)
	_beat.skip()
	# Long enough without a kick for him to remind you.
	(_beat.get_node(^"Swim") as GraveSwim).seconds = IntoTheGrave.SWIM_NUDGE + 0.5
	assert_bool(_beat.prompt.is_prompting).is_true()
	for tick: int in 600:
		if _beat.beat == IntoTheGrave.Beat.RESCUE:
			break
		await physics_ticks(_runner, 1)
	await physics_ticks(_runner, 5)
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.RESCUE)
	assert_bool(_beat.prompt.is_prompting).is_false()


func test_skipping_at_once_leaves_you_hearing_the_deep_not_the_fog() -> void:
	_start()
	_beat.pace = 1.0
	await physics_ticks(_runner, 60)
	_beat.skip()
	await physics_ticks(_runner, 360)
	assert_bool(_beat.under).is_true()
	assert_float(_beat._deep_sound.volume_db).is_greater(_beat._fog_sound.volume_db)


func test_a_controller_is_told_which_stick_to_swim_with() -> void:
	_start()
	await physics_ticks(_runner, 5)
	var push: InputEventJoypadMotion = InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_Y
	push.axis_value = -1.0
	InputGlyphs.note(push)
	_beat.skip()
	assert_str(InputGlyphs.spoken(_beat.prompt.shown_text())).contains("Left stick").not_contains("?")
	# The next case starts at the keyboard again.
	InputGlyphs.reset()


func test_youre_out_cold_from_the_wake_until_the_white() -> void:
	_start()
	var face: ShapeFace = FacePerformer.of(_beat.get_node(^"You/Character") as CharacterModel) as ShapeFace
	if face == null:
		# Without the art there's no face to shut.
		return
	assert_bool(await _play_until(IntoTheGrave.Beat.RESCUE)).is_true()
	for tick: int in 6000:
		if _beat.conversation.section() == &"found" or _beat.beat == IntoTheGrave.Beat.DONE:
			break
		await physics_ticks(_runner, 1)
	var least: float = 1.0
	for tick: int in 6000:
		if _beat.beat == IntoTheGrave.Beat.DONE:
			break
		least = minf(least, face.closed_amount)
		_carry_on()
		await physics_ticks(_runner, 1)
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.DONE)
	assert_float(least).is_equal_approx(1.0, 0.01)


func test_he_comes_up_from_below_and_the_rescue_asks_nothing_of_you() -> void:
	_start()
	await physics_ticks(_runner, 5)
	_beat.skip()
	(_beat.get_node(^"Swim") as GraveSwim).seconds = 0.5
	assert_bool(await _play_until(IntoTheGrave.Beat.RESCUE)).is_true()
	var you: Node3D = _beat.get_node(^"You") as Node3D
	var furthest: float = 0.0
	for tick: int in 6000:
		if _beat.conversation.is_active():
			break
		furthest = maxf(furthest, you.global_position.y - _beat.lantern.global_position.y)
		await physics_ticks(_runner, 1)
	assert_float(furthest).is_greater(6.0)
	assert_float(you.global_position.distance_to(_beat.lantern.global_position)).is_less(2.5)
	# His words are read, and that's all there is to press.
	for tick: int in 6000:
		if _beat.beat == IntoTheGrave.Beat.DONE:
			break
		assert_int(_beat.conversation.choices_waiting()).is_equal(0)
		assert_bool(_beat.prompt.is_prompting).is_false()
		_carry_on()
		await physics_ticks(_runner, 1)
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.DONE)


func test_both_your_hands_are_on_his_ring_while_he_takes_you_down() -> void:
	_start()
	var limbs: FilmLimbs = _beat.get_node(^"You/Limbs") as FilmLimbs
	for tick: int in 6000:
		if _beat.conversation.section() == &"let_go":
			break
		if _beat.beat < IntoTheGrave.Beat.CAPSIZE:
			_carry_on()
		await physics_ticks(_runner, 1)
	await physics_ticks(_runner, 20)
	assert_float(limbs.hands).is_equal(1.0)
	# (Without the art there are no hands, and both are 0.)
	for side: int in 2:
		assert_float(limbs.palm_miss(side)).is_less(0.05)
	assert_bool(await _play_until(IntoTheGrave.Beat.SWIM)).is_true()
	assert_float(limbs.hands).is_equal(0.0)


func test_holding_on_tighter_takes_the_better_grip_and_goes_on() -> void:
	assert_bool(await _asked_to_hold_on()).is_true()
	# At its own pace, so the wait for no answer is far longer than the hold.
	_beat.pace = 1.0
	Input.action_press(&"interact")
	await physics_ticks(_runner, int(IntoTheGrave.TIGHTEN_HOLD * 60.0) + 15)

	assert_str(String(_beat.conversation.section())).is_equal("please")
	# (Without the art there's no clip to take the grip with.)
	if _beat._model.clip_length(&"Hold_Tighter") > 0.0:
		assert_float(_beat._tightened).is_greater_equal(0.0)
	assert_str(_beat.prompt.shown_text()).is_empty()


func test_never_holding_on_still_goes_on_after_a_moment() -> void:
	assert_bool(await _asked_to_hold_on()).is_true()
	_beat.pace = 1.0
	await physics_ticks(_runner, int(IntoTheGrave.TIGHTEN_WAIT * 60.0) - 60)
	assert_str(_beat.prompt.shown_text()).contains(IntoTheGrave.TIGHTEN_WORDS)
	await physics_ticks(_runner, 90)

	assert_str(String(_beat.conversation.section())).is_equal("please")
	assert_str(_beat.prompt.shown_text()).is_empty()


func test_letting_go_of_the_button_early_still_goes_on() -> void:
	assert_bool(await _asked_to_hold_on()).is_true()
	_beat.pace = 1.0
	Input.action_press(&"interact")
	await physics_ticks(_runner, 20)
	Input.action_release(&"interact")
	await physics_ticks(_runner, 5)
	assert_float(_beat._tightened).is_less(0.0)
	await physics_ticks(_runner, int(IntoTheGrave.TIGHTEN_WAIT * 60.0))

	assert_str(String(_beat.conversation.section())).is_equal("please")
	assert_str(_beat.prompt.shown_text()).is_empty()


func test_a_button_already_down_from_reading_on_does_not_count_as_holding() -> void:
	Input.action_press(&"interact")
	assert_bool(await _asked_to_hold_on()).is_true()
	_beat.pace = 1.0
	await physics_ticks(_runner, int(IntoTheGrave.TIGHTEN_HOLD * 60.0) + 15)

	assert_str(_beat.prompt.shown_text()).contains(IntoTheGrave.TIGHTEN_WORDS)
	Input.action_release(&"interact")
	await physics_ticks(_runner, 5)
	Input.action_press(&"interact")
	await physics_ticks(_runner, int(IntoTheGrave.TIGHTEN_HOLD * 60.0) + 15)

	assert_str(_beat.prompt.shown_text()).is_empty()


func test_skipping_while_youre_asked_to_hold_on_takes_the_words_away() -> void:
	assert_bool(await _asked_to_hold_on()).is_true()
	# At its own pace, so it's still asking when the skip has been held long enough.
	_beat.pace = 1.0
	Input.action_press(&"skip_cutscene")
	await physics_ticks(_runner, 90)

	assert_bool(_beat.is_swimming()).is_true()
	assert_str(_beat.prompt.shown_text()).not_contains(IntoTheGrave.TIGHTEN_WORDS)


func test_it_ends_once_on_the_white() -> void:
	_start()
	var ends: Array[bool] = []
	_beat.finished.connect(func() -> void: ends.append(_beat.fade.is_white()))
	for tick: int in 6000:
		if not ends.is_empty():
			break
		_carry_on()
		await physics_ticks(_runner, 1)
	await physics_ticks(_runner, 60)

	assert_array(ends).is_equal([true])
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.DONE)
	assert_bool(_beat.fade.is_white()).is_true()
	assert_bool(_beat.conversation.is_active()).is_false()


func test_skipping_the_drift_puts_you_in_the_water_swimming() -> void:
	_start()
	await physics_ticks(_runner, 5)
	_beat.skip()

	assert_bool(_beat.is_swimming()).is_true()
	assert_bool(_beat.under).is_true()
	await physics_ticks(_runner, 60)
	# The film that was running has let go of it.
	assert_bool(_beat.is_swimming()).is_true()
	assert_bool(_beat.conversation.is_active()).is_false()


func test_skipping_while_he_speaks_works_the_same() -> void:
	_start()
	for tick: int in 3000:
		if _beat.conversation.is_active():
			break
		await physics_ticks(_runner, 1)
	assert_bool(_beat.conversation.is_active()).is_true()
	_beat.conversation.skip()
	await physics_ticks(_runner, 30)

	assert_bool(_beat.is_swimming()).is_true()


func test_one_long_hold_of_skip_never_costs_you_the_swim() -> void:
	# The hold that skips the film, or his line, is spent until it's let go of.
	for while_he_speaks: bool in [false, true]:
		_start()
		if while_he_speaks:
			for tick: int in 3000:
				if _beat.conversation.is_active():
					break
				await physics_ticks(_runner, 1)
			assert_bool(_beat.conversation.is_active()).is_true()
		Input.action_press(&"skip_cutscene")
		for tick: int in 300:
			if _beat.is_swimming():
				break
			await physics_ticks(_runner, 1)
		assert_bool(_beat.is_swimming()).is_true()
		await physics_ticks(_runner, 90)
		assert_bool(_beat.is_swimming()).is_true()

		Input.action_release(&"skip_cutscene")
		await physics_ticks(_runner, 2)
		Input.action_press(&"skip_cutscene")
		await physics_ticks(_runner, 90)
		Input.action_release(&"skip_cutscene")
		assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.DONE)


func test_holding_skip_at_a_question_skips_it_too() -> void:
	_start()
	for tick: int in 3000:
		if _beat.conversation.choices_waiting() > 1:
			break
		if _beat.conversation.is_active():
			_beat.conversation.press()
		await physics_ticks(_runner, 1)
	assert_int(_beat.conversation.choices_waiting()).is_greater(1)
	Input.action_press(&"skip_cutscene")
	await physics_ticks(_runner, 90)
	assert_bool(_beat.is_swimming()).is_true()
	assert_bool(_beat.conversation.is_active()).is_false()


func test_holding_start_on_a_controller_skips_and_a_tap_pauses() -> void:
	_start()
	var screen: PauseScreen = _beat.get_node(^"PauseScreen") as PauseScreen
	await physics_ticks(_runner, 2)
	_beat.skip()
	await physics_ticks(_runner, 2)

	# A tap in the swim, where nobody's speaking.
	_press_start(true)
	await physics_ticks(_runner, 5)
	assert_bool(screen.is_open()).is_false()
	_press_start(false)
	await physics_ticks(_runner, 2)
	assert_bool(screen.is_open()).is_true()
	screen.close()
	await physics_ticks(_runner, 2)

	_press_start(true)
	await physics_ticks(_runner, 90)
	assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.DONE)
	_press_start(false)
	await physics_ticks(_runner, 2)
	assert_bool(screen.is_open()).is_false()


func test_skipping_the_swim_or_the_rescue_ends_it_once() -> void:
	for from: IntoTheGrave.Beat in [IntoTheGrave.Beat.SWIM, IntoTheGrave.Beat.GIVING]:
		_start()
		var ends: Array[bool] = []
		_beat.finished.connect(func() -> void: ends.append(true))
		assert_bool(await _play_until(from)).is_true()
		_beat.skip()
		await physics_ticks(_runner, 90)

		assert_int(_beat.beat).is_equal(IntoTheGrave.Beat.DONE)
		assert_array(ends).is_equal([true])
		assert_bool(_beat.fade.is_white()).is_true()
		assert_bool(_beat.prompt.is_prompting).is_false()


# Plays to where you're asked to hold on tighter.
func _asked_to_hold_on() -> bool:
	_start()
	for tick: int in 6000:
		if _beat.prompt.shown_text().contains(IntoTheGrave.TIGHTEN_WORDS):
			return true
		_carry_on()
		await physics_ticks(_runner, 1)
	return false


# Loads the scene, hurried, and begins it (or not).
func _start(begin_now: bool = true) -> void:
	_beat = SCENE.instantiate() as IntoTheGrave
	_beat.begin_on_start = begin_now
	_beat.pace = 0.05
	auto_free(_beat)
	_runner = scene_runner(_beat)
	_beat.prompt.delay_seconds = 0.0


func _press_start(pressed: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_START
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# Reads his lines, and swims.
func _carry_on() -> void:
	if _beat.conversation.is_active():
		_beat.conversation.press()
	if _beat.is_swimming():
		(_beat.get_node(^"Swim") as GraveSwim).swim(Vector2(0.0, -1.0), 0.5)


func _play_until(there: IntoTheGrave.Beat) -> bool:
	for tick: int in 6000:
		if _beat.beat == there:
			return true
		_carry_on()
		await physics_ticks(_runner, 1)
	return false
