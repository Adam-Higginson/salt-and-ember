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
const MURMUR_EVERY: float = 300.0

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
## The day each last let out some of what's on their mind, by their dialogue's id.
var _told_on: Dictionary[StringName, int] = {}
## Whose bunk you're beside: they murmur as you come, and not again while you stay.
var _beside: StringName = &""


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
	(village.residents[&"Sarr"].body.get_node(^"Cap") as OfficersCap).setup(village,
			house.get_node_or_null(^"Marks/CapPeg/Cap") as Node3D)
	signals.sighted.connect(func() -> void: _seen_on = _clock.day())
	Game.dialogue.flag_changed.connect(_on_flag_changed)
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
	var told: Dictionary = {}
	for id: StringName in _told_on:
		told[String(id)] = _told_on[id]
	return {"seen_on": _seen_on, "told_on": told, "meetings": meetings.to_dict()}


## Has it back. The flags must be back already, and the village is settled after.
func unpack(kept: Dictionary) -> void:
	_seen_on = int(str(kept.get("seen_on", 0)).to_float())
	_told_on.clear()
	var told: Dictionary = kept.get("told_on", {})
	for id: Variant in told:
		_told_on[StringName(str(id))] = int(str(told[id]).to_float())
	var shared: Dictionary = kept.get("meetings", {})
	meetings.restore(shared)


func _physics_process(delta: float) -> void:
	if house == null:
		return
	_until_murmur -= delta
	if _murmur.go_on():
		return
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	var near: StringName = &""
	for who: StringName in WHO:
		var body: Crewmate = _village.residents[who].body
		if player != null and body.asleep \
				and player.global_position.distance_to(body.global_position) < BESIDE:
			near = who
	if near == _beside:
		return
	_beside = near
	if near != &"" and _until_murmur <= 0.0:
		_until_murmur = MURMUR_EVERY
		_murmur.begin(WatchRelief.FILE, &"asleep", [_village.residents[near].body], _clock.total)


func _on_flag_changed(flag: StringName, _value: int) -> void:
	var id: StringName = WatchFacts.who_told(flag)
	if id != &"":
		_told_on[id] = _clock.day()


func _answer_for_the_watch() -> void:
	var answers: Dictionary[StringName, Callable] = {
		&"watch_hour": func() -> int: return floori(_clock.now() / 60.0),
		&"watch_late": func() -> int: return roundi(relief.minutes_late()),
		&"watch_days": func() -> int: return _days_since(),
		&"watch_odd": func() -> int: return _clock.day() % 2,
	}
	for who: StringName in WHO:
		var id: StringName = WHO[who]
		answers[StringName("%s_has_more" % id)] = func() -> int:
			var told_on: int = _told_on.get(id, 0)
			return int(told_on != _clock.day())
		answers[StringName("%s_on_watch" % WHO[who])] = func() -> int:
			return int(relief.holder == who)
	WatchFacts.answer(answers)


func _days_since() -> int:
	return _clock.day() - _seen_on if Game.dialogue.is_set(WatchSignal.SEEN) else 0
