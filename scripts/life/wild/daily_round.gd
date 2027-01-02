class_name DailyRound
extends Node3D
## Where an animal is by the clock (#1240): the [RoundStop]s under this, one after another, every
## hour of the day. It keeps no time and moves nobody: whoever keeps the animal asks it
## ([method at], [method place]) and sends the animal there.


## Where it ought to be at [param hour], 0 to 24: the last stop it set off for, which before the
## first of the morning is last night's. Null with no stops at all.
func at(hour: float) -> RoundStop:
	var now: RoundStop = null
	var last: RoundStop = null
	for child: Node in get_children():
		var stop: RoundStop = child as RoundStop
		if stop == null:
			continue
		if stop.from <= hour and (now == null or stop.from >= now.from):
			now = stop
		if last == null or stop.from >= last.from:
			last = stop
	return now if now != null else last


## Where [param stop] is on [param day], in the world.
func place(stop: RoundStop, day: int) -> Transform3D:
	var spots: Array[Marker3D] = []
	for child: Node in stop.get_children():
		if child is Marker3D:
			spots.append(child as Marker3D)
	return stop.global_transform if spots.is_empty() \
			else spots[posmod(day, spots.size())].global_transform
