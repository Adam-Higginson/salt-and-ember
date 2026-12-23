class_name ObjectiveSlip
extends Control
## What to do next, on a slip of the journal's paper tucked into the right side
## of the screen: the quest's title underlined by hand, and a pencilled box to
## tick beside each thing to do. It stays while you explore. What you have done
## is ticked where you can see it, then the slip is pulled away and the next one
## slides in.
##
## Display only: it is handed a [QuestNote]. Its time only runs while it can be
## seen, so a tick isn't missed behind a conversation. Measurements are in the
## HUD's 480 by 270 design space.

## Cut from the journal by tools/textures/cut_objective_slip.py, four pixels to
## one of the HUD's.
const PAPER: Texture2D = preload("res://assets/journal/objective_slip.png")
const PAPER_SCALE: float = 4.0
## How much of the paper's top and bottom keeps its shape as the slip grows.
const PAPER_END: float = 12.0
const HAND: Font = preload("res://assets/fonts/Kalam-Regular.ttf")
const RUSTLE: AudioStream = preload("res://assets/audio/ui/bookFlip3.ogg")
const RUSTLE_DB: float = -12.0
const PENCIL: Color = Color("1f7a4d")
## Under the longest the action prompt gets, and how far in from the right.
const TOP: float = 72.0
const WIDTH: float = 112.0
## How much more paper there is past the edge of the screen.
const TUCKED: float = 10.0
const TILT: float = -0.018
const MARGIN: Vector2 = Vector2(11, 5)
const TITLE_SIZE: int = 10
const WORDS_SIZE: int = 8
## The handwriting's own lines are far apart, for a book.
const LEADING: float = -3.5
const BOX: float = 5.5
const BOX_GAP: float = 4.5
const PICTURE: Vector2 = Vector2(19, 12)
const STEP_GAP: float = 1.5
const TICK_SECONDS: float = 0.35
## How long a finished slip stays to be seen, and how long one takes to slide.
const HOLD_SECONDS: float = 1.3
const SLIDE_SECONDS: float = 0.4

## The note on the slip now, or null.
var note: QuestNote:
	get:
		return _now

var _icons: ItemIcons = null
var _now: QuestNote = null
var _next: QuestNote = null
var _changing: bool = false
var _seen: bool = false
var _hold: float = 0.0
## How far in the slip is, from 0 (off the screen) to 1.
var _in: float = 0.0
## How much of each tick has been drawn, from 0 to 1.
var _ticks: Array[float] = []
var _rustle: AudioStreamPlayer


func _ready() -> void:
	name = "ObjectiveSlip"
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -WIDTH
	offset_top = TOP
	offset_right = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_to_group(&"interface_preferences")
	_rustle = HearthUI.voice(self, RUSTLE)
	_rustle.volume_db = RUSTLE_DB
	hide()


# Whatever pauses the game takes the screen, and step stops being called.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()


## Takes its pictures of items from [param icons], the toolbar's own.
func setup(icons: ItemIcons) -> void:
	_icons = icons
	_icons.icon_made.connect(func(_key: String) -> void: queue_redraw())


func refresh_interface() -> void:
	queue_redraw()


## Shows [param next] (null for nothing). [param finished] ticks off what the
## slip says now before it goes. [param at_once] is for a voyage just loaded:
## nothing has just been done, so nothing is ticked off.
func show_note(next: QuestNote, finished: bool = false, at_once: bool = false) -> void:
	if at_once or _now == null:
		_put_up(next)
		return
	if _changing:
		_next = next
		return
	# First, so a flag that changes nothing here can't start the slide again.
	if _now.is_same(next):
		_now = next
		queue_redraw()
		return
	if not _seen:
		_put_up(next)
		return
	if finished:
		for step_now: QuestNote.Step in _now.steps:
			step_now.done = true
	_next = next
	_changing = true
	_hold = HOLD_SECONDS if finished else 0.0


## Called every frame, with whether the player is free to see it.
func step(can_show: bool, delta: float) -> void:
	visible = can_show and _now != null
	if not visible:
		return
	var pace: float = INF if GameSettings.steady_hud else delta
	if _changing and _draw_ticks(pace):
		_hold -= delta
		if _hold <= 0.0:
			_slide(0.0, pace)
			if _in <= 0.0:
				_put_up(_next)
	elif not _changing:
		if _in <= 0.0:
			_rustle.play()
		_slide(1.0, pace)
		if _in >= 1.0:
			_seen = true
			_draw_ticks(pace)


# Starts a slip off the screen. What was ticked before it came is ticked already.
func _put_up(next: QuestNote) -> void:
	_now = next
	_next = null
	_changing = false
	_seen = false
	_in = 0.0
	_ticks.clear()
	if _now != null:
		for each: QuestNote.Step in _now.steps:
			_ticks.append(1.0 if each.done else 0.0)
	queue_redraw()


func _slide(to: float, pace: float) -> void:
	if _in != to:
		_in = move_toward(_in, to, pace / SLIDE_SECONDS)
		queue_redraw()


# Draws the ticks still to be made. True once they all are.
func _draw_ticks(pace: float) -> bool:
	var all_made: bool = true
	for i: int in _ticks.size():
		if _now.steps[i].done and _ticks[i] < 1.0:
			_ticks[i] = move_toward(_ticks[i], 1.0, pace / TICK_SECONDS)
			all_made = all_made and _ticks[i] >= 1.0
			queue_redraw()
	return all_made


## How tall the slip is for [param shown].
static func height_for(shown: QuestNote) -> float:
	var tall: float = MARGIN.y * 2.0 + _title_height(shown) + 3.0
	for each: QuestNote.Step in shown.steps:
		tall += _step_height(each) + STEP_GAP
	return tall - STEP_GAP


static func _title_height(shown: QuestNote) -> float:
	return _written(shown.title, TITLE_SIZE, WIDTH - MARGIN.x * 2.0).get_size().y


# The words wrapped to a width, with the lines as close as on the journal's page.
static func _written(words: String, letters: int, wide: float) -> TextParagraph:
	var lines: TextParagraph = TextParagraph.new()
	lines.width = wide
	lines.line_spacing = LEADING
	lines.add_string(words, HAND, letters)
	return lines


static func _words_width(each: QuestNote.Step) -> float:
	var room: float = WIDTH - MARGIN.x - 6.0 - BOX - BOX_GAP
	return room if each.picture == null and each.item == null else room - PICTURE.x - 2.0


static func _step_height(each: QuestNote.Step) -> float:
	return _written(each.words, WORDS_SIZE, _words_width(each)).get_size().y


func _draw() -> void:
	if _now == null:
		return
	var tall: float = height_for(_now)
	# It eases in, and turns about the end tucked behind the screen's edge.
	var away: float = (1.0 - smoothstep(0.0, 1.0, _in)) * (WIDTH + TUCKED)
	draw_set_transform(Vector2(WIDTH + away, tall * 0.5), TILT)
	var corner: Vector2 = Vector2(-WIDTH, -tall * 0.5)
	_draw_paper(Rect2(corner + Vector2(1.5, 2.5), Vector2(WIDTH + TUCKED, tall)),
			Color(0.06, 0.03, 0.04, 0.3))
	_draw_paper(Rect2(corner, Vector2(WIDTH + TUCKED, tall)), Color.WHITE)
	var ink: Color = HearthUI.INK if GameSettings.high_contrast else BookView.INK
	var at: Vector2 = corner + MARGIN
	var title_tall: float = _title_height(_now)
	_written(_now.title, TITLE_SIZE, WIDTH - MARGIN.x * 2.0).draw(get_canvas_item(), at, ink)
	var under: float = minf(HAND.get_string_size(_now.title, HORIZONTAL_ALIGNMENT_LEFT, -1,
			TITLE_SIZE).x + 4.0, WIDTH - MARGIN.x * 2.0)
	at.y += title_tall
	draw_polyline(PackedVector2Array([at + Vector2(-2, -0.6), at + Vector2(under * 0.45, -1.3),
			at + Vector2(under, -1.0)]), Color(ink, 0.75), 0.6, true)
	at.y += 3.0
	for i: int in _now.steps.size():
		_draw_step(_now.steps[i], _ticks[i], at, ink)
		at.y += _step_height(_now.steps[i]) + STEP_GAP


# The ends keep their shape and the middle stretches, so any height will do.
func _draw_paper(box: Rect2, tint: Color) -> void:
	var sheet: Vector2 = PAPER.get_size()
	var end: float = minf(PAPER_END, box.size.y * 0.5)
	var cut: float = end * PAPER_SCALE
	var wide: float = minf(box.size.x * PAPER_SCALE, sheet.x)
	draw_texture_rect_region(PAPER, Rect2(box.position, Vector2(box.size.x, end)),
			Rect2(0, 0, wide, cut), tint)
	draw_texture_rect_region(PAPER, Rect2(box.position + Vector2(0, end),
			Vector2(box.size.x, box.size.y - end * 2.0)),
			Rect2(0, cut, wide, sheet.y - cut * 2.0), tint)
	draw_texture_rect_region(PAPER, Rect2(box.position + Vector2(0, box.size.y - end),
			Vector2(box.size.x, end)), Rect2(0, sheet.y - cut, wide, cut), tint)


func _draw_step(each: QuestNote.Step, ticked: float, at: Vector2, ink: Color) -> void:
	var line: float = HAND.get_height(WORDS_SIZE)
	var box: Vector2 = at + Vector2(0, (line - BOX) * 0.5)
	# Drawn by hand: the corners don't quite meet.
	draw_polyline(PackedVector2Array([box + Vector2(0.3, -0.3), box + Vector2(BOX, 0.2),
			box + Vector2(BOX - 0.3, BOX), box + Vector2(0, BOX - 0.3), box + Vector2(0.1, 0.4)]),
			Color(ink, 0.85), 0.6, true)
	var faded: Color = Color(ink, lerpf(1.0, 0.5, ticked))
	_written(each.words, WORDS_SIZE, _words_width(each)).draw(get_canvas_item(),
			at + Vector2(BOX + BOX_GAP, 0.0), faded)
	var picture: Texture2D = each.picture
	if picture == null and each.item != null and _icons != null:
		picture = _icons.icon_for_item(ItemInstance.new(each.item))
	if picture != null:
		var shape: Vector2 = picture.get_size()
		shape *= minf(PICTURE.x / shape.x, PICTURE.y / shape.y)
		var middle: Vector2 = Vector2(at.x + WIDTH - MARGIN.x - 5.0 - PICTURE.x * 0.5,
				at.y + _step_height(each) * 0.5)
		draw_texture_rect(picture, Rect2(middle - shape * 0.5, shape), false,
				Color(1, 1, 1, faded.a))
	if ticked > 0.0:
		_draw_tick(box, ticked)


# A quick down stroke, then a long one up and out of the box.
func _draw_tick(box: Vector2, drawn: float) -> void:
	var from: Vector2 = box + Vector2(0.6, 2.6)
	var foot: Vector2 = box + Vector2(2.6, 5.4)
	var up: Vector2 = box + Vector2(8.0, -2.4)
	var stroke: PackedVector2Array = PackedVector2Array([from,
			from.lerp(foot, minf(drawn / 0.3, 1.0))])
	if drawn > 0.3:
		stroke.append(foot.lerp(up, (drawn - 0.3) / 0.7))
	draw_polyline(stroke, PENCIL, 1.4, true)
