@tool
class_name LinkMessages
extends RefCounted
## The messages of the live link between the running game and the editor
## workspace (#350), built from plain values so both ends use the same names
## and tests can check them. The game's end is [WorkspaceLink]; the editor's
## is an [EditorDebuggerPlugin] capturing [constant CAPTURE].
##
## The game says nothing unless it was run with [constant RUN_ARG]: the editor
## warns about every message that nothing captures. The workspace's plugin adds
## it to every run (F5 and F6 too):
## [codeblock]
## func _run_scene(_scene: String, args: PackedStringArray) -> PackedStringArray:
##     args.append(LinkMessages.RUN_ARG)
##     return args
## [/codeblock]
##
## Messages from the game carry one Dictionary: [code]data[0][/code].
##
## Game to editor (the editor's plugin sees the full name):
## - [constant STARTED] [code]{moment}[/code]: a moment is up.
## - [constant NOW] (see [method now]): what is playing, sent when it changes,
##   at most 5 a second. When it all stops, one says nothing is (see
##   [method is_playing]).
## - [constant ERROR] [code]{text, kind, file, line}[/code]: a problem from
##   this run (see [method problem]), each one sent once.
## - [constant PICTURE] [code]{path, error}[/code]: a picture was saved, or why
##   it couldn't be (see [method picture]).
##
## Editor to game (the plugin sends the full name; the game's capture sees the
## part after the colon):
## - [constant REPLAY]: as F8, replay the last cutscene or conversation.
## - [constant RESTART]: as F7, start the moment again from clean, the scene and
##   what it uses read afresh from their files. Answered with [constant RESTART],
##   once the new scene is in and its moment has started ([constant STARTED]
##   comes just before), and once the film the scene opens with has begun, if it
##   has one. At once if the scene couldn't be changed:
##   [code]{restarted, refreshed, stale_files, stale_scripts}[/code].
##   [code]restarted[/code] says only that the scene changed. [code]refreshed
##   [/code] true says the scene and what it uses, the conversations and every
##   loaded file changed since launch (resources, scenes, shaders, art) were read
##   again, and no script has changed. It is false if a file failed or art isn't
##   imported yet ([code]stale_files[/code], also listed by [constant SHOT],
##   [constant NOW] and [constant PICTURE]) or a script has changed
##   ([code]stale_scripts[/code], which only a new launch picks up). Project
##   settings and text files the code reads for itself are not checked. Godot
##   logs false errors ([code]Unknown character '#'[/code], [code]Attempted to
##   free invalid ID[/code]) as it reads a changed shader include.
## - [constant START] (see [method LaunchRequest.to_dict]): start a moment.
## - [constant PICTURE] [code]{path}[/code]: save a picture of the game there.
## - [constant REPLAY_SHOT] [code]{loop}[/code]: the shot playing, again.
## - [constant JUMP_SHOT] [code]{section, loop}[/code]: another shot.
## - [constant TRANSPORT] [code]{paused, step}[/code]: hold the film, or move it
##   on [code]step[/code] physics ticks and hold it. Answered with [constant
##   TRANSPORT] [code]{paused, stepped}[/code], whether or not anything changed.
## - [constant CAMERA] [code]{shot, position, rotation, fov}[/code]: move a
##   shot's camera while it runs (leave the values out to read them). A clip
##   moving it goes on moving it, shifted. [code]{shot, reset}[/code] takes the
##   changes back, [code]{reset}[/code] alone all of them, and [code]{shot,
##   saved}[/code] says its files hold them now. The game writes no file itself.
## The game answers a shot with [constant SHOT] [code]{section, music, ms, untimed}[/code]
## (or [code]{section, error}[/code])
## and a camera with [constant CAMERA] [code]{shot, position, rotation, fov,
## node, edited, source}[/code], [code]edited[/code] being how far it is from its
## file and [code]source[/code] what saving it would rewrite (see [method
## ShotEdits.source]).
## While any camera is changed, [constant SHOT], [constant NOW] and [constant
## PICTURE] list the changed shots under [code]edited[/code].

## The capture prefix.
const CAPTURE: String = "salt_ember"
## The command-line argument saying an editor is there to capture the messages.
const RUN_ARG: String = "--salt-ember-link"
const STARTED: String = "salt_ember:started"
const NOW: String = "salt_ember:now"
const ERROR: String = "salt_ember:error"
const REPLAY: String = "salt_ember:replay"
const RESTART: String = "salt_ember:restart"
const START: String = "salt_ember:start"
const PICTURE: String = "salt_ember:picture"
## Asked: [code]{script, section, flags}[/code] shows a conversation without it
## counting, [code]{choose}[/code] takes a reply (from 1), [code]{}[/code] goes
## on a line. Answered, as is [constant REPLAY], with where it got to:
## [code]{script, section, speaker, text, choices, done, preview, sets,
## skipped_cues, changed_for_real, errors}[/code], or [code]{error}[/code].
const TALK: String = "salt_ember:talk"
## Editor to game, for working on a film without reloading it (#602, see
## [LivePreview]). Replaying and jumping rewind the running scene;
## [constant RESTART] is the one that loads it again.
const REPLAY_SHOT: String = "salt_ember:replay_shot"
const JUMP_SHOT: String = "salt_ember:jump_shot"
const TRANSPORT: String = "salt_ember:transport"
const CAMERA: String = "salt_ember:camera"
## Both ways: find or move a prop ([code]{at}[/code], or [code]{node, by,
## position, turn, scale, reset}[/code]); answered with what is at that spot
## [code]{at, hits}[/code], where the node now is [code]{node, file, inside,
## world, position, size, places, snapped, edited, was, becomes}[/code], or
## [code]{error}[/code].
const PROP: String = "salt_ember:prop"
## Where something is: bounds, what is under it, the water, its reach areas.
const MEASURE: String = "salt_ember:measure"
## Both ways: the home island's night and storm (#747, [IslandStorm]):
## [code]{night, rain, fog, seconds}[/code] eases those dials there (any of
## them), [code]{beacon: "out", seconds}[/code] puts the beacon out and brings
## all three on, [code]{beacon: "lit"}[/code] lets it burn again, and nothing
## asks; answered with [code]{night, rain, fog,
## easing}[/code] or [code]{error}[/code].
const STORM: String = "salt_ember:storm"
## Both ways: a camera of the director's own (#747), to look at anything
## close: [code]{from, at, fov}[/code] places it in the world,
## [code]{player: distance, height, side}[/code] frames the player's face from
## in front, [code]{off: true}[/code] gives the view back; answered with
## [code]{from, at, fov}[/code] or [code]{error}[/code].
const LOOK: String = "salt_ember:look"
## Whether someone standing somewhere could be seen from somewhere else (see
## [Sightline]): [code]{from or shot, at or around, span, step, tall}[/code];
## answered with [code]{from, spots}[/code], each spot
## [code]{at, seen, of, blocked_by}[/code], worst first, or [code]{error}[/code].
const SIGHTLINE: String = "salt_ember:sightline"
## Both ways: writes down how everybody on screen moves for a while (#1006, see
## [BodyRecorder]): [code]{path: folder, seconds}[/code]; answered at once with
## [code]{people, seconds, path}[/code] or [code]{error}[/code].
const BODIES: String = "salt_ember:bodies"
## Game to editor: the game has booted and can be asked for things.
const READY: String = "salt_ember:ready"
## Game to editor: a shot asked for is up.
const SHOT: String = "salt_ember:shot"

## The least time between two [constant NOW] messages, in seconds.
const NOW_INTERVAL: float = 0.2


static func started(moment: StringName) -> Dictionary:
	return {"moment": String(moment)}


## [param kind] is "error", "warning", "script" or "shader" from Godot, or
## "workspace" for something the link itself couldn't do.
static func problem(text: String, kind: String = "workspace", file: String = "",
		line: int = 0) -> Dictionary:
	return {"text": text, "kind": kind, "file": file, "line": line}


## The answer to a picture asked for: where it went, and "" or what went wrong.
## A [param warning] is left out when there is nothing to warn about, so every
## other picture answers exactly as it did before (#616).
static func picture(path: String, error: String = "", warning: String = "") -> Dictionary:
	var said: Dictionary = {"path": path, "error": error}
	if not warning.is_empty():
		said["warning"] = warning
	return said


## One clip that is playing.
static func clip(name: String, position: float, length: float) -> Dictionary:
	return {"name": name, "pos": position, "length": length}


## What is playing. [param line] is the line of the [code].dlg[/code] file
## showing (or holding the script), 1 and up, 0 for none; [param text] and
## [param speaker] are what's on screen, if anything; [param shot] the last
## [code]@shot[/code] still held; [param waiting] whether the game waits for
## the player to press something; [param clips] as [method clip]s; [param
## music] and [param sounds] as [code]Audio.now_playing()[/code] says; [param
## shot_in] the scene files the held shot is inside, innermost first.
static func now(conversation: String, section: String, line: int, text: String,
		speaker: String, shot: String, waiting: bool, clips: Array[Dictionary],
		music: Dictionary, sounds: PackedStringArray,
		shot_in: PackedStringArray = PackedStringArray()) -> Dictionary:
	return {
		"conversation": conversation,
		"section": section,
		"line": line,
		"text": text,
		"speaker": speaker,
		"shot": shot,
		"waiting": waiting,
		"paused": false,
		"clips": clips,
		"music": music,
		"sounds": Array(sounds),
		"shot_in": Array(shot_in),
	}


## Whether anything in a [method now] is playing: a conversation, a clip or a
## one-off sound. Music on its own doesn't count: it plays for ever, so only
## its changes are worth saying.
static func is_playing(snapshot: Dictionary) -> bool:
	var clips: Array = snapshot.get("clips", [])
	var sounds: Array = snapshot.get("sounds", [])
	return not str(snapshot.get("conversation", "")).is_empty() or not clips.is_empty() \
			or not sounds.is_empty()


## What two [method now]s must differ in to be worth sending again: everything
## but how far the music has got.
static func signature(snapshot: Dictionary) -> String:
	var copy: Dictionary = snapshot.duplicate(true)
	var music: Dictionary = copy.get("music", {})
	music.erase("position")
	return var_to_str(copy)
