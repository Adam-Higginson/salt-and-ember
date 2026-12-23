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


## Begins a voyage in [param slot] for the character just named, in place of
## any that was there.
static func begin(slot: int) -> void:
	use(slot)
	if SaveGame.write(SaveGame.capture(null, 1.0, null, Game.look, null, null, null,
			Game.hero_name), SaveGame.HOME):
		# The backup is now somebody else's voyage.
		SaveGame.erase_backup(SaveGame.path)


## How long the voyage being played has been played altogether, in seconds.
static func seconds_played() -> float:
	return _played_before + (Time.get_ticks_msec() - _opened_at) / 1000.0


## What [param slot] holds, for showing to the player.
static func summary(slot: int) -> VoyageSummary:
	return VoyageSummary.read(path_of(slot))


## The slot whose voyage was kept last, or 0 if none can be carried on.
static func newest() -> int:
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
	prefix += "_preview"
	for slot: int in range(1, COUNT + 1):
		erase(slot)
		for ending: String in ["", SaveGame.BACKUP]:
			if FileAccess.file_exists(own[slot - 1] + ending):
				DirAccess.copy_absolute(own[slot - 1] + ending, path_of(slot) + ending)
	use(current, seconds_played())
	return true
