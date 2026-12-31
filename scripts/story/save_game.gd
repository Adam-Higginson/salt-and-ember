class_name SaveGame
extends RefCounted
## One voyage's save file: which day it is and whether it's morning, how warm
## the lantern is, what conversations remember (their flags), the pockets
## (#300), the crafts' XP (#743), who the player is (their [PlayerLook] and
## their name) and [constant WHERE] the voyage was kept.
##
## [VoyageSlots] says which voyage's file it is. It's a small JSON file in the
## user folder (Project > Open User Data Folder), written whole beside the old
## one and then swapped in, so a crash can't leave half a save. The one before
## it is kept as a backup, and read if the newest can't be.

## What a file turned out to be.
enum State {
	## There's no file.
	EMPTY,
	## It can be carried on.
	READY,
	## It's from another [constant VERSION], so it can't be used.
	OTHER_VERSION,
	## There's a file, but neither it nor its backup can be read.
	DAMAGED,
}

## Raise this whenever what a save holds changes its meaning, so a save from
## before is never half understood (see the save-system skill). Something new
## that has a sensible default needs no new version. Saves of any other version
## can't be continued: the game isn't out yet, so they aren't carried over.
const VERSION: int = 5

## The key that says where the voyage was kept, which is where it carries on:
## one of the places below.
const WHERE: String = "where"
## Named, but nothing more: it opens on the first film.
const HOME: StringName = &"home"
const FIRST_VOYAGE: StringName = &"first_voyage"
## The storm night, on the home island.
const NIGHT: StringName = &"night"
const SHIP: StringName = &"ship"
const COVE: StringName = &"cove"
## Aboard the ship lost in the fog ([LostShipKeeper]).
const LOST_SHIP: StringName = &"lost_ship"
## The evening on the home island, wherever you stood ([HomeKeeper]).
const EVENING: StringName = &"evening"

## Added to a save's name for the one before it.
const BACKUP: String = ".bak"
const _UNFINISHED: String = ".tmp"

## The file of the voyage being played. [method VoyageSlots.use] sets it.
static var path: String = "user://voyage_1.save"


## What's worth keeping, now, as plain data.
static func capture(time: TimeOfDay, warmth: float, dialogue: DialogueState = null,
		look: PlayerLook.Body = PlayerLook.Body.BOY, pockets: Pockets = null,
		home: HomeExploration = null, crafts: Crafts = null,
		hero_name: String = "") -> Dictionary:
	return {
		"version": VERSION,
		"home_map": home.discoveries() if home != null else {},
		"day": time.day if time != null else 1,
		"morning": time != null and time.is_morning(),
		"warmth": warmth,
		"flags": dialogue.to_dict() if dialogue != null else {},
		"look": PlayerLook.to_text(look),
		"name": hero_name,
		"pockets": pockets.to_dict() if pockets != null else {},
		"crafts": crafts.to_dict() if crafts != null else {},
	}


## Keeps [param data] as the voyage being played, or in [param at] if given,
## saying it was kept at [param where]. Returns whether it worked: if not, the
## save there was before can still be read.
static func write(data: Dictionary, where: StringName = &"", at: String = "") -> bool:
	var file_path: String = path if at.is_empty() else at
	var kept: Dictionary = data.duplicate()
	if where != &"":
		kept[WHERE] = String(where)
	kept["saved_at"] = Time.get_unix_time_from_system()
	kept["played"] = VoyageSlots.seconds_played()
	return put(kept, file_path)


## Keeps [param data] in [param file_path] exactly as it is, as safely as
## [method write].
static func put(data: Dictionary, file_path: String) -> bool:
	var file: FileAccess = FileAccess.open(file_path + _UNFINISHED, FileAccess.WRITE)
	if file == null:
		push_warning("Can't write the save %s." % file_path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	var whole: bool = file.get_error() == OK
	file.close()
	if not whole:
		push_warning("Can't finish writing the save %s." % file_path)
		_remove(file_path + _UNFINISHED)
		return false
	# A damaged save mustn't take the place of a good backup.
	if not _parse(file_path).is_empty():
		# Copied, not moved: the save stays where it is until the new one is ready.
		if DirAccess.copy_absolute(file_path, file_path + BACKUP) != OK:
			push_warning("Can't back up the save %s." % file_path)
			_remove(file_path + _UNFINISHED)
			return false
	if DirAccess.rename_absolute(file_path + _UNFINISHED, file_path) != OK:
		push_warning("Can't put the new save %s in place." % file_path)
		return false
	return true


## The voyage being played, or the one kept in [param at]. An empty dictionary
## if there isn't one that can be carried on (see [method state]).
static func read(at: String = "") -> Dictionary:
	var data: Dictionary = _newest_readable(path if at.is_empty() else at)
	return data if _is_this_version(data) else {}


## What's in the voyage's file, or in [param at].
static func state(at: String = "") -> State:
	var file_path: String = path if at.is_empty() else at
	var data: Dictionary = _newest_readable(file_path)
	if not data.is_empty():
		return State.READY if _is_this_version(data) else State.OTHER_VERSION
	if FileAccess.file_exists(file_path) or FileAccess.file_exists(file_path + BACKUP):
		return State.DAMAGED
	return State.EMPTY


## Whether there's a voyage to continue.
static func exists() -> bool:
	return not read().is_empty()


## Forgets the voyage being played, or the one kept in [param at], and its backup.
static func erase(at: String = "") -> void:
	var file_path: String = path if at.is_empty() else at
	_remove(file_path)
	_remove(file_path + _UNFINISHED)
	erase_backup(file_path)


## Forgets only the save before the one in [param at].
static func erase_backup(at: String) -> void:
	_remove(at + BACKUP)


## Puts a saved voyage back: the day and time, the lantern's warmth, and what
## conversations remember. Anything the save doesn't have starts as new.
static func restore(data: Dictionary, time: TimeOfDay, spirit: LanternSpirit,
		dialogue: DialogueState = null, pockets: Pockets = null,
		home: HomeExploration = null, crafts: Crafts = null) -> void:
	if home != null:
		home.restore(data.get("home_map"))
	var morning: bool = data.get("morning", false)
	var day: int = data.get("day", 1)
	var warmth: float = data.get("warmth", 1.0)
	if time != null:
		time.dawn = 1.0 if morning else 0.0
		time.day = day
	if spirit != null:
		spirit.warmth = warmth
	if dialogue != null:
		var flags: Dictionary = data.get("flags", {})
		dialogue.restore(flags)
	if pockets != null:
		var saved: Dictionary = data.get("pockets", {})
		pockets.restore(saved)
	if crafts != null:
		var skill: Dictionary = data.get("crafts", {})
		crafts.restore(skill)


## Who the player was in the saved voyage [param data]: a boy, the first choice,
## if it doesn't say.
static func look_of(data: Dictionary) -> PlayerLook.Body:
	return PlayerLook.from_text(str(data.get("look", "")))


## What the player was called in the saved voyage [param data]: the default
## name if it has none that can be used.
static func name_of(data: Dictionary) -> String:
	var called: String = PlayerName.clean(str(data.get("name", "")))
	return PlayerName.DEFAULT if called.is_empty() else called


## Where the saved voyage [param data] was kept (see [constant WHERE]).
static func where_of(data: Dictionary) -> StringName:
	return StringName(str(data.get(WHERE, SHIP)))


# The file, or its backup if the file is missing or can't be read.
static func _newest_readable(file_path: String) -> Dictionary:
	var data: Dictionary = _parse(file_path)
	return data if not data.is_empty() else _parse(file_path + BACKUP)


static func _parse(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	# Not JSON.parse_string, which reports a damaged file as an error of ours.
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


static func _is_this_version(data: Dictionary) -> bool:
	return str(data.get("version", 0)).to_int() == VERSION


static func _remove(file_path: String) -> void:
	if FileAccess.file_exists(file_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
