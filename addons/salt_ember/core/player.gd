@tool
class_name SePlayer
extends RefCounted
## Starts the game at a moment, and asks the running one to stop, replay,
## restart or take a picture. Play, Story, Script and Quests all start it
## through here, so the rules are the same everywhere: save first (asked in
## the dock), one load, and a game already running changes moment in place.
##
## [codeblock]
## services.player.play(&"workshop")
## services.player.play(&"workshop", "workshop.again")       # a section
## services.player.play(&"home_stew", "", &"stew", &"cook")  # a quest stage
## [/codeblock]

## The folder, inside the user's Pictures, where pictures of the game go.
const PICTURES_FOLDER: String = "Salt and Ember"

## Where the launch note goes. Tests point it somewhere of their own.
var launch_path: String = LaunchRequest.PATH
## Where pictures go. Tests point it somewhere of their own.
var pictures_dir: String = ""

var _editor: SeEditor
var _link: SeLink
var _save_first: SeSaveFirst
var _workspace: SeWorkspace
var _catalog: SeCatalog
var _say: Callable
var _pictures_asked: PackedStringArray = PackedStringArray()


func _init(editor: SeEditor, link: SeLink, save_first: SeSaveFirst, workspace: SeWorkspace,
		catalog: SeCatalog, say: Callable) -> void:
	_editor = editor
	_link = link
	_save_first = save_first
	_workspace = workspace
	_catalog = catalog
	_say = say
	pictures_dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join(PICTURES_FOLDER)


## Whether there is a game running, or one starting.
func is_running() -> bool:
	return _link.running or _editor.is_playing()


## The scene the moment [param moment_id] plays: its own, or the one being
## edited if it says "whichever is open". "" when there's no such scene, with
## why in [method why_not].
func scene_of(moment_id: StringName) -> String:
	var found: SeCatalogStory.Moment = SeCatalogStory.of(_catalog).moment(moment_id)
	if found == null:
		return ""
	var scene: String = found.scene
	if scene.begins_with("uid://"):
		scene = ResourceUID.ensure_path(scene)
	if scene.is_empty():
		return _editor.edited_scene_path()
	return scene if ResourceLoader.exists(scene) else ""


## Why the moment [param moment_id] can't be played, in a sentence, or "".
func why_not(moment_id: StringName) -> String:
	var found: SeCatalogStory.Moment = SeCatalogStory.of(_catalog).moment(moment_id)
	if found == null:
		return "That moment isn't there any more."
	if not scene_of(moment_id).is_empty():
		return ""
	if found.scene.is_empty():
		return "This moment plays whichever location is open. Open one first."
	return "This moment's location isn't there any more."


## Plays the moment [param moment_id], optionally running a conversation
## section instead of its own ([param run]: "file" or "file.section") or at a
## quest stage. Returns false if it can't be played (and says why). Unsaved
## work is asked about first, and then it may not start at all. [param fresh]
## starts a new game even if one is running: a running game keeps the quests
## it started with, so one just changed needs a new one.
func play(moment_id: StringName, run: String = "", quest: StringName = &"",
		stage: StringName = &"", fresh: bool = false) -> bool:
	var reason: String = why_not(moment_id)
	if not reason.is_empty():
		_say.call(reason, true)
		return false
	_workspace.set_moment(moment_id)
	var request: LaunchRequest = LaunchRequest.make(moment_id, run, quest, stage)
	_save_first.run(_start.bind(request, scene_of(moment_id), fresh), "playing")
	return true


func stop() -> void:
	_editor.stop_playing()


## As F8 in the game.
func replay() -> bool:
	if _link.replay():
		return true
	_say.call("There's no running game to replay in.", true)
	return false


## As F7 in the game.
func restart() -> bool:
	if _link.restart():
		return true
	_say.call("There's no running game to restart.", true)
	return false


## Asks the game to save a picture of what it shows. Returns where it will
## go, or "" if there's no game to ask.
func picture() -> String:
	var named: String = String(_link.moment) if _link.moment != &"" else "game"
	var path: String = _unused_picture_path("%s %s" % [stamp(), named])
	if not _link.picture(path):
		_say.call("There's no running game to take a picture of.", true)
		return ""
	_pictures_asked.append(path)
	return path


## The time now as it can go in a file's name: "2026-12-04 21.05.09".
static func stamp() -> String:
	return Time.get_datetime_string_from_system(false, true).replace(":", ".")


# The stamp is to the second and the game writes the file later, so two pictures
# asked for within a second still need a name each.
func _unused_picture_path(wanted: String) -> String:
	var base: String = pictures_dir.path_join(wanted)
	var path: String = base + ".png"
	var number: int = 2
	while _pictures_asked.has(path) or FileAccess.file_exists(path):
		path = "%s %d.png" % [base, number]
		number += 1
	return path


# A game that is linked and awake changes moment where it is; otherwise one is
# started, and told by a note left for it (see LaunchRequest).
func _start(request: LaunchRequest, scene: String, fresh: bool) -> void:
	if not fresh and _link.running and not _link.broken and _link.start(request):
		_say.call("Starting the moment in the running game.", false)
		return
	if _editor.is_playing():
		_editor.stop_playing()
	var written: Error = request.write(launch_path)
	if written != OK:
		_say.call("Couldn't leave the game a note about the moment (%s)."
				% error_string(written), true)
		return
	_link.expect(request.moment)
	_editor.play_scene(scene)
