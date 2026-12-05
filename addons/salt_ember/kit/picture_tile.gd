@tool
class_name SePictureTile
extends Button
## Something shown as a picture with its name under it, in a grid: a shot. A
## click selects it (an ember edge), and a double click runs the main action.
## Its text is its name, so it can be pressed by name like any button.

## The main action: a double click.
signal activated

## A tile's height, design pixels.
const HEIGHT: int = 100

var selected: bool = false:
	set(value):
		selected = value
		theme_type_variation = &"SeTileSelected" if value else &"SeTile"

var _placeholder: Texture2D


## [param placeholder] stands in until there is a picture.
func _init(title: String = "", placeholder: Texture2D = null) -> void:
	text = title
	tooltip_text = title
	_placeholder = placeholder
	icon = placeholder
	theme_type_variation = &"SeTile"
	clip_text = true
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	custom_minimum_size.y = SeStyle.px(HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL


## Shows [param picture], or the placeholder again for null. A picture fills
## the tile; the placeholder icon stays its own size.
func set_picture(picture: Texture2D) -> void:
	icon = picture if picture != null else _placeholder
	expand_icon = picture != null


func has_picture() -> bool:
	return icon != null and icon != _placeholder


func se_report() -> Dictionary:
	return {"kind": "tile", "title": text, "selected": selected, "picture": has_picture()}


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed \
			and click.double_click:
		activated.emit()
