extends GameTestSuite
## Tests for SeaSpray: spray that follows the boat and is handed the sea's
## waves and the posts standing in the water.

const SPRAY_SCENE: String = "res://scenes/prototype/weather/sea_spray.tscn"
const SEA_SCENE: String = "res://scenes/prototype/weather/sea_surface.tscn"
const DUSK_SWELL: WaveSettings = preload("res://data/sea/dusk_swell.tres")


func test_the_scene_loads_and_frees_cleanly() -> void:
	var spray: SeaSpray = (load(SPRAY_SCENE) as PackedScene).instantiate() as SeaSpray
	add_child(spray)
	assert_object(spray.process_material).is_instanceof(ShaderMaterial)
	spray.free()


func test_it_follows_the_boat_and_is_given_the_waves_and_posts() -> void:
	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var sea: Sea = (load(SEA_SCENE) as PackedScene).instantiate() as Sea
	sea.settings = DUSK_SWELL
	world.add_child(sea)
	var boat: Node3D = Node3D.new()
	boat.position = Vector3(12.0, 0.4, -7.0)
	world.add_child(boat)
	var spray: SeaSpray = (load(SPRAY_SCENE) as PackedScene).instantiate() as SeaSpray
	spray.follow = boat
	spray.posts = PackedVector2Array([Vector2(1.0, 2.0), Vector2(3.0, 4.0)])
	world.add_child(spray)

	spray._process(1.0 / 60.0)

	assert_float(spray.global_position.x).is_equal_approx(12.0, 0.001)
	assert_float(spray.global_position.z).is_equal_approx(-7.0, 0.001)
	var material: ShaderMaterial = spray.process_material as ShaderMaterial
	assert_int(material.get_shader_parameter(&"wave_count")).is_equal(4)
	assert_int(material.get_shader_parameter(&"post_count")).is_equal(2)
	var posts: PackedVector3Array = material.get_shader_parameter(&"posts")
	assert_vector(posts[1]).is_equal(Vector3(3.0, 4.0, spray.post_radius))


func test_it_hands_its_splashes_the_boat_the_posts_and_the_wind() -> void:
	var boat: Node3D = Node3D.new()
	auto_free(boat)
	add_child(boat)
	var spray: SeaSpray = (load(SPRAY_SCENE) as PackedScene).instantiate() as SeaSpray
	auto_free(spray)
	spray.follow = boat
	spray.posts = PackedVector2Array([Vector2(1.0, 2.0)])
	add_child(spray)
	var splashes: SeaSplashes = spray.get_node(^"Splashes") as SeaSplashes
	assert_object(splashes.follow).is_same(boat)
	assert_int(splashes.posts.size()).is_equal(1)

	# Set by hand here: with follow on, the shared wind would set it every frame.
	spray.follow_shared_wind = false
	spray.wind = Vector3(3.0, 0.0, -1.0)
	spray._process(1.0 / 60.0)
	assert_vector(splashes.wind).is_equal(Vector3(3.0, 0.0, -1.0))
	var material: ShaderMaterial = spray.process_material as ShaderMaterial
	assert_vector(material.get_shader_parameter(&"wind")).is_equal(Vector3(3.0, 0.0, -1.0))


func test_wind_follows_the_shared_wind() -> void:
	WindModel.reset_shared()
	WindModel.shared.strength = WindModel.MAX_STRENGTH
	WindModel.shared.target_strength = WindModel.MAX_STRENGTH
	var spray: SeaSpray = (load(SPRAY_SCENE) as PackedScene).instantiate() as SeaSpray
	auto_free(spray)
	var runner: GdUnitSceneRunner = scene_runner(spray)
	await physics_ticks(runner, 1)
	var flow: Vector2 = WindModel.shared.velocity()
	assert_vector(spray.wind).is_equal(Vector3(flow.x, 0.0, flow.y))
	WindModel.reset_shared()


func test_wind_can_be_set_by_hand() -> void:
	var spray: SeaSpray = (load(SPRAY_SCENE) as PackedScene).instantiate() as SeaSpray
	auto_free(spray)
	spray.follow_shared_wind = false
	spray.wind = Vector3(3.0, 0.0, -1.0)
	var runner: GdUnitSceneRunner = scene_runner(spray)
	await physics_ticks(runner, 1)
	assert_vector(spray.wind).is_equal(Vector3(3.0, 0.0, -1.0))


func test_spray_beside_a_post_has_to_search_back_for_its_water() -> void:
	# The spray shader finds the water beside a pile by searching back from
	# the pile's spot, the way Waves.still_point does. Taking the spot as a
	# still-water point instead would carry the splash further than a pile
	# is thick, out into open water.
	var spot: Vector2 = Vector2(22.6, 26.5) + Vector2(0.35, 0.0)
	var furthest_unsearched: float = 0.0
	for i: int in 30:
		var time: float = i * 0.37
		var pushed: Vector3 = Waves.offset(DUSK_SWELL, spot, time)
		furthest_unsearched = maxf(furthest_unsearched, Vector2(pushed.x, pushed.z).length())
		var still: Vector2 = Waves.still_point(DUSK_SWELL, spot, time)
		var landed: Vector3 = Waves.offset(DUSK_SWELL, still, time)
		assert_float((still + Vector2(landed.x, landed.z)).distance_to(spot)).is_less(0.01)
	assert_float(furthest_unsearched).is_greater(0.3)
