extends GameTestSuite
## The briarthorn's rules (#902): each attack can be got out of the way of once it has warned you,
## each leaves it open, and keeping away is no answer. Times and distances are still being tuned,
## so these ask for the promise, not the number.

const Roots = preload("res://scripts/combat/briar_roots.gd")

var _hero: Player3D
var _foe: Stumpback
var _runner: GdUnitSceneRunner


func test_it_holds_off_by_day_until_it_is_faced() -> void:
	await _stage(false, 4.0)
	await _fight(150)
	assert_int(_foe.phase).is_equal(Stumpback.Phase.WATCH)
	_face()
	await _fight(10)
	assert_int(_foe.phase).is_equal(Stumpback.Phase.HUNT)


# With the drop behind you the backflip is a hop aside, which keeps you as near as you were, so
# the fist mustn't turn after you (#1028).
func test_hopping_aside_early_at_a_drop_still_gets_out_from_under_the_fist() -> void:
	await _stage(false, 1.6)
	_face()
	var dodge: Dodge = _set_fight()
	dodge.ring_middle = _foe.global_position
	dodge.ring = LockOn.flat_distance(_foe.global_position, _hero.global_position)
	await _until(Stumpback.Phase.WIND)
	assert_int(_foe.lock_sign()).is_equal(LockOn.Sign.WATCH)

	assert_bool(dodge.try_dodge()).is_true()
	assert_str(String(_hero.dodge_move.id)).is_equal("sidehop")
	await _until(Stumpback.Phase.STUCK)

	assert_int(duellist_of(_hero).hearts.halves).is_equal(duellist_of(_hero).hearts.max_halves)


# A stone short of you on your own side of a run, but far enough off to clear it (#1028).
func test_a_dodge_never_crosses_back_over_a_run_it_could_clear_on_its_own_side() -> void:
	var off: float = await _dodge_off_its_line(0.8, 1.0)
	assert_float(off).is_greater(0.8)


# Pinned against the stone, staying is being run down, so across is the only way out.
func test_a_dodge_crosses_a_run_when_its_own_side_cannot_clear_it() -> void:
	var off: float = await _dodge_off_its_line(0.4, 0.1)
	assert_float(off).is_less(-Stumpback.SHOULDERS)


func test_its_fist_follows_you_so_dodging_too_soon_is_no_use() -> void:
	await _stage(false, 1.6)
	_face()
	await _until(Stumpback.Phase.WIND)
	assert_int(_foe.lock_sign()).is_equal(LockOn.Sign.WATCH)
	await _hop()
	await _until(Stumpback.Phase.STUCK)
	assert_int(duellist_of(_hero).hearts.halves).is_less(duellist_of(_hero).hearts.max_halves)


func test_dodging_when_it_warns_you_leaves_it_open() -> void:
	await _stage(false, 1.6)
	_face()
	var answers: Array[bool] = []
	_foe.answered.connect(func(_attack: Stumpback.Attack, caught: bool) -> void:
		answers.append(caught))
	await _until_warned()
	await _hop()
	await _until(Stumpback.Phase.SWEEP)
	var line: float = _foe.rotation.y
	await _until(Stumpback.Phase.STUCK)
	# From the drop on, the line is set.
	assert_float(absf(angle_difference(line, _foe.rotation.y))).is_less(0.001)
	assert_int(duellist_of(_hero).hearts.halves).is_equal(duellist_of(_hero).hearts.max_halves)
	assert_bool(_foe.is_open()).is_true()
	assert_array(answers).contains_exactly([false])


func test_a_whole_combo_counts_before_it_pulls_free() -> void:
	await _stage(false, 1.6)
	_face()
	await _until_warned()
	await _hop()
	await _until(Stumpback.Phase.STUCK)
	var chain: Array[KnifeCut] = duellist_of(_hero).chain
	var seconds: float = 0.0
	for made: KnifeCut in chain:
		assert_bool(_foe.cut(made.damage)).is_true()
		seconds += made.seconds
	assert_float(_foe._opening_seconds).is_greater(seconds)
	assert_int(_foe.phase).is_equal(Stumpback.Phase.RISE)
	assert_bool(_foe.cut(10)).is_false()


func test_a_charge_into_something_hard_opens_it_for_longer_than_one_into_nothing() -> void:
	await _stage(false, 3.0)
	await _charge_past()
	assert_int(_foe.phase).is_equal(Stumpback.Phase.SKID)
	var tired: float = _foe._opening_seconds
	_foe.global_position = Vector3(0, 0, -3)
	_hero.global_position = Vector3(0, 0.05, 0)
	_hero.get_parent().add_child(static_box(Vector3(3, 2, 1), Vector3(0, 1, 2.6)))
	await physics_ticks(_runner, 2)
	await _charge_past()
	assert_int(_foe.phase).is_equal(Stumpback.Phase.STUNNED)
	assert_float(_foe._opening_seconds).is_greater(tired)
	assert_int(duellist_of(_hero).hearts.halves).is_equal(duellist_of(_hero).hearts.max_halves)


func test_a_charge_that_catches_you_throws_you_clear_and_hardly_opens_it() -> void:
	await _stage(false, 3.0)
	await _charge_past()
	var tired: float = _foe._opening_seconds
	_foe.global_position = Vector3(0, 0, -3)
	_hero.global_position = Vector3(0, 0.05, 0)
	await physics_ticks(_runner, 2)
	_charge()
	await _until(Stumpback.Phase.CHARGE)
	var along: Vector3 = _foe._direction
	var across: Vector3 = Vector3(along.z, 0, -along.x)
	var full: int = duellist_of(_hero).hearts.halves
	for i: int in 60:
		if duellist_of(_hero).hearts.halves < full:
			break
		await _fight(1)
	assert_int(duellist_of(_hero).hearts.halves).is_less(full)
	assert_int(_foe.lock_sign()).is_not_equal(LockOn.Sign.DODGE)
	# Out of its way before it can shove them along, and mashing the knife doesn't stop that.
	assert_bool(duellist_of(_hero).strike()).is_false()
	await _fight(20)
	assert_bool(duellist_of(_hero).strike()).is_false()
	assert_float(absf((_hero.global_position - _foe.global_position).dot(across))) \
			.is_greater(Stumpback.SHOULDERS)
	await _until(Stumpback.Phase.SKID)
	assert_float(_foe._opening_seconds).is_less(tired)
	await _until(Stumpback.Phase.RISE)
	assert_bool(_foe.rig.dust.is_trailing()).is_false()
	await _fight(30)
	assert_bool(duellist_of(_hero).strike()).is_true()


# Back along its line it would only run you down, and that's where a flip goes (#902).
func test_dodging_a_charge_standing_still_gets_you_clear_locked_on_or_not(meaner: bool,
		locked: bool, _test_parameters: Array = [[false, false], [false, true], [true, false]]) -> void:
	await _stage(meaner, 5.0)
	_charge()
	if not locked:
		_hero.lock_target = null
	await _until(Stumpback.Phase.PAW)
	await _until_warned()
	assert_bool((_hero.get_node(^"Dodge") as Dodge).try_dodge()).is_true()
	await _fight(4)
	# Still facing it, ready to cut.
	assert_float(_hero.facing.dot(Vector3.FORWARD)).is_greater(0.7)
	for i: int in 200:
		if _foe.is_open():
			break
		await _fight(1)
	assert_bool(_foe.is_open()).is_true()
	assert_int(duellist_of(_hero).hearts.halves).is_equal(duellist_of(_hero).hearts.max_halves)


func test_keeping_well_away_brings_a_charge() -> void:
	await _stage(false, 7.0)
	_foe._enter(Stumpback.Phase.HUNT)
	for i: int in 400:
		if _foe.phase == Stumpback.Phase.PAW:
			break
		# Always just out of its reach.
		_hero.global_position = _foe.global_position + Vector3(0, 0.05, 7.0)
		await _fight(1)
	assert_int(_foe.phase).is_equal(Stumpback.Phase.PAW)


func test_with_something_behind_it_and_no_room_to_run_it_walks_at_you() -> void:
	await _stage(false, 2.5)
	_hero.get_parent().add_child(static_box(Vector3(6, 2, 1), Vector3(0, 1, -4.4)))
	await physics_ticks(_runner, 2)
	_face()
	await _until(Stumpback.Phase.HUNT)
	# Too near to run at you, too far to reach you.
	_foe.global_position = Vector3(0, 0, -2.5)
	_foe._next = Stumpback.Attack.CHARGE
	# Long past the time it would give up walking and run.
	_foe.elapsed = Stumpback.CHASE + 1.0
	await _until(Stumpback.Phase.WIND)


func test_it_is_quicker_by_night_and_when_it_is_nearly_done() -> void:
	var day: Stumpback = Stumpback.new()
	auto_free(day)
	add_child(day)
	var fresh: float = day._punch_seconds()
	day.life = Stumpback.LAST_STAND
	assert_float(day._punch_seconds()).is_less(fresh)
	var night: Stumpback = Stumpback.new()
	auto_free(night)
	add_child(night)
	night.meaner = true
	assert_int(night.whole()).is_greater(day.whole())
	assert_float(night._punch_seconds()).is_less(fresh)


func test_by_night_you_meet_everything_it_can_do_before_anything_twice() -> void:
	var night: Stumpback = Stumpback.new()
	auto_free(night)
	add_child(night)
	night.meaner = true
	var met: Array[Stumpback.Attack] = []
	for i: int in 4:
		night._count = i + 1
		night._choose()
		assert_array(met).not_contains([night._next])
		met.append(night._next)
	for i: int in 24:
		var last: Stumpback.Attack = night._next
		night._count += 1
		night._choose()
		assert_int(night._next).is_not_equal(last)


func test_roots_catch_whoever_stays_and_miss_whoever_goes() -> void:
	await _stage(true, 6.0)
	var full: int = duellist_of(_hero).hearts.max_halves
	_send_roots()
	_hero.global_position += Vector3.RIGHT * 2.5
	await physics_ticks(_runner, 30)
	assert_int(duellist_of(_hero).hearts.halves).is_equal(full)
	_send_roots().call_off()
	await physics_ticks(_runner, 30)
	assert_int(duellist_of(_hero).hearts.halves).is_equal(full)
	_send_roots()
	await physics_ticks(_runner, 30)
	assert_int(duellist_of(_hero).hearts.halves).is_less(full)


# A fight the dodge button knows about, on ground with an edge.
func _set_fight() -> Dodge:
	(_hero.get_node(^"InteractionDetector") as InteractionDetector3D).duelling = true
	var dodge: Dodge = _hero.get_node(^"Dodge") as Dodge
	dodge.ring_middle = _hero.global_position
	dodge.ring = 20.0
	return dodge


# Dodges a run once it has set off, standing [param off] metres to one side of its line with a
# stone [param room] metres further that way. Returns how far off the line you end, that way.
func _dodge_off_its_line(off: float, room: float) -> float:
	await _stage(false, 6.0)
	var dodge: Dodge = _set_fight()
	_charge()
	await _until(Stumpback.Phase.CHARGE)
	var line: float = _hero.global_position.x
	_hero.global_position.x = line + off
	_hero.reset_physics_interpolation()
	var face: float = line + off + Dodge.BODY + room
	_hero.get_parent().add_child(static_box(Vector3(1, 2, 8), Vector3(face + 0.5, 1, 0)))
	await physics_ticks(_runner, 2)

	assert_bool(dodge.try_dodge()).is_true()
	await physics_ticks(_runner, 30)

	return _hero.global_position.x - line


func _stage(meaner: bool, gap: float) -> void:
	_hero = new_player_3d_on_floor()
	_foe = Stumpback.new()
	_foe.meaner = meaner
	_hero.get_parent().add_child(_foe)
	_foe.position = Vector3(0, 0, -gap)
	_runner = scene_runner(_hero.get_parent())
	await physics_ticks(_runner, 4)
	duellist_of(_hero).reset_woodland_duel(_foe)
	_foe.begin()


func _face() -> void:
	(_hero.get_node(^"LockOn") as LockOn).press()
	assert_object(_hero.lock_target).is_same(_foe)


func _fight(ticks: int) -> void:
	for i: int in ticks:
		_foe.advance(1.0 / 60.0, _hero, duellist_of(_hero), null)
		await physics_ticks(_runner, 1)


func _until(phase: Stumpback.Phase) -> void:
	for i: int in 400:
		if _foe.phase == phase:
			break
		await _fight(1)
	assert_int(_foe.phase).is_equal(phase)


func _until_warned() -> void:
	for i: int in 400:
		if _foe.lock_sign() == LockOn.Sign.DODGE:
			break
		await _fight(1)
	assert_int(_foe.lock_sign()).is_equal(LockOn.Sign.DODGE)


func _hop() -> void:
	Input.action_press(&"move_right")
	var hopped: bool = (_hero.get_node(^"Dodge") as Dodge).try_dodge()
	Input.action_release(&"move_right")
	assert_bool(hopped).is_true()
	await _fight(1)


# A charge at them, dodged as it comes.
func _charge_past() -> void:
	_charge()
	await _until(Stumpback.Phase.CHARGE)
	await _hop()
	for i: int in 200:
		if _foe.is_open():
			break
		await _fight(1)


func _charge() -> void:
	_hero.lock_target = _foe
	_foe._next = Stumpback.Attack.CHARGE
	_foe.rotation.y = 0.0
	_foe._prepare()


func _send_roots() -> Roots:
	var roots: Roots = Roots.new()
	_foe.add_child(roots)
	roots.speak(null, null)
	roots.start(_hero.global_position, 0.3, _hero, duellist_of(_hero))
	return roots
