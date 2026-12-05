@tool
class_name WorkspaceNowPlaying
extends RefCounted
## Turns what the running game says is playing (a [LinkMessages] "now") into
## the dock's plain words (#350). Names the game only knows by id (people,
## conversations, moments) are looked up by the caller.


## Where [param line_number] falls among the spoken lines of [param section] of
## [param document]: [code]{index, total}[/code], 1 and up, or an empty
## dictionary if it can't be told. A line the script is only waiting at (a cue)
## counts as the spoken line before it.
static func position_in(document: DlgDocument, section: StringName, line_number: int) -> Dictionary:
	if document == null or line_number < 1:
		return {}
	for each: DlgSection in document.sections():
		if each.name != section:
			continue
		var total: int = 0
		var index: int = 0
		for statement: DlgLine in each.statements:
			if statement.kind != DlgLine.Kind.SPOKEN:
				continue
			total += 1
			if statement.number <= line_number:
				index = total
		if index == 0:
			return {}
		return {"index": index, "total": total}
	return {}


## "Line 3 of 5 · The lantern: “Warm stones…”", or the parts of it that are
## known. [param speaker] is the name as said ("The lantern"), or "". With
## nothing being said it is "After line 3 of 5": the script is doing something
## else until the next one.
static func line_text(position: Dictionary, speaker: String, text: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var said: String = text.strip_edges()
	if not position.is_empty():
		var format: String = "Line %d of %d" if not said.is_empty() else "After line %d of %d"
		parts.append(format % [position["index"], position["total"]])
	if not said.is_empty():
		said = "“%s”" % said
		parts.append("%s: %s" % [speaker, said] if not speaker.is_empty() else said)
	return " · ".join(parts)


## "0:07", "1:32".
static func clock(seconds: float) -> String:
	var whole: int = maxi(0, floori(seconds))
	@warning_ignore("integer_division")
	return "%d:%02d" % [whole / 60, whole % 60]


## "Bell swings · 1.4 of 3.0 s".
static func move_text(clip: Dictionary) -> String:
	var name: String = WorkspaceNames.words(str(clip.get("name", "")).get_file())
	var length: float = clip.get("length", 0.0)
	var at: float = clip.get("pos", 0.0)
	if length <= 0.0:
		return name
	return "%s · %.1f of %.1f s" % [name, minf(at, length), length]


## How far along [param clip] is, 0 to 1.
static func move_progress(clip: Dictionary) -> float:
	var length: float = clip.get("length", 0.0)
	var at: float = clip.get("pos", 0.0)
	return clampf(at / length, 0.0, 1.0) if length > 0.0 else 0.0


## Where the music is [param since] seconds after the game said: it only says
## when something changes, so the dock carries the clock on.
static func music_position(music: Dictionary, since: float) -> float:
	var position: float = music.get("position", 0.0)
	var length: float = music.get("length", 0.0)
	position += maxf(since, 0.0)
	if length <= 0.0:
		return position
	return fmod(position, length) if music.get("loop", false) == true else minf(position, length)


## "Sunset (placeholder) · 0:07 of 2:00 · fading in".
static func music_text(music: Dictionary, since: float) -> String:
	var title: String = str(music.get("title", ""))
	if title.is_empty():
		title = WorkspaceNames.words(str(music.get("track", "")))
	var parts: PackedStringArray = PackedStringArray([title])
	var length: float = music.get("length", 0.0)
	if length > 0.0:
		parts.append("%s of %s" % [clock(music_position(music, since)), clock(length)])
	var fading: String = str(music.get("fading", ""))
	if fading == "in":
		parts.append("fading in")
	elif fading == "out":
		parts.append("fading out")
	elif fading == "crossfade":
		parts.append("crossfading")
	if music.get("silent", false) == true:
		parts.append("silent: the recording isn't on this computer")
	elif music.get("ducked", false) == true:
		parts.append("lowered while people talk")
	return " · ".join(parts)


## Whether [param now] says anything is going on at all, music included.
static func is_anything(now: Dictionary) -> bool:
	var music: Dictionary = now.get("music", {})
	return not now.is_empty() and (LinkMessages.is_playing(now) or not music.is_empty())


## What the status line says is playing. [param talk] is the conversation's
## title and [param moment] the moment's; either may be "".
static func summary(now: Dictionary, talk: String, moment: String) -> String:
	var title: String = talk if not talk.is_empty() else moment
	var said: String = "▶ Playing" if title.is_empty() else "▶ Playing: %s" % title
	if now.get("waiting", false) == true:
		said += " (waiting for you)"
	return said
