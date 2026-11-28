extends GameTestSuite
## Tests for the home island's hero view (#276): the HeroView camera in home
## waters is the frame the island is composed for and judged from, like the
## painting, so its landmarks must stay in it: the jetty and a lit lamp's
## streak on the water, the stair path up to the summit and the chain, the
## landmark tree against the sky, and the sea stacks.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## The game's window is 16:9.
const ASPECT: float = 16.0 / 9.0
## How far out from the middle a landmark may be, as a share of the half
## frame: a little inside the edge.
const INSIDE: float = 0.92

var _runner: GdUnitSceneRunner = null
var _world: Node3D = null
var _camera: Camera3D = null


func before_test() -> void:
	_runner = scene_runner(SCENE)
	_world = _runner.scene() as Node3D
	_camera = _world.get_node(^"HeroView") as Camera3D


func test_the_hero_view_is_not_the_game_camera() -> void:
	assert_bool(_camera.current).is_false()
	assert_object(_world.get_viewport().get_camera_3d()).is_same(_world.get_node(^"Camera"))


func test_the_jetty_the_summit_and_the_chain_are_in_the_frame() -> void:
	var jetty: Node3D = _world.get_node(^"Island/Jetty") as Node3D
	var mooring: Node3D = _world.get_node(^"Island/Mooring") as Node3D
	var chain: HangingChain = _world.get_node(^"Chain") as HangingChain
	_assert_in_frame(jetty.global_position + Vector3(0.0, 1.5, 0.0), "the jetty")
	_assert_in_frame(mooring.global_position, "the mooring on the summit")
	_assert_in_frame(chain.global_transform * chain.top, "the chain's top")


func test_a_lit_lamp_and_its_streak_on_the_water_are_in_the_frame() -> void:
	var lantern: Lantern = _world.get_node(^"Island/Lamps/Lamp1/LanternHook/Lantern") as Lantern
	assert_bool(lantern.lit).is_true()
	var lamp: Vector3 = lantern.global_position
	_assert_in_frame(lamp, "the jetty's first lamp")
	# The streak runs from under the lamp across the water towards the eye.
	var towards: Vector3 = _camera.global_position - lamp
	towards = Vector3(towards.x, 0.0, towards.z).normalized()
	for metres: float in PackedFloat32Array([2.0, 8.0, 16.0]):
		_assert_in_frame(Vector3(lamp.x, 0.0, lamp.z) + towards * metres,
				"the lamp's streak %d m out" % int(metres))


func test_the_stair_path_climbs_inside_the_frame() -> void:
	var stairs: PackedVector3Array = HomeIslandShape.paths[0]
	for point: Vector3 in stairs:
		_assert_in_frame(point, "the stair path at %s" % point)


func test_the_landmark_tree_stands_on_the_skyline() -> void:
	var tallest: IslandPlanner.Spot = null
	for spot: IslandPlanner.Spot in IslandPlan.load_baked().spots():
		if spot.kind == IslandPlanner.Kind.LANDMARK and (tallest == null or spot.size > tallest.size):
			tallest = spot
	assert_object(tallest).is_not_null()
	var crown: Vector3 = tallest.position + Vector3(0.0, tallest.size * 0.85, 0.0)
	_assert_in_frame(crown, "the landmark tree")
	# Seen against the sky: past the crown, the line of sight never meets
	# the ground.
	var shape: HomeIslandShape = HomeIslandShape.new()
	var ray: Vector3 = (crown - _camera.global_position).normalized()
	var travelled: float = 1.0
	while travelled < 150.0:
		var at: Vector3 = crown + ray * travelled
		assert_bool(shape.height_at(at.x, at.z) < at.y) \
				.override_failure_message("ground behind the landmark tree at %s" % at).is_true()
		travelled += 1.0


func test_the_sea_stacks_frame_it() -> void:
	var stacks: SeaStacks = _world.get_node(^"SeaStacks") as SeaStacks
	assert_int(stacks.stacks().size()).is_greater_equal(2)
	for stack: SeaStack in stacks.stacks():
		_assert_in_frame(stack.global_position + Vector3(0.0, stack.height, 0.0), stack.name)
		_assert_in_frame(stack.global_position, stack.name)


## Where [param point] falls in [param camera]'s frame at [param aspect]:
## x from -1 (left edge) to 1 (right), y from -1 (bottom) to 1 (top). Behind
## the camera is far outside.
static func frame_position(camera: Camera3D, point: Vector3, aspect: float) -> Vector2:
	var local: Vector3 = camera.global_transform.affine_inverse() * point
	if local.z > -0.01:
		return Vector2(INF, INF)
	# The camera keeps its height: fov is the frame's height.
	var half: float = tan(deg_to_rad(camera.fov) * 0.5)
	return Vector2(local.x / -local.z / (half * aspect), local.y / -local.z / half)


func _assert_in_frame(point: Vector3, what: String) -> void:
	var at: Vector2 = frame_position(_camera, point, ASPECT)
	assert_bool(absf(at.x) <= INSIDE and absf(at.y) <= INSIDE) \
			.override_failure_message("%s is out of the hero view (at %s)" % [what, at]).is_true()
