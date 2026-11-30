extends SceneTree
## Checks every story name in the game and prints what's wrong (see
## [StoryCheck]). Run it from a terminal with tools/story/check.sh, or from
## the editor with tools/story/check_for_problems.gd. Exits with 1 if anything
## is an error, so it can stop a build.


func _init() -> void:
	var check: StoryCheck = StoryCheck.new()
	check.check_everything()
	print(check.report())
	quit(1 if check.has_errors() else 0)
