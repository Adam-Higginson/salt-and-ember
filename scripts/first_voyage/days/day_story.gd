class_name DayStory
extends RefCounted
## How the story borrows the day, and gives it back. A cutscene or quest that has an hour of its
## own calls [method begin] with it and whoever it needs; everybody else goes on standing where
## they are, the clock stands still, and the sky shows the story's hour. [method finish] puts
## the day back as it was, or moves it on to the hour the story ended at.
##
## [b]Time never begins one.[/b] Something the player could start is kept in [member waiting], and
## stays there, night after night, until they choose it.

signal began(id: StringName)
signal finished(id: StringName)
## Another voyage was loaded in the middle of it. Told once that
## voyage is all back, so whatever was directing the story can stop and put itself away.
signal cancelled(id: StringName)
signal waiting_changed

## The stories waiting for the player to choose them, in the order they were offered.
var waiting: Array[StringName] = []
## The one that has the day now, or empty.
var running: StringName = &""
## The hour it shows, in minutes since midnight.
var minute: float = 0.0

var _clock: VoyageClock
var _village: VillageDay
var _cast: Array[StringName] = []
var _cut_short: StringName = &""


func setup(clock: VoyageClock, village: VillageDay) -> void:
	_clock = clock
	_village = village


## Something could begin now, if the player likes.
func offer(id: StringName) -> void:
	if not waiting.has(id) and running != id:
		waiting.append(id)
		waiting_changed.emit()


## The player has chosen. Shows [param at] (minutes since midnight) until [method finish], and lends
## [param cast] from the village, by the names in [code]village_day.tscn[/code]. Returns whether
## the day was free to take.
func begin(id: StringName, at: int, cast: Array[StringName] = []) -> bool:
	if not running.is_empty():
		return false
	running = id
	minute = float(at)
	if waiting.has(id):
		waiting.erase(id)
		waiting_changed.emit()
	_clock.pause(self)
	_cast.clear()
	for who: StringName in cast:
		_cast.append(who)
		_village.lend(who, self)
	began.emit(id)
	return true


## Gives the day back. [param until] is the hour it ended at, if time went by: the clock moves on to
## the next one. Otherwise the day carries on from when the story began.
func finish(until: int = -1) -> void:
	if running.is_empty():
		return
	var id: StringName = running
	_let_go()
	if until >= 0:
		_clock.wait_until(until)
		_village.settle()
	finished.emit(id)


## One in the middle is kept as waiting, first in line, so putting the voyage away never loses it.
func to_dict() -> Dictionary:
	var kept: Array[String] = []
	if not running.is_empty():
		kept.append(String(running))
	for id: StringName in waiting:
		kept.append(String(id))
	return {"stories": kept}


func restore(data: Dictionary) -> void:
	var id: StringName = running
	if not id.is_empty():
		_let_go()
	waiting.clear()
	var kept: Variant = data.get("stories")
	if kept is Array:
		var stories: Array = kept
		for entry: Variant in stories:
			var story: StringName = StringName(str(entry))
			if not story.is_empty() and not waiting.has(story):
				waiting.append(story)
	waiting_changed.emit()
	if not id.is_empty():
		_cut_short = id


## The rest of the voyage is back too: says which story that cut short, if any.
func all_back() -> void:
	var id: StringName = _cut_short
	_cut_short = &""
	if not id.is_empty():
		cancelled.emit(id)


func _let_go() -> void:
	running = &""
	_clock.resume(self)
	for who: StringName in _cast:
		_village.give_back(who, self)
	_cast.clear()
