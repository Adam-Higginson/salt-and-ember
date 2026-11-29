class_name LabClips
extends RefCounted
## Where the Animation Lab finds clips beyond a kid's own library (#286): the
## GLB files in the (gitignored) motion_tests folder, each made from a Meshy
## text-to-motion clip by tools/meshy/motion_to_glb.py and retargeted by
## tools/meshy/retarget_import.py.

const FOLDER: String = "res://assets/third_party/meshy/motion_tests/"


## The imported clip files, as [code]{name: path}[/code], the name being the
## file's (R1_prime). Empty without the art.
static func imported(folder: String = FOLDER,
		extension: String = ".glb") -> Dictionary[StringName, String]:
	var found: Dictionary[StringName, String] = {}
	var names: PackedStringArray = DirAccess.get_files_at(folder)
	names.sort()
	for file: String in names:
		if file.ends_with(extension):
			found[StringName(file.get_basename())] = folder + file
	return found


## The text shown for a clip in the list: imported ones are marked.
static func label(clip_name: StringName, is_imported: bool) -> String:
	return ("+ " if is_imported else "") + String(clip_name)
