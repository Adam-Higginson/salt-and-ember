extends GameTestSuite
## Without a screen (CI, the headless checks, a command-line export) the
## workspace must not start at all.


func test_it_does_nothing_headless() -> void:
	var plugin: Node = auto_free(Node.new())
	add_child(plugin)

	var host: SeHost = SeHost.start(plugin, "headless")

	assert_object(host).is_null()
	assert_int(plugin.get_child_count()).is_equal(0)
	assert_array(plugin.get_incoming_connections()).is_empty()


func test_only_a_headless_display_stops_it() -> void:
	assert_bool(SeGate.should_run("headless")).is_false()
	assert_bool(SeGate.should_run("Windows")).is_true()
	assert_bool(SeGate.should_run("X11")).is_true()


func test_the_driver_is_off_unless_asked_for() -> void:
	var variable: String = "SALT_EMBER_TEST_%d" % OS.get_process_id()
	assert_bool(SeGate.is_on(variable)).is_false()
	OS.set_environment(variable, "1")
	assert_bool(SeGate.is_on(variable)).is_true()
	OS.set_environment(variable, "0")
	assert_bool(SeGate.is_on(variable)).is_false()
	OS.unset_environment(variable)


func test_it_waits_for_godot_only_while_godot_is_starting() -> void:
	assert_bool(SeGate.is_still_opening(true, 6)).is_true()
	assert_bool(SeGate.is_still_opening(false, 6)).is_true()
	assert_bool(SeGate.is_still_opening(true, 5000)).is_true()
	assert_bool(SeGate.is_still_opening(false, 5000)).is_false()
