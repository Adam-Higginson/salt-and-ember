extends GameTestSuite
## Tests for a lock: it rattles without its key, opens with it, remembers, and
## one key does for every lock that asks for it.

const KEY: StringName = &"has_captains_key"
const OPENED: StringName = &"ship_hatch_aft_open"


func before_test() -> void:
	_forget()


func after_test() -> void:
	_forget()


func test_without_the_key_it_only_rattles() -> void:
	var lock: Lock = _new_lock()
	var tries: Array[int] = [0]
	lock.rattled.connect(func() -> void: tries[0] += 1)

	assert_bool(lock.try_open()).is_false()
	assert_int(tries[0]).is_equal(1)
	assert_bool(lock.is_open).is_false()
	assert_bool(Game.dialogue.is_set(OPENED)).is_false()


func test_the_key_opens_it_and_the_way_is_clear() -> void:
	var lock: Lock = _new_lock()
	var runner: GdUnitSceneRunner = scene_runner(lock)
	Game.dialogue.set_flag(KEY)

	assert_bool(lock.try_open()).is_true()
	assert_bool(Game.dialogue.is_set(OPENED)).is_true()
	assert_bool(lock.reach.enabled).is_false()
	await physics_ticks(runner, 60)
	assert_int(lock.barrier.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)


func test_one_key_opens_every_lock_that_asks_for_it() -> void:
	Game.dialogue.set_flag(KEY)
	assert_bool(_new_lock().try_open()).is_true()
	assert_bool(_new_lock(&"ship_hatch_fore_open").try_open()).is_true()


func test_a_loaded_voyage_finds_it_open() -> void:
	Game.dialogue.set_flag(OPENED)
	var lock: Lock = _new_lock()

	assert_bool(lock.is_open).is_true()
	assert_int(lock.barrier.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)


func _forget() -> void:
	for flag: StringName in [KEY, OPENED, &"ship_hatch_fore_open"]:
		Game.dialogue.clear(flag)


func _new_lock(opened: StringName = OPENED) -> Lock:
	var lock: Lock = Lock.new()
	lock.key_flag = KEY
	lock.opened_flag = opened
	lock.swing_seconds = 0.1
	lock.reach = Interactable3D.new()
	lock.barrier = static_box(Vector3.ONE, Vector3.ZERO)
	lock.add_child(lock.reach)
	lock.add_child(lock.barrier)
	add_child(lock)
	auto_free(lock)
	return lock
