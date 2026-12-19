@tool
class_name ScriptCue
extends RefCounted
## What a cue (a line starting [code]@[/code]) or a [code]set[/code] means, in the
## words the Script panel's chips use. The rules for how each is written stay in
## [CueList]; this only says what it is.
##
## Names of shots, marks, people and the rest come from a [Callable] taking a kind
## ([constant SHOT], ...) and an id, so the panel can use the titles the location
## gives and this stays testable. [method plain_name] is the fallback.

## The families a chip can belong to.
const CAMERA: StringName = &"camera"
const PERFORMANCE: StringName = &"performance"
const MOVE: StringName = &"move"
const PLACE: StringName = &"place"
const PAUSE: StringName = &"pause"
const SOUND: StringName = &"sound"
const MUSIC: StringName = &"music"
const FADE: StringName = &"fade"
const REMEMBER: StringName = &"flag"
const OTHER: StringName = &"other"

## The kinds a name is asked for.
const SHOT: StringName = &"shot"
const MARK: StringName = &"mark"
const PERSON: StringName = &"person"
const CLIP: StringName = &"move"
const MOTION: StringName = &"performance"
const NOISE: StringName = &"sound"
const TRACK: StringName = &"music"

## Editor icons by family.
const ICONS: Dictionary[StringName, StringName] = {
	CAMERA: &"Camera3D", PERFORMANCE: &"CharacterBody3D", MOVE: &"AnimationPlayer",
	PLACE: &"Marker3D", PAUSE: &"Timer", SOUND: &"AudioStreamPlayer",
	MUSIC: &"AudioStreamMP3", FADE: &"ColorRect", REMEMBER: &"PinPressed", OTHER: &"Tools",
}

const _FAMILIES: Dictionary[StringName, StringName] = {
	&"shot": CAMERA, &"anim": PERFORMANCE, &"play": MOVE, &"start": MOVE, &"queue": MOVE,
	&"place": PLACE, &"face": PLACE, &"hide": PLACE, &"show": PLACE, &"home": PLACE,
	&"go": PLACE, &"walk": PLACE, &"send": PLACE, &"lead": PLACE, &"wait": PAUSE,
	&"wait_for": PAUSE,
	&"sound": SOUND, &"music": MUSIC, &"fade": FADE,
}


## Which family the statement [param line] belongs to.
static func family(line: DlgLine) -> StringName:
	if line.kind == DlgLine.Kind.SET:
		return REMEMBER
	if line.kind == DlgLine.Kind.CUE:
		return _FAMILIES.get(line.verb, OTHER)
	return OTHER


static func icon_of(line: DlgLine) -> StringName:
	return ICONS[family(line)]


## A name for [param id] when nothing better is known.
static func plain_name(kind: StringName, id: String) -> String:
	if kind == PERSON:
		return "You" if id == "player" else WorkspaceNames.person(StringName(id))
	if kind == MOTION:
		return WorkspaceNames.performance(StringName(id))
	return WorkspaceNames.words(id)


## What the chip for [param line] says. [param speaker] is who says the card's line,
## so a performance of their own needn't name them.
static func label(line: DlgLine, names: Callable = Callable(),
		speaker: StringName = &"") -> String:
	var name: Callable = names if names.is_valid() else plain_name
	if line.kind == DlgLine.Kind.SET:
		return _flag_label(line)
	if line.kind != DlgLine.Kind.CUE:
		return line.raw.strip_edges()
	var args: PackedStringArray = line.args
	var first: String = args[0] if not args.is_empty() else ""
	var second: String = args[1] if args.size() > 1 else ""
	match line.verb:
		&"shot":
			var shot: String = "Your own camera" if first == "free" else str(name.call(SHOT, first))
			return "%s · cut" % shot if second == "cut" else shot
		&"anim":
			var motion: String = str(name.call(MOTION, second))
			var how: String = " · %s" % args[2] if args.size() > 2 else ""
			if StringName(first) == speaker:
				return motion + how
			return "%s: %s%s" % [name.call(PERSON, first), motion, how]
		&"play":
			return "%s · waits" % name.call(CLIP, first)
		&"start":
			return "%s · plays under" % name.call(CLIP, first)
		&"queue":
			return "%s · next" % name.call(CLIP, first)
		&"place":
			return "%s at %s" % [name.call(PERSON, first), _spot(name, second)]
		&"face":
			return _faces(name, first, second)
		&"walk":
			return "%s to %s" % [_verb(name, first, "walk"), _spot(name, second)]
		&"send":
			return "%s off to %s" % [_verb(name, first, "set"), _spot(name, second)]
		&"lead":
			var pace: String = " at a run" if args.size() > 2 and args[2] == "run" else ""
			return "%s you along %s%s" % [_verb(name, first, "lead"),
					second.replace("_", " "), pace]
		&"go":
			return "%s to %s" % [_verb(name, first, "float"), _spot(name, second)]
		&"hide":
			return "Hide %s" % _object(name, first)
		&"show":
			return "Show %s" % _object(name, first)
		&"home":
			return "%s home" % _verb(name, first, "go")
		&"wait":
			return "Pause %s s" % _seconds(first)
		&"wait_for":
			var press: String = "Wait for Interact" if first == "interact" else "Wait for a button"
			if args.size() > 1:
				press += " “%s”" % " ".join(args.slice(1))
			return press
		&"sound":
			return str(name.call(NOISE, first))
		&"music":
			return _music_label(name, args)
		&"fade":
			var fade: String = "Fade to white" if first == "white" else "Fade %s" % first
			return "%s · %s s" % [fade, _seconds(second)] if not second.is_empty() else fade
	return ("%s %s" % [WorkspaceNames.words(String(line.verb)), " ".join(args)]).strip_edges()


## The raw line, for a tooltip.
static func written(line: DlgLine) -> String:
	return line.raw.strip_edges()


# "Your twin walks", but "You walk".
static func _verb(name: Callable, who: String, verb: String) -> String:
	var subject: String = str(name.call(PERSON, who))
	var mine: bool = who == "player"
	if verb == "set":
		return "%s %s" % [subject, "set" if mine else "sets"]
	if verb == "go":
		return "%s %s" % [subject, "go" if mine else "goes"]
	return "%s %s" % [subject, verb if mine else verb + "s"]


# As an object: "Hide you", "Hide your twin".
static func _object(name: Callable, who: String) -> String:
	if who == "player":
		return "you"
	var said: String = str(name.call(PERSON, who))
	if said.begins_with("The ") or said.begins_with("Your "):
		return said[0].to_lower() + said.substr(1)
	return said


static func _spot(name: Callable, id: String) -> String:
	return "home" if id == "home" else str(name.call(MARK, id))


static func _faces(name: Callable, who: String, target: String) -> String:
	var at: String
	if target == "player":
		at = "you"
	else:
		# A mark or someone: a person's own name reads better than a mark's.
		at = _object(name, target)
	return "%s %s" % [_verb(name, who, "face"), at]


static func _flag_label(line: DlgLine) -> String:
	var flag: String = WorkspaceNames.words(String(line.flag))
	if line.clears:
		return "Forget: %s" % flag
	var found: RegExMatch = DialogueScript.set_pattern.search(line.raw.strip_edges())
	if found != null and not found.get_string(2).is_empty():
		var amount: String = found.get_string(3)
		match found.get_string(2):
			"+":
				return "Add %s to %s" % [amount, flag]
			"-":
				return "Take %s from %s" % [amount, flag]
			_:
				return "%s is %s" % [flag, amount]
	return "Remember: %s" % flag


static func _music_label(name: Callable, args: PackedStringArray) -> String:
	if args.is_empty():
		return "Music"
	var text: String
	var seconds: String = ""
	if args[0] == "stop":
		text = "Music stops"
		seconds = args[1] if args.size() > 1 else ""
	elif args[0] == "crossfade" and args.size() > 1:
		text = "Music crossfades to %s" % name.call(TRACK, args[1])
		seconds = args[2] if args.size() > 2 else ""
	else:
		text = "Music: %s" % name.call(TRACK, args[0])
		seconds = args[1] if args.size() > 1 else ""
	return "%s · %s s" % [text, _seconds(seconds)] if not seconds.is_empty() else text


# "1.50" as "1.5", "2.0" as "2".
static func _seconds(word: String) -> String:
	if not word.is_valid_float():
		return word
	var figure: String = "%.2f" % word.to_float()
	return figure.rstrip("0").rstrip(".")
