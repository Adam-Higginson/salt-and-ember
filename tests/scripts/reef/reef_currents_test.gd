extends GameTestSuite
## The reef's water keeps its promises (#1143): it always turns you back towards the island, the
## breathing hole puts you down where it says, and none of it leans on the island's own files.

const GARDEN: String = "res://scenes/prototype/intro/reef_garden.tscn"
# As fast as anybody can swim, with a little over.
const FASTEST: float = 5.6


func test_the_sea_far_out_is_stronger_than_a_swimmer_and_pushes_home() -> void:
	for i: int in 16:
		var way: Vector2 = Vector2.from_angle(TAU * i / 16.0)
		var spot: Vector3 = Vector3(way.x * 230.0, -5.0, way.y * 230.0 + 20.0)
		var push: Vector3 = ReefCurrents.boundary_at(spot)
		assert_float(push.slide(Vector3.UP).length()).is_greater(FASTEST)
		assert_float(push.dot(Vector3(0.0, 0.0, 20.0) - spot)).is_greater(0.0)


func test_the_deep_lifts_harder_than_anybody_can_dive() -> void:
	assert_float(ReefCurrents.boundary_at(Vector3(-15.0, -64.0, -90.0)).y).is_greater(FASTEST)


func test_the_reef_itself_is_still() -> void:
	for spot: Vector3 in [Vector3(16.0, -2.0, -16.0), Vector3(-34.0, -8.0, -22.0),
			Vector3(38.0, -1.0, 2.0), Vector3(-10.0, -4.0, -38.0)]:
		assert_float(ReefCurrents.boundary_at(spot).length()).is_less(0.05)


func test_the_edge_shows_before_the_sea_pushes_and_not_over_the_reef() -> void:
	for i: int in 16:
		var way: Vector2 = Vector2.from_angle(TAU * i / 16.0)
		var seen_at: float = INF
		var pushed_at: float = INF
		for out: int in range(40, 260, 2):
			var spot: Vector3 = Vector3(way.x * out, -1.0, way.y * out + 20.0)
			if seen_at == INF and ReefEdge.closeness(spot) > 0.1:
				seen_at = out
			if pushed_at == INF and ReefCurrents.boundary_at(spot).length() > 0.5:
				pushed_at = out
		assert_float(pushed_at).is_less(INF)
		assert_float(seen_at).is_less(pushed_at)
	for spot: Vector3 in [Vector3(16.0, -2.0, -16.0), Vector3(-34.0, -8.0, -22.0)]:
		assert_float(ReefEdge.closeness(spot)).is_equal(0.0)


func test_the_breathing_hole_lands_you_where_it_says() -> void:
	var vent: ReefVent = ReefVent.new()
	auto_free(vent)
	var from: Vector3 = Vector3(2.9, 0.0, 3.8)
	var gravity: float = 21.0
	var speed: Vector3 = vent.throw_speed(from, gravity)
	var top: float = speed.y * speed.y / (2.0 * gravity)
	var seconds: float = speed.y / gravity + sqrt(2.0 * (top - vent.lands_at.y) / gravity)
	var down: Vector3 = from + speed.slide(Vector3.UP) * seconds
	assert_float(down.x).is_equal_approx(vent.lands_at.x, 0.05)
	assert_float(down.z).is_equal_approx(vent.lands_at.z, 0.05)
	assert_float(top).is_greater(vent.lands_at.y)


func test_a_stream_pushes_along_itself_and_lets_go_outside() -> void:
	var stream: ReefStream = ReefStream.new()
	auto_free(stream)
	stream.curve = Curve3D.new()
	stream.curve.add_point(Vector3.ZERO)
	stream.curve.add_point(Vector3(0.0, 0.0, -30.0))
	add_child(stream)
	assert_float(stream.push_at(Vector3(0.0, 0.0, -15.0)).z).is_less(-1.0)
	assert_vector(stream.push_at(Vector3(stream.round + 1.0, 0.0, -15.0))).is_equal(Vector3.ZERO)
	# Weaker than a swimmer, so nobody is ever held in one.
	assert_float(stream.push_at(Vector3(0.0, 0.0, -15.0)).length()).is_less(3.3)


func test_you_can_stop_and_look_in_a_gentle_stream_but_not_at_the_edge() -> void:
	assert_float(ReefSwimmer.resting_drift(Vector3(1.3, 0.0, 0.0)).length()).is_less(0.05)
	var strong: Vector3 = Vector3(0.0, 0.0, FASTEST)
	assert_vector(ReefSwimmer.resting_drift(strong)).is_equal_approx(strong, Vector3.ONE * 0.01)


func test_a_lesson_not_taken_comes_back_and_then_leaves_you_be() -> void:
	var swimmer: ReefSwimmer = auto_free(ReefSwimmer.new())
	swimmer.feel = ReefFeel.new()
	swimmer.state = ReefSwimmer.State.SURFACE
	var guide: ReefGuide = auto_free(ReefGuide.new())
	guide.swimmer = swimmer
	var times: int = 0
	var showing: bool = false
	for i: int in 60 * 180:
		guide.step(1.0 / 60.0)
		var shows: bool = guide.hud_hint() == "Dive"
		if shows and not showing:
			times += 1
		showing = shows
	assert_int(times).is_equal(ReefGuide.TIMES)
	assert_bool(showing).is_false()


func test_the_beds_paint_still_fits_on_the_islands_ground() -> void:
	# ReefWaters joins its own lines to the end of this shader. A change to it can break that.
	var code: String = (load("res://shaders/home_terrain.gdshader") as Shader).code
	assert_str(code).contains("vec3 p = (INV_VIEW_MATRIX")
	assert_str(code).contains("noise_texture")
	assert_bool(code.strip_edges().ends_with("}")).is_true()


func test_every_piece_set_out_has_a_model() -> void:
	var scene: PackedScene = load(GARDEN) as PackedScene
	var garden: Node = scene.instantiate()
	auto_free(garden)
	for node: Node in garden.find_children("*", "Node3D", true, false):
		if node is ReefPiece:
			assert_object(ReefKit.mesh((node as ReefPiece).piece)).is_not_null()
		elif node is ReefPatch:
			for piece: String in (node as ReefPatch).pieces:
				assert_object(ReefKit.mesh(piece)).is_not_null()


func test_the_island_does_not_know_about_the_reef() -> void:
	for path: String in ResourceLoader.get_dependencies("res://scenes/prototype/intro/home_waters.tscn"):
		assert_str(path).not_contains("reef")
