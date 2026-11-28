extends GameTestSuite
## Tests for how the island's trees and plants move in the shared wind (#270):
## [IslandWind] mirrors the leaf shader's sums on the CPU, so the motion is
## checked without drawing (and the shader's numbers are checked to match).

const SHADER: String = "res://shaders/island_leaf.gdshader"
const DOWNWIND: Vector2 = Vector2(0.9, 0.43)
const LEAF: Vector3 = Vector3(0.4, 5.0, -0.3)


func test_a_calm_moves_nothing() -> void:
	for time: float in [0.0, 1.3, 7.9]:
		for frac: float in [0.0, 0.5, 1.0]:
			var moved: Vector3 = IslandWind.offset(frac, 6.0, 1.0, time, LEAF, DOWNWIND.normalized(), 0.0, 1.0)
			assert_vector(moved).is_equal(Vector3.ZERO)


func test_the_foot_never_moves() -> void:
	for time: float in [0.0, 2.5, 11.0]:
		var moved: Vector3 = IslandWind.offset(0.0, 6.0, 2.0, time, Vector3.ZERO, DOWNWIND.normalized(), 3.0, 1.0)
		assert_float(moved.length()).is_less(0.0001)


func test_a_gale_moves_the_top_much_more_than_a_breeze() -> void:
	var breeze: float = _furthest(1.0, 0.0)
	var gale: float = _furthest(3.0, 0.0)
	# A 6 m tree's top moves visibly in the breeze, and about three times as far in a gale.
	assert_float(breeze).is_greater(0.25)
	assert_float(gale).is_greater(breeze * 2.5)


func test_it_leans_downwind_and_a_gust_leans_it_further() -> void:
	var direction: Vector2 = DOWNWIND.normalized()
	var still: float = _mean_lean(direction, 0.0)
	var gusting: float = _mean_lean(direction, 1.0)
	assert_float(still).is_greater(0.0)
	assert_float(gusting).is_greater(still * 1.5)


func test_it_sways_back_and_forth() -> void:
	# Over a few seconds the top moves both further and less far downwind.
	var direction: Vector2 = DOWNWIND.normalized()
	var least: float = INF
	var most: float = -INF
	for i: int in 120:
		var moved: Vector3 = IslandWind.offset(1.0, 6.0, 0.7, i * 0.1, LEAF, direction, 1.0, 0.3)
		var along: float = Vector2(moved.x, moved.z).dot(direction)
		least = minf(least, along)
		most = maxf(most, along)
	assert_float(most - least).is_greater(0.15)


func test_each_plant_has_its_own_beat() -> void:
	var a: float = IslandWind.phase_for(Vector3(12.0, 4.0, 30.0))
	var b: float = IslandWind.phase_for(Vector3(14.0, 4.0, 31.0))
	assert_float(a).is_between(0.0, TAU)
	assert_float(absf(a - b)).is_greater(0.1)
	var direction: Vector2 = DOWNWIND.normalized()
	var first: Vector3 = IslandWind.offset(1.0, 6.0, a, 3.0, LEAF, direction, 1.0, 0.0)
	var second: Vector3 = IslandWind.offset(1.0, 6.0, b, 3.0, LEAF, direction, 1.0, 0.0)
	assert_float(first.distance_to(second)).is_greater(0.01)


func test_the_shader_uses_the_same_numbers() -> void:
	var code: String = (load(SHADER) as Shader).code
	var wanted: Dictionary[String, float] = {
		"bend": IslandWind.BEND, "gust_bend": IslandWind.GUST_BEND, "swing": IslandWind.SWING,
		"swing_speed": IslandWind.SWING_SPEED, "flutter": IslandWind.FLUTTER,
		"flutter_speed": IslandWind.FLUTTER_SPEED,
	}
	for uniform: String in wanted:
		var pattern: RegEx = RegEx.create_from_string("uniform float %s = ([0-9.]+);" % uniform)
		var found: RegExMatch = pattern.search(code)
		assert_object(found).override_failure_message("No uniform %s in the shader" % uniform).is_not_null()
		if found != null:
			assert_float(found.get_string(1).to_float()).is_equal_approx(wanted[uniform], 0.0001)
	# The shader reads the shared wind, not its own.
	for global: String in ["wind_direction", "wind_strength", "wind_gust"]:
		assert_bool(code.contains("global uniform")).is_true()
		assert_bool(code.contains(global)).is_true()


func test_the_wind_bent_tree_bends_less_than_a_bush() -> void:
	var source: StandardMaterial3D = StandardMaterial3D.new()
	var tree: ShaderMaterial = IslandLeaves.landmark_material_for(source, 6.0)
	var bend: float = tree.get_shader_parameter(&"bend")
	assert_float(bend).is_equal(IslandLeaves.LANDMARK_BEND)
	assert_float(bend).is_less(IslandWind.BEND)
	var shader: Shader = tree.shader
	assert_str(shader.resource_path).is_equal(SHADER)


## How far the top of a 6 m tree gets from where it stands, over 12 seconds.
func _furthest(strength: float, gust: float) -> float:
	var furthest: float = 0.0
	for i: int in 120:
		var moved: Vector3 = IslandWind.offset(1.0, 6.0, 1.3, i * 0.1, LEAF, DOWNWIND.normalized(), strength, gust)
		furthest = maxf(furthest, moved.length())
	return furthest


## How far downwind the top of a 6 m tree leans on average, over 20 seconds.
func _mean_lean(direction: Vector2, gust: float) -> float:
	var total: float = 0.0
	for i: int in 200:
		var moved: Vector3 = IslandWind.offset(1.0, 6.0, 0.4, i * 0.1, LEAF, direction, 1.0, gust)
		total += Vector2(moved.x, moved.z).dot(direction)
	return total / 200.0
