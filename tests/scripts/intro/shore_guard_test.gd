extends GameTestSuite
## Tests for ShoreGuard (#294): you can wade and stand on the jetty, but not
## walk off the island into deep water.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _guard: ShoreGuard = null


func before_test() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_guard = root.get_node(^"ShoreGuard") as ShoreGuard


func test_the_jetty_deck_is_safe_over_deep_water() -> void:
	assert_bool(_guard.is_safe(Vector3(38.3, 1.4, 6.5))).is_true()


func test_the_land_is_safe_and_deep_water_is_not() -> void:
	assert_bool(_guard.is_safe(Vector3(30.0, 6.0, 40.0))).is_true()
	assert_bool(_guard.is_safe(Vector3(0.0, 0.0, -60.0))).is_false()


func test_off_the_map_is_never_safe() -> void:
	assert_bool(_guard.is_safe(Vector3(5000.0, 0.0, 5000.0))).is_false()


func test_you_are_put_back_when_you_walk_into_the_sea() -> void:
	await physics_ticks(_runner, 5)
	var player: Player3D = _guard.player
	var safe: Vector3 = player.global_position
	place_player_3d(_runner, Vector3(-30.0, 0.0, -60.0))
	await physics_ticks(_runner, 3)
	assert_float(player.global_position.distance_to(safe)).is_less(1.0)
