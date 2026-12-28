extends GameTestSuite
## The Starback in the Dark Cut (#1143): gentle swimming never wakes her, a hard kick stirs her, a
## second sends you out, and hanging still by the lantern wakes them both. You can always try again.

const TICK: float = 1.0 / 30.0

var _sleeper: ReefSleeper
var _lantern: ReefLantern
var _beside: Vector3


func before_test() -> void:
	_lantern = auto_free(ReefLantern.new())
	_lantern.piece = "stone_lantern"
	_lantern.wakes_at = 0.0
	_lantern.ember = 0.5
	add_child(_lantern)
	_lantern.global_position = Vector3(15.4, -25.0, -59.6)
	_sleeper = auto_free(ReefSleeper.new())
	_sleeper.lantern = _lantern
	add_child(_sleeper)
	_beside = _lantern.light_at() + Vector3(-1.5, 0.5, 1.0)


# Goes by for [param seconds]; [param still] is whether they hang still the while.
func _pass(seconds: float, kicks: bool = false, still: bool = false, inside: bool = true) -> void:
	for i: int in roundi(seconds / TICK):
		_sleeper.feel(TICK, _beside, kicks, i * TICK if still else 0.0, inside)
		_lantern.tick(TICK, _beside)


func test_swimming_gently_never_wakes_her() -> void:
	_pass(60.0)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.ASLEEP)


func test_a_touch_of_the_button_is_not_a_kick_and_nor_is_one_outside() -> void:
	_pass(ReefSleeper.HARD_FOR * 0.6, true)
	_pass(1.0)
	_pass(5.0, true, false, false)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.ASLEEP)


func test_one_long_kick_only_stirs_her_until_there_was_time_to_see_it() -> void:
	_pass(ReefSleeper.HARD_FOR + ReefSleeper.GRACE * 0.8, true)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.STIRRING)
	# Left in peace, she settles.
	_pass(ReefSleeper.STIR + 0.5)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.ASLEEP)


func test_a_second_kick_puts_the_lantern_out_and_sends_you_away_and_then_you_can_try_again() -> void:
	_pass(1.0, true)
	_pass(ReefSleeper.STIR)
	_pass(1.0, true)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.TURNING)
	_pass(ReefSleeper.SWELL_AT + 1.0)
	assert_float(_lantern.lit).is_equal(0.0)
	# The water runs from her to the mouth, faster than anybody can swim.
	var swell: ReefStream = _sleeper.get_node(^"Swell") as ReefStream
	var push: Vector3 = swell.push_at(ReefCut.DARKEST)
	assert_float(push.length()).is_greater(ReefFeel.new().kick_speed)
	assert_float(push.normalized().dot((ReefCut.MOUTH - ReefCut.DARKEST).normalized())).is_greater(0.7)
	# It dies away, nothing wakes her for a while, and then all is as it was.
	_pass(ReefSleeper.TURN)
	assert_float(swell.push_at(ReefCut.DARKEST).length()).is_equal(0.0)
	_pass(ReefSleeper.STILL_FOR + 1.0, false, true)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.LEFT_ALONE)
	_pass(ReefSleeper.LEFT_FOR)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.ASLEEP)
	_pass(ReefSleeper.STILL_FOR + 0.5, false, true)
	assert_int(_sleeper.mood).is_equal(ReefSleeper.Mood.WAKING)


# Wherever in the room she is touched from, her tail's end included.
func test_the_swell_reaches_everywhere_beside_her() -> void:
	_pass(1.0, true)
	_pass(ReefSleeper.STIR)
	_pass(1.0, true)
	_pass(ReefSleeper.SWELL_AT + 1.0)
	var swell: ReefStream = _sleeper.get_node(^"Swell") as ReefStream
	var last: float = ReefCut.ROOM.end.x
	for along: float in [ReefCut.ROOM.position.x + 1.0, ReefCut.BED.x, last - 4.0, last]:
		var push: Vector3 = swell.push_at(Vector3(along, -23.5, -60.5))
		assert_float(-push.x).is_greater(ReefFeel.new().swim_speed)


func test_her_sleep_runs_on_when_the_time_alone_is_over() -> void:
	assert_bool(ReefSleeper.moves_anew(ReefSleeper.Mood.LEFT_ALONE, ReefSleeper.Mood.ASLEEP)).is_false()
	assert_bool(ReefSleeper.moves_anew(ReefSleeper.Mood.TURNING, ReefSleeper.Mood.LEFT_ALONE)).is_true()
	assert_bool(ReefSleeper.moves_anew(ReefSleeper.Mood.ASLEEP, ReefSleeper.Mood.STIRRING)).is_true()


func test_hanging_still_wakes_the_lantern_and_her_and_she_goes_for_good() -> void:
	_pass(ReefSleeper.STILL_FOR * 0.7, false, true)
	assert_bool(_lantern.awake).is_false()
	assert_float(_lantern.coaxed).is_greater(0.0)
	_pass(ReefSleeper.STILL_FOR + 0.5, false, true)
	assert_bool(_lantern.awake).is_true()
	# Kicking after her does no harm now.
	_pass(ReefSleeper.RISE, true)
	assert_bool(_sleeper.is_here()).is_false()
	_pass(20.0, true)
	assert_bool(_sleeper.is_here()).is_false()
	assert_bool(_lantern.awake).is_true()


func test_her_moves_last_as_long_as_they_are_given() -> void:
	var made: Node = auto_free((load(ReefSleeper.MOVES) as PackedScene).instantiate())
	var moves: AnimationPlayer = made.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var lasts: Dictionary[StringName, float] = {
		&"Starback_Sleep": ReefCut.BREATH, &"Starback_Stir": ReefSleeper.STIR,
		&"Starback_Turn": ReefSleeper.TURN, &"Starback_Rise": ReefSleeper.RISE,
	}
	for clip: StringName in lasts:
		assert_float(moves.get_animation(clip).length).is_equal_approx(lasts[clip], 0.05)


# Every way in to the rest starts from her sleeping, so nothing jumps.
func test_every_move_begins_where_she_sleeps_and_all_but_the_last_end_there() -> void:
	var made: Node = auto_free((load(ReefSleeper.MOVES) as PackedScene).instantiate())
	var moves: AnimationPlayer = made.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sleep: Animation = moves.get_animation(&"Starback_Sleep")
	for clip: StringName in [&"Starback_Sleep", &"Starback_Stir", &"Starback_Turn", &"Starback_Rise"]:
		var move: Animation = moves.get_animation(clip)
		for track: int in move.get_track_count():
			if move.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var same: int = sleep.find_track(move.track_get_path(track), Animation.TYPE_ROTATION_3D)
			var rest: Quaternion = sleep.rotation_track_interpolate(same, 0.0)
			assert_float(rest.angle_to(move.rotation_track_interpolate(track, 0.0))).is_less(0.03)
			if clip != &"Starback_Rise":
				assert_float(rest.angle_to(move.rotation_track_interpolate(track, move.length))) \
						.is_less(0.06)
