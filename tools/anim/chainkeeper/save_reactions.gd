extends SceneTree
## Saves the clips from [code]reactions.py[/code] again as Godot writes them,
## always with the same uid. Run it after every export:
## [code]godot_console.exe --headless --path . -s res://tools/anim/chainkeeper/save_reactions.gd[/code]

const PATH: String = "res://data/art/impact_layers.tres"
const UID: String = "uid://b5impactlayer"


func _init() -> void:
	var error: Error = ResourceSaver.save(load(PATH), PATH)
	if error == OK:
		error = ResourceSaver.set_uid(PATH, ResourceUID.text_to_id(UID))
	print("Saved %s: %s" % [PATH, error_string(error)])
	quit(0 if error == OK else 1)
