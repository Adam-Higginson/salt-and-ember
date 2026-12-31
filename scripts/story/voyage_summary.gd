class_name VoyageSummary
extends RefCounted
## What a voyage's slot holds, in the few facts a player knows it by.

const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug",
		"Sep", "Oct", "Nov", "Dec"]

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
## Its place among the voyage's saves: the highest is the newest.
var turn: int = 0
## What you were in the middle of, in a few words, or "".
var doing: String = ""


## Reads the voyage kept in [param path].
static func read(path: String) -> VoyageSummary:
	var found: VoyageSummary = VoyageSummary.new()
	found.state = SaveGame.state(path)
	if not found.can_continue():
		return found
	return of(SaveGame.read(path))


## What [param data], a save that can be carried on, holds.
static func of(data: Dictionary) -> VoyageSummary:
	var found: VoyageSummary = VoyageSummary.new()
	found.state = SaveGame.State.READY
	found.hero_name = SaveGame.name_of(data)
	found.look = SaveGame.look_of(data)
	found.where = SaveGame.where_of(data)
	found.day = data.get("day", 1)
	found.played_seconds = data.get("played", 0.0)
	found.saved_at = data.get("saved_at", 0.0)
	found.turn = VoyageSlots.turn_of(data)
	found.doing = str(data.get("doing", ""))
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
		SaveGame.FIRST_VOYAGE:
			return "First Voyage"
		SaveGame.HOME, SaveGame.EVENING:
			return "first evening"
		SaveGame.NIGHT:
			return "the storm"
		SaveGame.COVE:
			return "the cove"
		SaveGame.LOST_SHIP:
			return "a ship in the fog"
	return "aboard, day %d" % day


func play_time() -> String:
	var minutes: int = floori(played_seconds / 60.0)
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %d min" % [floori(minutes / 60.0), minutes % 60]


## What a save among others is known by: what you were doing, where, and how long
## you'd played; or why it can't be used.
func moment() -> String:
	if not can_continue():
		return title()
	var words: PackedStringArray = [place(), play_time()]
	if not doing.is_empty():
		words.insert(0, doing)
	return ", ".join(words)


## When it was made, by the PC's clock: "23 Dec, 14:05".
func when() -> String:
	if saved_at <= 0.0:
		return ""
	var zone: int = Time.get_time_zone_from_system()["bias"]
	var at: Dictionary = Time.get_datetime_dict_from_unix_time(int(saved_at) + zone * 60)
	var month: int = at["month"]
	return "%d %s, %02d:%02d" % [at["day"], MONTHS[month - 1], at["hour"], at["minute"]]
