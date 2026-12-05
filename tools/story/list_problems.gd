extends Node
## The story check as the editor workspace reads it (#350): the same checks as
## check_problems.gd, one problem to a line as JSON (see [StoryReport]), so the
## dock can say each in plain words and open the place it's about. Run headless
## in its own Godot, never inside the editor:
## [codeblock]
## godot --headless --path . res://tools/story/list_problems.tscn
## [/codeblock]
## It's a scene rather than a [code]--script[/code]: that way the autoloads are
## there before the game's scripts compile, and Godot doesn't now and then
## crash as it quits. Exits 0 once it has checked everything: finding problems
## isn't a failure of the run.


func _ready() -> void:
	var check: StoryCheck = StoryCheck.new()
	check.check_everything()
	for problem: StoryCheck.Problem in check.problems:
		print(StoryReport.line_for(
				"error" if problem.severity == StoryCheck.Severity.ERROR else "warning",
				String(problem.category), problem.place, problem.message))
	print(StoryReport.done_line(check.lines(StoryCheck.Severity.ERROR).size(),
			check.lines(StoryCheck.Severity.WARNING).size()))
	get_tree().quit(0)
