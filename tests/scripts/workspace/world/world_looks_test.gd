extends GameTestSuite
## Which light and weather a location offers, what applying one changes, and
## that previewing one never touches what would be saved.

const SKY: String = "res://data/art/environments/home_dusk.tres"


func test_a_location_with_only_a_sky_offers_the_games_skies() -> void:
	var root: Node3D = _room()

	var looks: Array[WorldLook] = WorldLooks.for_scene(root, PackedStringArray([SKY]))

	assert_int(looks.size()).is_equal(1)
	assert_str(looks[0].group).is_equal(WorldLook.SKY)
	assert_str(looks[0].title).is_equal("Home dusk")
	assert_bool(looks[0].is_applied()).is_false()


func test_applying_a_sky_is_known_afterwards() -> void:
	var root: Node3D = _room()
	var look: WorldLook = WorldLooks.for_scene(root, PackedStringArray([SKY]))[0]

	for change: Array in look.changes:
		var object: Object = change[0]
		var property: StringName = change[1]
		object.set(property, change[2])

	assert_bool(look.is_applied()).is_true()


func test_no_location_offers_nothing() -> void:
	assert_array(WorldLooks.for_scene(null, PackedStringArray([SKY]))).is_empty()


func test_the_parts_of_a_location_are_its_environment_and_sun() -> void:
	var root: Node3D = _room()

	var parts: Dictionary[String, Object] = WorldLooks.parts(root)

	assert_bool(parts.has("env")).is_true()
	assert_object(parts["sun"]).is_same(root.get_node(^"Sun"))
	assert_bool(parts.has("water")).is_false()


func test_a_preview_changes_a_copy_never_the_saved_environment() -> void:
	var base: Environment = Environment.new()
	base.ambient_light_energy = 0.5
	base.sky = Sky.new()
	base.sky.sky_material = ProceduralSkyMaterial.new()
	var correction: GradientTexture1D = GradientTexture1D.new()
	correction.gradient = Gradient.new()
	base.adjustment_color_correction = correction
	var before: PackedColorArray = correction.gradient.colors
	var values: Dictionary[String, Variant] = {
		"env:ambient_light_energy": 2.0,
		"grade:colors": PackedColorArray([Color.RED, Color.BLUE]),
	}

	var shown: Environment = WorldPreview.environment_for(base, values)

	assert_float(shown.ambient_light_energy).is_equal_approx(2.0, 0.001)
	assert_float(base.ambient_light_energy).is_equal_approx(0.5, 0.001)
	assert_object(shown.sky).is_not_same(base.sky)
	assert_object(shown.sky.sky_material).is_not_same(base.sky.sky_material)
	assert_array(correction.gradient.colors).contains_exactly(Array(before))


func test_previewing_puts_each_view_back_when_it_stops() -> void:
	var root: Node3D = _room()
	add_child(root)
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	var own: Environment = Environment.new()
	camera.environment = own
	var look: WorldLook = WorldLooks.for_scene(root, PackedStringArray([SKY]))[0]
	var preview: WorldPreview = WorldPreview.new()
	var cameras: Array[Camera3D] = [camera]
	var none: Dictionary[StringName, Variant] = {}

	preview.present(cameras, WorldLooks.parts(root), look, none)
	assert_object(camera.environment).is_not_same(own)
	preview.clear()

	assert_object(camera.environment).is_same(own)
	assert_bool(preview.is_showing()).is_false()
	remove_child(root)


func test_the_painted_preview_hangs_a_filter_and_takes_it_down() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	var preview: WorldPreview = WorldPreview.new()
	var cameras: Array[Camera3D] = [camera]
	var parts: Dictionary[String, Object] = {}

	var second: Camera3D = auto_free(Camera3D.new())
	add_child(second)
	cameras.append(second)

	preview.present(cameras, parts, null, PaintedPicture.settings_of())
	assert_object(camera.get_node_or_null(NodePath(WorldPreview.FILTER_NAME))).is_not_null()
	# One does every view.
	assert_int(second.get_child_count()).is_equal(0)
	preview.clear()

	assert_int(camera.get_child_count()).is_equal(0)


func test_rain_offered_is_what_the_time_of_day_would_let_fall() -> void:
	var root: Node3D = _room()
	var time: TimeOfDay = TimeOfDay.new()
	root.add_child(time)
	root.add_child(Weather.new())

	time.clear = 0.5
	var part: WorldLook = _look(root, "weather:downpour")
	assert_float(part.values["weather:intensity"]).is_equal_approx(0.4, 0.001)
	assert_bool(part.blocked).is_false()

	time.clear = 1.0
	var none: WorldLook = _look(root, "weather:downpour")
	for change: Array in none.changes:
		var object: Object = change[0]
		var property: StringName = change[1]
		object.set(property, change[2])
	assert_float(none.values["weather:intensity"]).is_equal(0.0)
	assert_bool(none.blocked).is_true()
	# The numbers are set, but nothing falls: not "in use".
	assert_bool(none.is_applied()).is_false()
	assert_bool(_look(root, "weather:dry").blocked).is_false()


func _look(root: Node, id: String) -> WorldLook:
	for look: WorldLook in WorldLooks.for_scene(root, PackedStringArray()):
		if look.id == id:
			return look
	return null


func test_the_island_storm_offers_its_nights_and_its_rain_in_place_of_the_weathers() -> void:
	var root: Node3D = _room()
	var storm: IslandStorm = IslandStorm.new()
	root.add_child(storm)
	root.add_child(Weather.new())

	var looks: Array[WorldLook] = WorldLooks.for_scene(root, PackedStringArray())

	var ids: Array[String] = []
	for look: WorldLook in looks:
		ids.append(look.id)
	assert_int(ids.filter(func(id: String) -> bool: return id.begins_with("storm:")).size()) \
			.is_equal(WorldLooks.STORMS.size())
	assert_bool(ids.any(func(id: String) -> bool: return id.begins_with("weather:"))).is_false()
	var first: WorldLook = looks.filter(
			func(look: WorldLook) -> bool: return look.id.begins_with("storm:"))[0]
	assert_bool(first.is_applied()).override_failure_message(
			"the island as built is the first look").is_true()



func _room() -> Node3D:
	var root: Node3D = auto_free(Node3D.new())
	var air: WorldEnvironment = WorldEnvironment.new()
	air.name = "Air"
	air.environment = Environment.new()
	root.add_child(air)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	root.add_child(sun)
	return root
