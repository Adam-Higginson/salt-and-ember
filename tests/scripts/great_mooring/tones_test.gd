extends GameTestSuite
## The dungeon's own sound bus.

const Tones = preload("res://scripts/great_mooring/tones.gd")


func test_coming_back_uses_the_same_bus_and_leaves_nothing_on_the_master() -> void:
	var on_master: int = AudioServer.get_bus_effect_count(0)
	_visit()
	var buses: int = AudioServer.bus_count
	_visit()
	assert_int(AudioServer.bus_count).is_equal(buses)
	var bus: int = AudioServer.get_bus_index(Tones.CAVERN)
	assert_int(bus).is_greater(0)
	assert_int(AudioServer.get_bus_effect_count(bus)).is_equal(1)
	assert_int(AudioServer.get_bus_effect_count(0)).is_equal(on_master)


func _visit() -> void:
	var tones: Tones = Tones.new()
	add_child(tones)
	tones.breathe(0.1, 0.5, false, "nest")
	remove_child(tones)
	tones.free()
