class_name ControlLessons
extends Node
## The controls nobody on the island ever says (#997), each taught through [KeyHint] when it
## would first help, and never to somebody who has already used it: opening Nell's map, changing
## what's in your hand, and running. It keeps quiet whenever anything else has something to teach.
##
## What's been learnt is a story flag, so it is saved with the voyage. A lesson that's ignored
## goes away by itself after [constant SHOWN_SECONDS], lets the next have its turn, and comes back
## after [constant REST_SECONDS]; after [constant MOST_SHOWINGS] it is left until you next come
## in by the title screen, so loading from inside the game doesn't start it nagging again
## (#1028). Running isn't mentioned while the [NoiseMeter] has something to creep up on.

enum Lesson { NONE, MAP, HAND, RUN }

const LEARNT: Dictionary[Lesson, StringName] = {
	Lesson.MAP: &"home_learnt_map",
	Lesson.HAND: &"home_learnt_hand",
	Lesson.RUN: &"home_learnt_run",
}
const SHOWN_SECONDS: float = 12.0
const REST_SECONDS: float = 90.0
const MOST_SHOWINGS: int = 3
## How long you have walked, all told, before anyone mentions running.
const WALKED_SECONDS: float = 8.0
## How long you must have been free to move before a lesson starts, in seconds.
const FREE_SECONDS: float = 2.0

## How often each lesson has been up and ignored since the title screen.
static var showings: Dictionary[Lesson, int] = {}

## Whose controls these are.
var player: Player3D

var _lesson: Lesson = Lesson.NONE
var _free: float = 0.0
var _walked: float = 0.0
var _shown: float = 0.0
var _rest: Dictionary[Lesson, float] = {}


func _ready() -> void:
	add_to_group(KeyHint.GROUP)


func _process(delta: float) -> void:
	step(delta)


func _input(event: InputEvent) -> void:
	if not _is_free():
		return
	if event.is_action_pressed(&"local_map") and Game.dialogue.is_set(&"home_island_map"):
		_learn(Lesson.MAP)
	if _is_choosing(event) and _choices() >= 2:
		_learn(Lesson.HAND)


## Moves [param delta] seconds on: which lesson, if any, is wanted now.
func step(delta: float) -> void:
	for lesson: Lesson in _rest:
		_rest[lesson] = maxf(0.0, _rest[lesson] - delta)
	if not _is_free():
		_free = 0.0
		_lesson = Lesson.NONE
		return
	_free += delta
	if Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").length() > 0.3:
		_walked += delta
		if Input.is_action_pressed(&"sprint"):
			_learn(Lesson.RUN)
	if _lesson == Lesson.NONE or not _applies(_lesson):
		_lesson = _wanted()
		_shown = 0.0
	# Nobody sees it while something else is teaching, so that isn't time it has had.
	if _lesson == Lesson.NONE or _others_are_teaching():
		return
	_shown += delta
	if _shown > SHOWN_SECONDS:
		_rest[_lesson] = REST_SECONDS
		showings[_lesson] = showings.get(_lesson, 0) + 1
		_lesson = Lesson.NONE
		# A breath before the next one.
		_free = 0.0


## What [KeyHint] says: nothing while anything else has something to teach.
func hud_hint() -> String:
	if _lesson == Lesson.NONE or _others_are_teaching():
		return ""
	match _lesson:
		Lesson.MAP:
			return "Open Nell's map"
		Lesson.HAND:
			return "Change what you hold" if _on_pad() else "Number keys change what you hold"
	return "Hold as you walk to run"


## Whether what it says is about the toolbar, which should be on screen to be seen.
func is_about_the_toolbar() -> bool:
	return _lesson == Lesson.HAND and not hud_hint().is_empty()


func hud_hint_action() -> StringName:
	match _lesson:
		Lesson.MAP:
			return &"local_map"
		Lesson.HAND:
			return &"select_slot_next" if _on_pad() else &""
		Lesson.RUN:
			return &"sprint"
	return &""


# The first lesson that's any use now and isn't resting.
func _wanted() -> Lesson:
	if _free < FREE_SECONDS:
		return Lesson.NONE
	for lesson: Lesson in LEARNT:
		if _applies(lesson):
			return lesson
	return Lesson.NONE


func _applies(lesson: Lesson) -> bool:
	if _knows(lesson) or _rest.get(lesson, 0.0) > 0.0 or showings.get(lesson, 0) >= MOST_SHOWINGS:
		return false
	match lesson:
		Lesson.MAP:
			return Game.dialogue.is_set(&"home_island_map")
		Lesson.HAND:
			return _choices() >= 2
	# Never two opposite things at once.
	if _is_creeping_wanted():
		return false
	# Not before you've been shown where you're going: the walk to Nell's is for looking about.
	return Game.dialogue.is_set(&"home_at_nells") and _walked >= WALKED_SECONDS


func _is_free() -> bool:
	if player == null or not player.controls_enabled \
			or not Game.dialogue.is_set(&"home_first_watch"):
		return false
	var fighter: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	if fighter != null and fighter.is_threatened():
		return false
	var talk: Conversation = Conversation.find(self)
	return talk == null or not talk.is_active()


func _knows(lesson: Lesson) -> bool:
	return Game.dialogue.is_set(LEARNT[lesson])


func _learn(lesson: Lesson) -> void:
	if not _knows(lesson):
		Game.dialogue.set_flag(LEARNT[lesson])


# How many things there are to choose between on the toolbar.
func _choices() -> int:
	return player.toolbar.get_items().size() + player.toolbar.get_tools().size()


func _is_choosing(event: InputEvent) -> bool:
	if event.is_action_pressed(&"select_slot_next") \
			or event.is_action_pressed(&"select_slot_previous"):
		return true
	for slot: int in Toolbar.SLOT_COUNT:
		if event.is_action_pressed(StringName("select_slot_%d" % (slot + 1))):
			return true
	return false


func _is_creeping_wanted() -> bool:
	for node: Node in get_tree().get_nodes_in_group(NoiseMeter.GROUP):
		if not (node as NoiseMeter).quarry().is_empty():
			return true
	return false


func _others_are_teaching() -> bool:
	# The words about walking and looking sit just where these would.
	for node: Node in get_tree().get_nodes_in_group(ControlHints.GROUP):
		if not (node as ControlHints).lesson_text().is_empty():
			return true
	for node: Node in get_tree().get_nodes_in_group(KeyHint.GROUP):
		if node != self and not str(node.call(&"hud_hint")).is_empty():
			return true
	return false


func _on_pad() -> bool:
	var prompt: ActionPrompt = get_tree().get_first_node_in_group(&"hud_actions") as ActionPrompt
	return prompt != null and prompt.device == ActionPrompt.Device.PAD
