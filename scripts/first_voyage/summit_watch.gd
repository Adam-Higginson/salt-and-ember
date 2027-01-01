extends RefCounted
## A conversation driven by where the twins look. No campaign flags or quest progress.

const LOWER_AFTER: float = 16.0
const LINES: Dictionary[StringName, String] = {
	&"beacon": "That fire keeps the fog off our island. Gran says it’s never gone out.",
	&"fog": "That’s the fog. Nell says you can hear a ship in there long after you lose sight of her.",
	&"chain": "That chain’s what keeps us here. Imagine waking up somewhere else tomorrow.",
	&"hills": "Those peaks were farther apart last spring. The islands really do drift.",
	&"gull": "Gull’s Rest. See the little beach under the tree?",
	&"flagship": "Look at all that canvas! How many hands d’you reckon it takes to bring it down?",
}

var quiet_morning: bool = false
var at_nest: bool = false
var elapsed: float = 0.0
var found: bool = false
var line: String = ""
var _spoken: Dictionary[StringName, bool] = {}
var _subject: StringName
var _held: float = 0.0
var _until: float = 0.0
var _asked: bool = false
var _helped: bool = false


func can_prompt() -> bool:
	return elapsed >= (20.0 if quiet_morning else LOWER_AFTER) and line.is_empty()


func advance(delta: float, sight: StringName, direction: Vector2) -> void:
	elapsed += delta
	if elapsed >= _until:
		line = ""
	if sight != _subject:
		_subject = sight
		_held = 0.0
	_held += delta
	if elapsed < 0.75:
		return
	if quiet_morning:
		if not _spoken.has(&"welcome"):
			_say(&"welcome", "See the beacon? What else can you see?", 3.4)
		elif elapsed >= _until + 0.55 and _held >= 0.85 and LINES.has(sight) and not _spoken.has(sight):
			_say(sight, LINES[sight], 5.2)
		return
	if not _spoken.has(&"six"):
		if at_nest:
			_say(&"six", "Five… six. I make it six ships. How many can you see?", 4.2)
		else:
			_say(&"six", "Six.", 1.65)
		return
	# Someone who already spotted the cutter never gets asked to find it again.
	if not found and sight == &"cutter" and _held >= 0.52:
		found = true
	if at_nest and elapsed < _until + 0.85:
		return
	if found and not _spoken.has(&"seven"):
		if elapsed >= 2.4:
			_say(&"seven", "Seven! See that little light on her bow? Even in daylight.", 4.6)
		return
	if at_nest and sight == &"beacon" and _held >= 1.0 and not _spoken.has(sight):
		_say(sight, LINES[sight], 5.2)
		return
	if not found and not _asked and elapsed >= 3.0:
		_asked = true
		_say(&"ask", "Hang on. Can you find a seventh? Just the one mast." if at_nest else
				"Hang on… Can you see the little one? Just the one mast.", 4.1)
		return
	if elapsed < _until + 0.85 or elapsed < 3.0:
		return
	if _held >= 1.0 and LINES.has(sight) and not _spoken.has(sight):
		_say(sight, LINES[sight], 5.2)
	elif not found and not _helped and elapsed >= 12.0 and sight != &"cutter":
		_helped = true
		var way: String = "right" if direction.x > 0.0 else "left"
		if absf(direction.y) > absf(direction.x):
			way = "up" if direction.y < 0.0 else "down"
		_say(&"hint", "Try a little to the %s. Look for a light just above the water." % way
				if way in ["right", "left"] else "A little %s. Look along the horizon." % way, 4.3)


func _say(key: StringName, words: String, seconds: float) -> void:
	_spoken[key] = true
	line = words
	_until = elapsed + seconds
