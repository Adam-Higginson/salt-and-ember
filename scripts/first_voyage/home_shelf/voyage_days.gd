extends Node
## The hut and Jo use the same hour as the village, including after sleeping or loading.

signal morning_came(day: int)
signal changed

const DAY: StringName = &"day"
const EVENING: StringName = &"evening"
const NIGHT: StringName = &"night"

var clock: VoyageClock = VoyageClock.new()
var village: VillageDay
var _storm: IslandStorm
var _last: StringName


func setup(world: ReefWaters) -> void:
	_storm = world.get_node(^"IslandStorm") as IslandStorm


func follow(days: VoyageDays) -> void:
	clock = days.clock
	village = days.village
	clock.morning_came.connect(morning_came.emit)
	_last = part()
	changed.emit()


func _process(_delta: float) -> void:
	if _last != part():
		_last = part()
		changed.emit()


func morning_day() -> int:
	return clock.morning_day()


func part() -> StringName:
	return clock.part()


func is_raining() -> bool:
	return _storm != null and _storm.rain > 0.2


func jo_is_in() -> bool:
	return village.is_at_work(&"Jo") if village != null else part() == DAY


func rest_prompt() -> String:
	match part():
		DAY:
			return "Rest till evening"
		EVENING:
			return "Rest till dark"
		_:
			return "Sleep till morning"


func rest() -> void:
	var next: int = VoyageClock.MORNING
	if part() == DAY:
		next = VoyageClock.EVENING
	elif part() == EVENING:
		next = VoyageClock.NIGHT
	clock.wait_until(next)
	if village == null and next == VoyageClock.MORNING:
		morning_came.emit(morning_day())
	_last = part()
	changed.emit()
