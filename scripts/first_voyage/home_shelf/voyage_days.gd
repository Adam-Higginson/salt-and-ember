extends Node
## Everything The Shelf asks about time and weather goes through here, and nowhere else.
##
## A stand-in until the voyage's own clock lands (branch first-voyage-whole-day). To join them,
## answer these from it and delete the rest: [method morning_day] and [method part] from its
## VoyageClock, [method jo_is_in] from VillageDay.is_at_work(&"Jo"), [signal morning_came] from
## its signal of the same name. Rain is IslandStorm's.

## A new morning, carrying its [method morning_day]. Never sent by loading.
signal morning_came(day: int)
signal changed

const DAY: StringName = &"day"
const EVENING: StringName = &"evening"
const NIGHT: StringName = &"night"
const PARTS: Array[StringName] = [DAY, EVENING, NIGHT]
## Evenings the stand-in makes wet: the second, and every third after it.
const WET_EVERY: int = 3
const WET_ON: int = 2
const RAIN: float = 0.45

var _world: ReefWaters
var _storm: IslandStorm
var _day: int = 1
var _part: StringName = EVENING


func setup(world: ReefWaters) -> void:
	_world = world
	_storm = world.get_node(^"IslandStorm") as IslandStorm


## The day, counted from 1, turning over in the morning rather than at midnight.
func morning_day() -> int:
	return _day


func part() -> StringName:
	return _part


func is_raining() -> bool:
	return _storm != null and _storm.rain > 0.2


func jo_is_in() -> bool:
	return _part == DAY


## What waiting would bring.
func rest_prompt() -> String:
	match _part:
		DAY:
			return "Rest till evening"
		EVENING:
			return "Rest till dark"
		_:
			return "Sleep till morning"


## Lets time go by to the next part of the day.
func rest() -> void:
	var next: int = PARTS.find(_part) + 1
	_part = PARTS[next % PARTS.size()]
	if _part == DAY:
		_day += 1
	_show()
	if _part == DAY:
		morning_came.emit(_day)
	changed.emit()


func to_dict() -> Dictionary:
	return {"day": _day, "part": String(_part)}


func restore(data: Dictionary) -> void:
	_day = maxi(1, int(str(data.get("day", 1)).to_float()))
	var saved: StringName = StringName(str(data.get("part", EVENING)))
	_part = saved if saved in PARTS else EVENING
	_show()
	changed.emit()


func _show() -> void:
	if _world == null:
		return
	var wet: bool = _part == EVENING and _day % WET_EVERY == WET_ON
	var hour: ReefWaters.Hour = ReefWaters.Hour.LATE_AFTERNOON
	if _part == NIGHT:
		hour = ReefWaters.Hour.MOONLIGHT
	elif _part == EVENING:
		hour = ReefWaters.Hour.OVERCAST if wet else ReefWaters.Hour.SUNSET
	_world.show_hour(hour)
	if wet:
		_storm.ease_dial(&"rain", RAIN, 0.0)
