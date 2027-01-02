class_name Exchange
extends RefCounted
## A few lines between two people that are really between them: each looks at the other, whoever is
## speaking makes a gesture, and the lines come from a file of remarks ([DialogueLibrary]). It
## only has words and looks: whoever starts one keeps the two of them standing there ([DayMeetings],
## [WatchRelief]), and calls [method stop] if either is wanted elsewhere.

## How far apart two people may stand and still talk, in metres.
const EARSHOT: float = 8.0
## How much of the way they turn their heads to each other, on their feet and at a table: a
## spoon is brought to where the mouth would be if they weren't looking anywhere.
const LOOKS: float = 0.8
const LOOKS_SEATED: float = 0.5

## What's been said and when, in whatever time [method begin] is given: minutes by the clock, so that
## a [code][cooldown 4320][/code] is three days.
var picker: RemarkPicker = RemarkPicker.new()

var _playback: RemarkPlayback = RemarkPlayback.new()
var _people: Array[Crewmate] = []
var _speaking: Crewmate = null
var _turns: int = 0


func _init() -> void:
	picker.near = EARSHOT


## Has [param people] say one of the remarks for [param moment] in [param file]. Every speaker in it
## must be one of them, and with two of them it has to be for both. Returns whether they've
## something to say.
func begin(file: StringName, moment: StringName, people: Array[Crewmate], now: float) -> bool:
	stop()
	var speakers: Dictionary[StringName, Speaker] = {}
	var places: Dictionary[StringName, Vector3] = {}
	for who: Crewmate in people:
		if who.head == null or who.head.muted or who.head.is_busy():
			return false
		speakers[who.head.who] = who.head
		places[who.head.who] = who.head.global_position
	var fitting: Array[Remark] = []
	for remark: Remark in DialogueLibrary.remarks(file):
		if remark.moment == moment and remark.speakers.size() == people.size():
			fitting.append(remark)
	var chosen: Remark = picker.pick(fitting, places, Game.dialogue, now, moment)
	if chosen == null or not _playback.start(chosen, speakers, Game.dialogue):
		return false
	picker.said(chosen, now)
	_people = people
	_speaking = null
	for who: Crewmate in people:
		_look(who, true)
	return true


## Call every tick while it lasts. Returns whether they're still talking.
func go_on() -> bool:
	if not _playback.is_playing():
		if not _people.is_empty():
			stop()
		return false
	for who: Crewmate in _people:
		if who != _speaking and who.head.is_busy():
			_speaking = who
			_gesture(who)
	return true


func is_on() -> bool:
	return _playback.is_playing()


## They break off, and look away.
func stop() -> void:
	_playback.stop()
	for who: Crewmate in _people:
		if is_instance_valid(who):
			_look(who, false)
	_people = []
	_speaking = null


func _gesture(who: Crewmate) -> void:
	var animator: CrewAnimator = who.get_node_or_null(^"Animator") as CrewAnimator
	var routine: Islander = who.get_node_or_null(^"Routine") as Islander
	if animator == null or animator.talk_animations.is_empty() or animator.is_down() \
			or animator.is_seated() \
			or animator.is_directed() or (routine != null and routine.is_carrying()):
		return
	_turns += 1
	animator.play_once(animator.talk_animations[_turns % animator.talk_animations.size()])


func _look(who: Crewmate, at_them: bool) -> void:
	var animator: CrewAnimator = who.get_node_or_null(^"Animator") as CrewAnimator
	if animator == null or animator.character == null or _people.size() < 2:
		return
	var other: Crewmate = _people[1] if _people[0] == who else _people[0]
	if not is_instance_valid(other):
		return
	var model: CharacterModel = animator.character
	var face: Node3D = _face_of(other)
	if at_them:
		if not is_instance_valid(model.watch):
			model.watch = face
			model.turn_head(LOOKS_SEATED if animator.is_seated() else LOOKS, 0.45)
	elif model.watch == face:
		model.turn_head(0.0, 0.5)
		model.watch = null


# Their body, whose own head is looked at wherever it is. Their words float at standing height
# even when they sit, so looking at those would be looking at the ceiling.
func _face_of(who: Crewmate) -> Node3D:
	var animator: CrewAnimator = who.get_node_or_null(^"Animator") as CrewAnimator
	return animator.character if animator != null and animator.character != null else who.head
