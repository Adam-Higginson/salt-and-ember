class_name VoyageSlots
extends RefCounted
## The voyages kept on this computer: a few numbered slots, one for each player,
## each with [SaveGame] files of its own. One is being played at a time, and
## everything that saves goes to that one.
##
## A voyage's main file is where it is now. [method keep] also puts each save in a
## file of its [enum Kind], so there are several to go back to: the player's own,
## the quick save, and the last few the game made by itself.

## How a save was made.
enum Kind {
	## The player chose where to put it.
	MANUAL,
	## The one the quick key writes over.
	QUICK,
	## The game made it by itself, in place of the oldest of its own.
	AUTO,
}

## How many of each [enum Kind] a voyage has.
const HOLDS: Dictionary[Kind, int] = {Kind.MANUAL: 10, Kind.QUICK: 1, Kind.AUTO: 3}
const _NAMES: Dictionary[Kind, String] = {
	Kind.MANUAL: "manual", Kind.QUICK: "quick", Kind.AUTO: "auto",
}

## How many voyages can be kept. Slots are numbered from 1.
const COUNT: int = 3

## What every slot's file name begins with. Tests, and runs that mustn't touch
## the player's own voyages, point it somewhere else.
static var prefix: String = "user://voyage"

## The slot being played.
static var current: int = 1
## Whether a voyage is being played. Not on the title, nor in a scene or a moment
## opened only to try it: nothing there may save over the player's own.
static var being_played: bool = false

# How long the voyage had been played when it was opened, in seconds, and when
# that was, in milliseconds since the game started.
static var _played_before: float = 0.0
static var _opened_at: int = 0
# The number of the voyage's newest save (see [method turn_of]), or -1 until it's
# been looked up.
static var _turn: int = -1


## The file [param slot]'s voyage is kept in.
static func path_of(slot: int) -> String:
	return "%s_%d.save" % [prefix, slot]


## The file of [param slot]'s save number [param number] (from 1) of [param kind].
static func file_of(slot: int, kind: Kind, number: int = 1) -> String:
	return "%s_%d_%s_%d.save" % [prefix, slot, _NAMES[kind], number]


## Every file [param slot]'s voyage can have, whether or not it's there: the main
## one first.
static func files(slot: int) -> PackedStringArray:
	var all: PackedStringArray = [path_of(slot)]
	for kind: Kind in HOLDS:
		for number: int in range(1, HOLDS[kind] + 1):
			all.append(file_of(slot, kind, number))
	return all


## Saves [param data] (see [method SaveGame.capture]) in the voyage being played,
## as kept at [param where]: in its save of [param kind] and as where it is now.
## [param number] is which of the player's own to write over. Returns whether it
## worked.
static func keep(kind: Kind, data: Dictionary, where: StringName, number: int = 1) -> bool:
	if kind == Kind.AUTO:
		number = _oldest_auto()
	var stamped: Dictionary = data.duplicate()
	if _turn < 0:
		_turn = turn_of(SaveGame.read(newest_file(current)))
	_turn += 1
	stamped["turn"] = _turn
	var file: String = file_of(current, kind, number)
	if not SaveGame.write(stamped, where, file):
		return false
	return SaveGame.put(SaveGame.read(file), path_of(current))


## Makes the save in [param file] where the voyage being played is now. The others
## stay as they are, so until something is saved here, Continue on the title still
## goes on from the newest of them.
static func go_back_to(file: String) -> bool:
	var data: Dictionary = SaveGame.read(file)
	if data.is_empty() or (file != SaveGame.path and not SaveGame.put(data, SaveGame.path)):
		return false
	use(current, VoyageSummary.of(data).played_seconds)
	return true


## Saves go to [param slot] from now on, whose voyage has been played for
## [param played_seconds] so far.
static func use(slot: int, played_seconds: float = 0.0) -> void:
	current = clampi(slot, 1, COUNT)
	SaveGame.path = path_of(current)
	_played_before = played_seconds
	_opened_at = Time.get_ticks_msec()
	_turn = -1


## Goes back to the voyage in [param slot], to be read with [method SaveGame.read].
## It goes on from the newest of its saves, or from [param file] if given.
static func resume(slot: int, file: String = "") -> void:
	use(slot)
	go_back_to(file if not file.is_empty() else newest_file(slot))
	_remember_last(slot)
	being_played = true


## Begins a voyage in [param slot] for the character just named, in place of
## any that was there.
static func begin(slot: int, where: StringName = SaveGame.HOME) -> void:
	use(slot)
	_remember_last(slot)
	for file: String in files(slot).slice(1):
		SaveGame.erase(file)
	var kept: bool = SaveGame.write(SaveGame.capture(null, 1.0, null, Game.look, null, null, null,
			Game.hero_name), where)
	# Whatever is left of the old voyage is somebody else's: the backup, or, if the
	# new one couldn't be written, all of it.
	if kept:
		SaveGame.erase_backup(SaveGame.path)
	else:
		SaveGame.erase(SaveGame.path)
	being_played = true


## How long the voyage being played has been played altogether, in seconds.
static func seconds_played() -> float:
	return _played_before + (Time.get_ticks_msec() - _opened_at) / 1000.0


## What [param slot] holds, for showing to the player: the newest of its saves.
static func summary(slot: int) -> VoyageSummary:
	return VoyageSummary.read(newest_file(slot))


## The file of [param slot]'s newest save that can be carried on. If there's none,
## the first file with something in it, or the main one.
static func newest_file(slot: int) -> String:
	var found: String = ""
	var latest: int = -1
	for file: String in files(slot):
		var data: Dictionary = SaveGame.read(file)
		if not data.is_empty() and turn_of(data) > latest:
			latest = turn_of(data)
			found = file
	if not found.is_empty():
		return found
	for file: String in files(slot):
		if SaveGame.state(file) != SaveGame.State.EMPTY:
			return file
	return path_of(slot)


## Counts a voyage's saves, so the newest is known whatever the PC's clock says.
static func turn_of(data: Dictionary) -> int:
	return str(data.get("turn", 0)).to_int()


# The game's own save to write over: an empty one, one that can't be used, or
# the oldest.
static func _oldest_auto() -> int:
	var oldest: int = 1
	var least: int = -1
	for number: int in range(1, HOLDS[Kind.AUTO] + 1):
		var data: Dictionary = SaveGame.read(file_of(current, Kind.AUTO, number))
		if data.is_empty():
			return number
		if least < 0 or turn_of(data) < least:
			least = turn_of(data)
			oldest = number
	return oldest


## The slot whose voyage was opened last, even if nothing was kept since, or 0 if
## none can be carried on. If that one is gone, it's the one kept last.
static func last_played() -> int:
	var opened: int = FileAccess.get_file_as_string(_last_path()).to_int() \
			if FileAccess.file_exists(_last_path()) else 0
	if opened >= 1 and opened <= COUNT and summary(opened).can_continue():
		return opened
	var found: int = 0
	var latest: float = -1.0
	for slot: int in range(1, COUNT + 1):
		var held: VoyageSummary = summary(slot)
		if held.can_continue() and held.saved_at > latest:
			latest = held.saved_at
			found = slot
	return found


## The first slot with nothing in it, or 0 if they're all taken. A voyage that
## can't be read still has its slot: only the player may give it up.
static func first_empty() -> int:
	for slot: int in range(1, COUNT + 1):
		if summary(slot).is_empty():
			return slot
	return 0


## Deletes the voyage in [param slot] and all its saves.
static func erase(slot: int) -> void:
	for file: String in files(slot):
		SaveGame.erase(file)


## Copies every voyage and uses the copies from now on, so nothing done in this
## run reaches the player's own. Returns false if it already does.
static func use_copies() -> bool:
	if prefix.ends_with("_preview"):
		return false
	var own: PackedStringArray = PackedStringArray()
	for slot: int in range(1, COUNT + 1):
		own.append_array(files(slot))
	var last: String = _last_path()
	prefix += "_preview"
	if FileAccess.file_exists(last):
		DirAccess.copy_absolute(last, _last_path())
	var copies: PackedStringArray = PackedStringArray()
	for slot: int in range(1, COUNT + 1):
		erase(slot)
		copies.append_array(files(slot))
	for i: int in own.size():
		for ending: String in ["", SaveGame.BACKUP]:
			if FileAccess.file_exists(own[i] + ending):
				DirAccess.copy_absolute(own[i] + ending, copies[i] + ending)
	use(current, seconds_played())
	return true


# A small file beside the voyages with the number of the slot opened last.
static func _last_path() -> String:
	return prefix + "_last.txt"


static func _remember_last(slot: int) -> void:
	var file: FileAccess = FileAccess.open(_last_path(), FileAccess.WRITE)
	if file != null:
		file.store_string(str(slot))
