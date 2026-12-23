class_name VoyageKeeper
extends Node
## Saves and loads the voyage being played, from the pause screen, the quick keys
## and by itself. [PauseScreen] has one, so there's one in every world. The place
## you're in says whether you may save and what there is to save (see
## [constant HomeKeeper.GROUP]); where nothing does, you can only load.

## Emitted when a save has been made, in [param file].
signal saved(file: String)

## The group it's in, for the story to say it has made a save itself.
const GROUP: StringName = &"voyage_keeper"
## Seconds of play between the saves the game makes by itself.
const AUTO_SECONDS: float = 300.0
## The least time between two of them, so a busy moment makes only one.
const AUTO_GAP: float = 15.0
const NOTICE: PackedScene = preload("res://ui/notice.tscn")
const FAILED: String = "The voyage couldn't be saved."

## Changes the scene, given its path. Tests swap it for a recorder.
var changer: Callable = Callable()

var _notice: Notice
# Since the last save or the last try at one, for when to try again.
var _since: float = 0.0
# Since the last save that worked, or since you came if there's been none.
var _since_saved: float = 0.0
var _wanted: bool = false
var _place: Node = null


func _ready() -> void:
	add_to_group(GROUP)
	var layer: CanvasLayer = CanvasLayer.new()
	# It says so over the pause screen too, but only time played counts.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.layer = 103
	add_child(layer)
	_notice = NOTICE.instantiate() as Notice
	_notice.show_seconds = 1.6
	layer.add_child(_notice)
	HearthUI.caption(_notice)
	_notice.add_theme_font_size_override(&"font_size", 9)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	Game.quests.finished.connect(_on_quest_finished)


func _exit_tree() -> void:
	Game.quests.finished.disconnect(_on_quest_finished)


func _process(delta: float) -> void:
	if not VoyageSlots.being_played:
		return
	_since += delta
	_since_saved += delta
	_watch_the_place()
	if _since >= AUTO_SECONDS:
		_wanted = true
	if _wanted and _since >= AUTO_GAP and why_not().is_empty():
		save(VoyageSlots.Kind.AUTO)


## Why the voyage can't be saved now, in words for the player, or "" if it can.
func why_not() -> String:
	if not VoyageSlots.being_played:
		return HomeKeeper.NOT_NOW
	_watch_the_place()
	return str(_place.call(&"why_not")) if _place != null else HomeKeeper.NOT_NOW


## Saves the voyage here, in the player's own save [param number] if it's one of
## those, and says so. Returns whether it did.
func save(kind: VoyageSlots.Kind, number: int = 1) -> bool:
	var problem: String = why_not()
	if not problem.is_empty():
		say(problem)
		return false
	var data: Dictionary = _place.call(&"capture")
	var where: StringName = _place.call(&"where")
	# Whether or not it works, the next try by itself can wait a while.
	_since = 0.0
	_wanted = false
	if not VoyageSlots.keep(kind, data, where, number):
		say(FAILED)
		return false
	_mark_saved()
	var note: String = saving_note()
	if kind == VoyageSlots.Kind.AUTO:
		say("Autosaved")
	else:
		say("Saved" if note.is_empty() else "Saved. " + note)
	saved.emit(VoyageSlots.file_of(VoyageSlots.current, kind, number))
	return true


## What to know about a save made here, or "" if it comes back to this very spot.
func saving_note() -> String:
	return str(_place.call(&"saving_note")) if has_a_place() \
			and _place.has_method(&"saving_note") else ""


## Whether there's anything here that can save the place you're in.
func has_a_place() -> bool:
	_watch_the_place()
	return _place != null


## The story has just saved the voyage itself, without a word.
func kept_by_the_story() -> void:
	_mark_saved()
	_since = 0.0
	_wanted = false


## How long ago the voyage was last saved, in words for the player.
static func last_save_words() -> String:
	var save: Dictionary = SaveGame.read()
	if save.is_empty():
		return "Nothing is saved yet."
	var at: float = save.get("saved_at", 0.0)
	return "Your last save was %s ago." % how_long(Time.get_unix_time_from_system() - at)


## [param seconds] in words, to the minute, hour or day.
static func how_long(seconds: float) -> String:
	var minutes: int = floori(seconds / 60.0)
	if minutes < 1:
		return "less than a minute"
	if minutes < 60:
		return _count(minutes, "minute")
	if minutes < 60 * 24:
		return _count(floori(minutes / 60.0), "hour")
	return _count(floori(minutes / (60.0 * 24.0)), "day")


## Whether anything would be lost by going back to a save now: not in the moment
## after making one.
func would_lose_something() -> bool:
	return _since_saved > 2.0


## Whether there's a quick save to go back to.
static func has_quick_save() -> bool:
	return SaveGame.state(quick_file()) == SaveGame.State.READY


static func quick_file() -> String:
	return VoyageSlots.file_of(VoyageSlots.current, VoyageSlots.Kind.QUICK)


## Leaves here and goes on from the save in [param file]. Returns false, changing
## nothing, if it can't be read.
func load_from(file: String) -> bool:
	if go_back(get_tree(), file, false, changer):
		return true
	say("That save can't be loaded.")
	return false


## Leaves what [param tree] is playing and goes on from the save in [param file],
## under a [VoyageCover]. [param rested] fills your hearts, whatever the save had
## left: after a lost fight, so it can't be lost before it starts. Returns false,
## changing nothing, if it can't be read.
static func go_back(tree: SceneTree, file: String, rested: bool = false,
		change: Callable = Callable()) -> bool:
	if not VoyageSlots.go_back_to(file):
		return false
	# Nothing here may save over what's being gone back to.
	VoyageSlots.being_played = false
	HomeKeeper.rested = rested
	CoveKeeper.returning = {}
	OpeningFlow.straight_back = true
	if change.is_valid():
		change.call(OpeningFlow.FLOW_SCENE)
	else:
		VoyageCover.raise(tree).close_over(tree.change_scene_to_file.bind(OpeningFlow.FLOW_SCENE))
	return true


## Says [param words] near the foot of the screen: over the toolbar, or under what's
## on the pause screen's board.
func say(words: String) -> void:
	_notice.offset_top = 241.0 if get_tree().paused else 211.0
	_notice.show_message(words)


## Takes down whatever was last said, so it isn't left over something else.
func hush() -> void:
	_notice.dismiss()


static func _count(number: int, unit: String) -> String:
	return "%d %s%s" % [number, unit, "" if number == 1 else "s"]


func _mark_saved() -> void:
	_since_saved = 0.0


func _on_quest_finished(_quest: Quest) -> void:
	_wanted = true


func _on_reached() -> void:
	_wanted = true


func _watch_the_place() -> void:
	if is_instance_valid(_place) and _place.is_inside_tree():
		return
	_place = get_tree().get_first_node_in_group(HomeKeeper.GROUP)
	if _place != null and _place.has_signal(&"reached"):
		_place.connect(&"reached", _on_reached)
