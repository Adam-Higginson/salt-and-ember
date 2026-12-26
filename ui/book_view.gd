class_name BookView
extends Control
## The open book you read in (#145). Play pauses, the world dims, and the
## book lies open across the screen: two pages of painted paper in a leather
## cover, the words in ink. Left and right turn the pages; Interact (or
## Cancel) closes it. The handwritten journal is held up in the reader's hands
## instead, and Jump (or the mouse wheel) leans in to read it close (#720).
##
## Display only: which pages are open is a [BookReading]'s business. Props
## open a book with [method open], finding this view through its group.

## Emitted when a book is opened.
signal opened(book: Book)
## Emitted when the book is closed.
signal closed(book: Book)
## Emitted when a page is turned, forward or back.
signal page_turned

const HeldJournal = preload("res://scripts/reading/held_journal.gd")
const LOWER_SECONDS: float = 0.39
## The group the view is in, so a prop can find it.
const GROUP: StringName = &"book_view"
## What can show a map, each with a [code]has_map() -> bool[/code].
const MAPS: StringName = &"map_openers"
## The old-book face the words are set in (IM Fell English, SIL Open Font
## Licence), cut from the Fell types of the 1670s.
const FONT: Font = preload("res://assets/fonts/book_font.tres")
const HAND: Font = preload("res://assets/fonts/Kalam-Regular.ttf")
const HAND_SIZES: Array[int] = [12, 11]
## The sizes the words of a page may be set at, largest first: a page too full
## for one is set at the next.
const BODY_SIZES: Array[int] = [11, 10, 9]
const HEADING_SIZE: int = 15
const NUMBER_SIZE: int = 8
## The space between one paragraph and the next, and under the heading.
const LINE_GAP: int = 4
## Where the words go on each page: the space between the page's ink rules.
const TEXT_SIZE: Vector2 = Vector2(148, 164)
## Ink, and the red-brown the headings are picked out in, as old books did.
const INK: Color = Color(0.22, 0.13, 0.07)
const RUBRIC: Color = Color(0.48, 0.14, 0.08)
## The dark edge round the prompt's letters, so it still reads over the
## paper when the reader leans in close.
const PROMPT_EDGE: Color = Color(0.13, 0.08, 0.05, 0.9)

## The page sounds (Kenney's RPG Audio, CC0), each at the volume that sits it
## level with the conversation's clicks.
const OPEN_SOUND: AudioStream = preload("res://assets/audio/ui/bookOpen.ogg")
const OPEN_DB: float = 2.0
const CLOSE_SOUND: AudioStream = preload("res://assets/audio/ui/bookClose.ogg")
const CLOSE_DB: float = -14.0
const FLIP_SOUNDS: Array[AudioStream] = [
	preload("res://assets/audio/ui/bookFlip2.ogg"),
	preload("res://assets/audio/ui/bookFlip3.ogg"),
]
const FLIP_DB: Array[float] = [5.0, 0.0]

## How long the book takes to come up and go away, in seconds.
@export var fade_seconds: float = 0.25

## What's open now, or null when no book is.
var reading: BookReading:
	get:
		return _reading

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _physical: HeldJournal
var _scan: TextureRect
var _lowering: HeldJournal
var _reading: BookReading = null
var _player: Player3D = null
## The frame the book opened on: the press that opened it mustn't close it.
var _opened_frame: int = -1
var _tween: Tween = null
var _last_flip: int = -1
## The page-turning directions being held now.
var _held: Dictionary[StringName, bool] = {}

@onready var _spread: Control = $Spread
@onready var _left_heading: Label = %LeftHeading
@onready var _left_lines: VBoxContainer = %LeftLines
@onready var _left_picture: TextureRect = %LeftPicture
@onready var _left_number: Label = %LeftNumber
@onready var _right_heading: Label = %RightHeading
@onready var _right_lines: VBoxContainer = %RightLines
@onready var _right_picture: TextureRect = %RightPicture
@onready var _right_number: Label = %RightNumber
@onready var _prompt: Label = %Prompt
@onready var _sound: AudioStreamPlayer = %Sound


func _ready() -> void:
	InputGlyphs.smooth(self)
	add_to_group(GROUP)
	add_to_group(InputGlyphs.USERS)
	_scan = TextureRect.new()
	_scan.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_scan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scan)
	_scan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scan.offset_top = 4
	_scan.offset_bottom = -28
	_scan.draw.connect(_draw_scan_ticks)
	_scan.hide()
	Seeding.apply(_rng, self, &"book_view")
	_prompt.add_theme_color_override(&"font_outline_color", PROMPT_EDGE)
	_prompt.add_theme_constant_override(&"outline_size", 3)
	for heading: Label in [_left_heading, _right_heading]:
		heading.add_theme_font_override("font", FONT)
		heading.add_theme_font_size_override("font_size", HEADING_SIZE)
		heading.add_theme_color_override("font_color", RUBRIC)
	for number: Label in [_left_number, _right_number]:
		number.add_theme_font_override("font", FONT)
		number.add_theme_font_size_override("font_size", NUMBER_SIZE)
		number.add_theme_color_override("font_color", INK)
	hide()


func refresh_glyphs() -> void:
	_refresh_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or not InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		return
	# The press that opened the book mustn't close it again.
	if Engine.get_process_frames() == _opened_frame:
		return
	if ViewButton.is_raw(event):
		return
	# Holding the pad's View from the journal goes to the map, where there is one.
	if ViewButton.is_hold(event) and event.is_pressed() and _reading.book.title == "Journal":
		if _has_map():
			get_viewport().set_input_as_handled()
			close()
			# The map won't open until the book is off the screen.
			visibility_changed.connect(ViewButton.send_hold, CONNECT_ONE_SHOT)
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel") \
			or event.is_action_pressed("menu_back") \
			or (_reading.book.title == "Journal" and event.is_action_pressed("journal")):
		get_viewport().set_input_as_handled()
		close()
	elif _physical != null and (event.is_action_pressed("jump")
			or event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out")):
		get_viewport().set_input_as_handled()
		# The wheel leans one way each; Jump goes whichever way it isn't.
		var closer: bool = event.is_action_pressed("zoom_in") if not event.is_action_pressed(
				"jump") else not is_closer()
		if closer:
			lean_closer()
		else:
			lean_back()
	elif event.is_action_pressed(&"journal_recipes"):
		get_viewport().set_input_as_handled()
		flip_section()
	elif event is InputEventJoypadButton and (event.is_action_pressed(&"page_previous")
			or event.is_action_pressed(&"page_next")):
		get_viewport().set_input_as_handled()
		_turn_page(1 if event.is_action_pressed(&"page_next") else -1)
	elif _newly_pushed(event, &"move_right") or _newly_pushed(event, &"ui_right"):
		get_viewport().set_input_as_handled()
		_read_across(1)
	elif _newly_pushed(event, &"move_left") or _newly_pushed(event, &"ui_left"):
		get_viewport().set_input_as_handled()
		_read_across(-1)
	else:
		# Up and down only look close up, but their letting go always counts,
		# or one held while leaning back would stay held.
		var row: int = 0
		if _newly_pushed(event, &"move_up") or _newly_pushed(event, &"ui_up"):
			row = 1
		elif _newly_pushed(event, &"move_down") or _newly_pushed(event, &"ui_down"):
			row = -1
		if row != 0 and is_closer():
			get_viewport().set_input_as_handled()
			_physical.look(_physical.close_page(), row)


## The world's book view, looked for from [param from], or null if there's
## none.
static func find(from: Node) -> BookView:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_tree().get_first_node_in_group(GROUP) as BookView


## Opens [param book] at its first pages for [param player], whose controls
## are off until it's closed. Returns whether it opened: not while another
## book is open.
func open(book: Book, player: Player3D = null) -> bool:
	if is_open() or book == null:
		return false
	if visibility_changed.is_connected(ViewButton.send_hold):
		visibility_changed.disconnect(ViewButton.send_hold)
	_reading = BookReading.new(book)
	if is_instance_valid(_lowering):
		_lowering.hide()
		_lowering.queue_free()
	_prompt.show()
	_player = player
	if is_instance_valid(_player):
		_player.controls_enabled = false
	_opened_frame = Engine.get_process_frames()
	_spread.visible = true
	if is_instance_valid(_player) and is_instance_valid(_player.camera_rig) \
			and _reading.left_page() != null and _reading.left_page().handwritten \
			and _player.camera_rig.held_shot() == null:
		_physical = HeldJournal.new()
		add_child(_physical)
		move_child(_physical, _prompt.get_index())
		_physical.present(_player)
		_spread.visible = false
	_held.clear()
	_show_pages()
	_note_recipes()
	_refresh_prompt()
	_play(OPEN_SOUND, OPEN_DB)
	modulate.a = 0.0
	show()
	_fade_to(1.0)
	opened.emit(book)
	return true


## Closes the book and gives the player their controls back.
func close() -> void:
	if not is_open():
		return
	var book: Book = _reading.book
	var lowering: bool = _physical != null
	if _physical != null:
		_prompt.hide()
		_lowering = _physical
		_lowering.lower(LOWER_SECONDS)
		_physical = null
	_reading = null
	if is_instance_valid(_player):
		_player.controls_enabled = true
	_player = null
	_play(CLOSE_SOUND, CLOSE_DB)
	if lowering:
		if _tween != null:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_interval(LOWER_SECONDS * 0.5)
		_tween.tween_property(self, "modulate:a", 0.0, LOWER_SECONDS * 0.5)
		_tween.tween_callback(hide)
	else:
		_fade_to(0.0).tween_callback(hide)
	closed.emit(book)


func is_open() -> bool:
	return _reading != null


## Whether the held journal is open and leant in close to read.
func is_closer() -> bool:
	return is_open() and _physical != null and _physical.is_closer()


## Leans in to the left page of the held journal. Returns whether it did: not
## for a printed book, or when already close.
func lean_closer() -> bool:
	if not is_open() or _physical == null or _physical.is_closer():
		return false
	_physical.lean(true, -1)
	_refresh_prompt()
	return true


## Holds the journal back at arm's length. Returns whether it moved.
func lean_back() -> bool:
	if not is_closer():
		return false
	_physical.lean(false)
	_refresh_prompt()
	return true


## Which page the close view is on, -1 the left or 1 the right; 0 when not
## leant in.
func close_page() -> int:
	return _physical.close_page() if is_closer() else 0


## Whether the close view is at the top of its page (1) or the foot (-1); 0
## when not leant in.
func close_row() -> int:
	return _physical.close_row() if is_closer() else 0


## Turns to the next two pages. Returns whether it turned.
func turn_forward() -> bool:
	return is_open() and _turned(_reading.turn_forward())


## Turns back two pages. Returns whether it turned.
func turn_back() -> bool:
	return is_open() and _turned(_reading.turn_back())


## Jumps from anywhere in the story to the recipes, or back again, to the top of the left
## page if leant in. Returns whether it did: not in a book without both.
func flip_section() -> bool:
	if not is_open() or not _turned(_reading.flip_section()):
		return false
	if is_closer():
		_physical.look(-1, 1)
	return true


## Turns to the Recipes section, unless the book is open there already.
func show_recipes() -> void:
	if is_open() and not _reading.in_recipes():
		flip_section()


# Once the journal has been open at your recipes, the way there needs no more telling.
func _note_recipes() -> void:
	if _reading != null and _reading.book.title == "Journal" and _reading.in_recipes():
		Game.dialogue.set_flag(JournalNews.LEARNT)


# Whether holding the pad's View would open a map from here.
func _has_map() -> bool:
	for node: Node in get_tree().get_nodes_in_group(MAPS):
		if node.call(&"has_map"):
			return true
	return false


## The words showing on the open pages, headings first, for tests.
func shown_text() -> PackedStringArray:
	var text: PackedStringArray = PackedStringArray()
	if not is_open():
		return text
	_append_shown(text, _left_heading, _left_lines)
	_append_shown(text, _right_heading, _right_lines)
	return text


## The size [param page]'s words are set at: the largest of [constant
## BODY_SIZES] they fit the page at, or the smallest if none fits.
static func body_size_for(page: BookPage) -> int:
	var sizes: Array[int] = HAND_SIZES if page.handwritten else BODY_SIZES
	for choice: int in sizes:
		if page_height(page, choice) <= TEXT_SIZE.y:
			return choice
	return sizes[-1]


## How tall [param page] stands with its words at [param body_size].
static func page_height(page: BookPage, body_size: int) -> float:
	var width: float = TEXT_SIZE.x
	var height: float = 0.0
	var font: Font = HAND if page.handwritten else FONT
	if not page.heading.is_empty():
		height += font.get_multiline_string_size(page.heading, HORIZONTAL_ALIGNMENT_CENTER,
				width, HEADING_SIZE).y + LINE_GAP
	for line: String in page.lines:
		height += font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, width,
				body_size).y + LINE_GAP
	if page.picture != null:
		height += page.picture.get_height() + LINE_GAP
	return height


## Whether [param page] fits its paper at the smallest size.
static func fits(page: BookPage) -> bool:
	return page_height(page, HAND_SIZES[-1] if page.handwritten else BODY_SIZES[-1]) <= TEXT_SIZE.y


# Close up, left and right go to the other page before they turn one.
func _read_across(way: int) -> void:
	if not is_closer():
		if way > 0:
			turn_forward()
		else:
			turn_back()
	elif _physical.close_page() != way:
		_physical.look(way, 1)
	elif (turn_forward() if way > 0 else turn_back()):
		_physical.look(-way, 1)


# A bumper turns the whole page, to the top of its left leaf if leant in.
func _turn_page(way: int) -> void:
	if (turn_forward() if way > 0 else turn_back()) and is_closer():
		_physical.look(-1, 1)


# Whether [param event] pushes [param action] from let go to held. A stick
# held over sends a stream of events; only the first of them turns a page.
func _newly_pushed(event: InputEvent, action: StringName) -> bool:
	if event.is_action_released(action):
		_held.erase(action)
		return false
	if not event.is_action_pressed(action) or _held.has(action):
		return false
	_held[action] = true
	return true


func _turned(did_turn: bool) -> bool:
	if not did_turn:
		return false
	_show_pages()
	_note_recipes()
	_refresh_prompt()
	# Never the same rustle twice running.
	var flip: int = _rng.randi() % FLIP_SOUNDS.size()
	if flip == _last_flip:
		flip = (flip + 1) % FLIP_SOUNDS.size()
	_last_flip = flip
	_play(FLIP_SOUNDS[flip], FLIP_DB[flip])
	page_turned.emit()
	return true


func _draw_scan_ticks() -> void:
	if _reading == null or _scan.texture == null:
		return
	var full: Vector2 = _scan.texture.get_size()
	var factor: float = minf(_scan.size.x / full.x, _scan.size.y / full.y)
	var corner: Vector2 = (_scan.size - full * factor) * 0.5
	for page: BookPage in [_reading.left_page(), _reading.right_page()]:
		if page != null and page.illustration != null:
			HeldJournal.Leaf.draw_ticks(_scan, page, corner + page.illustration.region.position * factor, factor)


func _show_pages() -> void:
	if _physical != null:
		_physical.show_spread(_reading)
	var left: BookPage = _reading.left_page()
	_scan.visible = _physical == null and left != null and left.illustration != null
	_scan.texture = left.illustration.atlas if _scan.visible else null
	_scan.queue_redraw()
	_spread.visible = _physical == null and not _scan.visible
	var left_number: int = _reading.left_index + 1
	_show_page(_reading.left_page(), _left_heading, _left_lines, _left_picture)
	_show_page(_reading.right_page(), _right_heading, _right_lines, _right_picture)
	_left_number.text = str(left_number) if _reading.left_page() != null else ""
	_right_number.text = str(left_number + 1) if _reading.right_page() != null else ""


func _show_page(page: BookPage, heading: Label, lines: VBoxContainer,
		picture: TextureRect) -> void:
	for child: Node in lines.get_children():
		lines.remove_child(child)
		child.queue_free()
	heading.visible = page != null and not page.heading.is_empty()
	picture.visible = page != null and page.picture != null
	if page == null:
		return
	var font: Font = HAND if page.handwritten else FONT
	heading.add_theme_font_override("font", font)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if page.handwritten \
			else HORIZONTAL_ALIGNMENT_CENTER
	heading.text = page.heading
	picture.texture = page.picture
	var body_size: int = body_size_for(page)
	for text: String in page.lines:
		var line: Label = Label.new()
		line.text = text
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(1, 0)
		line.add_theme_font_override("font", font)
		line.add_theme_font_size_override("font_size", body_size)
		line.add_theme_color_override("font_color", INK)
		lines.add_child(line)


func _append_shown(text: PackedStringArray, heading: Label, lines: VBoxContainer) -> void:
	if heading.visible:
		text.append(heading.text)
	for child: Node in lines.get_children():
		var line: Label = child as Label
		if line != null and not line.is_queued_for_deletion():
			text.append(line.text)


func _refresh_prompt() -> void:
	if not is_node_ready():
		return
	var stick: String = "Stick"
	if _physical == null or not _physical.is_closer():
		stick = "%s/%s" % [InputGlyphs.name_on(&"page_previous", InputGlyphs.device()),
				InputGlyphs.name_on(&"page_next", InputGlyphs.device())]
	var turn: String = stick if InputGlyphs.on_pad() else "%s/%s" % [
			InputGlyphs.name_on(&"move_left", InputGlyphs.device()),
			InputGlyphs.name_on(&"move_right", InputGlyphs.device())]
	var action: StringName = &"journal" if _reading != null \
			and _reading.book.title == "Journal" else &"interact"
	var close: String = "%s Close" % InputGlyphs.name_on(action, InputGlyphs.device())
	if action == &"journal" and InputGlyphs.on_pad() and _has_map():
		close = "hold %s Map      %s" % [
				InputGlyphs.name_on(&"local_map", InputGlyphs.device()), close]
	if _reading != null and _reading.has_recipes() and _reading.book.recipes_at > 0:
		var section: String = "Voyage" if _reading.in_recipes() else "Recipes"
		# Until you've been to your recipes, the button for them says so.
		if section == "Recipes" and _reading.book.title == "Journal" \
				and not Game.dialogue.is_set(JournalNews.LEARNT):
			section = "← Your new recipes"
		close = "%s %s      %s" % [
				InputGlyphs.name_on(&"journal_recipes", InputGlyphs.device()), section, close]
	if _physical == null:
		_prompt.text = "%s Turn the page      %s" % [turn, close]
		return
	var lean: String = InputGlyphs.name_on(&"jump", InputGlyphs.device())
	if not _physical.is_closer():
		_prompt.text = "%s Turn the page      %s Look closer      %s" % [turn, lean, close]
		return
	if not InputGlyphs.on_pad():
		turn = "/".join([InputGlyphs.name_on(&"move_up", InputGlyphs.device()),
				InputGlyphs.name_on(&"move_left", InputGlyphs.device()),
				InputGlyphs.name_on(&"move_down", InputGlyphs.device()),
				InputGlyphs.name_on(&"move_right", InputGlyphs.device())])
	_prompt.text = "%s Read on      %s Hold it back      %s" % [turn, lean, close]


func _play(sound: AudioStream, volume_db: float) -> void:
	_sound.stream = sound
	_sound.volume_db = volume_db
	_sound.play()


func _fade_to(alpha: float) -> Tween:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", alpha, fade_seconds)
	return _tween
