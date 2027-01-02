extends GameTestSuite
## Tests for GroundWalker, which walks an islander over open ground (#295): in
## a straight line to a mark, facing its way at the end, waiting while the
## player is in the way or someone is talking with them.

const ISLANDER: PackedScene = preload("res://scenes/prototype/people/islander.tscn")
const START: Vector3 = Vector3(0, 0, -3)
## 4 m to the right of the start and 3 m further on, facing -X: 5 m away.
const MARK: Transform3D = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(4, 0, -6))
const NEAR: Vector3 = Vector3(0.02, 0.02, 0.02)
## Physics ticks for 5 m at the islander's 0.9 m/s, with some to spare.
const WALK_TICKS: int = 7 * 60

var _player: Player3D
var _person: Crewmate
var _walker: GroundWalker
var _mark: Marker3D


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_they_walk_straight_to_the_mark_and_face_its_way() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	var moves: Array[bool] = []
	_walker.walking_changed.connect(func(moving: bool) -> void: moves.append(moving))
	var arrived: Array[int] = [0]
	_walker.arrived.connect(func() -> void: arrived[0] += 1)

	assert_bool(_walker.walk_to(_mark)).is_true()
	await physics_ticks(runner, 60)
	# Straight across, not by any corner: moved in both x and z already.
	assert_float(_person.global_position.x).is_greater(0.3)
	assert_float(_person.global_position.z).is_less(START.z - 0.3)
	await physics_ticks(runner, WALK_TICKS)

	assert_int(arrived[0]).is_equal(1)
	assert_bool(_walker.is_walking).is_false()
	assert_vector(_person.global_position).is_equal_approx(MARK.origin, NEAR)
	assert_float(_person.global_rotation.y).is_equal_approx(PI / 2.0, 0.02)
	assert_array(moves).is_equal([true, false])


func test_they_go_through_each_point_in_turn() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	var corner: Vector3 = Vector3(0, 0, -6)

	assert_bool(_walker.walk_via(PackedVector3Array([corner, MARK.origin]))).is_true()
	await physics_ticks(runner, 60)
	assert_float(_person.global_position.x).is_equal_approx(0.0, 0.01)
	await physics_ticks(runner, WALK_TICKS)

	assert_vector(_person.global_position).is_equal_approx(MARK.origin, NEAR)


func test_somebody_stood_on_a_corner_of_their_way_doesnt_hold_them_up() -> void:
	_build()
	var corner: Vector3 = Vector3(0, 0, -6)
	# However they've stopped there: a little short of it, past it or to either side.
	for beside: Vector3 in [Vector3.ZERO, Vector3(0.15, 0, 0.1), Vector3(-0.2, 0, 0.1),
			Vector3(0.1, 0, -0.2)] as Array[Vector3]:
		var idler: Crewmate = ISLANDER.instantiate() as Crewmate
		idler.position = corner + beside
		idler.name = "Idler%d" % _player.get_parent().get_child_count()
		_player.get_parent().add_child(idler)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.walk_via(PackedVector3Array([corner, MARK.origin]))
	await physics_ticks(runner, 10 * 60)
	assert_bool(_walker.is_walking).is_false()


func test_with_nowhere_to_go_they_stay() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)

	assert_bool(_walker.walk_via(PackedVector3Array())).is_false()
	assert_bool(_walker.is_walking).is_false()


func test_they_wait_while_the_player_is_in_the_way() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	place_player_3d(runner, Vector3(0.5, 0, -4.2))
	_walker.walk_to(_mark)

	await physics_ticks(runner, 120)
	assert_bool(_walker.is_waiting).is_true()

	place_player_3d(runner, Vector3(-6, 0, 2))
	await physics_ticks(runner, WALK_TICKS)
	assert_vector(_person.global_position).is_equal_approx(MARK.origin, NEAR)


func test_they_wait_while_someone_is_talking_with_them() -> void:
	_build()
	var conversation: Conversation = new_conversation(_player)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.walk_to(_mark)
	await physics_ticks(runner, 30)
	var tree: DialogueTree = DialogueScript.parse("fisherman: Hm.\nfisherman: Busy.", &"test")
	assert_bool(conversation.begin_tree(tree, _player, _person)).is_true()
	var there: Vector3 = _person.global_position

	await physics_ticks(runner, 60)
	assert_vector(_person.global_position).is_equal_approx(there, NEAR)
	assert_bool(_walker.is_waiting).is_true()

	conversation.stop()
	await physics_ticks(runner, WALK_TICKS)
	assert_vector(_person.global_position).is_equal_approx(MARK.origin, NEAR)


func test_stopping_ends_the_walk_without_arriving() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	var arrived: Array[int] = [0]
	var ended: Array[int] = [0]
	_walker.arrived.connect(func() -> void: arrived[0] += 1)
	_walker.walk_ended.connect(func() -> void: ended[0] += 1)
	_walker.walk_to(_mark)
	await physics_ticks(runner, 30)

	_walker.stop()

	assert_bool(_walker.is_walking).is_false()
	assert_int(arrived[0]).is_equal(0)
	assert_int(ended[0]).is_equal(1)


func test_they_arrive_when_the_ground_under_them_is_lower_than_the_mark() -> void:
	# The gardener walked on the spot at her water butt forever (#318): the
	# ground's height read where she set off was 3 cm above the ground under
	# her feet beside it, and every step up was put back on the ground.
	_build(true)
	var ground: FlatGroundWalker = _walker as FlatGroundWalker
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	var arrived: Array[int] = [0]
	_walker.arrived.connect(func() -> void: arrived[0] += 1)
	ground.level = 0.03
	_walker.walk_to(_mark)
	ground.level = 0.0

	await physics_ticks(runner, WALK_TICKS)

	assert_int(arrived[0]).is_equal(1)
	assert_bool(_walker.is_walking).is_false()
	assert_float(_person.global_position.y).is_equal_approx(0.0, 0.001)


# Clem's feet went through the stone steps on the way back to Nell's (#1060).
func test_they_stand_on_a_paths_stones_and_not_in_them() -> void:
	_build(true)
	var stones: PathStones = PathStones.new()
	_player.get_parent().add_child(stones)
	var line: PathLine = PathLine.new()
	for i: int in 3:
		line.steps.append(Vector4(0.0, 0.1 * (i + 1), START.z - 1.0 - 0.4 * i, PI))
		line.step_sizes.append(Vector2(0.1, 0.4))
	stones.build(IslandPath.STONE_MATERIAL, [line])
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	var on_stone: int = 0

	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -7)]))
	for tick: int in 300:
		var was: float = _person.global_position.y
		await physics_ticks(runner, 1)
		var at: Vector3 = _person.global_position
		assert_float(absf(at.y - was)).is_less(0.08)
		var top: float = PathStones.top_at(get_tree(), Vector3(at.x, 0.0, at.z))
		if is_finite(top):
			on_stone += 1
			assert_float(at.y).is_greater(top - 0.03)

	assert_int(on_stone).is_greater(30)
	# Off the far end, back on the ground.
	assert_float(_person.global_position.y).is_equal_approx(0.0, 0.001)


func test_off_a_high_stone_unseen_they_are_down_by_the_next_look() -> void:
	_build(true)
	var stones: PathStones = PathStones.new()
	_player.get_parent().add_child(stones)
	var line: PathLine = PathLine.new()
	for i: int in 3:
		line.steps.append(Vector4(0.0, 0.1 * (i + 1), START.z - 1.0 - 0.4 * i, PI))
		line.step_sizes.append(Vector2(0.1, 0.4))
	stones.build(IslandPath.STONE_MATERIAL, [line])
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_look_away()
	await physics_ticks(runner, 2)

	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -7)]))
	var highest: float = 0.0
	for tick: int in 300:
		await physics_ticks(runner, 1)
		highest = maxf(highest, _person.global_position.y)
		if _person.global_position.z < START.z - 1.8 - 0.25 - GroundWalker.STONE_REACH:
			break
	assert_float(highest).is_greater(0.25)
	await physics_ticks(runner, ceili(GroundWalker.UNSEEN_FOOTING * 1.2 * 60.0) + 2)
	assert_bool(_walker.is_walking).is_true()
	assert_float(_person.global_position.y).is_equal_approx(0.0, 0.01)


func test_leading_they_wait_while_you_fall_behind_until_you_catch_up() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.lead_wait_distance = 3.0
	_walker.lead_resume_distance = 1.5
	# Just behind them, on the way they've come.
	place_player_3d(runner, START + Vector3(0, 0, 1))
	assert_bool(_walker.walk_via(PackedVector3Array([Vector3(0, 0, -30)]))).is_true()
	_walker.lead(_player)
	assert_bool(_walker.is_leading).is_true()

	await physics_ticks(runner, 6 * 60)
	# Stopped as you fell back past the waiting distance, and turned to you.
	assert_bool(_walker.is_waiting).is_true()
	assert_float(_gap_to_player()).is_between(3.0, 3.2)
	var to_you: Vector3 = _player.global_position - _person.global_position
	assert_float(absf(angle_difference(_person.global_rotation.y,
			atan2(-to_you.x, -to_you.z)))).is_less(0.05)

	# Closer, but not yet as close as they wait for: still waiting.
	var waited_at: Vector3 = _person.global_position
	place_player_3d(runner, waited_at + Vector3(0, 0, 2.2))
	await physics_ticks(runner, 60)
	assert_bool(_walker.is_waiting).is_true()
	assert_vector(_person.global_position).is_equal_approx(waited_at, NEAR)

	# Caught up: they go on.
	place_player_3d(runner, waited_at + Vector3(0, 0, 1.0))
	await physics_ticks(runner, 30)
	assert_bool(_walker.is_waiting).is_false()
	assert_float(_person.global_position.z).is_less(waited_at.z - 0.2)


func test_leading_they_dont_wait_for_you_out_ahead() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.lead_wait_distance = 3.0
	# Well past the waiting distance, but further along the way, to one side.
	place_player_3d(runner, START + Vector3(1.5, 0, -7))
	var set_off_from: Vector3 = _person.global_position
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -30)]))
	_walker.lead(_player)

	await physics_ticks(runner, 120)

	assert_bool(_walker.is_waiting).is_false()
	assert_float(_person.global_position.z).is_less(set_off_from.z - 1.0)


func test_leading_from_where_they_stand_they_dont_wait_for_you_out_ahead() -> void:
	# A route that starts where they are: the way on is past that point.
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.lead_wait_distance = 3.0
	var set_off_from: Vector3 = _person.global_position
	place_player_3d(runner, set_off_from + Vector3(0.5, 0, -10))
	_walker.walk_via(PackedVector3Array([set_off_from, Vector3(0, 0, -30)]))
	_walker.lead(_player)

	await physics_ticks(runner, 120)

	assert_bool(_walker.is_waiting).is_false()
	assert_float(_person.global_position.z).is_less(set_off_from.z - 1.0)


func test_leading_at_a_run_they_go_at_the_run_speed_and_say_so() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.lead_wait_distance = 50.0
	var own_pace: float = _walker.speed
	# What the animator reads as they set off: a run, not the walk they began.
	var heard: Array[float] = []
	_walker.walking_changed.connect(func(moving: bool) -> void:
		if moving:
			heard.append(_walker.speed))
	var set_off_from: Vector3 = _person.global_position
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -40)]))
	_walker.lead(_player, true)

	await physics_ticks(runner, 60)

	assert_float(_walker.speed).is_equal(_walker.lead_run_speed)
	assert_float(heard[heard.size() - 1]).is_equal(_walker.lead_run_speed)
	assert_float(set_off_from.z - _person.global_position.z) \
			.is_between(_walker.lead_run_speed * 0.8, _walker.lead_run_speed * 1.05)
	assert_float(own_pace).is_less(_walker.lead_run_speed)


func test_a_run_lead_gives_them_their_own_pace_back_when_it_ends() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	var own_pace: float = _walker.speed
	_walker.lead_wait_distance = 50.0
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -5)]))
	_walker.lead(_player, true)
	_walker.lead(_player, true)

	await physics_ticks(runner, 120)

	assert_bool(_walker.is_walking).is_false()
	assert_float(_walker.speed).is_equal(own_pace)
	# Sent somewhere else mid-lead: their own pace too.
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -30)]))
	_walker.lead(_player, true)
	_walker.walk_to(_mark)
	assert_float(_walker.speed).is_equal(own_pace)


func test_a_walk_replacing_a_run_lead_says_they_walk_again() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.lead_wait_distance = 50.0
	var own_pace: float = _walker.speed
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -40)]))
	_walker.lead(_player, true)
	await physics_ticks(runner, 30)
	var heard: Array[float] = []
	_walker.walking_changed.connect(func(moving: bool) -> void:
		if moving:
			heard.append(_walker.speed))

	_walker.walk_to(_mark)

	assert_bool(heard.is_empty()).is_false()
	assert_float(heard[heard.size() - 1]).is_equal(own_pace)


func test_leading_they_face_the_way_they_came_in_once_there_and_the_lead_ends() -> void:
	# Nell's door: they bring you to something and look at it, not back at you.
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.lead_wait_distance = 20.0
	place_player_3d(runner, Vector3(7, 0, -3))
	var arrived: Array[int] = [0]
	_walker.arrived.connect(func() -> void: arrived[0] += 1)
	_walker.walk_via(PackedVector3Array([MARK.origin]))
	_walker.lead(_player)

	await physics_ticks(runner, WALK_TICKS)

	assert_int(arrived[0]).is_equal(1)
	assert_bool(_walker.is_leading).is_false()
	var came_in: Vector3 = MARK.origin - START
	assert_float(absf(angle_difference(_person.global_rotation.y,
			atan2(-came_in.x, -came_in.z)))).is_less(0.05)


func test_a_lead_ends_with_a_new_walk() -> void:
	_build()
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -30)]))
	_walker.lead(_player)

	_walker.walk_to(_mark)

	assert_bool(_walker.is_leading).is_false()


func test_they_walk_over_something_walkable_rather_than_under_it() -> void:
	# The mill bridge: the ground under its deck is the stream bed, a metre
	# down, and a walker kept to the ground waded through the bridge.
	_build(true)
	_add_block(Vector3(0, 0.1, -7), true)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -11)]))

	var highest: float = await _highest_on_the_way(runner)

	assert_float(highest).is_equal_approx(_BLOCK_TOP, 0.02)
	assert_float(_person.global_position.y).is_equal_approx(0.0, 0.001)


func test_they_still_cross_the_bridge_and_arrive_where_nobody_can_see_them() -> void:
	_build(true)
	_add_block(Vector3(0, 0.1, -7), true)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_look_away()
	await physics_ticks(runner, 2)
	assert_float(InSight.share(_person, _person.global_position, GroundWalker.TALL)).is_equal(0.0)
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -11)]))

	var highest: float = await _highest_on_the_way(runner)

	assert_float(highest).is_equal_approx(_BLOCK_TOP, 0.02)
	assert_bool(_walker.is_walking).is_false()
	assert_float(_person.global_position.y).is_equal_approx(0.0, 0.001)


func test_they_dont_step_onto_what_isnt_walkable_or_is_out_of_reach() -> void:
	_build(true)
	# A plain box in the way, and a walkable deck too high above to step onto.
	_add_block(Vector3(0, 0.1, -5), false)
	_add_block(Vector3(0, GroundWalker.STEP_UP + 0.5, -8), true)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	_walker.walk_via(PackedVector3Array([Vector3(0, 0, -11)]))

	var highest: float = await _highest_on_the_way(runner)

	assert_float(highest).is_equal_approx(0.0, 0.001)


## The top of a block [method _add_block] makes, above its middle.
const _BLOCK_TOP: float = 0.3


# A block across the way, its middle at [param at], 0.4 m deep; in the
# walkable group if [param walkable].
func _add_block(at: Vector3, walkable: bool) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(3, 0.4, 2)
	shape.shape = box
	body.add_child(shape)
	body.position = at
	if walkable:
		body.add_to_group(GroundWalker.WALKABLE)
	_player.get_parent().add_child(body)


# Their highest height while they walk to the end, looked at every few ticks.
func _highest_on_the_way(runner: GdUnitSceneRunner) -> float:
	var highest: float = -INF
	for i: int in 70:
		await physics_ticks(runner, 10)
		highest = maxf(highest, _person.global_position.y)
	return highest


# Puts the camera far off, looking the other way.
func _look_away() -> void:
	var camera: Camera3D = auto_free(Camera3D.new())
	camera.position = Vector3(0, 0, 100)
	camera.rotation.y = PI
	_player.get_parent().add_child(camera)
	camera.make_current()


func _gap_to_player() -> float:
	return _person.global_position.distance_to(_player.global_position)


## A walker on ground that's level everywhere, at [member level].
class FlatGroundWalker:
	extends GroundWalker

	var level: float = 0.0

	func _ground_height(_point: Vector3) -> float:
		return level


func _build(flat_ground: bool = false) -> void:
	_player = new_player_3d_on_floor()
	_person = ISLANDER.instantiate() as Crewmate
	if flat_ground:
		_swap_walker(FlatGroundWalker.new())
	_person.position = START
	_player.get_parent().add_child(_person)
	_walker = _person.get_node("Walker") as GroundWalker
	_mark = new_marker(_player.get_parent(), &"marks", "Spot", MARK)


# Puts [param walker] in the islander's place of its own, before it's in the
# tree, so their routine and animator use it.
func _swap_walker(walker: GroundWalker) -> void:
	var old: GroundWalker = _person.get_node("Walker") as GroundWalker
	walker.speed = old.speed
	_person.remove_child(old)
	old.free()
	walker.name = "Walker"
	_person.add_child(walker)
	(_person.get_node("Animator") as CrewAnimator).walker = walker
	(_person.get_node("Routine") as Islander).walker = walker


func test_somebody_standing_still_notices_the_ground_change_under_them() -> void:
	_build()
	var land: Terrain3D = new_test_terrain(0.0)
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 30)
	assert_float(_person.global_position.y).is_equal_approx(0.0, 0.02)
	for x: int in range(-4, 5):
		for z: int in range(-4, 5):
			land.data.set_height(START + Vector3(x, 0.0, z) * 0.5, 1.0)
	land.data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	await physics_ticks(runner, ceili(GroundWalker.FOOTING * 1.2 * 60.0) + 2)
	assert_float(_person.global_position.y).is_equal_approx(1.0, 0.02)
