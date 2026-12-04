@tool
extends RefCounted
## Where the Direct spikes (#351) put their numbers and pictures: a folder per
## open scene under res://.godot/, so nothing is ever committed.

const FOLDER: String = "res://.godot/salt_ember/spike"

var _folder: String
var _file: String
var _lines: PackedStringArray = PackedStringArray()


func _init(spike: String) -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	var scene: String = root.scene_file_path.get_file().get_basename() if root != null else ""
	_folder = FOLDER.path_join(scene)
	DirAccess.make_dir_recursive_absolute(_folder)
	_file = _folder.path_join("%s.log" % spike)
	note("---- %s on %s, %s" % [spike, scene, Time.get_datetime_string_from_system()])


## Prints [param text] and adds it to the log, written at once so a crash
## keeps what was found.
func note(text: String) -> void:
	print("SPIKE ", text)
	_lines.append(text)
	var file: FileAccess = FileAccess.open(_file, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_lines) + "\n")


## Saves [param picture] as [code]<name>.png[/code] beside the log.
func keep(picture: Image, name: String) -> void:
	if picture != null:
		picture.save_png(_folder.path_join("%s.png" % name))
