@tool
class_name SePlayArea
extends SeLazyArea
## Play (#350): start the game at any moment; stop, replay or restart it; take a
## picture; choose where it runs; see what's playing and what went wrong; and
## free F7 and F8 for the game. This has the commands and what must be heard
## while Play isn't open; what is shown is [code]SePlayPanel[/code]'s, loaded the
## first time it is wanted (see [SeLazyArea]).

const ORDER: int = 60
const TITLE: String = "Play"
const ICON: String = "Play"
const ENTRIES: Array[Dictionary] = [{"label": "Play from a moment", "icon": "Play"}]
const PANEL: String = "res://addons/salt_ember/areas/play/play_panel.gd"

const CHOOSE: StringName = &"play.choose"
const PLAY: StringName = &"play.play"
const STOP: StringName = &"play.stop"
const REPLAY: StringName = &"play.replay"
const RESTART: StringName = &"play.restart"
const PICTURE: StringName = &"play.picture"
const INSIDE: StringName = &"play.inside"
const MOVE_KEYS: StringName = &"play.f7_f8"
const KEYS_BACK: StringName = &"play.keys_back"
const SHOW_HIDDEN: StringName = &"play.show_hidden"

## The keys that always work. Restart and Replay take F7 and F8 once Godot's
## own are moved off them.
const PLAY_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_P
const STOP_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_X
const REPLAY_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_R
const RESTART_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_T
const PICTURE_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_C

## Godot's own F7 and F8.
var engine_keys: SeEngineKeys
## Where the game runs: in Godot's Game tab or a window of its own.
var game_window: SeGameWindow
## The last picture taken since Play, and why it failed if it did.
var picture_path: String = ""
var picture_error: String = ""


func panel_path() -> String:
	return PANEL


func register_commands(commands: SeCommands) -> void:
	engine_keys = SeEngineKeys.new(services.editor)
	game_window = SeGameWindow.new(services.editor)
	commands.add(SeCommand.new(CHOOSE, "Choose a moment…", ask.bind(&"open_picker"))
			.with_icon(&"Search").with_tooltip("pick the moment to start from"))
	commands.add(SeCommand.new(PLAY, "Play", _play).with_icon(&"Play")
			.with_tooltip("start the game at the chosen moment").with_keys(PLAY_KEY)
			.when(_can_play))
	commands.add(SeCommand.new(STOP, "Stop", services.player.stop).with_icon(&"Stop")
			.with_tooltip("close the running game").with_keys(STOP_KEY)
			.when(services.player.is_running))
	commands.add(SeCommand.new(REPLAY, "Replay this part", services.player.replay)
			.with_icon(&"Reload")
			.with_tooltip("play the last cutscene or conversation again, with your edits")
			.with_keys(REPLAY_KEY).when(_is_game_listening))
	commands.add(SeCommand.new(RESTART, "Restart the moment", services.player.restart)
			.with_icon(&"RotateLeft")
			.with_tooltip("load the location again and start the moment from clean")
			.with_keys(RESTART_KEY).when(_is_game_listening))
	commands.add(SeCommand.new(PICTURE, "Picture", _take_picture).with_icon(&"Camera2D")
			.with_tooltip("save a picture of what the game shows").with_keys(PICTURE_KEY)
			.when(_is_game_listening))
	commands.add(SeCommand.new(INSIDE, "Game inside Godot", _toggle_inside)
			.with_tooltip("play in Godot's Game tab, or in a window of its own")
			.when(_can_choose_window))
	commands.add(SeCommand.new(MOVE_KEYS, "Use F7 and F8 for Restart and Replay", _move_keys)
			.with_tooltip("moves Godot's Pause and Stop to Shift+F7 and Shift+F8, for every project")
			.when(_keys_are_taken))
	commands.add(SeCommand.new(KEYS_BACK, "Put Godot's keys back", _put_keys_back)
			.with_tooltip("Pause on F7 and Stop on F8 again, for every project")
			.when(engine_keys.are_ours))
	commands.add(SeCommand.new(SHOW_HIDDEN, "Show known messages", ask.bind(&"toggle_hidden"))
			.with_tooltip("list the messages that don't matter too"))
	update_keys()
	# Not commands.refresh itself: Godot refuses a second connection of it, and
	# others make one.
	services.link.running_changed.connect(_on_game_changed.unbind(1))
	services.link.broken_changed.connect(_on_game_changed.unbind(1))
	services.link.moment_changed.connect(_on_game_changed.unbind(1))
	services.link.problems_changed.connect(_on_problems_changed)
	services.link.picture_taken.connect(_on_picture_taken)


## The moment Play starts: the one chosen, else the one last chosen, else the
## first for the open location, else the first there is. Null if there are none.
func chosen() -> SeCatalogStory.Moment:
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var found: SeCatalogStory.Moment = story.moment(services.workspace.moment)
	if found == null:
		found = story.moment(StringName(services.memory.text(SeMemory.MOMENT)))
	if found == null and not services.workspace.location.is_empty():
		for each: SeCatalogStory.Moment in story.moments():
			if services.player.scene_of(each.id) == services.workspace.location:
				return each
	if found == null and not story.moments().is_empty():
		found = story.moments()[0]
	return found


## Restart and Replay are F7 and F8 only while Godot isn't using them.
func update_keys() -> void:
	var free: bool = engine_keys.are_free()
	services.commands.find(RESTART).keys = KEY_F7 if free else RESTART_KEY
	services.commands.find(REPLAY).keys = KEY_F8 if free else REPLAY_KEY


func _can_play() -> bool:
	var moment: SeCatalogStory.Moment = chosen()
	return moment != null and services.player.why_not(moment.id).is_empty() \
			and not services.save_first.is_asking()


func _is_game_listening() -> bool:
	return services.link.running and not services.link.broken


func _can_choose_window() -> bool:
	return game_window.why_not().is_empty()


func _keys_are_taken() -> bool:
	return services.editor.has_shortcut(SeEngineKeys.STOP) and not engine_keys.are_free()


func _play() -> void:
	var moment: SeCatalogStory.Moment = chosen()
	if moment == null:
		return
	picture_path = ""
	services.player.play(moment.id)
	services.commands.refresh()
	# Nothing has said so yet: the game takes a moment to answer.
	_tell_panel(&"game_changed")


func _take_picture() -> void:
	var path: String = services.player.picture()
	if not path.is_empty():
		services.say("Taking a picture…")


func _toggle_inside() -> void:
	var inside: bool = not game_window.is_inside()
	if game_window.set_inside(inside):
		services.say("The next game opens %s."
				% ("inside Godot" if inside else "in its own window"))
	else:
		services.say("Couldn't change it. Open the Game tab and tick or untick "
				+ "'Embed Game on Next Play' in its menu.", true)
	# The tick box shows what Godot says, however it was asked.
	services.commands.refresh()


func _move_keys() -> void:
	engine_keys.move()
	_after_keys_changed("F7 now restarts the moment and F8 replays this part, from the next "
			+ "game you start.")


func _put_keys_back() -> void:
	engine_keys.restore()
	_after_keys_changed("Godot's Pause is back on F7 and Stop on F8.")


func _after_keys_changed(said: String) -> void:
	update_keys()
	services.commands.refresh()
	_tell_panel(&"keys_changed")
	services.say(said)


# Whether a command can be done depends on the game that is running.
func _on_game_changed() -> void:
	services.commands.refresh()


# What the panel shows, if it is made, has changed.
func _tell_panel(method: StringName) -> void:
	if panel != null:
		panel.call(method)


func _on_problems_changed() -> void:
	# A message the dock caused (nothing to replay, no such moment) is feedback
	# to a button just pressed, so it is said at once too.
	if not services.link.problems.is_empty():
		var latest: Dictionary = services.link.problems[-1]
		if str(latest.get("kind", "")) == "workspace":
			services.say(str(latest.get("text", "")), true)


func _on_picture_taken(path: String, error: String) -> void:
	picture_path = path
	picture_error = error
	if error.is_empty():
		services.say("Picture saved in your Pictures, in the “%s” folder."
				% path.get_base_dir().get_file())
	else:
		services.say("The picture wasn't saved. %s" % error, true)
