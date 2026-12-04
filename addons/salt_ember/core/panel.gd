@tool
class_name SePanel
extends MarginContainer
## A panel along the bottom of the editor, such as the Quest panel. Add one
## with [method SeServices.add_panel] and bring it up with
## [method SeServices.show_panel]. Its content is made the first time it is
## seen, so a panel nobody opens costs nothing. [SeHost] puts each in a dock of
## its own.

## The panel's least height, in design pixels: as the Script panel's.
const MIN_HEIGHT: int = 260

var id: StringName
var title: String

var _make: Callable
var _editor: SeEditor
var _content: Control = null


func _init(panel_id: StringName, panel_title: String, make: Callable,
		bridge: SeEditor) -> void:
	id = panel_id
	title = panel_title
	name = panel_title.to_pascal_case()
	_make = make
	_editor = bridge
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = SeStyle.px(MIN_HEIGHT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		add_theme_constant_override(side, SeStyle.px(SeStyle.SPACE_S))
	apply_theme()


## Takes the editor theme's current fonts and colours.
func apply_theme() -> void:
	theme = SeStyle.build_theme(_editor.theme())


## The panel's content, made now if it hasn't been.
func content() -> Control:
	if _content == null:
		var started: int = SePerf.start()
		_content = _make.call()
		add_child(_content)
		SePerf.report("panel build", started)
	return _content


func is_built() -> bool:
	return _content != null


## Its content's picker while that is up, or null. Content with a picker has a
## [code]picker()[/code] method.
func open_picker() -> SePicker:
	if _content == null or not _content.has_method(&"picker"):
		return null
	var found: SePicker = _content.call(&"picker")
	return found if found != null and found.visible else null


## What's on it, for the driver and tests: what each kit control says of itself.
func report() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if _content != null and visible:
		_collect(_content, found)
	return found


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		content()


static func _collect(node: Node, into: Array[Dictionary]) -> void:
	var control: Control = node as Control
	if control != null and not control.visible:
		return
	if node.has_method(&"se_report"):
		var said: Dictionary = node.call(&"se_report")
		into.append(said)
		return
	for child: Node in node.get_children():
		_collect(child, into)
