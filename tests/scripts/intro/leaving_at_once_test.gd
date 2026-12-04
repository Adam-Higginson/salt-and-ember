extends GameTestSuite
## A scene can be taken away in the very frame it arrives (a moment started or
## restarted while the game is still starting, #350). Everything it put off to
## the end of that frame has to cope with having left the tree.

const OPENING: String = "res://scenes/prototype/intro/home_waters.tscn"


func test_the_opening_taken_away_in_its_first_frame_prints_no_errors() -> void:
	var scene: Node = auto_free((load(OPENING) as PackedScene).instantiate())
	var errors: ErrorCounter = ErrorCounter.new()

	OS.add_logger(errors)
	add_child(scene)
	remove_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	OS.remove_logger(errors)

	assert_array(errors.found).is_empty()


# Counts errors only: loading the island prints warnings of its own.
class ErrorCounter:
	extends Logger

	var found: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			found.append("%s:%d %s %s" % [file, line, code, rationale])
