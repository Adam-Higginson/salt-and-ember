extends Node
## The story check as a terminal and the editor's menu read it: every flag,
## cutscene, mark, shot, clip and animation track that doesn't lead anywhere
## (see [StoryCheck]). Run by tools/story/check.sh. Exits 1 if anything is an
## error, so it can stop a build.
##
## It's a scene rather than a [code]--script[/code], for the reasons
## list_problems.gd gives (#350): run as a lone script the autoloads aren't
## set up, so every game script naming [code]Game[/code] fails to compile and
## prints an error over the report, and Godot now and then crashes as it
## quits. The report was right either way -- the checks read scripts as text --
## but nine lines of SCRIPT ERROR around a clean verdict is how a working tool
## gets mistaken for a broken one.


func _ready() -> void:
	# This one is run by hand in a worktree, where the game's own save is the
	# player's. Nothing here means to write one, but the autoloads are alive.
	LivePreview.protect_saves()
	var check: StoryCheck = StoryCheck.new()
	check.check_everything()
	print(check.report())
	get_tree().quit(1 if check.has_errors() else 0)
