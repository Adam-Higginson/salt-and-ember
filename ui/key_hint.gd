class_name KeyHint
extends Control
## A few words above the toolbar that teach the thing the player is in the middle of
## (#996), with a keycap when a button does it. It asks everything in [constant GROUP]
## for [code]hud_hint() -> String[/code] and shows the first that has something to say,
## so anything that needs teaching joins the group and no more. It may also answer
## [code]hud_hint_action() -> StringName[/code] with the input action for the keycap.
##
## Measured in the HUD's 480 by 270 design space. The noise meter draws its own words
## the same way, with [method draw_row].

const GROUP: StringName = &"hint_sources"
const WORDS: int = 8
const FADE: float = 4.0

var _words: String = ""
var _action: StringName = &""
var _cap: StyleBoxFlat = cap()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0


## What it would say now, or "" for nothing.
func wanted() -> String:
	var talk: Conversation = Conversation.find(self)
	if talk != null and talk.is_active():
		return ""
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var words: String = node.call(&"hud_hint")
		if not words.is_empty():
			_action = node.call(&"hud_hint_action") \
					if node.has_method(&"hud_hint_action") else &""
			return words
	return ""


func _process(delta: float) -> void:
	var now: String = wanted()
	# It keeps its words while it fades.
	_words = _words if now.is_empty() else now
	modulate.a = move_toward(modulate.a, 0.0 if now.is_empty() else 1.0, delta * FADE)
	queue_redraw()


func _draw() -> void:
	if _words.is_empty() or modulate.a <= 0.0:
		return
	var key: String = key_of(self, _action)
	var wide: float = width_of(key, _words)
	draw_row(self, _cap, Vector2((size.x - wide) * 0.5, 0.0), key, _words)


static func cap() -> StyleBoxFlat:
	return HearthUI.panel(HearthUI.INK, HearthUI.BRASS, 3, 1)


## What the keycap for [param action] reads on whatever was last used, or "" for no action.
static func key_of(from: Node, action: StringName) -> String:
	if action.is_empty():
		return ""
	var prompt: ActionPrompt = from.get_tree().get_first_node_in_group(&"hud_actions") \
			as ActionPrompt
	var device: ActionPrompt.Device = prompt.device if prompt != null \
			else ActionPrompt.Device.KEYBOARD_MOUSE
	return ActionPrompt.button_name(action, device)


## How wide [method draw_row] comes out.
static func width_of(key: String, words: String) -> float:
	var said: float = _width(words)
	return said if key.is_empty() else _key_width(key) + 4.0 + said


## Draws a keycap (if [param key] isn't empty) and [param words], from [param top].
static func draw_row(on: CanvasItem, box: StyleBox, top: Vector2, key: String,
		words: String) -> void:
	var font: Font = HearthUI.BODY
	var left: float = top.x
	if not key.is_empty():
		var key_wide: float = _key_width(key)
		on.draw_style_box(box, Rect2(left, top.y, key_wide, 12.0))
		on.draw_string(font, Vector2(left + (key_wide - _width(key)) * 0.5, top.y + 9.0), key,
				HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, HearthUI.IVORY)
		left += key_wide + 4.0
	var at: Vector2 = Vector2(left, top.y + 9.0)
	on.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, 3, HearthUI.INK)
	on.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, HearthUI.IVORY)


static func _key_width(key: String) -> float:
	return maxf(12.0, ceilf(_width(key)) + 6.0)


static func _width(words: String) -> float:
	return HearthUI.BODY.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS).x
