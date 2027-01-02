extends SceneTree
## Plays the Gullet by its buttons, as somebody fairly good would, and says how it went (#1180):
##   py tools/quiet/godot.py --path . --resolution 1280x720 --fixed-fps 60 [--write-movie a.avi] \
##       -s res://tools/gullet/playthrough.gd -- [--from 1] [--quick] [--slow 0.3] [--limit 420] [--whole]
## --whole plays it in the dungeon, not in its own trial scene.
## --film says how many pictures a second --write-movie is taking, so that the times printed are the film's.
## --slow is how long it takes to react, in seconds. It tells nobody whether the fight is fun.
## What it does is in plays_it.gd: a script run this way can't name the game's own classes.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var plays: Node = Node.new()
	plays.set_script(load("res://tools/gullet/plays_it.gd"))
	root.add_child(plays)
