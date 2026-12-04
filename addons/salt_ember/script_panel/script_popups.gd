@tool
class_name SeScriptPopups
extends Node
## The Script panel's popups, one of each: the [SePicker] every name is chosen
## from, a short menu, the box that asks for a name, and a player so sounds and
## music can be heard before they're chosen.

var picker: SePicker
var menu: PopupMenu
var prompt: SeScriptNamePrompt

var _on_pick: Callable
var _on_name: Callable
var _menu_actions: Array[Callable] = []
var _player: AudioStreamPlayer


func _init() -> void:
	picker = SePicker.new()
	picker.picked.connect(_on_picked)
	picker.popup_hide.connect(stop_preview)
	add_child(picker)
	menu = PopupMenu.new()
	menu.id_pressed.connect(_on_menu_id)
	add_child(menu)
	prompt = SeScriptNamePrompt.new()
	prompt.named.connect(_on_named)
	add_child(prompt)
	_player = AudioStreamPlayer.new()
	add_child(_player)


## Applies the panel's look to the popups (they are windows of their own).
func set_theme(theme: Theme) -> void:
	picker.theme = theme
	prompt.theme = theme


## Opens the picker by [param anchor] with [param items]; [param on_pick] gets
## the chosen id. [param preview] (optional) is given an id by the ▶ button.
func ask(items: Array[SePickerItem], on_pick: Callable, anchor: Control,
		preview: Callable = Callable(), preview_icon: Texture2D = null) -> void:
	_on_pick = on_pick
	picker.set_items(items, preview, preview_icon)
	if anchor != null and anchor.is_inside_tree():
		picker.open_under(anchor)


## A menu at [param at] (on screen). [param entries] are
## [code][label, action][/code] pairs; [code][][/code] is a divider, and an
## action that isn't valid shows greyed out.
func show_menu(entries: Array, at: Vector2) -> void:
	menu.clear()
	_menu_actions.clear()
	for entry: Array in entries:
		if entry.is_empty():
			menu.add_separator()
			continue
		var label: String = entry[0]
		var action: Callable = entry[1]
		menu.add_item(label, _menu_actions.size())
		_menu_actions.append(action)
		if not action.is_valid():
			menu.set_item_disabled(menu.item_count - 1, true)
	menu.reset_size()
	menu.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


## Chooses the menu entry labelled [param label], as a click would. Returns
## whether there was one to choose.
func choose_menu(label: String) -> bool:
	for index: int in menu.item_count:
		if menu.get_item_text(index) == label and not menu.is_item_disabled(index):
			var id: int = menu.get_item_id(index)
			menu.hide()
			_on_menu_id(id)
			return true
	return false


## Asks for a name; [param on_name] gets what was typed.
func ask_name(question: String, button: String, at: Vector2, on_name: Callable,
		text: String = "") -> void:
	_on_name = on_name
	prompt.ask(question, button, at, text)


## Plays a recording so it can be heard before it's chosen.
func play_preview(stream: AudioStream) -> void:
	_player.stream = stream
	if stream != null:
		_player.play()


func stop_preview() -> void:
	_player.stop()


func se_report() -> Dictionary:
	var entries: PackedStringArray = PackedStringArray()
	if menu.visible:
		for index: int in menu.item_count:
			entries.append(menu.get_item_text(index))
	var report: Dictionary = {"menu": entries}
	if picker.visible:
		report["picker"] = picker.se_report()
	if prompt.visible:
		report["prompt"] = prompt.se_report()
	return report


func _on_picked(id: String) -> void:
	stop_preview()
	if _on_pick.is_valid():
		_on_pick.call(id)


func _on_menu_id(id: int) -> void:
	if id >= 0 and id < _menu_actions.size() and _menu_actions[id].is_valid():
		_menu_actions[id].call()


func _on_named(text: String) -> void:
	if _on_name.is_valid():
		_on_name.call(text)
