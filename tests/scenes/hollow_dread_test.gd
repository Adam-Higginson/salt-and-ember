extends GameTestSuite
## What the Hollow's place sounds like never hides what the Hollow is about to do.

const FOE: PackedScene = preload("res://hollow/foe.tscn")
const PLACE: PackedScene = preload("res://hollow/drowned.tscn")
const Hollow = preload("res://hollow/hollow.gd")
const Dread = preload("res://hollow/dread.gd")
const STEP: float = 0.05


func test_the_hush_before_a_blow_is_never_silence() -> void:
	var dread: Dread = _dread()
	_pass(dread, 6.0)
	var fog: float = dread._fog.volume_db
	var deep: float = dread._deep.volume_db
	dread.braced = true
	_pass(dread, 0.5)
	# The fog goes, and what is under it is still there.
	assert_float(dread._fog.volume_db).is_less(fog - 12.0)
	assert_float(dread._deep.volume_db).is_greater(deep - 8.0).is_less(deep)
	dread.braced = false
	_pass(dread, 1.0)
	assert_float(dread._fog.volume_db).is_equal_approx(fog, 0.1)


func test_nothing_far_off_is_heard_as_a_blow_is_drawn_back() -> void:
	var dread: Dread = _dread()
	dread.braced = true
	_pass(dread, dread.wait_early.y * 2.0)
	assert_bool(dread._far.playing).is_false()
	# It comes once the blow has fallen, and breaks off for the next.
	dread.braced = false
	_pass(dread, STEP * 2.0)
	assert_bool(dread._far.playing).is_true()
	dread.braced = true
	_pass(dread, 0.5)
	assert_bool(dread._far.playing).is_false()


func test_a_knock_is_heard_alone() -> void:
	var dread: Dread = _dread()
	dread._wait = 0.0
	_pass(dread, STEP)
	assert_bool(dread._far.playing).is_true()
	dread.hold_still(4.0)
	_pass(dread, 0.5)
	assert_bool(dread._far.playing).is_false()
	dread._wait = minf(dread._wait, 1.0)
	dread.hold_still(4.0)
	_pass(dread, 3.0)
	assert_bool(dread._far.playing).is_false()


func test_it_closes_in_as_the_mask_cracks() -> void:
	var dread: Dread = _dread()
	_pass(dread, 6.0)
	var early: float = dread._deep.volume_db
	dread.closeness = 1.0
	_pass(dread, 6.0)
	assert_float(dread._deep.volume_db).is_greater(early)


func test_it_stops_when_you_leave() -> void:
	var dread: Dread = _dread()
	_pass(dread, 1.0)
	dread.groan(0.5, -6.0)
	dread.stop()
	for voice: Node in dread.find_children("*", "AudioStreamPlayer", true, false):
		assert_bool((voice as AudioStreamPlayer).playing).is_false()
	assert_bool(dread._far.playing).is_false()


func test_the_groan_gives_way_to_a_blow_too() -> void:
	var dread: Dread = _dread()
	dread.groan(0.5, -6.0)
	_pass(dread, 1.0)
	assert_bool(dread._groan.playing).is_true()
	dread.braced = true
	_pass(dread, 0.5)
	assert_bool(dread._groan.playing).is_false()


func test_nothing_far_off_begins_while_a_blow_is_on_its_way() -> void:
	var dread: Dread = _dread()
	dread.striking = true
	_pass(dread, dread.wait_early.y * 2.0)
	assert_bool(dread._far.playing).is_false()


func test_nothing_comes_out_of_the_dark_once_it_is_won() -> void:
	var dread: Dread = _dread()
	dread._wait = 0.0
	_pass(dread, STEP)
	assert_bool(dread._far.playing).is_true()
	dread.let_go()
	await await_millis(roundi(Dread.DIE_AWAY * 1000.0) + 500)
	assert_bool(dread._far.playing).is_false()
	_pass(dread, dread.wait_early.y * 2.0)
	assert_bool(dread._far.playing).is_false()


func test_the_lamps_come_up_with_the_rest_and_swing_only_between_blows() -> void:
	var dread: Dread = _new_dread()
	var posts: Array[Node3D] = []
	for i: int in 9:
		var post: Node3D = Node3D.new()
		dread.add_child(post)
		posts.append(post)
	# The real sound isn't in the public repo.
	dread.hang_sound(Dread.WATER, posts)
	_begin(dread)
	var lamp: AudioStreamPlayer3D = dread._lamps[0]
	assert_float(lamp.volume_db).is_less(dread.sway_level - 20.0)
	_pass(dread, 6.0)
	dread.swing_lamps(func(_at: Vector3) -> float: return 1.0)
	assert_float(lamp.volume_db).is_greater(dread.sway_level + 6.0)
	dread.braced = true
	_pass(dread, 0.5)
	lamp.volume_db = dread.sway_level
	dread.swing_lamps(func(_at: Vector3) -> float: return 1.0)
	assert_float(lamp.volume_db).is_less_equal(dread.sway_level)


func test_the_place_tells_it_what_the_hollow_is_doing() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Hollow = FOE.instantiate() as Hollow
	foe.position = player.position + Vector3(0, 0, -1.5)
	player.get_parent().add_child(foe)
	var place: DrownedPlace = PLACE.instantiate() as DrownedPlace
	player.get_parent().add_child(place)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	foe.set_physics_process(false)
	place.enter(player, foe)
	var dread: Dread = place._dread
	assert_bool(dread._deep.playing).is_true()
	foe.cycle.reset(foe.cycle.health / 2)
	foe.cycle._state = CrabCycle.State.WINDUP
	place._process(STEP)
	assert_bool(dread.braced).is_true()
	assert_float(dread.closeness).is_equal_approx(0.5, 0.01)
	foe.cycle._state = CrabCycle.State.ATTACK
	place._process(STEP)
	assert_bool(dread.braced).is_false()
	assert_bool(dread.striking).is_true()
	dread._wait = 0.0
	place.knock(0)
	assert_float(dread._wait).is_greater(1.0)
	place.shatter()
	assert_bool(dread._over).is_true()
	assert_bool(dread._groan.playing).is_true()
	place.leave()
	assert_bool(dread._deep.playing).is_false()
	assert_bool(dread.is_processing()).is_false()


func _dread() -> Dread:
	var dread: Dread = _new_dread()
	_begin(dread)
	return dread


func _new_dread() -> Dread:
	var dread: Dread = Dread.new()
	auto_free(dread)
	add_child(dread)
	return dread


func _begin(dread: Dread) -> void:
	var listener: Node3D = Node3D.new()
	auto_free(listener)
	add_child(listener)
	dread.begin(listener)
	# Its time passes only when a test says so.
	dread.set_process(false)


func _pass(dread: Dread, seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		dread._process(STEP)
