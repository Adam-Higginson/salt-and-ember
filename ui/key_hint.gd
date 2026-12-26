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
## The letter size a button's picture is drawn at in a keycap.
const PICTURE: int = 11
const FADE: float = 4.0
## How long the keycap stands out when the moment comes, in seconds, and how much bigger.
const POP_SECONDS: float = 0.18
const POP: float = 0.35

var _words: String = ""
var _action: StringName = &""
var _cap: StyleBoxFlat = cap()
var _urgent: bool = false
var _was_urgent: bool = false
var _pop: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0


## What it would say now, or "" for nothing.
func wanted() -> String:
	_urgent = false
	var talk: Conversation = Conversation.find(self)
	if talk != null and talk.is_active():
		return ""
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var words: String = node.call(&"hud_hint")
		if not words.is_empty():
			_action = node.call(&"hud_hint_action") \
					if node.has_method(&"hud_hint_action") else &""
			_urgent = node.has_method(&"hud_hint_urgent") and node.call(&"hud_hint_urgent")
			return words
	return ""


func _process(delta: float) -> void:
	var now: String = wanted()
	# It keeps its words while it fades.
	_words = _words if now.is_empty() else now
	_pop = POP_SECONDS if _urgent and not _was_urgent else maxf(0.0, _pop - delta)
	_was_urgent = _urgent
	modulate.a = move_toward(modulate.a, 0.0 if now.is_empty() else 1.0, delta * FADE)
	queue_redraw()


func _draw() -> void:
	if _words.is_empty() or modulate.a <= 0.0:
		return
	var key: String = key_of(_action)
	var top: Vector2 = Vector2((size.x - width_of(key, _words)) * 0.5, 0.0)
	var round_key: bool = InputGlyphs.is_face(_action)
	if _pop <= 0.0 or key.is_empty():
		draw_row(self, _cap, top, key, _words, round_key)
		return
	var swell: float = 1.0 + POP * _pop / POP_SECONDS
	var key_wide: float = _key_width(key)
	draw_row(self, _cap, top + Vector2(key_wide + 4.0, 0.0), "", _words)
	draw_set_transform((top + Vector2(key_wide * 0.5, 6.0)) * (1.0 - swell), 0.0,
			Vector2.ONE * swell)
	draw_row(self, _cap, top, key, "", round_key)
	draw_set_transform(Vector2.ZERO)


static func cap() -> StyleBoxFlat:
	return HearthUI.panel(HearthUI.INK, HearthUI.BRASS, 3, 1)


## What the keycap for [param action] reads on whatever was last used, or "" for no action.
static func key_of(action: StringName) -> String:
	return "" if action.is_empty() else InputGlyphs.name_of(action)


## How wide [method draw_row] comes out.
static func width_of(key: String, words: String) -> float:
	var said: float = _width(words)
	return said if key.is_empty() else _key_width(key) + 4.0 + said


## Draws a keycap (if [param key] isn't empty) and [param words], from [param top].
static func draw_row(on: CanvasItem, box: StyleBox, top: Vector2, key: String,
		words: String, round_key: bool = false) -> void:
	var font: Font = HearthUI.BODY
	var left: float = top.x
	if not key.is_empty():
		var key_wide: float = _key_width(key)
		# A pad's face buttons are round, in their colours, as the corner draws them.
		on.draw_style_box(HearthUI.panel(HearthUI.INK, HearthUI.BRASS, 6, 1) if round_key else box,
				Rect2(left, top.y, key_wide, 12.0))
		var letters: int = _key_letters(key)
		on.draw_string(font, Vector2(left + (key_wide - _width(key, letters)) * 0.5,
				top.y + (10.0 if InputGlyphs.is_picture(key) else 9.0)), key,
				HORIZONTAL_ALIGNMENT_LEFT, -1, letters, InputGlyphs.key_colour(key))
		left += key_wide + 4.0
	var at: Vector2 = Vector2(left, top.y + 9.0)
	on.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, 3, HearthUI.INK)
	on.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, WORDS, HearthUI.IVORY)


static func _key_width(key: String) -> float:
	return maxf(12.0, ceilf(_width(key, _key_letters(key))) + 6.0)


static func _key_letters(key: String) -> int:
	return PICTURE if InputGlyphs.is_picture(key) else WORDS


static func _width(words: String, letters: int = WORDS) -> float:
	return HearthUI.BODY.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
