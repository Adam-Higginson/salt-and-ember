class_name WatchDay
extends Node3D
## The garrison's day in First Voyage: their timetables (the [DayPlan]s here), the relief, what they
## share with the rest of the island, and what they do when the white arch is seen. Instanced in
## [code]village_day.tscn[/code], whose [VillageDay] moves them like everybody else.
##
## They live in a real room, so without the watch house there's no garrison, and nothing here runs.

## Each of them by their name in the timetable, and the id of their [Person] and dialogue. Bram is
## [code]tully[/code]: [code]bram[/code] is the blacksmith from the old restaurant.
const WHO: Dictionary[StringName, StringName] = {
	&"Sarr": &"sarr", &"Bram": &"tully", &"Wilf": &"wilf",
}
## What the voyage's save calls this.
const SECTION: String = "watch"
## Where the house is, from the world.
const HOUSE: NodePath = ^"Island/WatchHouse"
## How near you have to be to somebody asleep to hear them, in metres, and how often.
const BESIDE: float = 1.6
const MURMUR_EVERY: float = 40.0

@export var relief: WatchRelief
@export var meetings: DayMeetings
@export var signals: WatchSignal

var house: Node3D

var _village: VillageDay
var _clock: VoyageClock
var _murmur: Exchange = Exchange.new()
var _until_murmur: float = 0.0
## The day the arch was seen, for what comes of it slowly.
var _seen_on: int = 0


func setup(world: Node3D, village: VillageDay, clock: VoyageClock) -> void:
	_village = village
	_clock = clock
	(world.get_node(^"Islanders/Watch/Evening") as WatchEvening).stand_down()
	house = world.get_node_or_null(HOUSE) as Node3D
	if house == null:
		for who: StringName in WHO:
			(world.get_node("Islanders/Watch/%s" % who) as Crewmate).set_present(false)
		return
	relief.setup(village, clock, house.get_node(^"Marks/Post") as Node3D)
	signals.setup(village, clock, relief, house)
	meetings.setup(village, clock)
	signals.sighted.connect(func() -> void: _seen_on = _clock.day())
	_answer_for_the_watch()


## Whether there's a garrison at all.
func is_here() -> bool:
	return house != null


## Lets you talk to all three of them, through [param talk].
func talk_through(talk: ResidentTalk) -> void:
	if house == null:
		return
	for who: StringName in WHO:
		talk.offer(who, _village.residents[who].body, WHO[who])


func pack() -> Dictionary:
	return {"seen_on": _seen_on, "meetings": meetings.to_dict()}


## Has it back. The flags must be back already, and the village is settled after.
func unpack(kept: Dictionary) -> void:
	_seen_on = int(str(kept.get("seen_on", 0)).to_float())
	var shared: Dictionary = kept.get("meetings", {})
	meetings.restore(shared)


func _physics_process(delta: float) -> void:
	if house == null:
		return
	if house.has_method(&"set_bunk_taken"):
		for who: StringName in WHO:
			house.call(&"set_bunk_taken", who, _village.residents[who].routine.is_abed())
	_until_murmur -= delta
	if _murmur.go_on() or _until_murmur > 0.0:
		return
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	for who: StringName in WHO:
		var body: Crewmate = _village.residents[who].body
		if player != null and body.asleep \
				and player.global_position.distance_to(body.global_position) < BESIDE:
			_until_murmur = MURMUR_EVERY
			_murmur.begin(WatchRelief.FILE, &"asleep", [body], _clock.total)


func _answer_for_the_watch() -> void:
	var answers: Dictionary[StringName, Callable] = {
		&"watch_hour": func() -> int: return floori(_clock.now() / 60.0),
		&"watch_late": func() -> int: return roundi(relief.minutes_late()),
		&"watch_days": func() -> int: return _days_since(),
	}
	for who: StringName in WHO:
		answers[StringName("%s_on_watch" % WHO[who])] = func() -> int:
			return int(relief.holder == who)
	WatchFacts.answer(answers)


func _days_since() -> int:
	return _clock.day() - _seen_on if Game.dialogue.is_set(WatchSignal.SEEN) else 0
