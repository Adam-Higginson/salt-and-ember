extends GameTestSuite
## The editor's end of the live link: what the game says is kept for the areas
## to read, and nothing is sent when there's no game to hear it.

var _link: SeLink
var _sent: Array[Array] = []


func before_test() -> void:
	_sent = []
	_link = SeLink.new()
	_link.send = func(message: String, data: Array) -> bool:
		_sent.append([message, data])
		return true


func test_nothing_is_sent_without_a_running_game() -> void:
	assert_bool(_link.replay()).is_false()
	assert_bool(_link.restart()).is_false()
	assert_bool(_link.picture("a.png")).is_false()
	assert_bool(_link.start(LaunchRequest.make(&"workshop"))).is_false()

	assert_array(_sent).is_empty()
	assert_str(String(_link.moment)).is_empty()


func test_the_running_game_is_asked_in_the_links_own_words() -> void:
	_link.session_started()

	assert_bool(_link.replay()).is_true()
	assert_bool(_link.restart()).is_true()
	assert_bool(_link.start(LaunchRequest.make(&"workshop", "workshop.again"))).is_true()
	assert_bool(_link.picture("C:/a.png")).is_true()

	assert_array(_sent.map(func(each: Array) -> String: return each[0])).contains_exactly(
			[LinkMessages.REPLAY, LinkMessages.RESTART, LinkMessages.START, LinkMessages.PICTURE])
	var data: Array = _sent[2][1]
	var started: Dictionary = data[0]
	assert_str(str(started["moment"])).is_equal("workshop")
	assert_str(str(started["run"])).is_equal("workshop.again")
	assert_str(String(_link.moment)).is_equal("workshop")


func test_it_keeps_what_the_game_says() -> void:
	var told: Array[StringName] = []
	_link.moment_changed.connect(func(moment: StringName) -> void: told.append(moment))
	_link.session_started()

	assert_bool(_link.receive(LinkMessages.STARTED, [LinkMessages.started(&"workshop")])).is_true()
	assert_bool(_link.receive(LinkMessages.NOW, [{"conversation": "workshop"}])).is_true()
	assert_bool(_link.receive(LinkMessages.ERROR, [LinkMessages.problem("No.")])).is_true()

	assert_array(told).contains_exactly([&"workshop"])
	assert_str(str(_link.now["conversation"])).is_equal("workshop")
	assert_int(_link.problems.size()).is_equal(1)


# A scene run by hand afterwards isn't the moment that played before it.
func test_the_moment_is_forgotten_when_the_game_stops() -> void:
	_link.expect(&"workshop")
	_link.session_started()
	assert_str(String(_link.moment)).is_equal("workshop")

	_link.session_stopped()
	_link.session_started()

	assert_str(String(_link.moment)).is_empty()


# Now playing says how long ago the moment began, not the game.
func test_a_moment_starting_again_restarts_its_clock() -> void:
	_link.session_started()
	_link.receive(LinkMessages.STARTED, [LinkMessages.started(&"workshop")])
	_link.moment_msec = 0

	_link.receive(LinkMessages.STARTED, [LinkMessages.started(&"workshop")])

	assert_int(_link.moment_msec).is_greater(0)


func test_a_picture_answer_is_passed_on() -> void:
	var told: Array[String] = []
	_link.picture_taken.connect(func(path: String, error: String) -> void:
			told.append("%s|%s" % [path, error]))

	_link.receive(LinkMessages.PICTURE, [LinkMessages.picture("C:/a.png", "no disk")])

	assert_array(told).contains_exactly(["C:/a.png|no disk"])


func test_someone_elses_messages_are_left_alone() -> void:
	assert_bool(_link.receive("godot_ai:screenshot", [{}])).is_false()
	assert_bool(_link.receive("salt_ember:something_new", [{}])).is_false()


func test_a_new_run_starts_clean_and_the_last_one_keeps_its_problems() -> void:
	_link.session_started()
	_link.receive(LinkMessages.NOW, [{"conversation": "workshop"}])
	_link.receive(LinkMessages.ERROR, [LinkMessages.problem("No.")])

	_link.session_stopped()
	assert_bool(_link.running).is_false()
	assert_dict(_link.now).is_empty()
	assert_int(_link.problems.size()).is_equal(1)

	_link.session_started()
	assert_int(_link.problems.size()).is_equal(0)


func test_it_stops_collecting_problems_past_the_limit() -> void:
	_link.session_started()
	for index: int in SeLink.PROBLEM_LIMIT + 5:
		_link.receive(LinkMessages.ERROR, [LinkMessages.problem("No. %d" % index)])

	assert_int(_link.problems.size()).is_equal(SeLink.PROBLEM_LIMIT)


func test_a_stop_without_a_start_says_nothing() -> void:
	var changes: Array[bool] = []
	_link.running_changed.connect(func(running: bool) -> void: changes.append(running))

	_link.session_stopped()

	assert_array(changes).is_empty()


func test_a_game_frozen_on_an_error_is_said_once() -> void:
	var changes: Array[bool] = []
	_link.broken_changed.connect(func(broken: bool) -> void: changes.append(broken))
	_link.session_started()

	_link.session_broken(true)
	_link.session_broken(true)
	_link.session_broken(false)

	assert_array(changes).contains_exactly([true, false])


func test_every_game_run_is_told_the_dock_can_hear_it() -> void:
	var host: SeHost = SeHost.new()

	var args: PackedStringArray = host.run_arguments("", PackedStringArray(["--scene"]))
	assert_array(args).contains_exactly(["--scene", LinkMessages.RUN_ARG])
	assert_array(host.run_arguments("", args)).contains_exactly(["--scene", LinkMessages.RUN_ARG])
