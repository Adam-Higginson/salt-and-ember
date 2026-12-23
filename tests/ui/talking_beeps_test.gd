extends GameTestSuite
## Tests for the beeps under people's words (#864), through the [DialogueBox]
## that makes them, so any scene with a box is covered.

const BOX: PackedScene = preload("res://ui/dialogue_box.tscn")

var _box: DialogueBox
var _beeps: TalkingBeeps


func before_test() -> void:
	_box = BOX.instantiate() as DialogueBox
	auto_free(_box)
	add_child(_box)
	_beeps = _box.get_node("TalkingBeeps") as TalkingBeeps


func after_test() -> void:
	GameSettings.restore_defaults()


func test_a_box_beeps_as_somebody_speaks() -> void:
	_box.show_line(_person(1.0), "Hello there.")
	var heard: bool = false
	for i: int in 30:
		await _ticks(1)
		heard = heard or _beeps.playing
	assert_bool(heard).is_true()


func test_narration_is_silent() -> void:
	_box.show_line(null, "The stove ticks.")
	assert_bool(_beeps.on_letter("T")).is_false()


func test_narration_after_somebody_speaks_is_silent() -> void:
	_box.show_line(_person(1.0), "Hm.")
	_box.show_line(null, "The stove ticks.")
	assert_bool(_beeps.on_letter("T")).is_false()


func test_spaces_are_silent_and_do_not_take_a_turn() -> void:
	_box.show_line(_person(1.0), "a bc")
	assert_bool(_beeps.on_letter("a")).is_true()
	assert_bool(_beeps.on_letter(" ")).is_false()
	assert_bool(_beeps.on_letter("b")).is_false()
	assert_bool(_beeps.on_letter("c")).is_true()


func test_each_speaker_has_their_own_pitch() -> void:
	_box.show_line(_person(0.7), "Hm.")
	_beeps.on_letter("H")
	var deep: float = _beeps.pitch_scale
	_box.show_line(_person(1.5), "Oh!")
	_beeps.on_letter("O")
	assert_float(_beeps.pitch_scale).is_greater(deep)


func test_a_line_finished_early_says_no_more() -> void:
	_box.show_line(_person(1.0), "A long line that somebody is in a hurry to read.")
	var letters: Array[String] = []
	_box.letter_typed.connect(func(letter: String) -> void: letters.append(letter))
	await _ticks(10)
	assert_array(letters).is_not_empty()
	_box.finish_typing()
	letters.clear()
	await _ticks(10)
	assert_array(letters).is_empty()


func test_the_setting_turns_them_down_and_off() -> void:
	_box.show_line(_person(1.0), "Hm.")
	_beeps.on_letter("H")
	var full: float = _beeps.volume_db
	GameSettings.set_talking(0.5)
	_box.show_line(_person(1.0), "Hm.")
	_beeps.on_letter("H")
	assert_float(_beeps.volume_db).is_less(full)
	GameSettings.set_talking(0.0)
	_box.show_line(_person(1.0), "Hm.")
	assert_bool(_beeps.on_letter("H")).is_false()


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _person(pitch: float) -> Person:
	var person: Person = Person.new()
	person.voice_pitch = pitch
	return person
