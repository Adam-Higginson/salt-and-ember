class_name VoyageSummary
extends RefCounted
## What a voyage's slot holds, in the few facts a player knows it by.

## Whether there's a voyage, and whether it can be carried on.
var state: SaveGame.State = SaveGame.State.EMPTY
## What the character is called.
var hero_name: String = ""
var look: PlayerLook.Body = PlayerLook.Body.BOY
## Where it was kept (see [constant SaveGame.WHERE]).
var where: StringName = &""
## The day aboard. Only the ship counts days.
var day: int = 1
## How long it has been played, in seconds.
var played_seconds: float = 0.0
## When it was kept, in seconds since 1970.
var saved_at: float = 0.0


## Reads the voyage kept in [param path].
static func read(path: String) -> VoyageSummary:
	var found: VoyageSummary = VoyageSummary.new()
	found.state = SaveGame.state(path)
	if not found.can_continue():
		return found
	var data: Dictionary = SaveGame.read(path)
	found.hero_name = SaveGame.name_of(data)
	found.look = SaveGame.look_of(data)
	found.where = SaveGame.where_of(data)
	found.day = data.get("day", 1)
	found.played_seconds = data.get("played", 0.0)
	found.saved_at = data.get("saved_at", 0.0)
	return found


func can_continue() -> bool:
	return state == SaveGame.State.READY


func is_empty() -> bool:
	return state == SaveGame.State.EMPTY


## Whose voyage it is, or what's wrong with it.
func title() -> String:
	match state:
		SaveGame.State.EMPTY:
			return "Empty"
		SaveGame.State.OTHER_VERSION:
			return "Can't be continued"
		SaveGame.State.DAMAGED:
			return "Damaged"
	return hero_name


## Who they are, how far they've come and how long it took; or why it can't be
## carried on.
func detail() -> String:
	match state:
		SaveGame.State.EMPTY:
			return "Begin a new voyage"
		SaveGame.State.OTHER_VERSION:
			return "From another version of the game"
		SaveGame.State.DAMAGED:
			return "This voyage can't be read"
	return "%s, %s, %s" % ["Girl" if look == PlayerLook.Body.GIRL else "Boy", place(),
			play_time()]


## Where the voyage was kept, in words.
func place() -> String:
	match where:
		SaveGame.HOME:
			return "first evening"
		SaveGame.NIGHT:
			return "the storm"
		SaveGame.COVE:
			return "the cove"
	return "aboard, day %d" % day


func play_time() -> String:
	var minutes: int = floori(played_seconds / 60.0)
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %d min" % [floori(minutes / 60.0), minutes % 60]
