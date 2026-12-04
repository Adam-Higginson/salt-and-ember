@tool
class_name SeGameWindow
extends RefCounted
## Whether the game plays inside Godot or in its own window. Godot keeps this
## per project, in the Game tab's own "Embed Game on Next Play" tick box, so we
## press that box for the user rather than change any editor setting. The box
## is the editor's insides: if a Godot update moves it, [method why_not] says
## where to tick it by hand.

## The "make floating" item of the Game tab's window menu, by how it starts.
const FLOATING_ITEM: String = "Make Game Workspace Floating"
## Editor Settings > Run > Window Placement > Game Embed Mode: 0 lets each
## project choose; anything else decides it for every project.
const MODE_SETTING: String = "run/window_placement/game_embed_mode"

var _editor: SeEditor


func _init(editor: SeEditor) -> void:
	_editor = editor


## Why it can't be changed from here, in a sentence, or "".
func why_not() -> String:
	var mode: Variant = _editor.editor_setting(MODE_SETTING)
	if mode is int and mode != 0:
		return "Editor Settings (Game Embed Mode) decide this for every project."
	var menu: PopupMenu = _editor.game_window_menu()
	if menu == null:
		return "Tick or untick 'Embed Game on Next Play' in the Game tab's menu."
	if menu.is_item_disabled(_index(menu, SeEditor.GAME_EMBED_ITEM)):
		return "Godot can't embed the game on this computer."
	return ""


## Whether the next game plays inside Godot's main window.
func is_inside() -> bool:
	var menu: PopupMenu = _editor.game_window_menu()
	if menu == null:
		return false
	var floating: int = _index(menu, FLOATING_ITEM)
	var floats: bool = floating >= 0 and not menu.is_item_disabled(floating) \
			and menu.is_item_checked(floating)
	return menu.is_item_checked(_index(menu, SeEditor.GAME_EMBED_ITEM)) and not floats


## Chooses inside Godot or its own window, as ticking the boxes would. Applies
## from the next game started. Returns whether it is now so.
func set_inside(inside: bool) -> bool:
	var menu: PopupMenu = _editor.game_window_menu()
	if menu == null or not why_not().is_empty():
		return false
	var embed: int = _index(menu, SeEditor.GAME_EMBED_ITEM)
	if inside:
		if not menu.is_item_checked(embed):
			_press(menu, embed)
		# "Floating" would put the embedded game in a window of its own.
		var floating: int = _index(menu, FLOATING_ITEM)
		if floating >= 0 and menu.is_item_checked(floating) and not menu.is_item_disabled(floating):
			_press(menu, floating)
	elif menu.is_item_checked(embed):
		_press(menu, embed)
	return is_inside() == inside


static func _index(menu: PopupMenu, prefix: String) -> int:
	for index: int in menu.item_count:
		if menu.get_item_text(index).begins_with(prefix):
			return index
	return -1


static func _press(menu: PopupMenu, index: int) -> void:
	menu.id_pressed.emit(menu.get_item_id(index))
