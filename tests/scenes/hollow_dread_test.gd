extends GameTestSuite
## What the Hollow's place sounds like never hides what the Hollow is about to do.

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


func _dread() -> Dread:
	var listener: Node3D = Node3D.new()
	auto_free(listener)
	add_child(listener)
	var dread: Dread = Dread.new()
	auto_free(dread)
	add_child(dread)
	dread.begin(listener)
	# Its time passes only when a test says so.
	dread.set_process(false)
	return dread


func _pass(dread: Dread, seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		dread._process(STEP)
