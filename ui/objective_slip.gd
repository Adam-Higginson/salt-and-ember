class_name ObjectiveSlip
extends Control
## What to do next, written small at the right side of the screen in the
## journal's hand, with nothing behind it but a soft shade: the quest's title,
## and a box to tick beside each thing to do. It fades back once there has been
## time to read it: right out, or to faint while [member stays] or the settings
## keep the HUD up. What you have done is ticked where you can see it, then the
## next thing slides in.
##
## Display only: it is handed a [QuestNote]. Its time only runs while it can be
## seen, so a tick isn't missed behind a conversation. Measurements are in the
## HUD's 480 by 270 design space.

const HAND: Font = preload("res://assets/fonts/Kalam-Regular.ttf")
const RUSTLE: AudioStream = preload("res://assets/audio/ui/bookFlip3.ogg")
const RUSTLE_DB: float = -12.0
const CHALK: Color = Color("fff1dc")
const EDGE: Color = Color("171319")
const TICK: Color = Color("8fe0a8")
## Under the longest the action prompt gets, and the most room it may take.
const TOP: float = 68.0
const WIDTH: float = 104.0
const MARGIN: float = 7.0
const TITLE_SIZE: int = 9
const WORDS_SIZE: int = 8
## The handwriting's own lines are far apart, for a book.
const LEADING: float = -3.5
const TITLE_GAP: float = 2.0
const BOX: float = 5.0
const BOX_GAP: float = 4.0
const STEP_GAP: float = 0.5
## How long it is plain to see for, and how much of it is left after that.
const READ_SECONDS: float = 6.0
const FADE_SECONDS: float = 1.2
const RISE_SECONDS: float = 0.15
const FAINT: float = 0.9
const TICK_SECONDS: float = 0.35
## How long a finished slip stays to be seen, and how long one takes to slide.
const HOLD_SECONDS: float = 1.3
const SLIDE_SECONDS: float = 0.4

## The note on the slip now, or null.
var note: QuestNote:
	get:
		return _now

## Only fades back to faint, never right out.
var stays: bool = false

var _now: QuestNote = null
var _next: QuestNote = null
var _changing: bool = false
var _seen: bool = false
var _hold: float = 0.0
## How long it is still plain to see for.
var _fresh: float = 0.0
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
	add_to_group(&"interface_preferences")
	add_to_group(SpeechBubble3D.KEEP_CLEAR)
	_rustle = HearthUI.voice(self, RUSTLE)
	_rustle.volume_db = RUSTLE_DB
	hide()


# Whatever pauses the game takes the screen, and step stops being called.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		hide()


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
		if _says(next) != _says(_now):
			_fresh = READ_SECONDS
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
	_fresh = READ_SECONDS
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
			_fresh = maxf(0.0, _fresh - delta)
	var low: float = FAINT if stays or not GameSettings.fades_hud() else 0.0
	var plain: float = 1.0 if GameSettings.high_contrast \
			else lerpf(low, 1.0, clampf(_fresh / FADE_SECONDS, 0.0, 1.0))
	modulate.a = minf(plain, modulate.a + delta / RISE_SECONDS)


## The part of the screen its words are on, in canvas units, for speech bubbles
## to keep out of (see [method SpeechBubble3D.keep_clear_of]). Empty while there
## is nothing to read.
func covered() -> Rect2:
	if _now == null or not is_visible_in_tree() or modulate.a < 0.2:
		return Rect2()
	var body: Vector2 = Vector2(_width_for(_now), height_for(_now))
	var words: Rect2 = Rect2(Vector2(WIDTH - MARGIN - body.x, 0.0), body)
	return get_global_transform_with_canvas() * words.grow_individual(8, 4, MARGIN, 4)


## Brings it up again to be read, as it did when it was new.
func remind() -> void:
	_fresh = READ_SECONDS


# Everything there is to read on it, ticks and all.
static func _says(shown: QuestNote) -> String:
	var all: String = ""
	for each: QuestNote.Step in shown.steps:
		all += "%s %s\n" % [each.done, each.words]
	return all


# Starts a note off the screen. What was ticked before it came is ticked already.
func _put_up(next: QuestNote) -> void:
	_now = next
	_next = null
	_changing = false
	_seen = false
	_in = 0.0
	_fresh = READ_SECONDS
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


## How tall [param shown] is, written out.
static func height_for(shown: QuestNote) -> float:
	var tall: float = _title(shown).get_size().y + TITLE_GAP
	for each: QuestNote.Step in shown.steps:
		tall += _words(each).get_size().y + STEP_GAP
	return tall - STEP_GAP


# How wide it is, so a short one keeps to the edge of the screen.
static func _width_for(shown: QuestNote) -> float:
	var wide: float = _title(shown).get_size().x
	for each: QuestNote.Step in shown.steps:
		wide = maxf(wide, BOX + BOX_GAP + _words(each).get_size().x)
	return wide


static func _title(shown: QuestNote) -> TextParagraph:
	return _written(shown.title, TITLE_SIZE, WIDTH - MARGIN)


static func _words(each: QuestNote.Step) -> TextParagraph:
	return _written(each.words, WORDS_SIZE, WIDTH - MARGIN - BOX - BOX_GAP)


static func _written(words: String, letters: int, wide: float) -> TextParagraph:
	var lines: TextParagraph = TextParagraph.new()
	lines.width = wide
	lines.line_spacing = LEADING
	lines.add_string(words, HAND, letters)
	return lines


func _draw() -> void:
	if _now == null:
		return
	var body: Vector2 = Vector2(_width_for(_now), height_for(_now))
	var away: float = (1.0 - smoothstep(0.0, 1.0, _in)) * WIDTH
	draw_set_transform(Vector2(WIDTH - MARGIN - body.x + away, 0.0))
	_draw_shade(Rect2(Vector2.ZERO, body))
	var title: TextParagraph = _title(_now)
	_write(title, Vector2.ZERO, CHALK)
	var at: Vector2 = Vector2(0.0, title.get_size().y + TITLE_GAP)
	var under: float = title.get_size().x
	draw_polyline(PackedVector2Array([Vector2(-1, at.y - 1.6),
			Vector2(under * 0.45, at.y - 2.2), Vector2(under + 2.0, at.y - 1.9)]),
			Color(CHALK, 0.6), 0.5, true)
	for i: int in _now.steps.size():
		_draw_step(_now.steps[i], _ticks[i], at)
		at.y += _words(_now.steps[i]).get_size().y + STEP_GAP


# Even behind all of the words, so they read over a pale wall as well as over
# grass, then gone to the left of them, so there is no panel to see. High contrast has a solid one.
func _draw_shade(body: Rect2) -> void:
	if GameSettings.high_contrast:
		draw_rect(body.grow_individual(5, 3, MARGIN, 3), EDGE)
		return
	var box: Rect2 = body.grow_individual(22, 0, MARGIN, 0)
	var dark: Color = Color(EDGE, 0.42)
	var clear: Color = Color(EDGE, 0.0)
	var soft: float = 9.0
	var left: float = box.position.x
	var right: float = box.end.x
	var words: float = body.position.x
	var rows: Array[float] = [box.position.y - soft, box.position.y + soft * 0.5,
			box.end.y - soft * 0.5, box.end.y + soft]
	for i: int in 3:
		var above: Color = clear if i == 0 else dark
		var below: Color = clear if i == 2 else dark
		draw_polygon(PackedVector2Array([Vector2(left, rows[i]), Vector2(words, rows[i]),
				Vector2(words, rows[i + 1]), Vector2(left, rows[i + 1])]),
				PackedColorArray([clear, above, below, clear]))
		draw_polygon(PackedVector2Array([Vector2(words, rows[i]), Vector2(right, rows[i]),
				Vector2(right, rows[i + 1]), Vector2(words, rows[i + 1])]),
				PackedColorArray([above, above, below, below]))


func _write(lines: TextParagraph, at: Vector2, colour: Color) -> void:
	lines.draw_outline(get_canvas_item(), at, 2, Color(EDGE, 0.75 * colour.a))
	lines.draw(get_canvas_item(), at, colour)


func _draw_step(each: QuestNote.Step, ticked: float, at: Vector2) -> void:
	var box: Vector2 = at + Vector2(0, (HAND.get_height(WORDS_SIZE) - BOX) * 0.5)
	# Drawn by hand: the corners don't quite meet.
	var square: PackedVector2Array = PackedVector2Array([box + Vector2(0.3, -0.3),
			box + Vector2(BOX, 0.2), box + Vector2(BOX - 0.3, BOX),
			box + Vector2(0, BOX - 0.3), box + Vector2(0.1, 0.4)])
	draw_polyline(square, Color(EDGE, 0.6), 1.5, true)
	draw_polyline(square, CHALK, 0.6, true)
	_write(_words(each), at + Vector2(BOX + BOX_GAP, 0.0),
			Color(CHALK, lerpf(1.0, 0.6, ticked)))
	if ticked > 0.0:
		_draw_tick(box, ticked)


# A quick down stroke, then a long one up and out of the box.
func _draw_tick(box: Vector2, drawn: float) -> void:
	var from: Vector2 = box + Vector2(0.6, 2.2)
	var foot: Vector2 = box + Vector2(2.3, 4.7)
	var up: Vector2 = box + Vector2(7.0, -2.2)
	var stroke: PackedVector2Array = PackedVector2Array([from,
			from.lerp(foot, minf(drawn / 0.3, 1.0))])
	if drawn > 0.3:
		stroke.append(foot.lerp(up, (drawn - 0.3) / 0.7))
	draw_polyline(stroke, Color(EDGE, 0.7), 2.4, true)
	draw_polyline(stroke, TICK, 1.3, true)
