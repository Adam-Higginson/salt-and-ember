extends GameTestSuite
## A scene transition can bring in the next mix before the previous one exits.

const MistVoice = preload("res://scripts/weather/mist_voice.gd")


func test_leaving_the_storm_restores_the_mix_even_if_effects_move() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	var before: int = AudioServer.get_bus_effect_count(master)
	var first: Node = Node.new()
	var second: Node = Node.new()
	auto_free(first)
	auto_free(second)
	add_child(first)
	add_child(second)
	MistVoice.limit_peaks(first)
	MistVoice.limit_peaks(second)
	assert_int(AudioServer.get_bus_effect_count(master)).is_equal(before + 2)
	var later: AudioEffect = AudioServer.get_bus_effect(master, before + 1)
	remove_child(first)
	assert_int(AudioServer.get_bus_effect_count(master)).is_equal(before + 1)
	assert_bool(AudioServer.get_bus_effect(master, before) == later).is_true()
	remove_child(second)
	assert_int(AudioServer.get_bus_effect_count(master)).is_equal(before)
