class_name ControlLessons
extends Node
## The controls nobody on the island ever says (#997), each taught through [KeyHint] when it
## would first help, and never to somebody who has already used it: opening Nell's map, changing
## what's in your hand, and running. It keeps quiet whenever anything else has something to teach.
##
## What's been learnt is a story flag, so it is saved with the voyage. A lesson that's ignored
## goes away by itself after [constant SHOWN_SECONDS] and comes back after [constant REST_SECONDS].

enum Lesson { NONE, MAP, HAND, RUN }

const LEARNT: Dictionary[Lesson, StringName] = {
	Lesson.MAP: &"home_learnt_map",
	Lesson.HAND: &"home_learnt_hand",
	Lesson.RUN: &"home_learnt_run",
}
const SHOWN_SECONDS: float = 12.0
const REST_SECONDS: float = 90.0
## How long you have walked, all told, before anyone mentions running.
const WALKED_SECONDS: float = 8.0
## How long you must have been free to move before a lesson starts, in seconds.
const FREE_SECONDS: float = 2.0

## Whose controls these are.
var player: Player3D

var _lesson: Lesson = Lesson.NONE
var _free: float = 0.0
var _walked: float = 0.0
var _shown: float = 0.0
var _rest: float = 0.0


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
	_rest = maxf(0.0, _rest - delta)
	if not _is_free():
		_free = 0.0
		_lesson = Lesson.NONE
		return
	_free += delta
	if Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").length() > 0.3:
		_walked += delta
		if Input.is_action_pressed(&"sprint"):
			_learn(Lesson.RUN)
	var wanted: Lesson = _wanted()
	if wanted != _lesson:
		_lesson = wanted
		_shown = 0.0
	if _lesson != Lesson.NONE:
		_shown += delta
		if _shown > SHOWN_SECONDS:
			_rest = REST_SECONDS
			_lesson = Lesson.NONE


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


func hud_hint_action() -> StringName:
	match _lesson:
		Lesson.MAP:
			return &"local_map"
		Lesson.HAND:
			return &"select_slot_next" if _on_pad() else &""
		Lesson.RUN:
			return &"sprint"
	return &""


func _wanted() -> Lesson:
	if _rest > 0.0 or _free < FREE_SECONDS:
		return Lesson.NONE
	if Game.dialogue.is_set(&"home_island_map") and not _knows(Lesson.MAP):
		return Lesson.MAP
	if _choices() >= 2 and not _knows(Lesson.HAND):
		return Lesson.HAND
	# Not before you've been shown where you're going: the walk to Nell's is for looking about.
	if Game.dialogue.is_set(&"home_at_nells") and _walked >= WALKED_SECONDS \
			and not _knows(Lesson.RUN):
		return Lesson.RUN
	return Lesson.NONE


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


func _others_are_teaching() -> bool:
	for node: Node in get_tree().get_nodes_in_group(KeyHint.GROUP):
		if node != self and not str(node.call(&"hud_hint")).is_empty():
			return true
	return false


func _on_pad() -> bool:
	var prompt: ActionPrompt = get_tree().get_first_node_in_group(&"hud_actions") as ActionPrompt
	return prompt != null and prompt.device == ActionPrompt.Device.PAD
