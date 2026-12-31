class_name VoyageClock
extends RefCounted
## The one clock First Voyage has: a day number and a time that run on through midnight and
## dawn for as long as the player likes. It never ends a day, warns or hurries anybody.
##
## Everything that wants the time asks here, and nothing else may keep its own. The campaign's
## [GameClock] is another thing altogether: it stops at 2 am and isn't touched.
##
## Something that needs time to stand still pauses it as its own source, so closing one page
## can't start it again under another.

## Midnight went by: [param day] has begun. Once for each one crossed, in order, however far
## the clock was moved. A loaded voyage sends nothing.
signal day_rolled(day: int)
## Six in the morning went by, with the day it is the morning of. Once for each one crossed.
signal morning_came(day: int)
## The clock was moved on by hand (a sleep, a wait) and everything daily has been told.
signal skipped(from: float, to: float)

const DAY: int = 24 * 60
const MORNING: int = 6 * 60
const EVENING: int = 18 * 60
const NIGHT: int = 21 * 60
## A new voyage starts here: nine in the morning, day 1.
const FIRST: float = 9.0 * 60.0
## Voyages kept before there was a clock were always in this light.
const BEFORE_THERE_WAS_ONE: float = 17.5 * 60.0

## How many real minutes a day and a night take.
var real_minutes_per_day: float = 30.0
## Minutes since the midnight day 1 began on.
var total: float:
	get:
		return _total

var _total: float = FIRST
var _paused_by: Array[Object] = []


## Adds [param delta] real seconds. Nothing happens while anything has it paused.
func tick(delta: float) -> void:
	if not is_paused() and delta > 0.0:
		_advance(_total + delta * DAY / (maxf(real_minutes_per_day, 0.01) * 60.0))


## The date: 1, 2, 3. It changes at midnight.
func day() -> int:
	return int(floorf(_total / DAY)) + 1


## Which morning was the last to come: this is what grows back overnight counts by, so that
## nothing reappears in the dark. A new voyage starts on morning 1.
func morning_day() -> int:
	return maxi(int(floorf((_total - MORNING) / DAY)) + 1, 1)


## Minutes since midnight, 0 to 1439.
func minutes() -> int:
	return int(now())


## The same with the seconds left in, for the light.
func now() -> float:
	return fposmod(_total, float(DAY))


## [code]day[/code] (from six), [code]evening[/code] (from six at night) or [code]night[/code].
func part() -> StringName:
	var time: int = minutes()
	if time < MORNING or time >= NIGHT:
		return &"night"
	return &"evening" if time >= EVENING else &"day"


## "Day 3, 7:40 pm".
func says() -> String:
	@warning_ignore("integer_division")
	return "Day %d, %s" % [day(), GameClock.format_time(minutes() / 10 * 10)]


## Minutes from now until the clock next shows [param minute], never nought: asked at noon
## for noon, it is a whole day.
func until(minute: int) -> float:
	var left: float = fposmod(float(minute) - now(), float(DAY))
	return left if left > 0.001 else float(DAY)


## Moves on to the next [param minute] of the day. Every midnight and morning on the way is
## told once. Works while paused: it is the player who asked.
func wait_until(minute: int) -> void:
	var from: float = _total
	# To the minute exactly, so days of waiting never drift.
	_advance(roundf(_total + until(minute)))
	skipped.emit(from, _total)


func pause(source: Object) -> void:
	if not _paused_by.has(source):
		_paused_by.append(source)


func resume(source: Object) -> void:
	_paused_by.erase(source)


## A source that was freed without saying so holds nothing any more.
func is_paused() -> bool:
	for i: int in range(_paused_by.size() - 1, -1, -1):
		if not is_instance_valid(_paused_by[i]):
			_paused_by.remove_at(i)
	return not _paused_by.is_empty()


func to_dict() -> Dictionary:
	return {"total": _total}


## Puts a kept time back, telling nobody a day went by. Nothing kept (an older voyage) is
## the hour those were always in; a time that makes no sense is too.
func restore(data: Dictionary) -> void:
	var kept: Variant = data.get("total")
	_total = BEFORE_THERE_WAS_ONE
	if typeof(kept) == TYPE_FLOAT or typeof(kept) == TYPE_INT:
		var time: float = kept
		if is_finite(time) and time >= 0.0:
			_total = time


# One midnight or morning at a time, so whoever is told asks a clock that agrees.
func _advance(to: float) -> void:
	while true:
		var midnight: float = (floorf(_total / DAY) + 1.0) * DAY
		var morning: float = (floorf((_total - MORNING) / DAY) + 1.0) * DAY + MORNING
		var next: float = minf(midnight, morning)
		if next > to:
			break
		_total = next
		if next == midnight:
			day_rolled.emit(day())
		else:
			morning_came.emit(morning_day())
	_total = maxf(to, _total)
