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
## scene's sun takes the shadow setting as it arrives (#714), and to [SmallShadows] (#1215).

## The input action that switches.
const ACTION: StringName = &"toggle_fullscreen"


func _ready() -> void:
	# The addon starts with DLSS on, or it couldn't be turned on later (#962).
	Dlss.put(Dlss.OFF)
	# The settings kept from the last run (#669): this autoload is up before
	# any scene, so the first frame is already drawn as they were.
	GameSettings.load_saved()
	get_tree().node_added.connect(PictureDetail.meet)
	var small_shadows: SmallShadows = SmallShadows.new()
	small_shadows.name = "SmallShadows"
	get_tree().node_added.connect(small_shadows.meet)
	add_child(small_shadows)
	# The resolution is a share of the screen the game covers (#1010).
	get_tree().root.size_changed.connect(GameSettings.refit)
	GameSettings.refit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION):
		GameSettings.toggle_fullscreen()
		get_viewport().set_input_as_handled()


## The mode to switch to from [param mode]: a window from any fullscreen,
## fullscreen from any window.
static func next_mode(mode: DisplayServer.WindowMode) -> DisplayServer.WindowMode:
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
			or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		return DisplayServer.WINDOW_MODE_WINDOWED
	return DisplayServer.WINDOW_MODE_FULLSCREEN
