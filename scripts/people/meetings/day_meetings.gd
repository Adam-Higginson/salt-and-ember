class_name DayMeetings
extends Node3D
## Has the [DayMeeting]s under it happen: one at a time, each when its two people are standing
## near each other with nothing else on. They're held where they are while it lasts
## ([method VillageDay.hold]) and go on with their day after.
##
## [b]Either can be taken away at any moment[/b]: you talk to one of them, something startles one, a
## story borrows one, or the clock jumps. Then it just ends, for both. If they'd said nothing
## yet it can begin again later; otherwise that was it for the day.

signal began(meeting: DayMeeting)
## [param whole] is whether they got to the end of it.
signal ended(meeting: DayMeeting, whole: bool)

enum Part { TURNING, TALKING, DOING }

## How often to look for two people who could, in seconds.
const LOOK_EVERY: float = 0.5
const TURN_SECONDS: float = 0.7

## The file their remarks are in.
@export var file: StringName = &"watch_meetings"

var running: DayMeeting = null
var exchange: Exchange = Exchange.new()

var _village: VillageDay
var _clock: VoyageClock
var _part: Part = Part.TURNING
var _left: float = 0.0
var _until_look: float = 0.0
var _moment: int = 0
## The last day each happened, by its name.
var _last: Dictionary[StringName, int] = {}
## The clip each was given to do, to be let go of again, and which pose of theirs it was.
var _doing: Dictionary[Crewmate, int] = {}
var _was_idle: Dictionary[Crewmate, StringName] = {}


func setup(village: VillageDay, clock: VoyageClock) -> void:
	_village = village
	_clock = clock
	village.taken.connect(_on_taken)
	village.settled.connect(stop)


func _physics_process(delta: float) -> void:
	if _village == null:
		return
	if running != null:
		_go_on(delta)
		return
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = LOOK_EVERY
	for child: Node in get_children():
		var meeting: DayMeeting = child as DayMeeting
		if meeting != null and can_begin(meeting):
			_begin(meeting)
			return


## Whether [param meeting] could happen this minute.
func can_begin(meeting: DayMeeting) -> bool:
	if not meeting.is_time(_clock.now()) \
			or _clock.day() - _last.get(meeting.name, -99) < meeting.every_days \
			or not DialogueCondition.holds(String(meeting.when), Game.dialogue):
		return false
	var one: Crewmate = _body(meeting.one)
	var other: Crewmate = _body(meeting.other)
	return one != null and other != null and _is_free(meeting.one) and _is_free(meeting.other) \
			and one.global_position.distance_to(other.global_position) <= meeting.near


func stop() -> void:
	if running != null:
		_end(false)


func to_dict() -> Dictionary:
	var days: Dictionary = {}
	for title: StringName in _last:
		days[String(title)] = _last[title]
	return {"days": days, "said": exchange.picker.to_dict()}


func restore(data: Dictionary) -> void:
	stop()
	_last.clear()
	var days: Variant = data.get("days")
	if days is Dictionary:
		var kept: Dictionary = days
		for title: Variant in kept:
			_last[StringName(str(title))] = int(str(kept[title]).to_float())
	var said: Dictionary = data.get("said", {})
	exchange.picker.restore(said)


func _begin(meeting: DayMeeting) -> void:
	running = meeting
	_moment = 0
	_part = Part.TURNING
	_left = TURN_SECONDS
	for who: StringName in [meeting.one, meeting.other] as Array[StringName]:
		_village.hold(who, self)
	if meeting.turn_to_each_other:
		_turn(_body(meeting.one), _body(meeting.other))
		_turn(_body(meeting.other), _body(meeting.one))
	began.emit(meeting)


func _turn(who: Crewmate, to: Crewmate) -> void:
	var routine: Islander = who.get_node(^"Routine") as Islander
	# With a hand on something, or something in it, only the head turns.
	if not routine.is_carrying():
		who.face_towards(to.global_position)


func _go_on(delta: float) -> void:
	if not _is_still(running.one) or not _is_still(running.other):
		_end(false)
		return
	_left -= delta
	match _part:
		Part.TURNING:
			if _left <= 0.0:
				_say()
		Part.TALKING:
			if not exchange.go_on():
				_last[running.name] = _clock.day()
				_do_it_together()
		Part.DOING:
			if _left <= 0.0:
				_stop_doing()
				_moment += 1
				if _moment < running.moments.size():
					_say()
				else:
					_end(true)


func _say() -> void:
	_part = Part.TALKING
	exchange.begin(file, running.moments[_moment],
			[_body(running.one), _body(running.other)], _clock.total)


func _do_it_together() -> void:
	_part = Part.DOING
	_left = running.seconds
	_do(_body(running.one), running.does_one)
	_do(_body(running.other), running.does_other)


func _do(who: Crewmate, clip: StringName) -> void:
	var animator: CrewAnimator = who.get_node_or_null(^"Animator") as CrewAnimator
	if clip == &"" or animator == null:
		return
	if animator.is_seated():
		if clip in CrewAnimator.SEATED and animator.character.clip_length(clip) > 0.0:
			_was_idle[who] = animator.idle_animation
			animator.set_idle(clip)
	elif not animator.is_down() and animator.direct(clip, &"loop"):
		_doing[who] = animator.pose_number()


func _stop_doing() -> void:
	for who: Crewmate in _doing:
		var animator: CrewAnimator = who.get_node(^"Animator") as CrewAnimator
		if animator.pose_number() == _doing[who]:
			animator.release_pose()
	for who: Crewmate in _was_idle:
		var seated: CrewAnimator = who.get_node(^"Animator") as CrewAnimator
		if seated.is_seated():
			seated.set_idle(_was_idle[who])
	_doing.clear()
	_was_idle.clear()


func _end(whole: bool) -> void:
	var meeting: DayMeeting = running
	running = null
	exchange.stop()
	_stop_doing()
	for who: StringName in [meeting.one, meeting.other] as Array[StringName]:
		_village.release(who, self)
		var body: Crewmate = _body(who)
		# Whoever you're talking to goes on facing you.
		if body != null and not _village.is_lent(who) and not _is_talked_to(body):
			body.rest()
	_until_look = LOOK_EVERY
	ended.emit(meeting, whole)


func _on_taken(who: StringName) -> void:
	if running != null and (running.one == who or running.other == who):
		_end(false)


func _body(who: StringName) -> Crewmate:
	return _village.residents[who].body if _village.residents.has(who) else null


func _is_free(who: StringName) -> bool:
	if not _village.is_about(who) or _village.is_walking(who) or _village.is_held(who):
		return false
	var body: Crewmate = _body(who)
	var routine: Islander = body.get_node(^"Routine") as Islander
	# Somebody who has just come to their stool sits down first.
	if _village.doing(who).clip in CrewAnimator.SEATED and not routine.animator.is_seated():
		return false
	return not body.directed and not body.asleep and not routine.is_busy() and not routine.is_abed() \
			and not routine.animator.is_directed() and not body.head.is_busy() \
			and not Onlooker.is_busy_reacting(body) and not _is_talked_to(body)


func _is_still(who: StringName) -> bool:
	var body: Crewmate = _body(who)
	return body != null and _village.is_about(who) and not body.directed \
			and not Onlooker.is_busy_reacting(body) and not _is_talked_to(body)


func _is_talked_to(body: Crewmate) -> bool:
	var talk: Conversation = Conversation.find(self)
	return talk != null and talk.is_active() and talk.partner == body
