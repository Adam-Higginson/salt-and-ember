class_name Overture
extends Node
## What a new game shows while the island is made behind it (#974): who made it, then
## the legend in pictures. The opening film's own first two parts, from the same scenes,
## played before the place the rest of the film happens in is there.
##
## The island is built in one go, with no frames in between, so the pictures are moved
## on by [method advance] from the frames [BuildWatch] draws inside it. They keep to the
## clock, not to the frames, or the storyteller would get ahead of them.
##
## A pause of [constant LONG_PAUSE] or more would lose part of the story that way, so the
## picture it came in is played again from its start (#1053). While the island is still
## being made it is put away first, for the loading screen under it, until [method go_on].
##
## Holding the skip button ends it, as it does in the film.

## Emitted once, when it's over: played through or skipped.
signal finished

## The parts, in order. Each is a [Stage] with a clip of the same name.
const PARTS: Dictionary[StringName, String] = {
	&"credit": "res://scenes/prototype/intro/credit_stage.tscn",
	&"legend": "res://scenes/prototype/intro/legend_stage.tscn",
}
## Above the loading screen it plays over.
const LAYER: int = 111
## The most one frame counts towards holding the skip button, in seconds.
const MOST_HELD_IN_A_FRAME: float = 0.1
## The shortest pause between frames that plays a picture again, in seconds. After a
## shorter one the pictures catch up, to stay in time with the storyteller.
const LONG_PAUSE: float = 2.0
## The shortest pause worth a line in the log, in seconds.
const PAUSE_TO_NOTE: float = 0.5

## Whether it keeps to the clock, and not to the seconds it's given: not where every run
## must be the same.
var by_the_clock: bool = not Seeding.is_on()
## Whether it's over.
var is_over: bool = false
## The part showing, or nothing before and after.
var part: StringName = &""
## Whether what's being made behind it isn't ready yet.
var is_loading: bool = true
## Whether it's put away until [method go_on], after a long pause.
var is_held: bool = false
## The pauses worth noting, for the log: where each came and how long it was.
var pauses: PackedStringArray = []

var _stages: Dictionary[StringName, Stage] = {}
var _clips: AnimationPlayer = null
var _hints: ControlHints
var _started: int = 0
# When it was last moved on: frames come from the tree and from the build.
var _moved_at: int = 0
var _held: float = 0.0
# The button may still be down from skipping the title's last move.
var _let_go: bool = false
# Where in the part to go on from, and the picture last played again: once is enough, or a
# machine whose every frame is that long would never get to the end.
var _from: float = 0.0
var _again: Array = []


func _ready() -> void:
	for id: StringName in PARTS:
		var stage: Stage = (load(PARTS[id]) as PackedScene).instantiate() as Stage
		stage.layer = LAYER
		# Moved on by hand, so a frame drawn from inside a build can do it too.
		var clips: AnimationPlayer = stage.get_node(^"Clips") as AnimationPlayer
		clips.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		# Calls put off until the engine is idle would wait for the whole build, and the
		# storyteller's lines are calls (#1053).
		clips.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
		add_child(stage)
		_stages[id] = stage
	_hints = ControlHints.new()
	_hints.overture = self
	add_child(_hints)
	_hints.layer = LAYER + 1


func _process(delta: float) -> void:
	advance(delta)


## Starts it.
func begin() -> void:
	_show_part(&"credit")


## Moves it on. [param delta] is the seconds since the last frame.
func advance(delta: float) -> void:
	if is_over or _clips == null:
		return
	var now: int = Time.get_ticks_msec()
	var pause: float = delta if not by_the_clock else (now - _moved_at) / 1000.0
	_watch_for_skip(pause)
	_moved_at = now
	if is_over:
		return
	if pause >= PAUSE_TO_NOTE:
		pauses.append("%s at %.1f s: %.1f s%s" % [part, _from if is_held
				else _clips.current_animation_position, pause, " (put away)" if is_held else ""])
	if is_held:
		return
	var step: float = delta
	if pause >= LONG_PAUSE:
		if _play_again():
			return
		# Played again already, so on it goes, but by no more than a pause it can catch up.
		step = LONG_PAUSE
		_started = now - roundi((_clips.current_animation_position + step) * 1000.0)
	if by_the_clock:
		step = (now - _started) / 1000.0 - _clips.current_animation_position
	_clips.advance(maxf(step, 0.0))
	if _clips.is_playing():
		return
	if part == &"credit":
		_show_part(&"legend")
	else:
		_end()


## What was being made is ready: comes back, if a long pause had put it away.
func go_on() -> void:
	is_loading = false
	if is_over or not is_held:
		return
	is_held = false
	_stages[part].open(true)
	_play_from(_from)


## Ends it now. Does nothing once it's over.
func skip() -> void:
	if not is_over:
		_end()


## Whether holding the skip button now would end it.
func can_skip() -> bool:
	return not is_over and part != &""


## How far the skip button is towards skipping, from 0 to 1.
func skip_progress() -> float:
	return clampf(_held / Conversation.SKIP_HOLD_SECONDS, 0.0, 1.0)


func _show_part(id: StringName) -> void:
	if part != &"":
		_stages[part].close(true)
	part = id
	_stages[id].open(true)
	_clips = _stages[id].get_node(^"Clips") as AnimationPlayer
	_play_from(0.0)


func _play_from(seconds: float) -> void:
	_clips.play(part)
	if seconds > 0.0:
		_clips.seek(seconds, true)
	_moved_at = Time.get_ticks_msec()
	_started = _moved_at - roundi(seconds * 1000.0)


# From the start of the picture showing, or of the credit. The words may have been read out
# in full while the picture stood still. Returns false if it has been played again already.
func _play_again() -> bool:
	var at: float = _clips.current_animation_position
	var legend: Legend = _stages[part].get_node(^"View") as Legend
	_from = legend.starts[legend.picture_at(at)] if legend != null else 0.0
	var picture: Array = [part, _from]
	if _again == picture:
		return false
	_again = picture
	# Stops its sounds too.
	_clips.stop()
	_stages[part].close(true)
	is_held = true
	if not is_loading:
		go_on()
	return true


func _watch_for_skip(delta: float) -> void:
	if not Input.is_action_pressed(Conversation.SKIP_ACTION):
		_let_go = true
		_held = 0.0
		return
	if not _let_go:
		return
	# A frame that took a second isn't a second of holding: it may be one press.
	_held += minf(delta, MOST_HELD_IN_A_FRAME)
	if _held >= Conversation.SKIP_HOLD_SECONDS:
		_end()


func _end() -> void:
	is_over = true
	is_held = false
	if part != &"":
		_stages[part].close(true)
	part = &""
	_clips = null
	finished.emit()
