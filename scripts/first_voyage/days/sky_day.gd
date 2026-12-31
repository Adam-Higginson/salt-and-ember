class_name SkyDay
extends Resource
## A whole day of light: its [SkyHour]s in order from midnight. The last runs on into the first.

@export var hours: Array[SkyHour] = []


## Where [param minute] falls: x is which hour it is past, y how far to the next.
func at(minute: float) -> Vector2:
	var count: int = hours.size()
	for i: int in range(count - 1, -1, -1):
		var from: float = hours[i].minute
		if minute >= from or i == 0:
			var start: int = i if minute >= from else count - 1
			from = hours[start].minute
			var to: float = hours[(start + 1) % count].minute
			var long: float = fposmod(to - from, float(VoyageClock.DAY))
			var along: float = fposmod(minute - from, float(VoyageClock.DAY))
			return Vector2(start, clampf(along / maxf(long, 0.001), 0.0, 1.0))
	return Vector2.ZERO
