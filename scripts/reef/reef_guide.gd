class_name ReefGuide
extends Node
## Teaches the few buttons the water has (#1143), each once, when it would first help, through the
## same [KeyHint] as the island's; and clears the toolbar and the land's prompts off the picture
## while you swim. Nothing here is saved: it is the reef's own, and forgets when you leave.

enum Lesson { NONE, DIVE, RISE, KICK }

const FLOATS_FIRST: float = 2.0
const SHOWN_SECONDS: float = 4.5
## How long under water before the way up is worth a word, when the breath has not said so first.
const UNDER_FIRST: float = 25.0
## Holding the button this long under water is knowing it.
const HELD: float = 0.6
## How soon after one lesson the next may come, in seconds.
const BETWEEN: float = 6.0
const TIMES: int = 3
## Where the words sit while you swim, from the foot of the screen: under the swimmer they
## would be in the way, and down here the toolbar they usually stand clear of is put away.
const LOW: float = -20.0

var swimmer: ReefSwimmer
var hud: Hud3D
var words: KeyHint

var _learnt: Dictionary[Lesson, bool] = {}
var _times: Dictionary[Lesson, int] = {}
var _lesson: Lesson = Lesson.NONE
var _shown: float = 0.0
var _waited: float = 0.0
var _rest: float = 0.0
var _clear: float = 1.0
var _rising: float = 0.0
var _under: float = 0.0
# Where the words stand on land, from the foot of the screen.
var _on_land: float = 0.0


func _ready() -> void:
	add_to_group(KeyHint.GROUP)
	if words != null:
		_on_land = words.offset_top
	swimmer.dived.connect(func(_at: Vector3) -> void: _learn(Lesson.DIVE))
	swimmer.surfaced.connect(func(_at: Vector3, _speed: float) -> void: _learn(Lesson.RISE))


func _process(delta: float) -> void:
	step(delta)
	if hud == null:
		return
	var swims: bool = swimmer.is_swimming() or swimmer.is_hands_free()
	_clear = move_toward(_clear, 0.0 if swims else 1.0, delta * 4.0)
	hud.hint_held = swims
	hud.show_breath_afloat(swimmer.is_swimming() and swimmer.is_listening())
	_place_the_words(swims)
	for part: NodePath in [^"%Toolbar", ^"%HeldItem", ^"%ActionPrompt"]:
		(hud.get_node(part) as CanvasItem).modulate.a = _clear


# Low while you swim, and until the last words have faded after you get out.
func _place_the_words(swims: bool) -> void:
	if words == null:
		return
	var low: bool = swims or (words.offset_top == LOW and words.modulate.a > 0.0)
	var tall: float = words.offset_bottom - words.offset_top
	words.offset_top = LOW if low else _on_land
	words.offset_bottom = words.offset_top + tall


## Moves [param delta] seconds on: which lesson, if any, is wanted now.
func step(delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	_under = _under + delta if swimmer.is_under() else 0.0
	var now: Lesson = _wanted()
	_waited = _waited + delta if now != Lesson.NONE else 0.0
	if _lesson != Lesson.NONE:
		_shown += delta
		if _shown > SHOWN_SECONDS or (_lesson != now and _shown > 1.5) \
				or swimmer.state == ReefSwimmer.State.CLIMB:
			_put_by(_lesson)
	elif now != Lesson.NONE and _waited > FLOATS_FIRST and _rest <= 0.0:
		_lesson = now
		_shown = 0.0
	if swimmer.is_under() and swimmer.flow.length() > swimmer.feel.swim_speed * 1.3:
		_learn(Lesson.KICK)
	_rising = _rising + delta if swimmer.is_under() and Input.is_action_pressed(&"jump") else 0.0
	if _rising > HELD:
		_learn(Lesson.RISE)


func hud_hint() -> String:
	match _lesson:
		Lesson.DIVE:
			return "Dive"
		Lesson.RISE:
			return "Hold to swim up"
		Lesson.KICK:
			return "Hold to kick hard"
	return ""


## The trigger on a pad: it leaves your thumbs for steering and looking.
func hud_hint_action() -> StringName:
	match _lesson:
		Lesson.DIVE:
			return &"lock_on" if InputGlyphs.on_pad() else &"sneak"
		Lesson.RISE:
			return &"jump"
		Lesson.KICK:
			return &"use_tool" if InputGlyphs.on_pad() else &"sprint"
	return &""


func _wanted() -> Lesson:
	if swimmer.state == ReefSwimmer.State.CLIMB:
		return Lesson.NONE
	if swimmer.state == ReefSwimmer.State.SURFACE and not _learnt.has(Lesson.DIVE):
		return Lesson.DIVE
	if swimmer.is_under():
		# How to come up matters more as the breath goes.
		if not _learnt.has(Lesson.RISE) and (swimmer.breath < 0.55 or _under > UNDER_FIRST):
			return Lesson.RISE
		if not _learnt.has(Lesson.KICK):
			return Lesson.KICK
	return Lesson.NONE


# Shown, and not done yet: it comes back after a rest, [constant TIMES] times in all.
func _put_by(lesson: Lesson) -> void:
	_times[lesson] = _times.get(lesson, 0) + 1
	if _times[lesson] >= TIMES:
		_learn(lesson)
		return
	_lesson = Lesson.NONE
	_waited = 0.0
	_rest = BETWEEN * 3.0


func _learn(lesson: Lesson) -> void:
	_learnt[lesson] = true
	if _lesson == lesson:
		_lesson = Lesson.NONE
		_waited = 0.0
		_rest = BETWEEN
