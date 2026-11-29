extends GameTestSuite
## Tests for the lamps' streaks as placed in home_waters.tscn (#274): the
## registry finds the island's lamps and windows, and the low ones by the
## jetty shine on the water.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _home: Node3D = null


func before_test() -> void:
	_home = auto_free((load(SCENE) as PackedScene).instantiate() as Node3D)
	add_child(_home)


func _reflections() -> LampReflections:
	var reflections: LampReflections = _home.get_node(^"LampReflections") as LampReflections
	reflections.refresh()
	return reflections


func test_every_lamp_post_and_window_is_found() -> void:
	var reflections: LampReflections = _reflections()
	for lamp: Node in _home.get_node(^"Island/Lamps").get_children():
		var light: OmniLight3D = lamp.get_node(^"LanternHook/Lantern/Light") as OmniLight3D
		assert_array(reflections.lights).contains([light])
	for cottage: Node in _home.get_node(^"Island").get_children():
		var window: OmniLight3D = cottage.get_node_or_null(^"WindowLight") as OmniLight3D
		if window != null:
			assert_array(reflections.lights).contains([window])


func test_the_jetty_lamps_and_window_shine_on_the_water() -> void:
	var reflections: LampReflections = _reflections()
	var jetty_lamp: OmniLight3D = _home.get_node(^"Island/Lamps/Lamp1/LanternHook/Lantern/Light") as OmniLight3D
	var jetty_window: OmniLight3D = _home.get_node(^"Island/JettyCottage/WindowLight") as OmniLight3D
	assert_array(reflections.shining()).contains([jetty_lamp, jetty_window])


func test_the_bow_lanterns_glow_is_left_out() -> void:
	# The lantern spirit's own glow rides right under the camera; it isn't a
	# lamp on the island, so it lays no streak.
	var bow: OmniLight3D = _home.get_node(^"Rowboat/BowPole/Light") as OmniLight3D
	assert_array(_reflections().lights).not_contains([bow])
