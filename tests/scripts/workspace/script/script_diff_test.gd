extends GameTestSuite
## Which lines differ, for Compare.


func test_the_same_text_has_no_changes() -> void:
	assert_array(ScriptDiff.changes("a\nb\n", "a\nb\n")).is_empty()


func test_a_changed_line_shows_both_versions() -> void:
	var rows: Array[ScriptDiff.Row] = ScriptDiff.rows("a\nmine\nc\n", "a\ntheirs\nc\n")

	assert_array(_said(rows)).contains_exactly(["= a", "- mine", "+ theirs", "= c"])


func test_added_and_removed_lines() -> void:
	var rows: Array[ScriptDiff.Row] = ScriptDiff.rows("a\nb\nc\n", "a\nc\nd\n")

	assert_array(_said(rows)).contains_exactly(["= a", "- b", "= c", "+ d"])


func test_only_the_places_that_differ_are_kept() -> void:
	var mine: String = "1\n2\n3\n4\n5\n6\n7\n8\n"
	var rows: Array[ScriptDiff.Row] = ScriptDiff.changes(mine, mine.replace("2", "two")
			.replace("7", "seven"))

	assert_array(_said(rows)).contains_exactly([
		"= 1", "- 2", "+ two", "= 3", "…", "= 6", "- 7", "+ seven", "= 8",
	])


func test_a_change_of_line_ending_is_not_a_change() -> void:
	assert_array(ScriptDiff.changes("a\r\nb\r\n", "a\nb\n")).is_empty()


func _said(rows: Array[ScriptDiff.Row]) -> Array[String]:
	var found: Array[String] = []
	var marks: Dictionary = {ScriptDiff.Kind.SAME: "= ", ScriptDiff.Kind.MINE: "- ",
			ScriptDiff.Kind.THEIRS: "+ "}
	for row: ScriptDiff.Row in rows:
		found.append("…" if row.kind == ScriptDiff.Kind.GAP else str(marks[row.kind], row.text))
	return found
