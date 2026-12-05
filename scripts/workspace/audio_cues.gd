@tool
class_name WorkspaceAudioCues
extends RefCounted
## The audio cues the workspace writes, and what any of them means in plain words.
## The grammar is the game's ([CueList]); nothing here knows about the editor.
## [codeblock]
## var ways: Array[WorkspaceAudioCues.Way] = WorkspaceAudioCues.music_ways()
## var args: PackedStringArray = WorkspaceAudioCues.music_args(&"sunset_sit", ways[2])
## document.insert_cue(&"start", 0, WorkspaceAudioCues.MUSIC, args)
## [/codeblock]

## The verb of a music cue.
const MUSIC: StringName = &"music"
## The verb of a sound cue.
const SOUND: StringName = &"sound"
## Words [code]@music[/code] uses itself, so no track can be called them.
const RESERVED: PackedStringArray = ["stop", "crossfade"]

# Seconds the game takes when a cue gives none (as MusicPlayer's defaults).
const _FADE_IN: float = MusicPlayer.DEFAULT_FADE
const _CROSSFADE: float = MusicPlayer.DEFAULT_CROSSFADE
const _STOP: float = MusicPlayer.DEFAULT_STOP


## One way for music to come in or go out.
class Way extends RefCounted:
	## What the user reads, such as "Fade in over 2 s".
	var words: String
	var crossfade: bool
	## How long it takes; 0 is at once.
	var seconds: float

	func _init(way_words: String, way_seconds: float, way_crossfade: bool = false) -> void:
		words = way_words
		seconds = way_seconds
		crossfade = way_crossfade


## The ways to start a track, the usual one first.
static func music_ways() -> Array[Way]:
	return [
		Way.new("Fade in over 2 s", 2.0),
		Way.new("Fade in over 1 s", 1.0),
		Way.new("Fade in over 4 s", 4.0),
		Way.new("Fade in over 8 s", 8.0),
		Way.new("Crossfade over 2 s", 2.0, true),
		Way.new("Crossfade over 4 s", 4.0, true),
		Way.new("Crossfade over 8 s", 8.0, true),
		Way.new("Start at once", 0.0),
	]


## The ways to stop the music, the usual one first.
static func stop_ways() -> Array[Way]:
	return [
		Way.new("Fade out over 2 s", 2.0),
		Way.new("Fade out over 1 s", 1.0),
		Way.new("Fade out over 4 s", 4.0),
		Way.new("Fade out over 8 s", 8.0),
		Way.new("Stop at once", 0.0),
	]


## The words after [code]@music[/code] that start [param track] this [param way].
static func music_args(track: StringName, way: Way) -> PackedStringArray:
	var args: PackedStringArray = PackedStringArray()
	if way.crossfade:
		args.append("crossfade")
	args.append(String(track))
	args.append(_number(way.seconds))
	return args


## The words after [code]@music[/code] that stop it this [param way].
static func stop_args(way: Way) -> PackedStringArray:
	return PackedStringArray(["stop", _number(way.seconds)])


static func sound_args(sound: StringName) -> PackedStringArray:
	return PackedStringArray([String(sound)])


## The cue as it is written, such as [code]@music sunset_sit 2.0[/code].
static func written(verb: StringName, args: PackedStringArray) -> String:
	return ("@%s %s" % [verb, " ".join(args)]).strip_edges()


## The track or sound an audio cue is about, or &"" (stopping the music, or a
## cue that isn't an audio one).
static func named_in(verb: StringName, args: PackedStringArray) -> StringName:
	if args.is_empty():
		return &""
	if verb == SOUND:
		return StringName(args[0])
	if verb != MUSIC or args[0] == "stop":
		return &""
	if args[0] == "crossfade":
		return StringName(args[1]) if args.size() > 1 else &""
	return StringName(args[0])


## An audio cue in plain words. [param title] is what the track or sound is
## called ([method named_in] says which one it is).
static func describe(verb: StringName, args: PackedStringArray, title: String = "") -> String:
	var name: String = title if not title.is_empty() \
			else WorkspaceNames.words(String(named_in(verb, args)))
	if verb == SOUND:
		return "Sound: %s" % name
	if verb != MUSIC or args.is_empty():
		return written(verb, args)
	if args[0] == "stop":
		var out: float = _seconds(args, 1, _STOP)
		return "Stop the music at once" if out <= 0.0 \
				else "Fade the music out over %s" % _long(out)
	if args[0] == "crossfade":
		return "Crossfade to %s over %s" % [name, _long(_seconds(args, 2, _CROSSFADE))]
	var coming: float = _seconds(args, 1, _FADE_IN)
	return "Start %s at once" % name if coming <= 0.0 \
			else "Fade in %s over %s" % [name, _long(coming)]


## Where a cue goes so it happens as the line [param line] of [param section] is
## reached: an index for [method DlgDocument.insert_cue]. Before a choice it
## goes ahead of the whole menu, never between two replies. -1 if the line isn't
## a statement of the section.
static func index_before(section: DlgSection, line: DlgLine) -> int:
	if section == null or line == null:
		return -1
	var menu: Array[DlgLine] = section.menu_at(line.number)
	var first: int = line.number if menu.is_empty() else menu[0].number
	return section.index_of(first)


## A file name for a new track or sound called [param title], not one of
## [param taken] and not a word [code]@music[/code] uses.
static func id_for(title: String, taken: Array[StringName], fallback: String = "track") -> String:
	var id: String = ""
	for letter: String in title.to_lower():
		var plain: bool = (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9")
		if plain:
			id += letter
		elif not id.is_empty() and not id.ends_with("_"):
			id += "_"
	id = id.trim_suffix("_")
	if id.is_empty():
		id = fallback
	if RESERVED.has(id):
		id += "_" + fallback
	var found: String = id
	var count: int = 2
	while taken.has(StringName(found)):
		found = "%s_%d" % [id, count]
		count += 1
	return found


static func _seconds(args: PackedStringArray, at: int, otherwise: float) -> float:
	return args[at].to_float() if args.size() > at else otherwise


# As written in a cue: 2.0, 0.5, 0.0.
static func _number(seconds: float) -> String:
	var said: String = String.num(seconds, 2)
	return said if said.contains(".") else said + ".0"


# As read by the user: 2 s, 0.5 s.
static func _long(seconds: float) -> String:
	return "%s s" % String.num(seconds, 2).trim_suffix(".0")
