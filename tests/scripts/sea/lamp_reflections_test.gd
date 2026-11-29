extends GameTestSuite
## Tests for LampReflections (#274): it finds the lamps and windows, hands
## the water only the lit ones, follows them as they move, and the water
## shader takes as many as it hands over.

const LANTERN_SCENE: String = "res://scenes/prototype/props/lantern.tscn"
const REFLECTIONS_SCENE: String = "res://scenes/prototype/weather/lamp_reflections.tscn"
const DUSK_WATER: ShaderMaterial = preload("res://assets/placeholder/materials/water_dusk.tres")
const WATER_BODY: String = "res://shaders/water.gdshaderinc"

var _world: Node3D = null
var _water: ShaderMaterial = null


func before_test() -> void:
	_world = auto_free(Node3D.new())
	add_child(_world)
	# A copy, so the tests never change the real dusk sea's material.
	_water = DUSK_WATER.duplicate() as ShaderMaterial


## A lantern hung [param high] metres above the water at [param x], [param z].
func _lantern(x: float, z: float, high: float = 3.0) -> Lantern:
	var lantern: Lantern = (load(LANTERN_SCENE) as PackedScene).instantiate() as Lantern
	_world.add_child(lantern)
	lantern.global_position = Vector3(x, high, z)
	return lantern


func _window(x: float, z: float, high: float, called: StringName = LampReflections.WINDOW_LIGHT) -> OmniLight3D:
	# Each in its own cottage, as in the game: siblings can't share a name.
	var cottage: Node3D = Node3D.new()
	_world.add_child(cottage)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = called
	light.light_energy = 1.5
	cottage.add_child(light)
	light.global_position = Vector3(x, high, z)
	return light


## The registry, looking under the test world, with a sea at height 0.
func _reflections() -> LampReflections:
	var sea: MeshInstance3D = MeshInstance3D.new()
	sea.material_override = _water
	_world.add_child(sea)
	var reflections: LampReflections = (load(REFLECTIONS_SCENE) as PackedScene).instantiate() as LampReflections
	reflections.sea = sea
	reflections.search = _world
	_world.add_child(reflections)
	reflections.refresh()
	return reflections


func _spot(index: int) -> Vector4:
	var spots: PackedVector4Array = _water.get_shader_parameter(&"lamp_spot")
	return spots[index]


func _count() -> int:
	var count: int = _water.get_shader_parameter(&"lamp_count")
	return count


func test_a_lit_lamp_makes_a_streak_and_an_unlit_one_does_not() -> void:
	var lantern: Lantern = _lantern(2.0, 5.0)
	var reflections: LampReflections = _reflections()
	var light: OmniLight3D = lantern.get_node(^"Light") as OmniLight3D
	assert_array(reflections.shining()).contains_exactly([light])
	assert_int(_count()).is_equal(1)
	assert_float(_spot(0).w).is_greater(0.0)

	lantern.lit = false
	reflections.refresh()
	assert_array(reflections.shining()).is_empty()
	assert_int(_count()).is_equal(0)

	lantern.lit = true
	reflections.refresh()
	assert_int(_count()).is_equal(1)


func test_the_streak_follows_its_light() -> void:
	var lantern: Lantern = _lantern(2.0, 5.0)
	_reflections()
	var light: OmniLight3D = lantern.get_node(^"Light") as OmniLight3D
	var reflections: LampReflections = _world.get_node(^"LampReflections") as LampReflections
	var first: Vector4 = _spot(0)
	assert_vector(Vector3(first.x, first.y, first.z)).is_equal_approx(light.global_position, Vector3.ONE * 0.001)

	lantern.global_position += Vector3(6.0, 0.5, -3.0)
	reflections.refresh()
	var moved: Vector4 = _spot(0)
	assert_vector(Vector3(moved.x, moved.y, moved.z)).is_equal_approx(light.global_position, Vector3.ONE * 0.001)
	assert_float(moved.x - first.x).is_equal_approx(6.0, 0.001)


func test_windows_are_found_by_name_and_other_lights_are_not() -> void:
	var window: OmniLight3D = _window(0.0, 0.0, 3.0)
	_window(4.0, 0.0, 3.0, &"Spark")
	var reflections: LampReflections = _reflections()
	assert_array(reflections.lights).contains_exactly([window])
	assert_array(reflections.shining()).contains_exactly([window])
	# Its colour is warmed by the tint, and handed over linear.
	var colours: PackedVector4Array = _water.get_shader_parameter(&"lamp_color")
	var expected: Color = (window.light_color * reflections.tint).srgb_to_linear()
	assert_float(colours[0].y).is_equal_approx(expected.g, 0.001)
	assert_float(colours[0].z).is_less(colours[0].x)


func test_the_buoy_lamp_shines_once_it_is_lit() -> void:
	var buoy: Node3D = (load("res://scenes/props/home/buoy.tscn") as PackedScene).instantiate() as Node3D
	_world.add_child(buoy)
	var reflections: LampReflections = _reflections()
	var lamp: BuoyLamp = buoy.get_node(^"Lamp") as BuoyLamp
	assert_array(reflections.lights).contains([lamp.light])
	# Dead and dark at first.
	assert_array(reflections.shining()).is_empty()
	lamp.light_up()
	# Its glow comes up over glow_seconds, on physics ticks.
	for _tick: int in int(lamp.glow_seconds * 60.0) + 10:
		await get_tree().physics_frame
	reflections.refresh()
	assert_array(reflections.shining()).contains_exactly([lamp.light])


func test_lights_high_up_the_hill_fade_out() -> void:
	var reflections: LampReflections = _reflections()
	var low: OmniLight3D = _window(0.0, 0.0, 3.0)
	var middle: OmniLight3D = _window(0.0, 0.0, (reflections.fade_from + reflections.fade_to) * 0.5)
	var high: OmniLight3D = _window(0.0, 0.0, reflections.fade_to + 2.0)
	assert_float(reflections.strength_of(low)).is_equal_approx(low.light_energy, 0.001)
	assert_float(reflections.strength_of(middle)).is_between(0.01, middle.light_energy - 0.01)
	assert_float(reflections.strength_of(high)).is_equal(0.0)


func test_a_light_added_later_is_taken_in() -> void:
	var reflections: LampReflections = _reflections()
	assert_array(reflections.lights).is_empty()
	var window: OmniLight3D = _window(1.0, 1.0, 2.5)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_array(reflections.lights).contains_exactly([window])


func test_no_more_lights_than_the_shader_takes() -> void:
	for i: int in LampReflections.LIMIT + 4:
		_window(float(i), 0.0, 3.0)
	var reflections: LampReflections = _reflections()
	assert_int(reflections.shining().size()).is_equal(LampReflections.LIMIT)
	assert_int(_count()).is_equal(LampReflections.LIMIT)
	# The script's limit is the shader's array size.
	var body: String = FileAccess.get_file_as_string(WATER_BODY)
	assert_str(body).contains("#define LAMP_LIMIT %d" % LampReflections.LIMIT)
	var spots: PackedVector4Array = _water.get_shader_parameter(&"lamp_spot")
	assert_int(spots.size()).is_equal(LampReflections.LIMIT)


func test_switched_off_or_gone_it_leaves_the_water_dark() -> void:
	_lantern(2.0, 5.0)
	var reflections: LampReflections = _reflections()
	assert_int(_count()).is_equal(1)
	reflections.enabled = false
	assert_int(_count()).is_equal(0)
	reflections.enabled = true
	reflections.refresh()
	assert_int(_count()).is_equal(1)
	# The real material is shared and outlives a scene, so leaving puts it out.
	_world.remove_child(reflections)
	assert_int(_count()).is_equal(0)
	reflections.free()

