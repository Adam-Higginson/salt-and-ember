@tool
class_name SeAreaRegistry
extends RefCounted
## Finds the areas: each folder of [code]areas/[/code] with a script ending
## [code]_area.gd[/code]. Adding an area touches no shared file. Each declares
## [code]ORDER[/code], [code]TITLE[/code] and [code]ICON[/code] constants, and
## may declare [code]ENTRIES[/code] (see [member Info.entries]).

const FOLDER: String = "res://addons/salt_ember/areas"
const ENDING: String = "_area.gd"


class Info extends RefCounted:
	## The area's folder name, such as [code]home[/code].
	var id: StringName
	## Where its tab goes: lower first. Tabs step by ten, and the key to show
	## it is Alt+Shift+(ORDER / 10).
	var order: int
	var title: String
	## An editor icon's name.
	var icon: StringName
	## Things Home offers that this area does: dictionaries with
	## [code]label[/code] and [code]icon[/code] ("Compose a shot").
	var entries: Array = []
	var area_script: GDScript


static func discover(folder: String = FOLDER) -> Array[Info]:
	var found: Array[Info] = []
	for area: String in DirAccess.get_directories_at(folder):
		var area_folder: String = folder.path_join(area)
		for file: String in DirAccess.get_files_at(area_folder):
			if not file.ends_with(ENDING):
				continue
			var script: GDScript = load(area_folder.path_join(file)) as GDScript
			var info: Info = _info(StringName(area), script)
			if info != null:
				found.append(info)
			break
	found.sort_custom(func(a: Info, b: Info) -> bool:
			return a.order < b.order or (a.order == b.order and a.id < b.id))
	return found


static func _info(id: StringName, script: GDScript) -> Info:
	if script == null:
		push_error("Salt & Ember: the %s area's script didn't load." % id)
		return null
	var constants: Dictionary = script.get_script_constant_map()
	for wanted: String in ["ORDER", "TITLE", "ICON"]:
		if not constants.has(wanted):
			push_error("Salt & Ember: the %s area declares no %s." % [id, wanted])
			return null
	var info: Info = Info.new()
	info.id = id
	info.order = constants["ORDER"]
	info.title = str(constants["TITLE"])
	info.icon = StringName(str(constants["ICON"]))
	info.entries = constants.get("ENTRIES", [])
	info.area_script = script
	return info
