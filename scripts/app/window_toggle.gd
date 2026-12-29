class_name WindowToggle
extends Node
## Switches the game between fullscreen and a window (#196): Alt+Enter or F11
## (the [code]toggle_fullscreen[/code] action). An autoload, so it works
## everywhere, in every scene.
##
## Builds start fullscreen (Godot's borderless "Fullscreen", which covers the
## screen like a window and alt-tabs at once: [code]window/size/mode.release[/code]
## in the project settings); run from the editor, the game starts in a window.
## A build comes back fullscreen or not as it was left ([GameSettings]).
## It also hands every node coming into the game to [PictureDetail], so a
## scene's sun takes the shadow setting as it arrives (#714).

## The input action that switches.
const ACTION: StringName = &"toggle_fullscreen"
## Milliseconds rested each frame by a game nobody can see, so it doesn't draw flat out.
const HIDDEN_REST: int = 10


func _ready() -> void:
	set_process(false)
	_settle_out_of_sight()
	# The addon starts with DLSS on, or it couldn't be turned on later (#962).
	Dlss.put(Dlss.OFF)
	# The settings kept from the last run (#669): this autoload is up before
	# any scene, so the first frame is already drawn as they were.
	GameSettings.load_saved()
	get_tree().node_added.connect(PictureDetail.meet)
	# The resolution is a share of the screen the game covers (#1010).
	get_tree().root.size_changed.connect(GameSettings.refit)
	GameSettings.refit()


func _process(_delta: float) -> void:
	OS.delay_msec(HIDDEN_REST)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION):
		GameSettings.toggle_fullscreen()
		get_viewport().set_input_as_handled()


## Whether a game was started out of sight (tools/quiet/godot.py) without what that needs, as one
## played from a hidden editor is (#1181): Godot doesn't pass an editor's options on to it.
## [param flags] is what the launcher says is needed.
static func needs_settling(flags: String, vsync: DisplayServer.VSyncMode) -> bool:
	return not flags.is_empty() and vsync != DisplayServer.VSYNC_DISABLED


# With no screen there is no refresh for vsync to wait for: it would draw two frames a second.
func _settle_out_of_sight() -> void:
	if DisplayServer.get_name() == "headless" or not needs_settling(
			OS.get_environment("QUIET_GODOT_FLAGS"), DisplayServer.window_get_vsync_mode()):
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	set_process(true)


## The mode to switch to from [param mode]: a window from any fullscreen,
## fullscreen from any window.
static func next_mode(mode: DisplayServer.WindowMode) -> DisplayServer.WindowMode:
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
			or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		return DisplayServer.WINDOW_MODE_WINDOWED
	return DisplayServer.WINDOW_MODE_FULLSCREEN
