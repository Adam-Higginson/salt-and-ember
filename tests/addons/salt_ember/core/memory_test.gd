extends GameTestSuite
## What Home's "Where you left off" remembers as the user works.

var _workspace: SeWorkspace
var _memory: SeMemory


func before_test() -> void:
	_workspace = SeWorkspace.new()
	_memory = SeMemory.new()
	_memory.attach(_workspace)


func test_there_is_nowhere_to_carry_on_from_at_first() -> void:
	assert_bool(_memory.has_a_place()).is_false()


func test_the_open_location_is_remembered() -> void:
	_workspace.set_location("res://a.tscn")

	assert_bool(_memory.has_a_place()).is_true()
	assert_str(_memory.text(SeMemory.LOCATION)).is_equal("res://a.tscn")


func test_the_locations_opened_lately_come_newest_first_without_repeats() -> void:
	for path: String in ["res://scenes/a.tscn", "res://scenes/b.tscn", "res://scenes/a.tscn"]:
		_memory.add_recent_location(path)

	assert_array(Array(_memory.recent_locations())).contains_exactly(
			["res://scenes/a.tscn", "res://scenes/b.tscn"])


func test_only_so_many_recent_locations_are_kept_and_only_the_games() -> void:
	_memory.add_recent_location("res://tests/fixtures/room.tscn")
	assert_array(Array(_memory.recent_locations())).is_empty()

	for index: int in SeMemory.RECENT_MOST + 3:
		_memory.add_recent_location("res://scenes/%d.tscn" % index)

	assert_int(_memory.recent_locations().size()).is_equal(SeMemory.RECENT_MOST)


func test_closing_everything_does_not_forget_the_place() -> void:
	_workspace.set_location("res://a.tscn")

	_workspace.set_location("")

	assert_str(_memory.text(SeMemory.LOCATION)).is_equal("res://a.tscn")


func test_a_selection_belongs_to_its_location() -> void:
	_workspace.set_location("res://a.tscn")
	_workspace.set_selection(_thing("Marks/Door"))
	assert_str(_memory.selection()).is_equal("Marks/Door")

	_workspace.set_location("res://b.tscn")

	assert_str(_memory.selection()).is_empty()


# Godot restores its open scenes one by one at start-up.
func test_passing_through_other_scenes_loses_nothing() -> void:
	_workspace.set_location("res://a.tscn")
	_workspace.set_selection(_thing("Marks/Door"))

	_workspace.set_location("res://b.tscn")
	_workspace.set_location("res://c.tscn")
	_workspace.set_location("res://a.tscn")

	assert_str(_memory.selection()).is_equal("Marks/Door")


func test_selecting_nothing_or_the_root_is_not_remembered() -> void:
	_workspace.set_location("res://a.tscn")
	_workspace.set_selection(_thing("Marks/Door"))

	_workspace.set_selection(null)
	_workspace.set_selection(_thing("."))

	assert_str(_memory.selection()).is_equal("Marks/Door")


func test_the_conversation_and_section_are_remembered() -> void:
	_workspace.set_conversation(&"workshop", &"greeting")

	assert_str(_memory.text(SeMemory.CONVERSATION)).is_equal("workshop")
	assert_str(_memory.text(SeMemory.SECTION)).is_equal("greeting")


func test_the_timeline_counts_only_while_its_player_is_still_selected() -> void:
	_workspace.set_location("res://a.tscn")
	_workspace.set_selection(_thing("Clips"))
	_memory.remember_timeline("Clips", "bell_swings")
	assert_str(_memory.timeline()).is_equal("bell_swings")

	_workspace.set_selection(_thing("Marks/Door"))
	assert_str(_memory.timeline()).is_empty()

	# The same path in another location is another player.
	_workspace.set_location("res://b.tscn")
	_workspace.set_selection(_thing("Clips"))
	assert_str(_memory.timeline()).is_empty()


func test_flags() -> void:
	assert_bool(_memory.is_set(&"introduced")).is_false()

	_memory.set_flag(&"introduced", true)

	assert_bool(_memory.is_set(&"introduced")).is_true()


func _thing(node_path: String) -> WorkspaceThing:
	return WorkspaceThing.make(WorkspaceThing.PART, node_path, node_path, node_path)
