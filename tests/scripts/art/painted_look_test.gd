extends GameTestSuite
## Tests for PaintedLook's depth: crisp near the camera, looser and broader
## further off (#270), as home waters sets it, and unchanged elsewhere.

const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"


func test_home_waters_paints_the_distance_and_keeps_the_foreground_clean() -> void:
	var look: PaintedLook = _home_waters_look()
	# Within a dozen metres (the jetty, the boat) almost no brush.
	for distance: float in [1.0, 5.0, 10.0, 12.0]:
		assert_float(look.brush_share(distance)).is_less(0.12)
	# From the sea, past 60 m, the full brush and a bit more.
	for distance: float in [60.0, 90.0, 150.0]:
		assert_float(look.brush_share(distance)).is_greater_equal(1.6)
	# Growing all the way, never shrinking.
	var before: float = 0.0
	for metres: int in range(0, 120, 2):
		var share: float = look.brush_share(float(metres))
		assert_float(share).is_greater_equal(before - 0.0001)
		before = share


func test_other_scenes_keep_their_painting() -> void:
	# The default starts the growth right in front, as before #270.
	var look: PaintedLook = auto_free(PaintedLook.new())
	assert_float(look.paint_from).is_equal(0.0)
	assert_float(look.brush_share(0.0)).is_equal_approx(look.near_paint, 0.0001)
	assert_float(look.brush_share(look.far_end)).is_equal_approx(look.far_brush, 0.0001)


func test_other_scenes_have_no_far_haze_or_far_paint() -> void:
	# Only a scene that asks for them (home waters) gets the long-range haze and paint.
	var look: PaintedLook = auto_free(PaintedLook.new())
	assert_float(look.haze_far_strength).is_equal(0.0)
	assert_float(look.paint_far_strokes).is_equal(0.0)
	assert_float(look.paint_far_brush).is_equal(1.0)
	assert_float(look.paint_far_tone).is_equal(0.0)


func test_the_filter_shader_reads_where_the_painting_starts() -> void:
	var code: String = (load("res://shaders/painted_filter.gdshader") as Shader).code
	assert_bool(code.contains("uniform float paint_from")).is_true()
	assert_bool(code.contains("smoothstep(paint_from, far_end, -seen.z)")).is_true()


## A PaintedLook set up as home waters sets its own, read from the scene's
## file without building the scene.
func _home_waters_look() -> PaintedLook:
	var look: PaintedLook = auto_free(PaintedLook.new())
	var state: SceneState = (load(HOME_WATERS) as PackedScene).get_state()
	for node: int in state.get_node_count():
		if state.get_node_name(node) != &"PaintedLook":
			continue
		for property: int in state.get_node_property_count(node):
			var name: StringName = state.get_node_property_name(node, property)
			if name in [&"near_paint", &"paint_from", &"far_start", &"far_end", &"far_brush"]:
				look.set(name, state.get_node_property_value(node, property))
	return look
