class_name FrameSampler
extends RefCounted
## Keeps how long the recent frames took (#688), for the debug overlay's
## performance page: the average, the worst, and how many were slow enough to
## see as a stutter. Times are real time, not game time, so slow motion or a
## paused game doesn't hide a slow frame.

## How far back the worst frame and the stutters are counted, in seconds.
const WINDOW_SECONDS: float = 5.0
## A frame longer than this, in milliseconds, is a stutter: under 30 fps.
const HITCH_MS: float = 1000.0 / 30.0

# When each kept frame ended, in seconds, oldest first.
var _ended_at: PackedFloat64Array = PackedFloat64Array()
# How long each kept frame took, in milliseconds, in the same order.
var _took_ms: PackedFloat32Array = PackedFloat32Array()


## Notes a frame that took [param milliseconds] and ended at [param now]
## seconds, and forgets frames older than [constant WINDOW_SECONDS].
func record(milliseconds: float, now: float) -> void:
	_ended_at.append(now)
	_took_ms.append(milliseconds)
	var old: int = 0
	while old < _ended_at.size() and _ended_at[old] < now - WINDOW_SECONDS:
		old += 1
	if old > 0:
		_ended_at = _ended_at.slice(old)
		_took_ms = _took_ms.slice(old)


## The last [param count] frame times in milliseconds, oldest first: fewer if
## fewer are kept.
func recent(count: int) -> PackedFloat32Array:
	return _took_ms.slice(maxi(_took_ms.size() - count, 0))


## How many frames are kept.
func size() -> int:
	return _took_ms.size()


## The mean frame time of the last [param count] frames, in milliseconds;
## 0 with none.
func average_ms(count: int) -> float:
	var frames: PackedFloat32Array = recent(count)
	if frames.is_empty():
		return 0.0
	var total: float = 0.0
	for took: float in frames:
		total += took
	return total / frames.size()


## The longest frame in the last [constant WINDOW_SECONDS], in milliseconds.
func worst_ms() -> float:
	var worst: float = 0.0
	for took: float in _took_ms:
		worst = maxf(worst, took)
	return worst


## How many frames in the last [constant WINDOW_SECONDS] took longer than
## [constant HITCH_MS].
func hitches() -> int:
	var count: int = 0
	for took: float in _took_ms:
		if took > HITCH_MS:
			count += 1
	return count
