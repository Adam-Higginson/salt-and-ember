class_name BeatLibrary
extends RefCounted
## Finds the beat presets: every [BeatPreset] saved in [constant FOLDER].

## Where the presets live.
const FOLDER: String = "res://data/beats"


## Every preset, by [member BeatPreset.order] and then file name.
static func all() -> Array[BeatPreset]:
	var found: Array[BeatPreset] = []
	var names: PackedStringArray = DirAccess.get_files_at(FOLDER)
	names.sort()
	for file_name: String in names:
		# An exported game lists resources with a .remap ending.
		var path: String = "%s/%s" % [FOLDER, file_name.trim_suffix(".remap")]
		if not path.ends_with(".tres"):
			continue
		var preset: BeatPreset = load(path) as BeatPreset
		if preset != null:
			found.append(preset)
	found.sort_custom(func(a: BeatPreset, b: BeatPreset) -> bool:
			return a.order < b.order or (a.order == b.order and a.id() < b.id()))
	return found


## The preset called [param id] (see [method BeatPreset.id]), or null.
static func find(id: StringName) -> BeatPreset:
	for preset: BeatPreset in all():
		if preset.id() == id:
			return preset
	return null
