extends GameTestSuite
## One bucket of water for the whole house (#951).

const Wash = preload("res://scripts/cleaning/wash_activity.gd")
const Kit := preload("res://scripts/cleaning/cleaning_kit.gd")


func after_test() -> void:
	_hold_e(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# A floor job, ready to begin.
func _job() -> Wash:
	var room: Node3D = Node3D.new()
	auto_free(room)
	add_child(room)
	var wash: Wash = Wash.new()
	wash.pane = Wash.make_floor(room, Vector3.ZERO)
	wash.brush = true
	wash.in_game = true
	return wash


func _start(wash: Wash) -> void:
	auto_free(wash)
	add_child(wash)
	wash.begin()


func _hold_e(down: bool) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	key.pressed = down
	Input.parse_input_event(key)
	Input.flush_buffered_events()


# Works the bucket for [param seconds] with the pour held.
func _tip(wash: Wash, seconds: float) -> void:
	_hold_e(true)
	wash.pail.zoom = 1.0
	for i: int in int(seconds * 60.0):
		wash.hold -= 1.0 / 60.0
		if wash.opened:
			wash._work_bucket(1.0 / 60.0, 0.0)


func test_the_bucket_cannot_be_tipped_out_between_jobs() -> void:
	var wash: Wash = _job()
	wash.keeps_water = true
	_start(wash)
	wash._bucket()
	assert_bool(wash.opened).is_true()
	_tip(wash, 4.0)
	assert_float(wash.surface.kit.water).is_equal(1.0)


func test_a_job_is_done_once_dry_with_no_bucket_to_empty() -> void:
	var wash: Wash = _job()
	wash.keeps_water = true
	_start(wash)
	wash.surface.mask.fill(Color.BLACK)
	wash.surface.revision += 1
	wash.check_time = 0.0
	wash._wipe(Rect2(0, 0, 100, 100), 0.0, 0.1)
	assert_bool(wash.done).is_true()
	assert_float(wash.surface.kit.water).is_equal(1.0)


func test_the_water_carries_over_and_clouds_a_share_at_a_time() -> void:
	var wash: Wash = _job()
	wash.keeps_water = true
	wash.dirt_before = 0.4
	wash.dirt_per_job = 0.2
	_start(wash)
	var kit: Kit = wash.surface.kit
	assert_float(kit.dirt).is_equal_approx(0.4, 0.001)
	for rinse: int in 3:
		kit.used[Kit.Tool.SPONGE] = 1.0
		wash.surface.squeeze(Kit.Tool.SPONGE, 1.0)
	assert_float(kit.dirt).is_between(0.41, 0.65)


# The first push of a stick at rest must pour (#951).
func test_a_controller_can_pour_with_its_first_push() -> void:
	var wash: Wash = _job()
	wash.emptying = true
	wash.controls.device = 0
	_start(wash)
	var push: InputEventJoypadMotion = InputEventJoypadMotion.new()
	push.device = 0
	push.axis = JOY_AXIS_RIGHT_Y
	push.axis_value = 1.0
	wash.controls.axis(push)
	assert_float(wash.controls.tip()).is_equal(1.0)


func test_pouring_it_away_starts_with_the_bucket_up_and_ends_once_it_is_poured() -> void:
	var wash: Wash = _job()
	wash.emptying = true
	wash.dirt_before = 1.0
	_start(wash)
	assert_bool(wash.opened).is_true()
	assert_float(wash.surface.kit.dirt).is_equal(1.0)
	wash._bucket()
	assert_bool(wash.opened).is_true()
	_tip(wash, 0.4)
	assert_bool(wash.done).is_false()
	_tip(wash, 10.0)
	assert_bool(wash.done).is_true()


# Tipped out in the river, it isn't done until it's been filled again (#1062).
func test_the_bucket_comes_back_from_the_river_full_of_clean_water() -> void:
	var wash: Wash = _job()
	wash.emptying = true
	wash.dirt_before = 1.0
	_start(wash)
	_tip(wash, 12.0)
	assert_bool(wash.done).is_true()
	assert_float(wash.surface.kit.water).is_equal(1.0)
	assert_float(wash.surface.kit.dirt).is_equal(0.0)

