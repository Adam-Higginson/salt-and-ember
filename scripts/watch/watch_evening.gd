class_name WatchEvening
extends Node
## The garrison on the last evening, in the campaign. There's no clock there, so the story's flags
## say what part of the evening it is, and each part gives the three of them something to do about the
## watch house. First Voyage has a clock and a whole day for them instead ([WatchDay]), and turns
## this off with [method stand_down].
##
## It works from the flags alone, so it comes out the same whether the announcement on the quay was
## watched, skipped or had already happened when the voyage was loaded.

enum Beat {
	## An ordinary evening. Sarr has the watch.
	BEFORE,
	## The twins have seen sails through the glass, and so has the Watch.
	SAILS,
	## The Returners are in, and Vale is about to speak.
	SPEECH,
	## The island has heard. The Watch does what its book says to.
	AFTER,
	## Everybody is being sent to bed.
	BEDTIME,
}

const HOUSE: NodePath = ^"../../../Island/WatchHouse"
const WHO: Array[StringName] = [&"Sarr", &"Bram", &"Wilf"]
## What everybody does in each part: the marks they go round, and the clip at each. One mark is
## somewhere they stay.
const DUTIES: Dictionary[Beat, Dictionary] = {
	Beat.BEFORE: {
		&"Sarr": [[&"Rail", &"Rail_Lean"], [&"Telescope", &"Telescope"], [&"SignalLamp", &"Lamp_Oil"]],
		&"Bram": [[&"Terrace1", &"Flag_Signal"]],
		&"Wilf": [[&"Terrace2", &"Flag_Signal"]],
	},
	Beat.SAILS: {
		&"Sarr": [[&"Telescope", &"Telescope"]],
		&"Bram": [[&"Bench", &"Sitting_Idle"]],
		&"Wilf": [[&"RailNorth", &"Rail_Lean"], [&"Shelf", &""]],
	},
	Beat.SPEECH: {
		&"Sarr": [[&"Rail", &""]],
		&"Bram": [[&"Terrace1", &""]],
		&"Wilf": [[&"RailNorth", &"Rail_Lean"]],
	},
	Beat.AFTER: {
		&"Sarr": [[&"Desk", &"Write"]],
		&"Bram": [[&"Bench", &"Sitting_Idle"]],
		&"Wilf": [[&"SignalLamp", &"Lamp_Signal"]],
	},
	Beat.BEDTIME: {
		&"Sarr": [[&"Desk", &"Write"]],
		&"Bram": [[&"BunkBram", &"Sleep"]],
		&"Wilf": [[&"RailNorth", &"Rail_Lean"], [&"Telescope", &"Telescope"], [&"Stove", &"Warm_Hands"]],
	},
}
## The flags that can change which part it is.
const TELLING: Array[StringName] = [&"find_hideout_spyglass", &"home_wood_trip", &"home_notice",
		&"find_twins_flag", &"home_roll_read", &"home_quay_heard", &"home_bedtime", &"home_sent_up",
		&"home_twins_asleep"]
## Seconds between one sending of the signal and the next, for as long as Wilf is at the lamp.
const SIGNAL_EVERY: float = 24.0
## How long they do a thing before the next on a round, in seconds.
const STAY: Vector2 = Vector2(14.0, 26.0)

var beat: Beat = Beat.BEFORE

var _house: Node3D
var _rounds: Node3D
var _until_signal: float = 2.0
var _stood_down: bool = false


func _ready() -> void:
	set_physics_process(false)
	_open.call_deferred()


## Leaves the three of them to somebody else.
func stand_down() -> void:
	set_physics_process(false)
	_stood_down = true
	_house = null
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)
		Game.dialogue.restored.disconnect(_on_restored)


## Which part of the evening [param state] makes it.
static func beat_of(state: DialogueState) -> Beat:
	if state.is_set(&"home_sent_up") or state.is_set(&"home_twins_asleep"):
		return Beat.BEDTIME
	if state.is_set(&"home_quay_heard") or state.is_set(&"home_roll_read"):
		return Beat.AFTER
	if state.is_set(&"find_twins_flag") or state.is_set(&"home_notice"):
		return Beat.SPEECH
	if state.is_set(&"find_hideout_spyglass") or state.is_set(&"home_wood_trip"):
		return Beat.SAILS
	return Beat.BEFORE


func _physics_process(delta: float) -> void:
	if beat != Beat.AFTER:
		return
	_until_signal -= delta
	if _until_signal > 0.0:
		return
	var wilf: Islander = _routine(&"Wilf")
	# A conversation or a startle stops the lamp for a moment too.
	if wilf.current_stop() == null or wilf.crewmate.directed \
			or Onlooker.is_busy_reacting(wilf.crewmate):
		return
	_until_signal = SIGNAL_EVERY
	if _house.has_method(&"flash"):
		_house.call(&"flash", WatchSignal.PATTERN)
	Game.dialogue.set_flag(WatchSignal.SENT)


func _open() -> void:
	if not is_inside_tree() or _stood_down:
		return
	_house = get_node_or_null(HOUSE) as Node3D
	if _house == null:
		for who: StringName in WHO:
			_body(who).set_present(false)
		return
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_on_restored)
	_answer_for_the_watch()
	set_physics_process(true)
	_take_their_places(true)


func _exit_tree() -> void:
	stand_down()


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag in TELLING and beat_of(Game.dialogue) != beat:
		_take_their_places(false)


func _on_restored() -> void:
	_take_their_places(true)


# Everybody to what this part of the evening has them doing: on foot, or [param at_once] for a voyage
# that has just been loaded.
func _take_their_places(at_once: bool) -> void:
	beat = beat_of(Game.dialogue)
	_until_signal = 2.0
	if beat >= Beat.AFTER:
		Game.dialogue.set_flag(WatchSignal.SEEN)
	if beat == Beat.BEDTIME:
		Game.dialogue.set_flag(WatchSignal.SENT)
	# The last part's stay, as somebody may still be getting up from one of them.
	_rounds = Node3D.new()
	add_child(_rounds)
	for who: StringName in WHO:
		var duty: Array = DUTIES[beat][who]
		_give_a_round(who, duty, at_once)


func _give_a_round(who: StringName, duty: Array, at_once: bool) -> void:
	var round_there: Node3D = Node3D.new()
	round_there.name = who
	_rounds.add_child(round_there)
	for entry: Array in duty:
		var title: StringName = entry[0]
		var mark: Node3D = _house.get_node_or_null("Marks/%s" % title) as Node3D
		if mark == null:
			continue
		var stop: IslanderStop = IslanderStop.new()
		stop.name = title
		stop.animation = entry[1]
		stop.seconds = STAY if duty.size() > 1 else Vector2(900.0, 1200.0)
		round_there.add_child(stop)
		stop.global_transform = mark.global_transform
		if stop.animation == BedRest.SLEEP:
			stop.bed = _house.get_node_or_null("Marks/%s" % String(title).replace("Bunk", "Lie")) \
					as Node3D
	var routine: Islander = _routine(who)
	var first: IslanderStop = round_there.get_child(0) as IslanderStop
	if first == null:
		return
	routine.errand = null
	# They belong at the first of them, and go round from there.
	routine.move_home(first.global_transform)
	routine.home_seconds = Vector2(0.3, 0.6)
	_body(who).talk = &"" if first.bed != null else WatchDay.WHO[who]
	if at_once:
		routine.stops = round_there
		routine.start_over(true)
		_body(who).global_transform = Transform3D(
				Basis(Vector3.UP, first.global_rotation.y), first.global_position)
		_body(who).reset_physics_interpolation()
		routine.start_at(first)
	else:
		routine.change_round(round_there, first.global_transform)


# No clock here: it's the same evening all the way through.
func _answer_for_the_watch() -> void:
	# One evening, so one thing each.
	WatchFacts.answer({
		&"sarr_has_more": func() -> int: return int(WatchFacts.how_much(&"sarr") == 0),
		&"tully_has_more": func() -> int: return int(WatchFacts.how_much(&"tully") == 0),
		&"wilf_has_more": func() -> int: return int(WatchFacts.how_much(&"wilf") == 0),
		&"watch_evening": func() -> int: return 1,
		&"sarr_on_watch": func() -> int: return int(beat < Beat.AFTER),
		&"wilf_on_watch": func() -> int: return int(beat >= Beat.AFTER),
		&"watch_hour": func() -> int: return 20 if beat >= Beat.AFTER else 18,
	})


func _body(who: StringName) -> Crewmate:
	return get_node("../%s" % who) as Crewmate


func _routine(who: StringName) -> Islander:
	return _body(who).get_node(^"Routine") as Islander
