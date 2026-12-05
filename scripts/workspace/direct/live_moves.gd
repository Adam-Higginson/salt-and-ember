@tool
class_name LiveMoves
extends RefCounted
## How far each move the running game has played got. The game only reports
## the moves playing now, but one that has ended leaves its shot where it
## ended, so the monitor goes on showing it there.

## A move last reported this near its end had finished: reports are
## [constant LinkMessages.NOW_INTERVAL] apart, and a move may play fast.
const END_MARGIN: float = LinkMessages.NOW_INTERVAL * 2.0

# By the move's name, the one most recently playing last.
var _reached: Dictionary[String, float] = {}
# The length of each move the last report had playing.
var _playing: Dictionary[String, float] = {}


## Takes in the "clips" of a report from the game. Taking the same one again
## changes nothing.
func take(clips: Array) -> void:
	var now: Dictionary[String, float] = {}
	for clip: Dictionary in clips:
		var name: String = str(clip.get("name", "")).get_file()
		now[name] = clip.get("length", 0.0)
		_reached.erase(name)
		_reached[name] = clip.get("pos", 0.0)
	for name: String in _playing:
		if not now.has(name) and _playing[name] - _reached[name] <= END_MARGIN:
			_reached[name] = _playing[name]
	_playing = now


## Of [param names], the move that was playing most recently, or "" if the game
## has played none of them.
func latest(names: PackedStringArray) -> String:
	var found: String = ""
	for name: String in _reached:
		if names.has(name):
			found = name
	return found


## How far, in seconds, the move [param name] got.
func reached(name: String) -> float:
	return _reached.get(name, 0.0)


## Forgets them: the game has stopped.
func clear() -> void:
	_reached.clear()
	_playing.clear()
