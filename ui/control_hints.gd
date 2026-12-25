class_name ControlHints
extends CanvasLayer
## The few words that say which buttons do what, only while they're wanted:
## how to skip, as the opening's legend begins and when somebody presses
## something during a cutscene, and how to walk and look, the first time the
## player is given their feet.
##
## Display only: [Conversation] does the skipping, and [method teach_walking]
## is called by whoever hands over control.

## How long "Hold to skip" stays after the last press, in seconds.
const SKIP_SECONDS: float = 2.6
## How long it stays when it comes up by itself (see [member announced_at]).
const ANNOUNCE_SECONDS: float = 4.0
## Above the black fade and the legend's stage, which cover everything else.
const LAYER: int = 102
## How much walking and looking it takes to have learnt each, in seconds.
const LEARNT_SECONDS: float = 0.9
## The longest the walking words stay, in seconds, for somebody who only stands.
const LESSON_SECONDS: float = 25.0
const RING: float = 5.0
## The group it's in, so nothing else is taught in the same place while it is.
const GROUP: StringName = &"control_hints"

## Whose cutscenes can be skipped.
@export var conversation: Conversation
## Or what can be skipped before there is a conversation (#974).
var overture: Overture = null
## The sections of a cutscene that say how to skip as they begin, unasked.
@export var announced_at: Array[StringName] = [&"legend"]

var _device: ActionPrompt.Device = ActionPrompt.Device.KEYBOARD_MOUSE
var _skip_left: float = 0.0
var _section: StringName = &""
var _lesson_left: float = 0.0
var _to_walk: float = 0.0
var _to_look: float = 0.0
var _looked: bool = false
var _skip: Label = Label.new()
var _lesson: Label = Label.new()
var _ring: Control = Control.new()


func _ready() -> void:
	add_to_group(GROUP)
	layer = LAYER
	for label: Label in [_skip, _lesson]:
		HearthUI.caption(label)
		label.add_theme_font_size_override(&"font_size", 9)
		label.add_theme_constant_override(&"outline_size", 3)
		label.modulate.a = 0.0
		add_child(label)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.offset_right = -26.0
	_skip.offset_top = 9.0
	_lesson.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lesson.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lesson.offset_top = -56.0
	_lesson.offset_bottom = -40.0
	_ring.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_ring.position += Vector2(-16.0, 15.0)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.modulate.a = 0.0
	_ring.draw.connect(_draw_ring)
	add_child(_ring)


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouse:
		_device = ActionPrompt.Device.KEYBOARD_MOUSE
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion
			and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		_device = ActionPrompt.Device.PAD
	if event is InputEventMouseMotion:
		_looked = true
	if not event.is_pressed() or event.is_echo() or not can_skip():
		return
	# Turning a page of talk isn't asking to be somewhere else.
	if conversation != null and conversation.is_showing_words() \
			and not event.is_action(Conversation.SKIP_ACTION):
		return
	_skip_left = SKIP_SECONDS


# It's drawn over the pause screen's own layer, so it goes while that's up.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		visible = false
	elif what == NOTIFICATION_UNPAUSED:
		visible = true


func _process(delta: float) -> void:
	_step_skip(delta)
	_step_lesson(delta)


## Whether holding the button now would skip something.
func can_skip() -> bool:
	if overture != null:
		return overture.can_skip()
	return conversation != null and conversation.can_skip()


## Starts the words about walking and looking. They go once both are done.
func teach_walking() -> void:
	_lesson_left = LESSON_SECONDS
	_to_walk = LEARNT_SECONDS
	_to_look = LEARNT_SECONDS


## What's being taught now, or "" when nothing is.
func lesson_text() -> String:
	if _lesson_left <= 0.0:
		return ""
	var pad: bool = _device == ActionPrompt.Device.PAD
	var parts: PackedStringArray = PackedStringArray()
	if _to_walk > 0.0:
		parts.append("[Left stick]  Walk" if pad else "[%s %s %s %s]  Walk" % [
				_key(&"move_up"), _key(&"move_left"), _key(&"move_down"), _key(&"move_right")])
	if _to_look > 0.0:
		parts.append("[Right stick]  Look around" if pad else "[Mouse]  Look around")
	return "        ".join(parts)


## The words about skipping, or "" when they aren't up.
func skip_text() -> String:
	if _skip_left <= 0.0:
		return ""
	return "Hold [%s] to skip" % ActionPrompt.button_name(Conversation.SKIP_ACTION, _device)


func _step_skip(delta: float) -> void:
	_skip_left = maxf(0.0, _skip_left - delta) if can_skip() else 0.0
	var section: StringName = _part() if can_skip() else &""
	if section != _section:
		_section = section
		if section in announced_at:
			_skip_left = ANNOUNCE_SECONDS
	if can_skip() and _progress() > 0.0:
		_skip_left = SKIP_SECONDS
	_fade(_skip, skip_text(), delta)
	_ring.modulate.a = _skip.modulate.a
	_ring.queue_redraw()


func _part() -> StringName:
	return overture.part if overture != null else conversation.section()


func _progress() -> float:
	if overture != null:
		return overture.skip_progress()
	return conversation.skip_progress() if conversation != null else 0.0


func _step_lesson(delta: float) -> void:
	if _lesson_left > 0.0 and conversation != null and not conversation.is_cutscene():
		_lesson_left -= delta
		if Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").length() > 0.3:
			_to_walk -= delta
		if _looked or Input.get_vector(&"camera_left", &"camera_right",
				&"camera_up", &"camera_down").length() > 0.3:
			_to_look -= delta
		if _to_walk <= 0.0 and _to_look <= 0.0:
			_lesson_left = 0.0
	_looked = false
	_fade(_lesson, "" if conversation != null and conversation.is_cutscene()
			else lesson_text(), delta)


# Keeps the last words while they fade away.
func _fade(label: Label, words: String, delta: float) -> void:
	if not words.is_empty():
		label.text = words
	label.modulate.a = move_toward(label.modulate.a, 0.0 if words.is_empty() else 1.0,
			delta * 3.0)


func _draw_ring() -> void:
	_ring.draw_arc(Vector2.ZERO, RING, 0.0, TAU, 24, Color(HearthUI.INK, 0.7), 3.0, true)
	var share: float = _progress()
	if share > 0.0:
		_ring.draw_arc(Vector2.ZERO, RING, -PI / 2.0, -PI / 2.0 + TAU * share, 24,
				HearthUI.IVORY, 2.0, true)


func _key(action: StringName) -> String:
	return ActionPrompt.button_name(action, ActionPrompt.Device.KEYBOARD_MOUSE)
