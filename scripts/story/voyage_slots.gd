class_name VoyageSlots
extends RefCounted
## The voyages kept on this computer: a few numbered slots, one for each player,
## each with a [SaveGame] file of its own. One is being played at a time, and
## everything that saves goes to that one.

## How many voyages can be kept. Slots are numbered from 1.
const COUNT: int = 3

## What every slot's file name begins with. Tests, and runs that mustn't touch
## the player's own voyages, point it somewhere else.
static var prefix: String = "user://voyage"

## The slot being played.
static var current: int = 1

# How long the voyage had been played when it was opened, in seconds, and when
# that was, in milliseconds since the game started.
static var _played_before: float = 0.0
static var _opened_at: int = 0


## The file [param slot]'s voyage is kept in.
static func path_of(slot: int) -> String:
	return "%s_%d.save" % [prefix, slot]


## Saves go to [param slot] from now on, whose voyage has been played for
## [param played_seconds] so far.
static func use(slot: int, played_seconds: float = 0.0) -> void:
	current = clampi(slot, 1, COUNT)
	SaveGame.path = path_of(current)
	_played_before = played_seconds
	_opened_at = Time.get_ticks_msec()


## Goes back to the voyage in [param slot], to be read with [method SaveGame.read].
static func resume(slot: int) -> void:
	use(slot, summary(slot).played_seconds)
	_remember_last(slot)


## Begins a voyage in [param slot] for the character just named, in place of
## any that was there.
static func begin(slot: int) -> void:
	use(slot)
	_remember_last(slot)
	var kept: bool = SaveGame.write(SaveGame.capture(null, 1.0, null, Game.look, null, null, null,
			Game.hero_name), SaveGame.HOME)
	# Whatever is left of the old voyage is somebody else's: the backup, or, if the
	# new one couldn't be written, all of it.
	if kept:
		SaveGame.erase_backup(SaveGame.path)
	else:
		SaveGame.erase(SaveGame.path)


## How long the voyage being played has been played altogether, in seconds.
static func seconds_played() -> float:
	return _played_before + (Time.get_ticks_msec() - _opened_at) / 1000.0


## What [param slot] holds, for showing to the player.
static func summary(slot: int) -> VoyageSummary:
	return VoyageSummary.read(path_of(slot))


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
		if SaveGame.state(path_of(slot)) == SaveGame.State.EMPTY:
			return slot
	return 0


## Deletes the voyage in [param slot].
static func erase(slot: int) -> void:
	SaveGame.erase(path_of(slot))


## Copies every voyage and uses the copies from now on, so nothing done in this
## run reaches the player's own. Returns false if it already does.
static func use_copies() -> bool:
	if prefix.ends_with("_preview"):
		return false
	var own: PackedStringArray = PackedStringArray()
	for slot: int in range(1, COUNT + 1):
		own.append(path_of(slot))
	var last: String = _last_path()
	prefix += "_preview"
	if FileAccess.file_exists(last):
		DirAccess.copy_absolute(last, _last_path())
	for slot: int in range(1, COUNT + 1):
		erase(slot)
		for ending: String in ["", SaveGame.BACKUP]:
			if FileAccess.file_exists(own[slot - 1] + ending):
				DirAccess.copy_absolute(own[slot - 1] + ending, path_of(slot) + ending)
	use(current, seconds_played())
	return true


# A small file beside the voyages with the number of the slot opened last.
static func _last_path() -> String:
	return prefix + "_last.txt"


static func _remember_last(slot: int) -> void:
	var file: FileAccess = FileAccess.open(_last_path(), FileAccess.WRITE)
	if file != null:
		file.store_string(str(slot))
