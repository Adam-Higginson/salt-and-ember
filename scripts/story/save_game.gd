class_name SaveGame
extends RefCounted
## The voyage so far, kept between plays: which day it is and whether it's
## morning, how warm the lantern is,
## what conversations remember (their flags), the pockets (#300), the crafts' XP (#743) and
## who the player is (their [PlayerLook] and their name). Saved when you wake from sleep in your bunk, loaded by the [Opening].
##
## A small JSON file in the user folder (Project > Open User Data Folder).
## Delete it to start a new voyage.

## Where the voyage is kept. Tests point it somewhere else.
static var path: String = "user://voyage.save"

## Bumped if the format changes, so an old save can be recognised. A save of
## any other version reads as no save at all, so the game starts the new
## opening (#232, which began version 2): the old voyages are not carried over.
const VERSION: int = 2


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


## Writes [param data] to [member path]. Returns whether it worked.
static func write(data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


## The saved voyage, or an empty dictionary if there isn't one (or it can't
## be read).
static func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {}
	var data: Dictionary = parsed
	var version: int = data.get("version", 0)
	if version != VERSION:
		return {}
	return data


## Whether there's a voyage to continue.
static func exists() -> bool:
	return not read().is_empty()


## Forgets the saved voyage.
static func erase() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Puts a saved voyage back: the day and time, the lantern's warmth, and what
## conversations remember. A save from before conversations has no flags, and
## that's fine; one with memories of home in it (removed in #207) still loads.
static func restore(data: Dictionary, time: TimeOfDay, spirit: LanternSpirit,
		dialogue: DialogueState = null, pockets: Pockets = null,
		home: HomeExploration = null, crafts: Crafts = null) -> void:
	if home != null:
		home.restore(data.get("home_steps", []), data.get("home_map"))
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
		# Voyages already sent to the ridge predate the cleaning bag.
		if not flags.has("home_island_map") and (flags.get("home_journal_shared", 0) \
				or flags.get("quest.home_sail.started", 0) or flags.get("home_asked", 0) \
				or flags.get("find_hideout_spyglass", 0)):
			flags = flags.duplicate()
			for key: String in ["home_island_map", "has_cleaning_bag", "home_clean_kitchen", "home_clean_door"]:
				flags[key] = 1
		# The first supper saves only lent the knife while filleting. Before the
		# cut, Nell still has it to give (#862).
		if flags.get("home_supper_cut", 0) and not flags.get("has_chefs_knife", 0):
			flags = flags.duplicate()
			flags["has_chefs_knife"] = 1
		# Clem used to lend the key. A voyage already sent to the wood has its lamp.
		if flags.get("home_wood_trip", 0) and not flags.get("home_lamp_errand", 0):
			flags = flags.duplicate()
			flags["home_lamp"] = 1
			var kept: Dictionary = data.get("pockets", {})
			if kept.get("wood_unlocked", false) == true:
				flags["home_lamp_lit"] = 1
		dialogue.restore(flags)
	if pockets != null:
		# A save from before coins has none, which restores empty pockets.
		var saved: Dictionary = data.get("pockets", {})
		pockets.restore(saved)
	if crafts != null:
		# A save from before crafts has none: every craft starts at level 1.
		var skill: Dictionary = data.get("crafts", {})
		crafts.restore(skill)


## Who the player was in the saved voyage [param data]. A save from before
## looks were chosen is a boy, the first choice.
static func look_of(data: Dictionary) -> PlayerLook.Body:
	return PlayerLook.from_text(str(data.get("look", "")))


## What the player was called in the saved voyage [param data]. A save from
## before names were given, or with one that can't be used, has the default.
static func name_of(data: Dictionary) -> String:
	var called: String = PlayerName.clean(str(data.get("name", "")))
	return PlayerName.DEFAULT if called.is_empty() else called
