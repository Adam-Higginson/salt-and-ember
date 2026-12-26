class_name DialogueBox
extends Control
## The box a proper conversation is read in, at the bottom of the screen: a
## dark sea-teal panel in a riveted brass frame, the speaker's name on a
## little plank at its top-left corner, and their words typed out
## letter by letter, with a soft beep in their own pitch ([TalkingBeeps]).
## When there's a reply to pick, the choices are listed in place of the words.
##
## Display only: it shows what it's told to and knows nothing of what comes
## next. The conversation decides that and reads the buttons.

## Emitted when a line has finished typing out.
signal typed
## Emitted as each letter of a line appears.
signal letter_typed(letter: String)

const FRAME: Texture2D = preload("res://assets/placeholder/hud/tide_slate.svg")
const COAL: Texture2D = preload("res://assets/placeholder/hud/coal.svg")
const AMBER: Color = Color(1.0, 0.74, 0.34)
const CHOICE_COLOR: Color = Color(0.78, 0.8, 0.76)
const SELECTED_COLOR: Color = Color(1.0, 0.96, 0.85)

## The rounded font the words are set in (M PLUS Rounded 1c, SIL Open Font Licence).
const FONT: Font = preload("res://assets/fonts/dialogue_font.tres")
const FONT_SIZE: int = 10

## Seconds the typing waits after a comma, and at the end of a sentence.
const COMMA_PAUSE: float = 0.12
const SENTENCE_PAUSE: float = 0.3

## How tall the box is, and how many choices it then has room for.
const HEIGHT: float = 58.0
## The most choices shown at once: the box grows upwards to fit this many,
## and a longer list scrolls.
const MOST_CHOICES_SHOWN: int = 4
## How tall one choice is.
const CHOICE_HEIGHT: float = 15.0

## How many letters are typed out a second.
@export var letters_per_second: float = 45.0
## How far the "more" arrow bobs, in canvas pixels, and how often a second.
@export var arrow_bob: float = 1.5
@export var arrow_bob_rate: float = 1.4

## Which choice the cursor is on, from 0.
var selected: int:
	get:
		return _selected

var _typing: bool = false
## How many letters are showing, as a fraction so slow speeds still add up.
var _letters: float = 0.0
## Whether the line showing is the last, so the arrow becomes an ember.
var _last: bool = false
## Whether the line showing is waiting to be read (an arrow invites a press).
var _waits: bool = true
## Seconds left of a pause after a letter, before the next appears.
var _pause: float = 0.0
var _selected: int = 0
## Every choice on offer, and the first one in view.
var _options: PackedStringArray = PackedStringArray()
var _first_shown: int = 0
# The line as asked for, its buttons still named by action.
var _line: String = ""
var _time: float = 0.0
var _beeps: TalkingBeeps = null
var _plank: StyleBoxFlat = HearthUI.panel(Color("482c20"), HearthUI.BRASS, 4, 2)
var _wash: StyleBoxFlat = HearthUI.panel(Color("f9b65220"), Color("eab76133"), 4)

@onready var _name: Label = %Name
@onready var _text: RichTextLabel = %Text
@onready var _choices: VBoxContainer = %Choices


func _ready() -> void:
	# Not before now: a box freed before it enters the tree would leave it behind.
	_beeps = TalkingBeeps.new()
	_beeps.name = "TalkingBeeps"
	add_child(_beeps)
	letter_typed.connect(_beeps.on_letter)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# No name until someone speaks: choices offered with nobody speaking (the
	# title's menu) have no name plate.
	_name.hide()
	hide()
	add_to_group(InputGlyphs.USERS)


func _process(delta: float) -> void:
	if not visible:
		return
	_time = 0.0 if GameSettings.steady_hud else _time + delta
	if _typing:
		_type(delta)
	# The arrow bobs and the cursor flickers.
	queue_redraw()


func _draw() -> void:
	_draw_frame()
	if _name.visible:
		_draw_name_plank()
	if _choices.visible:
		_draw_cursor()
	elif not _typing and _waits:
		_draw_arrow()


## Types out [param text] as said by [param person]. With no person, or one
## with no name yet, there's no name (a narrator). [param is_last] says
## nothing follows, so the arrow shows an ember instead. With [param waits]
## false the line isn't waiting to be read (it will go by itself), so there's
## no arrow at all.
func show_line(person: Person, text: String, is_last: bool = false, waits: bool = true) -> void:
	_choices.hide()
	_text.show()
	_show_name(person)
	_beeps.begin_line(person)
	_line = text
	_write_line()
	_text.visible_characters = 0
	_letters = 0.0
	_pause = 0.0
	_last = is_last
	_waits = waits
	_typing = true
	show()
	queue_redraw()


## Renames the buttons in what's on screen, without starting the line again.
func refresh_glyphs() -> void:
	if _choices.visible:
		_fill_choices()
	elif not _line.is_empty():
		var showing: int = _text.visible_characters
		_write_line()
		_text.visible_characters = showing
	queue_redraw()


## Lists [param options] to pick from, the cursor on the first. The box
## grows to fit up to [constant MOST_CHOICES_SHOWN]; a longer list scrolls as
## the cursor moves. The replies are [param person]'s to say (the hero's), so
## the name plate shows their name, or none while they have none (#206).
func show_choices(options: PackedStringArray, person: Person = null) -> void:
	_show_name(person)
	_options = options
	_first_shown = 0
	_typing = false
	_text.hide()
	_choices.show()
	show()
	select(0)


## Moves the cursor to choice [param index], wrapping round at either end,
## and scrolls the list so it's in view.
func select(index: int) -> void:
	if _options.is_empty():
		return
	_selected = posmod(index, _options.size())
	_first_shown = first_shown_for(_selected, _first_shown, shown_count())
	_fill_choices()
	queue_redraw()


## How many choices are in view at once.
func shown_count() -> int:
	return mini(_options.size(), MOST_CHOICES_SHOWN)


## The first choice in view once the cursor is on [param chosen], for a list
## showing [param count] at a time whose first in view was [param first]: it
## only moves as far as it must to keep the cursor in view.
static func first_shown_for(chosen: int, first: int, count: int) -> int:
	if chosen < first:
		return chosen
	if chosen >= first + count:
		return chosen - count + 1
	return first


## The whole of the line showing, without its markup.
func line_text() -> String:
	return _text.get_parsed_text()


## As much of the line as has typed out so far.
func shown_text() -> String:
	var words: String = _text.get_parsed_text()
	return words if _text.visible_characters < 0 else words.left(_text.visible_characters)


## The name on the plate, or "" for a narrator.
func speaker_name() -> String:
	return _name.text if _name.visible else ""


## The choices in view, top to bottom.
func shown_choices() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for child: Node in _choices.get_children():
		texts.append((child as Label).text)
	return texts


## Whether a line is still typing out.
func is_typing() -> bool:
	return _typing


## Shows the rest of the line at once.
func finish_typing() -> void:
	if not _typing:
		return
	_typing = false
	_text.visible_characters = -1
	queue_redraw()
	typed.emit()


## Puts the box away.
func close() -> void:
	_typing = false
	_name.hide()
	hide()


## How long the typing waits after [param letter] before going on, in
## seconds: a beat at a comma and a breath at the end of a sentence, so lines
## read like speech rather than a ticker.
static func pause_after(letter: String) -> float:
	match letter:
		".", "!", "?", "…":
			return SENTENCE_PAUSE
		",", ";", ":":
			return COMMA_PAUSE
	return 0.0


## Turns a line as written into the BBCode a [RichTextLabel] draws:
## [code]*sea-fennel*[/code] becomes amber, and square brackets stay as typed. A
## button's picture ([InputGlyphs]) keeps its own colour.
static func to_bbcode(text: String) -> String:
	var safe: String = text.replace("[", "[lb]")
	for letter: String in safe:
		if InputGlyphs.is_picture(letter):
			safe = safe.replace(letter, "[color=#ffffff]%s[/color]" % letter)
	var stars: RegEx = RegEx.create_from_string("\\*([^*]+)\\*")
	return stars.sub(safe, "[color=#%s]$1[/color]" % AMBER.to_html(false), true)


# Shows the letters that are due, one at a time, each announced for the speaker's
# mouth and their beeps, and stopping for a moment where pause_after says to.
func _type(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		return
	_letters += letters_per_second * delta
	var total: int = _text.get_total_character_count()
	var words: String = _text.get_parsed_text()
	var showing: int = _text.visible_characters
	while showing < mini(int(_letters), total):
		var letter: String = words[showing] if showing < words.length() else ""
		showing += 1
		letter_typed.emit(letter)
		_pause = pause_after(letter) if showing < total else 0.0
		if _pause > 0.0:
			_letters = float(showing)
			break
	_text.visible_characters = showing
	if showing >= total:
		finish_typing()


func _draw_frame() -> void:
	draw_texture_rect(FRAME, Rect2(Vector2.ZERO, size), false)


func _draw_name_plank() -> void:
	var width: float = _name.size.x + 16.0
	var plank: Rect2 = Rect2(10, -9, width, 14)
	draw_style_box(_plank, plank)
	for x: float in [plank.position.x + 4, plank.end.x - 4]:
		draw_circle(Vector2(x, -2), 1.0, HearthUI.BRASS, true, -1, true)
		draw_circle(Vector2(x - 0.2, -2.3), 0.4, HearthUI.IVORY, true, -1, true)


func _chevron(at: Vector2, direction: float) -> void:
	var side: float = -1.6 * direction
	draw_polyline(PackedVector2Array([at + Vector2(-2.6, side), at + Vector2(0, -side),
			at + Vector2(2.6, side)]), AMBER, 1.1, true)


func _draw_arrow() -> void:
	var at: Vector2 = Vector2(size.x - 12, size.y - 9)
	if _last:
		HearthUI.ember(self, at, 1.5)
	else:
		at.y += sin(_time * arrow_bob_rate * TAU) * arrow_bob
		_chevron(at, 1)


func _draw_cursor() -> void:
	var row: int = _selected - _first_shown
	if row < 0 or row >= _choices.get_child_count():
		return
	var label: Control = _choices.get_child(row) as Control
	var middle: float = _choices.position.y + label.get_rect().get_center().y
	var wash: Rect2 = Rect2(10, middle - label.size.y * 0.5, size.x - 30, label.size.y)
	draw_style_box(_wash, wash)
	var height: float = 10.0 + 0.5 * sin(_time * 5.0)
	draw_texture_rect(COAL, Rect2(14, middle - height * 0.5, 8, height), false)
	if _first_shown > 0:
		_chevron(Vector2(size.x - 12, 10), -1)
	if _first_shown + shown_count() < _options.size():
		_chevron(Vector2(size.x - 12, size.y - 10), 1)


# The name plate for [param person]: their name, or no plate for nobody or
# someone with no name yet.
func _show_name(person: Person) -> void:
	_name.visible = person != null and not person.display_name.is_empty()
	if _name.visible:
		_name.text = person.display_name
		var wide: float = FONT.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT,
				-1, FONT_SIZE).x
		_name.size.x = minf(size.x - 36, ceilf(wide) + 2)


# Puts the line in the box, which grows to fit the whole of it.
func _write_line() -> void:
	_text.text = to_bbcode(InputGlyphs.fill(_line))
	# Reserve the whole line before typing so the frame never jumps mid-word.
	_text.visible_characters = -1
	_set_height(maxf(HEIGHT, _text.get_content_height() + 15.0))
	_text.offset_bottom = size.y - 6.0


# Shows the choices in view, the chosen one brightest.
func _fill_choices() -> void:
	for child: Node in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	var tall: float = 0.0
	for i: int in range(_first_shown, _first_shown + shown_count()):
		var label: Label = Label.new()
		label.text = InputGlyphs.fill(_options[i])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var measured: Vector2 = FONT.get_multiline_string_size(label.text,
				HORIZONTAL_ALIGNMENT_LEFT, _choices.size.x, FONT_SIZE)
		label.custom_minimum_size.y = maxf(CHOICE_HEIGHT, ceilf(measured.y) + 2)
		tall += label.custom_minimum_size.y
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", FONT_SIZE)
		label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.9))
		label.add_theme_color_override("font_color",
				SELECTED_COLOR if i == _selected else CHOICE_COLOR)
		_choices.add_child(label)
	_set_height(maxf(HEIGHT, tall + 13.0))
	_choices.offset_bottom = size.y - 7


# Makes the box [param tall], growing upwards from its bottom edge.
func _set_height(tall: float) -> void:
	offset_top = offset_bottom - tall
