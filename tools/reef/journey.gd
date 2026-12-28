extends SceneTree
## Swims a journey through the Living Reef (#1143) with real button presses and real
## collision, from a script of steps, taking pictures and writing down every tick.
##
##   C:/Godot/godot.exe --path . --fixed-fps 60 -s res://tools/reef/journey.gd -- STEPS OUT_FOLDER
##
## Add --write-movie FILE.avi before the -s to film it. A step a line:
##   hour sunset | start jetty | wait 1.5 | hold move_up | let move_up | tap jump
##   look YAW PITCH SECONDS   turn the view to a heading (0 is out to sea), in degrees
##   aim X Y Z SECONDS        turn the view to a place, and keep on it
##   wave METRES              until the next wave in is that far short of the swimmer
##   until under|surface|land SECONDS | near X Y Z METRES SECONDS
##   pic NAME | sheetless note WORDS | set feel PROPERTY VALUE | view X Y Z  X Y Z FOV | free
## "until" and "near" say in the log if they ran out of time, and the run ends with 1.

## This only starts it: tools/reef/journey_run.gd does the swimming, and is loaded once the
## game's autoloads are there for it to compile against.


func _initialize() -> void:
	_begin()


func _begin() -> void:
	await process_frame
	var script: GDScript = load("res://tools/reef/journey_run.gd") as GDScript
	if script == null or not script.can_instantiate():
		push_error("The journey's script doesn't compile.")
		quit(2)
		return
	var runner: Node = script.new()
	root.add_child(runner)
