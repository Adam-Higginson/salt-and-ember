extends GameTestSuite
## The rows a condition is edited as: reading the text a quest stores and
## writing it back unchanged.


func _kinds(condition: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for each: WorkspaceCondition.Part in WorkspaceCondition.parse(condition):
		found.append("%s:%s/%s" % [each.kind, each.name, each.section])
	return found


func test_each_kind_of_check_is_read_as_its_row() -> void:
	assert_array(_kinds("talked.heron and talked.workshop.again and holds.herbs "
			+ "and home_fish and not night and day >= 3")).is_equal(PackedStringArray([
		"talked:heron/", "section:workshop/again", "holds:herbs/", "set:home_fish/",
		"not:night/", "other:day >= 3/",
	]))


func test_an_empty_condition_has_no_rows_and_composes_to_nothing() -> void:
	assert_array(WorkspaceCondition.parse("   ")).is_empty()
	assert_str(WorkspaceCondition.compose(WorkspaceCondition.parse(""))).is_empty()


func test_composing_what_was_read_gives_the_same_text() -> void:
	for condition: String in ["home_fish", "talked.twin and holds.herbs",
			"quest.home_errand.done and not night and day == 3"]:
		assert_str(WorkspaceCondition.compose(WorkspaceCondition.parse(condition))) \
				.is_equal(condition)


func test_a_condition_that_cant_be_read_is_kept_as_typed() -> void:
	var parts: Array[WorkspaceCondition.Part] = WorkspaceCondition.parse("home_fish or night")
	assert_int(parts.size()).is_equal(1)
	assert_str(String(parts[0].kind)).is_equal("other")
	assert_str(WorkspaceCondition.compose(parts)).is_equal("home_fish or night")


func test_rows_are_added_once_and_taken_away_by_place() -> void:
	var talked: WorkspaceCondition.Part = WorkspaceCondition.part(
			WorkspaceCondition.TALKED, "twin")
	var holding: WorkspaceCondition.Part = WorkspaceCondition.part(
			WorkspaceCondition.HOLDS, "herbs")
	var made: String = WorkspaceCondition.with_part("", talked)
	made = WorkspaceCondition.with_part(made, holding)
	made = WorkspaceCondition.with_part(made, talked)
	assert_str(made).is_equal("talked.twin and holds.herbs")
	assert_str(WorkspaceCondition.without(made, 0)).is_equal("holds.herbs")
	assert_str(WorkspaceCondition.without(made, 7)).is_equal(made)


func test_each_row_says_which_flag_or_fact_it_asks_about() -> void:
	var asked: Array[StringName] = []
	for each: WorkspaceCondition.Part in WorkspaceCondition.parse(
			"not night and talked.heron.news and day > 2"):
		asked.append(each.asks_about())
	assert_array(asked).is_equal([&"night", &"talked.heron.news", &"day"])
