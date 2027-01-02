extends GameTestSuite
## The garrison in the campaign, which has no clock: what they do comes from the story's flags alone,
## whether they were set by watching, by skipping or by loading. And there's always something to say.

const WATCH: PackedScene = preload("res://scenes/prototype/intro/home_watch.tscn")
const MEETINGS: PackedScene = preload("res://scenes/prototype/first_voyage/days/watch_day.tscn")
const IDS: Dictionary[StringName, StringName] = {&"Sarr": &"sarr", &"Bram": &"tully",
		&"Wilf": &"wilf", &"Nell": &"nell", &"Tom": &"fisherman", &"Tess": &"tess",
		&"Ivo": &"bell_ringer", &"Otis": &"otis"}

var _world: Node3D
var _evening: WatchEvening


func before_test() -> void:
	Game.dialogue.reset()
	_world = auto_free(Node3D.new())
	var island: Node3D = Node3D.new()
	island.name = "Island"
	var house: WatchHouseStandIn = WatchHouseStandIn.new()
	house.name = "WatchHouse"
	island.add_child(house)
	_world.add_child(island)
	var people: Node3D = Node3D.new()
	people.name = "Islanders"
	_world.add_child(people)
	var watch: Node3D = WATCH.instantiate() as Node3D
	people.add_child(watch)
	_evening = watch.get_node(^"Evening") as WatchEvening
	add_child(_world)
	await get_tree().physics_frame
	await get_tree().physics_frame


func after_test() -> void:
	Game.dialogue.reset()


func test_the_announcement_changes_the_watch_for_good_however_it_comes() -> void:
	assert_int(_evening.beat).is_equal(WatchEvening.Beat.BEFORE)
	assert_bool(Game.dialogue.is_set(WatchSignal.SEEN)).is_false()
	Game.dialogue.set_flag(&"home_quay_heard")
	assert_int(_evening.beat).is_equal(WatchEvening.Beat.AFTER)
	assert_bool(Game.dialogue.is_set(WatchSignal.SEEN)).is_true()
	# Loaded afterwards: the same, and they're already there.
	var kept: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.reset()
	Game.dialogue.restore(kept)
	assert_int(_evening.beat).is_equal(WatchEvening.Beat.AFTER)
	var wilf: Crewmate = _evening.get_node(^"../Wilf") as Crewmate
	var lamp: Node3D = _world.get_node(^"Island/WatchHouse/Marks/SignalLamp") as Node3D
	assert_float(wilf.global_position.distance_to(lamp.global_position)).is_less(0.4)


func test_every_part_of_the_evening_has_somebody_at_the_post() -> void:
	for beat: WatchEvening.Beat in WatchEvening.DUTIES:
		for who: StringName in WatchEvening.WHO:
			assert_bool(WatchEvening.DUTIES[beat].has(who)).is_true()
	for facts: StringName in [&"sarr_on_watch", &"wilf_on_watch"] as Array[StringName]:
		assert_bool(Game.dialogue.is_fact(facts)).is_true()
	assert_int(Game.dialogue.value(&"sarr_on_watch")
			+ Game.dialogue.value(&"wilf_on_watch")).is_equal(1)


func test_whoever_relieves_whom_they_have_something_to_say() -> void:
	for guard: StringName in WatchRelief.WATCHES:
		assert_int(_plain(WatchRelief.FILE, &"late", [guard])).is_greater_equal(2)
		for relief: StringName in WatchRelief.WATCHES:
			if relief != guard:
				assert_int(_plain(WatchRelief.FILE, &"relief", [guard, relief])).is_greater_equal(2)


func test_every_meeting_has_lines_for_its_two_people() -> void:
	var day: WatchDay = auto_free(MEETINGS.instantiate() as WatchDay)
	var count: int = 0
	for child: Node in day.meetings.get_children():
		var meeting: DayMeeting = child as DayMeeting
		count += 1
		for moment: StringName in meeting.moments:
			assert_int(_plain(day.meetings.file, moment, [meeting.one, meeting.other])) \
					.override_failure_message("%s repeats itself." % meeting.name).is_greater_equal(3)
	assert_int(count).is_greater(0)


# How many remarks for a moment can be said by exactly these people with nothing in the story set.
func _plain(file: StringName, moment: StringName, people: Array[StringName]) -> int:
	var found: int = 0
	for remark: Remark in DialogueLibrary.remarks(file):
		var fits: bool = remark.moment == moment and remark.guard == "" \
				and remark.speakers.size() == people.size()
		for who: StringName in people:
			fits = fits and remark.speakers.has(IDS[who])
		found += int(fits)
	return found
