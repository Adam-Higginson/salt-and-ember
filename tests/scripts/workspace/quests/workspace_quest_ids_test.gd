extends GameTestSuite
## The ids the workspace mints from the titles the user types.


func test_a_title_becomes_a_lower_case_id() -> void:
	assert_str(WorkspaceQuestIds.slug("Fetch the lantern oil")).is_equal("fetch_the_lantern_oil")
	assert_str(WorkspaceQuestIds.slug("  Heron's  Bell! ")).is_equal("herons_bell")
	assert_str(WorkspaceQuestIds.slug("2 fish for the twin")).is_equal("fish_for_the_twin")
	assert_str(WorkspaceQuestIds.slug("???")).is_empty()


func test_a_long_title_is_cut_at_a_word() -> void:
	var made: String = WorkspaceQuestIds.slug(
			"Go all the way up the hill to the lighthouse and ring the great bell twice")
	assert_int(made.length()).is_less_equal(WorkspaceQuestIds.LONGEST)
	assert_bool(made.ends_with("_")).is_false()
	assert_str(made).starts_with("go_all_the_way")


func test_a_taken_id_gets_a_number() -> void:
	var taken: PackedStringArray = PackedStringArray(["fish", "fish_2"])
	assert_str(WorkspaceQuestIds.unique("fish", taken)).is_equal("fish_3")
	assert_str(WorkspaceQuestIds.unique("herbs", taken)).is_equal("herbs")


func test_a_stage_never_takes_the_quests_own_words() -> void:
	assert_str(WorkspaceQuestIds.stage_id("Done", PackedStringArray())).is_equal("done_2")
	assert_str(WorkspaceQuestIds.stage_id("Started", PackedStringArray())).is_equal("started_2")
	assert_str(WorkspaceQuestIds.stage_id("", PackedStringArray(["stage"]))).is_equal("stage_2")


func test_the_prefix_follows_the_location() -> void:
	assert_str(WorkspaceQuestIds.prefix_for("res://scenes/workshop/workshop.tscn")) \
			.is_equal("home_workshop_")
	assert_str(WorkspaceQuestIds.prefix_for("res://scenes/prototype/intro/home_waters.tscn")) \
			.is_equal("home_")
	assert_str(WorkspaceQuestIds.prefix_for("res://scenes/prototype/islands/cove.tscn")) \
			.is_equal("cove_")
	assert_str(WorkspaceQuestIds.prefix_for("res://scenes/prototype/galley.tscn")) \
			.is_equal("ship_")


func test_a_new_flag_is_prefixed_once_and_not_taken() -> void:
	assert_str(WorkspaceQuestIds.flag("Look in the crate",
			"res://scenes/workshop/workshop.tscn", PackedStringArray())) \
			.is_equal("home_workshop_look_in_the_crate")
	assert_str(WorkspaceQuestIds.flag("Workshop door",
			"res://scenes/workshop/workshop.tscn", PackedStringArray())) \
			.is_equal("home_workshop_door")
	assert_str(WorkspaceQuestIds.flag("Ring the bell", "res://scenes/prototype/galley.tscn",
			PackedStringArray(["ship_ring_the_bell"]))).is_equal("ship_ring_the_bell_2")
