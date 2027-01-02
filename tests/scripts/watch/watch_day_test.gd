extends GameTestSuite
## The harbour garrison on the real island: the post is always kept, everybody sleeps and eats and can
## get to their watch, what they share ends cleanly, and the sighting happens once.

const IslandRun = preload("res://scripts/first_voyage/island.gd")
const WHO: Array[StringName] = [&"Sarr", &"Bram", &"Wilf"]
## How fast people walk, in metres for each minute by the clock.
const METRES_A_MINUTE: float = 1.1 * 75.0 / 60.0
## How much longer a walk takes with people to greet on it, and the least they stay after a long one.
const GREETINGS: float = 1.25
const LONG_WALK: float = 30.0
const STAYS: float = 8.0

var _run: IslandRun


func before() -> void:
	_run = IslandRun.new()
	_run.continue_voyage = false
	_run.book.prefix = "user://watch_day_test_%d" % OS.get_process_id()
	add_child(_run)
	await physics_ticks_here(6)


func after() -> void:
	for file: String in DirAccess.get_files_at("user://"):
		if file.begins_with(_run.book.prefix.get_file()):
			DirAccess.remove_absolute("user://" + file)
	_run.free()


func before_test() -> void:
	_run.days.story.restore({})
	_run.days.village.recall_everybody()
	Game.dialogue.clear(WatchSignal.SEEN)
	Game.dialogue.clear(WatchSignal.SENT)
	_run.days.go_to(9 * 60)


func test_they_all_sleep_and_eat_every_day() -> void:
	for who: StringName in WHO:
		var blocks: Array[DayBlock] = _run.days.village.residents[who].plan.blocks()
		var asleep: int = 0
		var meals: int = 0
		var mugs: int = 0
		for i: int in blocks.size():
			var next: int = blocks[(i + 1) % blocks.size()].minute()
			if blocks[i].lies_on != "":
				asleep += posmod(next - blocks[i].minute(), VoyageClock.DAY)
			if String(blocks[i].clip).ends_with("_Eat"):
				meals += 1
			elif String(blocks[i].clip).ends_with("_Drink"):
				mugs += 1
		assert_int(asleep).override_failure_message("%s sleeps %d minutes." % [who, asleep]) \
				.is_greater_equal(7 * 60)
		# Seen at it, whatever the block is called.
		assert_int(meals).override_failure_message("%s never eats." % who).is_greater_equal(1)
		assert_int(meals + mugs).is_greater_equal(2)


func test_everybody_can_walk_to_the_next_thing_in_time() -> void:
	var village: VillageDay = _run.days.village
	for who: StringName in WHO:
		var blocks: Array[DayBlock] = village.residents[who].plan.blocks()
		for i: int in blocks.size():
			var block: DayBlock = blocks[i]
			var before_it: DayBlock = blocks[i - 1]
			# From wherever in their last round they have furthest to come.
			var length: float = _walk_length(village, before_it.global_position, block.global_position)
			for stop: Node in before_it.get_children():
				if stop is IslanderStop:
					length = maxf(length, _walk_length(village, (stop as IslanderStop).global_position,
							block.global_position))
			var minutes: float = length / METRES_A_MINUTE
			var spare: int = posmod(blocks[(i + 1) % blocks.size()].minute() - block.minute(),
					VoyageClock.DAY)
			if block.post:
				spare = posmod(WatchRelief.WATCHES[who] - block.minute(), VoyageClock.DAY)
			# They stop to greet people on the way, and a long walk is for something at the end of it.
			minutes = minutes * GREETINGS + (STAYS if minutes > LONG_WALK else 0.0)
			assert_float(minutes).override_failure_message("%s needs %.0f minutes to %s, and has %d."
					% [who, minutes, block.name, spare]).is_less(float(spare))


func test_the_post_is_kept_at_every_hour_you_wake_at() -> void:
	var relief: WatchRelief = _run.days.watch.relief
	for half: int in 48:
		_run.days.go_to(half * 30)
		await physics_ticks_here(2)
		assert_str(String(relief.holder)).is_equal(String(WatchRelief.on_duty_at(half * 30.0)))
		assert_bool(relief.is_kept()).is_true()
		assert_bool(relief.is_handing_over()).is_false()


func test_a_late_relief_is_waited_for_and_then_takes_over() -> void:
	var village: VillageDay = _run.days.village
	var relief: WatchRelief = _run.days.watch.relief
	_run.days.go_to(11 * 60 + 30)
	village.lend(&"Sarr", self)
	_run.days.clock.wait_until(12 * 60 + 40)
	await physics_ticks_here(30)
	assert_str(String(relief.holder)).is_equal("Bram")
	assert_bool(relief.is_kept()).is_true()
	assert_float(relief.minutes_late()).is_greater(30.0)
	# The holder's own next thing waits too, however long it is.
	assert_bool(village.doing(&"Bram").post).is_true()
	# The next one on is Wilf: whoever comes takes it from whoever is there.
	_run.days.clock.wait_until(19 * 60 + 50)
	await physics_ticks_here(30)
	assert_str(String(relief.holder)).is_equal("Bram")
	village.put_at(&"Bram", _mark("Post"))
	village.put_at(&"Wilf", _mark("Handover"))
	assert_bool(await _until_held_by(&"Wilf")).is_true()
	village.give_back(&"Sarr", self)
	assert_bool(relief.is_kept()).is_true()


func test_an_early_relief_keeps_the_watch() -> void:
	var relief: WatchRelief = _run.days.watch.relief
	_run.days.go_to(11 * 60 + 43)
	_run.days.village.put_at(&"Sarr", _mark("Handover"))
	assert_bool(await _until_held_by(&"Sarr")).is_true()
	assert_float(relief.minutes_late()).is_equal(0.0)
	# Till nearly the hour, with Bram beside them and still on his watch by the clock.
	var held: bool = true
	while _run.days.clock.now() < 11 * 60 + 59:
		relief.exchange.stop()
		await get_tree().physics_frame
		held = held and relief.holder == &"Sarr" and relief.part in [
				WatchRelief.Part.KEEPING, WatchRelief.Part.PARTING]
	assert_str(String(relief.on_duty())).is_equal("Bram")
	assert_bool(held).is_true()


func test_a_handover_broken_off_leaves_the_old_guard_and_is_done_again() -> void:
	var village: VillageDay = _run.days.village
	var relief: WatchRelief = _run.days.watch.relief
	_run.days.go_to(11 * 60 + 51)
	village.put_at(&"Sarr", _mark("Handover"))
	assert_bool(await _until(relief.is_handing_over, 1800)).is_true()
	assert_str(String(relief.holder)).is_equal("Bram")
	village.lend(&"Sarr", self)
	await physics_ticks_here(5)
	assert_bool(relief.is_handing_over()).is_false()
	assert_str(String(relief.holder)).is_equal("Bram")
	assert_bool(village.is_held(&"Bram")).is_false()
	village.give_back(&"Sarr", self)
	village.put_at(&"Sarr", _mark("Handover"))
	assert_bool(await _until_held_by(&"Sarr")).is_true()


func test_loading_in_the_middle_of_a_relief_settles() -> void:
	var relief: WatchRelief = _run.days.watch.relief
	_run.days.go_to(12 * 60 + 2)
	_run.days.village.put_at(&"Bram", _mark("Rail"))
	_run._save()
	assert_bool(_run._load_checkpoint()).is_true()
	await physics_ticks_here(3)
	assert_str(String(relief.holder)).is_equal("Sarr")
	assert_bool(relief.is_kept() and not relief.is_handing_over()).is_true()


func test_a_voyage_kept_inside_the_house_goes_on_there() -> void:
	var house: Node3D = _run.days.watch.house
	var before: Vector3 = _run.player.global_position
	for spot: Vector3 in [Vector3(-5.6, 0.05, -1.6), Vector3(-2.42, 0.05, -2.4)] as Array[Vector3]:
		_run.player.global_position = house.to_global(spot)
		_run.player.reset_motion()
		await physics_ticks_here(20)
		_run._save()
		_run.player.global_position = before
		assert_bool(_run._load_checkpoint()).is_true()
		await physics_ticks_here(20)
		var at: Vector3 = house.to_local(_run.player.global_position)
		assert_float(at.distance_to(spot)).override_failure_message("Loaded at %s" % at) \
				.is_less(0.5)
	_run.player.global_position = before
	_run.player.reset_motion()


func test_something_shared_ends_cleanly_when_one_is_wanted() -> void:
	var village: VillageDay = _run.days.village
	var meetings: DayMeetings = _run.days.watch.meetings
	_run.days.go_to(9 * 60 + 5)
	village.put_at(&"Nell", village.residents[&"Nell"].block)
	village.put_at(&"Sarr", village.residents[&"Sarr"].block)
	assert_bool(await _until(func() -> bool: return meetings.running != null, 600)).is_true()
	village.lend(&"Nell", self)
	assert_object(meetings.running).is_null()
	assert_bool(village.is_held(&"Sarr")).is_false()
	assert_bool(village.residents[&"Sarr"].routine.animator.is_directed()).is_false()
	village.give_back(&"Nell", self)


func test_the_arch_is_seen_once_reported_once_and_remembered() -> void:
	var days: VoyageDays = _run.days
	_run.hut.recognised.emit()
	assert_bool(Game.dialogue.is_set(WatchSignal.SEEN)).is_true()
	assert_bool(days.watch.signals.sight()).is_false()
	await physics_ticks_here(5)
	var signaller: StringName = days.watch.signals.signaller
	assert_str(String(signaller)).is_not_empty()
	assert_str(String(signaller)).is_not_equal(String(days.watch.relief.holder))
	# Put away before it's sent, and it's still to be sent.
	_run._save()
	Game.dialogue.clear(WatchSignal.SEEN)
	assert_bool(_run._load_checkpoint()).is_true()
	assert_bool(days.watch.signals.is_due()).is_true()
	await physics_ticks_here(5)
	signaller = days.watch.signals.signaller
	days.village.put_at(signaller, _mark("SignalLamp"))
	assert_bool(await _until(days.watch.signals.is_sending, 300)).is_true()
	days.watch.signals.hurry()
	assert_bool(await _until(
			func() -> bool: return Game.dialogue.is_set(WatchSignal.SENT), 300)).is_true()
	assert_bool(days.village.is_held(signaller)).is_false()
	_run._save()
	assert_bool(_run._load_checkpoint()).is_true()
	await physics_ticks_here(20)
	assert_bool(days.watch.signals.is_due()).is_false()
	assert_str(String(days.watch.signals.signaller)).is_empty()


func test_whoever_signals_still_goes_to_the_lamp_when_their_day_moves_on() -> void:
	var days: VoyageDays = _run.days
	days.go_to(9 * 60 + 47)
	days.watch.signals.sight()
	assert_bool(await _until(
			func() -> bool: return days.watch.signals.signaller != &"", 300)).is_true()
	var who: StringName = days.watch.signals.signaller
	var was: DayBlock = days.village.doing(who)
	days.clock.wait_until(9 * 60 + 52)
	assert_bool(await _until(func() -> bool: return days.village.doing(who) != was, 300)).is_true()
	await physics_ticks_here(5)
	assert_bool(days.village.belongs_at(days.watch.signals.signaller, _mark("SignalLamp"))).is_true()
	assert_bool(days.watch.signals.is_sending()).is_false()


func test_they_walk_to_work_and_to_bed_and_begin_when_they_are_there() -> void:
	var wilf: VillageDay.Resident = _run.days.village.residents[&"Wilf"]
	_run.days.go_to(4 * 60 + 59)
	await physics_ticks_here(2)
	assert_str(wilf.block.lies_on).is_empty()
	var bed: Vector3 = _mark("LieWilf").global_position
	var early: bool = false
	for tick: int in 2400:
		await physics_ticks_here(1)
		if wilf.routine.is_abed():
			break
		early = early or wilf.routine.animator.idle_animation == BedRest.SLEEP
	assert_bool(early).is_false()
	assert_bool(wilf.routine.is_abed()).is_true()
	assert_bool(await _until(func() -> bool:
			return wilf.body.global_position.distance_to(bed) < 0.05, 600)).is_true()
	assert_bool(await _until(func() -> bool:
			return BunkBlanket.on(_mark("LieWilf")).lies == BunkBlanket.Lies.DRAWN_UP, 600)).is_true()


func test_the_cap_is_on_its_peg_whenever_sarr_is_at_home() -> void:
	var cap: OfficersCap = _run.days.village.residents[&"Sarr"].body.get_node(^"Cap") as OfficersCap
	for when: Array in [[9 * 60, true], [14 * 60, false], [23 * 60, false], [7 * 60, true]]:
		var minute: int = when[0]
		var out: bool = when[1]
		_run.days.go_to(minute)
		await physics_ticks_here(5)
		assert_bool(cap.is_carried()).override_failure_message("At %d" % minute).is_equal(out)


func test_out_of_bed_the_boots_belong_on_the_floor_and_not_where_the_body_is() -> void:
	_run.days.go_to(2 * 60)
	await physics_ticks_here(3)
	var bram: VillageDay.Resident = _run.days.village.residents[&"Bram"]
	var model: CharacterModel = bram.routine.animator.character
	var rest: BedRest = bram.body.get_node(^"BedRest") as BedRest
	var high: float = bram.body.global_position.y
	rest.get_up(&"Idle")
	var carried: bool = false
	for tick: int in 900:
		await physics_ticks_here(1)
		if not is_instance_valid(rest) or rest.is_queued_for_deletion():
			break
		if model != null and bram.body.global_position.y < high - 0.1:
			carried = carried or model.floor_below > 0.05
	assert_bool(is_instance_valid(rest) and not rest.is_queued_for_deletion()).is_false()
	assert_float(bram.body.global_position.y).is_less(high - 0.3)
	# The real bodies aren't in every copy of the game.
	if model != null:
		assert_bool(carried).is_true()
		assert_float(model.floor_below).is_equal(0.0)


func test_nobody_asleep_is_woken_to_talk() -> void:
	_run.days.go_to(2 * 60)
	await physics_ticks_here(3)
	var bram: VillageDay.Resident = _run.days.village.residents[&"Bram"]
	assert_bool(bram.body.asleep).is_true()
	_run.player.global_position = bram.body.global_position
	assert_str(_run.inn_talk.prompt()).is_empty()


# Until [param who] has the post. They don't say all of it: how long it takes isn't what's tested.
func _until_held_by(who: StringName) -> bool:
	var relief: WatchRelief = _run.days.watch.relief
	return await _until(func() -> bool:
		relief.exchange.stop()
		return relief.holder == who, 1200)


func _mark(title: String) -> Node3D:
	return _run.days.watch.house.get_node("Marks/" + title) as Node3D


func _until(done: Callable, ticks: int) -> bool:
	for i: int in ticks:
		if done.call():
			return true
		await get_tree().physics_frame
	return false


func physics_ticks_here(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func test_each_lets_out_one_thing_a_day_however_often_you_ask() -> void:
	_run.days.go_to(14 * 60)
	assert_int(Game.dialogue.value(&"sarr_has_more")).is_equal(1)
	Game.dialogue.add(&"talked.sarr.watch_day")
	assert_int(Game.dialogue.value(&"sarr_has_more")).is_equal(1)
	Game.dialogue.add(&"talked.sarr.letters_1")
	assert_int(Game.dialogue.value(&"sarr_has_more")).is_equal(0)
	assert_int(Game.dialogue.value(&"wilf_has_more")).is_equal(1)
	_run._save()
	assert_bool(_run._load_checkpoint()).is_true()
	await physics_ticks_here(3)
	assert_int(Game.dialogue.value(&"sarr_has_more")).is_equal(0)
	_run.days.clock.wait_until(9 * 60)
	assert_int(Game.dialogue.value(&"sarr_has_more")).is_equal(1)
	Game.dialogue.clear(&"talked.sarr.letters_1")
	Game.dialogue.clear(&"talked.sarr.watch_day")


func test_the_arch_stays_chalked_on_the_slate() -> void:
	var house: WatchHouse = _run.days.watch.house as WatchHouse
	await physics_ticks_here(3)
	assert_bool(house.slate_arch.visible).is_false()
	Game.dialogue.set_flag(WatchSignal.SENT)
	_run._save()
	assert_bool(_run._load_checkpoint()).is_true()
	await physics_ticks_here(3)
	assert_bool(house.slate_arch.visible).is_true()


func test_they_have_every_gesture_they_talk_with() -> void:
	for who: StringName in WHO:
		var body: Crewmate = _run.days.village.residents[who].body
		var model: CharacterModel = body.get_node(^"Model/Character") as CharacterModel
		var animator: CrewAnimator = body.get_node(^"Animator") as CrewAnimator
		for clip: StringName in animator.talk_animations:
			assert_bool(model.parts_override.whole_clips.has(clip)).override_failure_message(
					"%s has no %s." % [who, clip]).is_true()


func test_nobody_is_talked_to_through_a_wall() -> void:
	_run.days.go_to(21 * 60)
	await physics_ticks_here(3)
	var sarr: Crewmate = _run.days.village.residents[&"Sarr"].body
	var talk: ResidentTalk = _run.find_children("*", "ResidentTalk", true, false)[0] as ResidentTalk
	var house: Node3D = _run.days.watch.house
	var at: Vector3 = house.to_local(sarr.global_position)
	_run.player.global_position = house.to_global(Vector3(at.x - 0.9, at.y, at.z + 0.6))
	await physics_ticks_here(2)
	assert_str(talk.prompt()).contains("Sarr")
	_run.player.global_position = house.to_global(Vector3(at.x, at.y, -6.7))
	assert_float(_run.player.global_position.distance_to(sarr.global_position)) \
			.is_less(ResidentTalk.REACH)
	assert_str(talk.prompt()).is_empty()


func test_nobody_behind_you_is_offered() -> void:
	_run.days.go_to(21 * 60)
	await physics_ticks_here(3)
	var sarr: Crewmate = _run.days.village.residents[&"Sarr"].body
	var talk: ResidentTalk = _run.find_children("*", "ResidentTalk", true, false)[0] as ResidentTalk
	var house: Node3D = _run.days.watch.house
	var at: Vector3 = house.to_local(sarr.global_position)
	_run.player.global_position = house.to_global(Vector3(at.x - 0.9, at.y, at.z + 0.6))
	await physics_ticks_here(2)
	var to_them: Vector3 = (sarr.global_position - _run.player.global_position).slide(Vector3.UP)
	_run.player.face_towards(sarr.global_position)
	assert_str(talk.prompt()).contains("Sarr")
	_run.player.face_towards(_run.player.global_position - to_them)
	assert_str(talk.prompt()).is_empty()


func _walk_length(village: VillageDay, from: Vector3, to: Vector3) -> float:
	var length: float = 0.0
	var at: Vector3 = from
	for point: Vector3 in village.paths.route_in_world(from, to):
		length += at.distance_to(point)
		at = point
	return length + at.distance_to(to)
