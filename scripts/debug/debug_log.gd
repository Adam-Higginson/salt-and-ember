class_name DebugLog
extends RefCounted
## The debug event log (#325): what the story logic did, with the time it
## happened, newest last. The overlay shows its tail. It keeps the last
## [constant LIMIT] entries.

## Emitted when something is added.
signal added(line: String)

## The most entries kept.
const LIMIT: int = 200

## The entries, as formatted lines.
var lines: PackedStringArray = PackedStringArray()

var _started_msec: int = Time.get_ticks_msec()


## Adds "[12.3s] kind  text". [param kind] is a short word: flag, talk, cue,
## trigger, beat, cmd.
func add(kind: String, text: String) -> void:
	var seconds: float = (Time.get_ticks_msec() - _started_msec) / 1000.0
	var line: String = "[%6.1fs] %-7s %s" % [seconds, kind, text]
	lines.append(line)
	if lines.size() > LIMIT:
		lines.remove_at(0)
	added.emit(line)


## The last [param count] lines.
func tail(count: int) -> PackedStringArray:
	return lines.slice(maxi(lines.size() - count, 0))


## Whether any line has [param kind] and contains [param text].
func has(kind: String, text: String = "") -> bool:
	for line: String in lines:
		if line.substr(10, 7).strip_edges() == kind and line.contains(text):
			return true
	return false
