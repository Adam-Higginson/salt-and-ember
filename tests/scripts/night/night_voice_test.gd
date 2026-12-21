extends GameTestSuite
## A second cue started as soon as the first ends must get its own bubble.

const NightVoice = preload("res://scripts/night/night_voice.gd")


func test_consecutive_remarks_finish_on_their_own_speakers() -> void:
	var voice: NightVoice = NightVoice.new()
	auto_free(voice)
	var runner: GdUnitSceneRunner = scene_runner(voice)
	var heard: Array[StringName] = []
	voice.said.connect(func(_words: String) -> void: heard.append(voice.who))
	_exchange(voice)
	await physics_ticks(runner, 100)
	assert_array(heard).is_equal([&"twin", &"lantern"])
	assert_bool(voice.is_busy()).is_false()


func _exchange(voice: NightVoice) -> void:
	await voice.cue(&"trees", 0.5)
	await voice.cue(&"gate", 0.5)
