extends GameTestSuite
## Tests for the title's own small world (#974): it's cut from home waters by name, so a
## part that's renamed there must be renamed here too, and what's kept must stand alone.

var _home: PackedScene = null


func before() -> void:
	_home = load(OpeningFlow.HOME_WATERS_SCENE) as PackedScene


func test_everything_it_keeps_is_in_home_waters() -> void:
	var waters: TitleWaters = _waters()
	for part: String in TitleWaters.KEPT:
		assert_object(waters.get_node_or_null(part)).override_failure_message(
				"home waters has no %s for the title to keep" % part).is_not_null()
	for part: String in TitleWaters.KEPT_ON_THE_ISLAND:
		assert_object(waters.get_node_or_null("Island/" + part)).override_failure_message(
				"the island has no %s for the title to keep" % part).is_not_null()
	for part: String in TitleWaters.KEPT_ON_SCREEN:
		assert_object(waters.get_node_or_null("Screen/" + part)).override_failure_message(
				"the screen has no %s for the title to keep" % part).is_not_null()


func test_nothing_kept_points_at_something_that_went() -> void:
	var waters: TitleWaters = _waters()
	var waiting: Array[Node] = [waters]
	while not waiting.is_empty():
		var part: Node = waiting.pop_back()
		waiting.append_array(part.get_children())
		if part.get_script() == null:
			continue
		for property: Dictionary in part.get_property_list():
			var usage: int = property["usage"]
			var name: String = property["name"]
			if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE):
				continue
			var value: Variant = part.get(name)
			assert_bool(typeof(value) == TYPE_OBJECT and not is_instance_valid(value)) \
					.override_failure_message("%s.%s was freed" % [part.name, name]).is_false()


func test_it_holds_the_title_over_a_quiet_sea_with_the_island_beyond() -> void:
	var waters: TitleWaters = TitleWaters.made_from(_home)
	auto_free(waters)
	var home_waves: WaveSettings = (waters.get_node(^"SeaSurface") as Sea).settings
	var full: float = home_waves.layers[0].amplitude
	add_child(waters)
	assert_int(waters.title.phase).is_equal(HomeTitle.Phase.HELD)
	assert_float((waters.get_node(^"SeaSurface") as Sea).settings.layers[0].amplitude) \
			.is_less(full)
	# The scene's own waves are left as they were, for the island that's made next.
	assert_float(home_waves.layers[0].amplitude).is_equal(full)
	assert_float(waters.title.boat.global_position.distance_to(
			(waters.get_node(^"HomeCentre") as Node3D).global_position)).is_greater(170.0)


func test_the_scene_has_the_painted_logo_without_the_title_menu() -> void:
	# The film plays in a home waters of its own, which the menu is never added to (#1052).
	var logo: TextureRect = _waters().get_node_or_null(
			^"Screen/OpeningTitle/Name/Logo") as TextureRect
	assert_object(logo).is_not_null()
	assert_object(logo.texture).is_same(VoyageMenu.LOGO)
	assert_bool(logo.visible).is_true()


func _waters() -> TitleWaters:
	var waters: TitleWaters = TitleWaters.made_from(_home)
	auto_free(waters)
	add_child(waters)
	return waters
