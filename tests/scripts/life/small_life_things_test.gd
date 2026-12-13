extends GameTestSuite
## Tests for the moths, dusk motes, washing line and cloud shadows (#258): they
## stay where they should, follow the shared wind, and are the same for a
## given seed.

const CLOSE: Vector3 = Vector3(0.001, 0.001, 0.001)

var _wind: WindModel = null


func before_test() -> void:
	_wind = WindModel.new()


func _lamp(at: Vector3) -> Node3D:
	var node: Node3D = auto_free(Node3D.new())
	add_child(node)
	node.global_position = at
	return node


# --- Moths ---

func _moths(seed_value: int = 258) -> Moths:
	var moths: Moths = auto_free(Moths.new())
	moths.seed_value = seed_value
	add_child(moths)
	var lanterns: Array[Node3D] = [_lamp(Vector3(5.0, 3.0, 5.0)), _lamp(Vector3(-8.0, 6.0, 2.0))]
	moths.set_lanterns(lanterns)
	return moths


func test_there_are_a_few_moths_per_lamp() -> void:
	var moths: Moths = _moths()
	assert_int(moths.count()).is_equal(6)
	assert_int(moths.multimesh.instance_count).is_equal(6)


func test_moths_stay_close_to_their_flame() -> void:
	var moths: Moths = _moths()
	for i: int in moths.count():
		for t: int in 200:
			assert_float(moths.offset_at(i, float(t) * 0.37).length()).is_less(1.4)


func test_moths_circle_outside_the_glass_without_leaving_the_lamplight() -> void:
	var moths: Moths = _moths()
	for i: int in moths.count():
		for tick: int in 48:
			var at: Vector3 = moths.offset_at(i, tick * 0.15)
			assert_float(Vector2(at.x, at.z).length()).is_greater(0.21)
			assert_float(at.length()).is_less(moths.max_stray)


func test_moths_are_the_same_for_a_seed() -> void:
	var one: Moths = _moths(4)
	var two: Moths = _moths(4)
	var other: Moths = _moths(5)
	assert_vector(one.offset_at(2, 3.3)).is_equal(two.offset_at(2, 3.3))
	assert_vector(one.offset_at(2, 3.3)).is_not_equal(other.offset_at(2, 3.3))


func test_a_lantern_put_out_loses_its_moths() -> void:
	var scene: PackedScene = load("res://scenes/prototype/props/lantern.tscn") as PackedScene
	var lantern: Lantern = auto_free(scene.instantiate() as Lantern)
	add_child(lantern)
	var moths: Moths = auto_free(Moths.new())
	add_child(moths)
	assert_bool(moths.is_lit(lantern)).is_true()
	lantern.lit = false
	assert_bool(moths.is_lit(lantern)).is_false()


# --- Dusk motes ---

func _motes(seed_value: int = 258) -> DuskMotes:
	var motes: DuskMotes = auto_free(DuskMotes.new())
	motes.seed_value = seed_value
	add_child(motes)
	return motes


func test_motes_are_sparse_and_low_over_land() -> void:
	var terrain: Terrain3D = new_test_terrain(3.0)
	var motes: DuskMotes = _motes()
	assert_int(motes.anchors.size()).is_between(1, 16)
	for at: Vector3 in motes.anchors:
		var ground: float = GroundSnap.height_or_sea(terrain, at.x, at.z)
		assert_float(ground).is_greater(2.5)
		assert_float(at.y - ground).is_between(0.4, 1.8)


func test_every_mote_stays_inside_the_island_bounds() -> void:
	new_test_terrain(3.0)
	for seed_value: int in [1, 2, 3, 4, 258]:
		var motes: DuskMotes = _motes(seed_value)
		for at: Vector3 in motes.anchors:
			assert_bool(HomeGulls.within_island(at)).is_true()
		for i: int in motes.anchors.size():
			for t: int in 60:
				assert_bool(HomeGulls.within_island(motes.position_at(i, float(t) * 7.0))) \
						.is_true()


func test_motes_keep_clear_of_buildings() -> void:
	new_test_terrain(3.0)
	var motes: DuskMotes = auto_free(DuskMotes.new())
	add_child(motes)
	var building: Vector2 = Vector2(14.0, 46.0)
	motes.avoid = PackedVector2Array([building])
	motes.scatter()
	# Each drift's centre keeps clear; its motes spread up to 2.2 m round it.
	for at: Vector3 in motes.anchors:
		assert_float(Vector2(at.x, at.z).distance_to(building)).is_greater(motes.avoid_radius - 2.3)


func test_motes_are_the_same_for_a_seed_and_vanish_by_day() -> void:
	new_test_terrain(3.0)
	var one: DuskMotes = _motes(6)
	var two: DuskMotes = _motes(6)
	assert_array(Array(one.anchors)).is_equal(Array(two.anchors))
	assert_bool(one.visible).is_true()
	one.dusk = 0.0
	assert_bool(one.visible).is_false()
	assert_float(one.glow_at(0, 4.0)).is_equal(0.0)


# --- Washing ---

func _washing(base_angle: float) -> WashingLine:
	var line: WashingLine = auto_free(WashingLine.new())
	line.foot_a = Vector3(0.0, 0.0, 0.0)
	line.foot_b = Vector3(4.0, 0.0, 0.0)
	add_child(line)
	_wind.base_angle = base_angle
	return line


func test_the_cloth_hangs_downwind() -> void:
	# Along the line the wind has no side to push to; at any other angle the
	# cloth's bottom edge swings the way the wind blows, whichever side.
	for angle: float in [0.9, 1.6, 2.4, -0.9, -1.6, 4.0]:
		var line: WashingLine = _washing(angle)
		for i: int in line.pieces:
			var swung: Vector3 = line.hang_offset(i, _wind)
			var flat: Vector3 = Vector3(swung.x, 0.0, swung.z)
			assert_float(flat.dot(_wind.direction3())).is_greater(0.0)


func test_the_cloth_swings_further_in_a_stronger_wind() -> void:
	var line: WashingLine = _washing(1.57)
	var breeze: float = line.sway_angle(0, _wind, 0.0)
	_wind.strength = 2.5
	assert_float(line.sway_angle(0, _wind, 0.0)).is_greater(breeze)


func test_the_cloth_follows_the_wind_when_it_veers() -> void:
	var line: WashingLine = _washing(1.2)
	var before: Vector3 = line.lean_vector(_wind)
	_wind.base_angle = 1.2 + PI
	assert_vector(line.lean_vector(_wind)).is_equal_approx(-before, CLOSE)


func test_the_line_hangs_between_its_poles() -> void:
	var line: WashingLine = _washing(1.0)
	assert_vector(line.line_point(0.0)).is_equal_approx(line.hook_a(), CLOSE)
	assert_vector(line.line_point(1.0)).is_equal_approx(line.hook_b(), CLOSE)
	assert_float(line.line_point(0.5).y).is_less(line.hook_a().y)


# --- Cloud shadows ---

func _clouds(seed_value: int = 258) -> CloudShadows:
	var clouds: CloudShadows = auto_free(CloudShadows.new())
	clouds.seed_value = seed_value
	add_child(clouds)
	return clouds


func test_there_are_a_few_big_slow_shadows() -> void:
	var clouds: CloudShadows = _clouds()
	assert_int(clouds.count()).is_equal(3)
	assert_float(clouds.speed).is_less(3.0)


func test_cloud_shadows_slide_along_the_wind_direction() -> void:
	for angle: float in [0.45, 1.5, 3.0, -2.0]:
		var clouds: CloudShadows = _clouds()
		var wind: WindModel = WindModel.new()
		wind.base_angle = angle
		for i: int in clouds.count():
			var before: Vector2 = clouds.offset_of(i, wind)
			wind.advance(2.0)
			var moved: Vector2 = clouds.offset_of(i, wind) - before
			assert_float(moved.dot(wind.direction())).is_greater(0.0)


func test_cloud_shadows_go_faster_in_a_stronger_wind() -> void:
	var clouds: CloudShadows = _clouds()
	var calm: WindModel = WindModel.new()
	var gale: WindModel = WindModel.new()
	gale.strength = 3.0
	gale.target_strength = 3.0
	var start: Vector2 = clouds.offset_of(0, calm)
	calm.advance(2.0)
	gale.advance(2.0)
	assert_float(clouds.offset_of(0, gale).distance_to(start)).is_greater(
			clouds.offset_of(0, calm).distance_to(start) * 2.0)


func test_cloud_shadows_fade_out_before_they_wrap_round() -> void:
	var clouds: CloudShadows = _clouds()
	var wind: WindModel = WindModel.new()
	var faded: bool = false
	var solid: bool = false
	for i: int in 400:
		wind.advance(1.0)
		var fade: float = clouds.fade_of(0, wind)
		assert_float(fade).is_between(0.0, 1.0)
		faded = faded or fade < 0.02
		solid = solid or fade > 0.98
		assert_float(absf(clouds.offset_of(0, wind).dot(wind.direction()))) \
				.is_less(clouds.span * 0.5 + 0.01)
	assert_bool(faded and solid).is_true()


func test_cloud_shadows_are_the_same_for_a_seed() -> void:
	var one: CloudShadows = _clouds(8)
	var two: CloudShadows = _clouds(8)
	assert_vector(one.offset_of(1, _wind)).is_equal(two.offset_of(1, _wind))
