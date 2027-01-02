extends GameTestSuite
## The village by the clock, on the real island: everybody has a whole day, only one thing
## moves each of them, and the boat, the story and a loaded voyage can all borrow and return.

const IslandRun = preload("res://scripts/first_voyage/island.gd")
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const NOON: int = 12 * 60
const LATE: int = 23 * 60 + 30

var _run: IslandRun


# One island for the whole suite: starting it is what takes the time.
func before() -> void:
	_run = IslandRun.new()
	_run.continue_voyage = false
	_run.book.prefix = "user://voyage_days_test_%d" % OS.get_process_id()
	add_child(_run)
	await _ticks(6)


func after() -> void:
	_forget(_run.book.prefix)
	_run.free()


func before_test() -> void:
	_run.days.story.restore({})
	_run.days.village.recall_everybody()
	_run.days.go_to(NOON)


func test_everybody_has_a_way_home_every_night() -> void:
	var village: VillageDay = _run.days.village
	assert_int(village.residents.size()).is_greater(10)
	for who: VillageDay.Resident in village.residents.values():
		var blocks: Array[DayBlock] = who.plan.blocks()
		# The garrison sleep in their own bunks, in a room you can walk into, at any hour.
		var beds: Array[DayBlock] = blocks.filter(
				func(block: DayBlock) -> bool: return block.lies_on != "")
		if beds.is_empty():
			assert_object(who.door).override_failure_message(
					"%s has no door." % who.name).is_not_null()
			assert_bool(blocks[-1].indoors).override_failure_message(
					"%s has nowhere to sleep." % who.name).is_true()
		for i: int in blocks.size() - 1:
			assert_int(blocks[i].minute()).is_less(blocks[i + 1].minute())


func test_two_days_running_and_everybody_in_by_night() -> void:
	var days: VoyageDays = _run.days
	for day: int in 2:
		days.clock.wait_until(NOON)
		days.village.settle()
		for who: StringName in days.village.residents:
			assert_bool(days.village.is_about(who)).override_failure_message(
					"%s isn't about at noon." % who).is_true()
		days.clock.wait_until(LATE)
		days.village.settle()
		for who: StringName in days.village.residents:
			if days.village.residents[who].door == null:
				# Somebody has the harbour's watch. The others are in bed.
				assert_bool(days.village.is_in_bed(who) or days.village.doing(who).post) \
						.override_failure_message("%s is up all night." % who).is_true()
				continue
			assert_bool(days.village.is_indoors(who)).override_failure_message(
					"%s is out all night." % who).is_true()
			assert_bool(days.village.residents[who].body.is_present()).is_false()


func test_coming_out_is_through_the_door() -> void:
	var village: VillageDay = _run.days.village
	var tom: VillageDay.Resident = village.residents[&"Tom"]
	_run.days.go_to(tom.plan.blocks()[0].minute() - 1)
	assert_bool(village.is_indoors(&"Tom")).is_true()
	_run.days.clock.wait_until(tom.plan.blocks()[0].minute())
	var seen: bool = false
	for i: int in 600:
		await _ticks(1)
		if tom.body.is_present():
			seen = true
			break
	assert_bool(seen).is_true()
	assert_float(tom.body.global_position.distance_to(tom.door.inside())).is_less(1.5)


func test_somebody_talking_is_not_marched_off() -> void:
	var village: VillageDay = _run.days.village
	var bea: VillageDay.Resident = village.residents[&"Bea"]
	var next: DayBlock = bea.plan.blocks()[2]
	_run.days.go_to(next.minute() - 1)
	bea.body.head.say_now("Hold on, I’m telling you something.")
	_run.days.clock.wait_until(next.minute())
	await _ticks(10)
	assert_object(village.doing(&"Bea")).is_not_same(next)


func test_the_story_borrows_an_hour_and_gives_it_back() -> void:
	var days: VoyageDays = _run.days
	var began: float = days.clock.total
	days.story.offer(&"stand_in")
	days.clock.wait_until(LATE)
	days.clock.wait_until(NOON)
	# Two days on, nothing has started by itself.
	assert_str(String(days.story.running)).is_empty()
	assert_array(days.story.waiting).contains([&"stand_in"])
	days.village.settle()
	var before_it: float = days.clock.total
	assert_float(before_it).is_greater(began)
	assert_bool(days.story.begin(&"stand_in", LATE, [&"Clem", &"Bea"])).is_true()
	assert_bool(days.story.begin(&"another", NOON)).is_false()
	await await_idle_frame()
	await _ticks(20)
	assert_float(days.clock.total).is_equal(before_it)
	assert_float(days.sky.dark).is_greater(0.9)
	assert_bool(days.village.is_lent(&"Clem")).is_true()
	assert_bool(days.village.is_lent(&"Tom")).is_false()
	days.story.finish()
	assert_float(days.clock.total).is_equal(before_it)
	assert_bool(days.village.is_lent(&"Clem")).is_false()
	assert_bool(days.clock.is_paused()).is_false()


func test_a_story_that_ends_at_dusk_leaves_it_dusk() -> void:
	var days: VoyageDays = _run.days
	days.story.begin(&"stand_in", 15 * 60, [&"Clem"])
	days.story.finish(19 * 60)
	assert_int(days.clock.minutes()).is_equal(19 * 60)


func test_a_story_put_away_in_the_middle_is_offered_again() -> void:
	var story: DayStory = _run.days.story
	var stopped: Array[StringName] = []
	var hear: Callable = func(id: StringName) -> void: stopped.append(id)
	story.cancelled.connect(hear)
	story.offer(&"stand_in")
	story.offer(&"another")
	story.begin(&"stand_in", LATE, [&"Bea"])
	_run._save()
	assert_bool(_run._load_checkpoint()).is_true()
	story.cancelled.disconnect(hear)
	assert_array(story.waiting).is_equal([&"stand_in", &"another"])
	assert_array(stopped).is_equal([&"stand_in"])
	assert_bool(_run.days.village.is_lent(&"Bea")).is_false()
	assert_bool(_run.days.clock.is_paused()).is_false()
	await _check_tool_cleanup()


func test_somebody_lent_twice_is_kept_till_both_are_done() -> void:
	var village: VillageDay = _run.days.village
	village.lend(&"Bea", self)
	_run.days.story.begin(&"stand_in", NOON, [&"Bea"])
	village.give_back(&"Bea", self)
	assert_bool(village.is_lent(&"Bea")).is_true()
	_run.days.story.finish()
	assert_bool(village.is_lent(&"Bea")).is_false()


func test_somebody_woken_and_not_moved_goes_back_to_bed() -> void:
	var village: VillageDay = _run.days.village
	_run.days.go_to(LATE)
	village.lend(&"Tom", self)
	var tom: VillageDay.Resident = village.residents[&"Tom"]
	assert_bool(tom.body.is_present()).is_true()
	assert_float(tom.body.global_position.distance_to(tom.door.outside())).is_less(0.5)
	village.give_back(&"Tom", self)
	assert_bool(village.is_indoors(&"Tom")).is_true()
	assert_bool(tom.body.is_present()).is_false()


func test_the_walk_to_the_west_boat_has_no_cross_country_gap() -> void:
	var route: PackedVector3Array = _run.days.village.paths.route_in_world(
			IslandRun.LOOKOUT, RowingMate.AT_WEST)
	assert_bool(route.is_empty()).is_false()
	for i: int in range(1, route.size()):
		assert_float(route[i].distance_to(route[i - 1])).is_less(10.0)


func test_clem_is_there_again_after_rowing_to_either_shore() -> void:
	var bow: Node3D = _run.rowing.get_node(^"Rowboat/Clem") as Node3D
	for berth: Vector3 in [DayRowing.BERTH, DayRowing.WEST, DayRowing.ISLAND_BERTH]:
		await _row_out_with_clem()
		assert_bool(_run.clem.is_present()).is_false()
		assert_bool(bow.visible).is_true()
		_run.rowing.boat.global_position = berth
		assert_bool(_run.rowing.land()).is_true()
		assert_bool(_run.clem.is_present()).is_true()
		assert_bool(bow.visible).is_false()
		# Long enough to have dropped through whatever they were stood on.
		await _ticks(30)
		assert_float(_run.clem.global_position.distance_to(_run.player.global_position)).is_less(6.0)
		assert_float(absf(_run.clem.global_position.y - _run.player.global_position.y)).is_less(1.0)
	assert_bool(_run.days.village.is_lent(&"Clem")).is_true()
	_run.days.mate.bring_home()
	assert_bool(_run.days.village.is_lent(&"Clem")).is_false()


func test_the_boat_going_home_leaves_a_story_its_clem() -> void:
	await _row_out_with_clem()
	_run.rowing.boat.global_position = DayRowing.ISLAND_BERTH
	assert_bool(_run.rowing.land()).is_true()
	_run.days.story.begin(&"stand_in", NOON, [&"Clem"])
	var mark: Vector3 = _run.player.global_position
	_run.clem.global_position = mark
	_run.days.mate.bring_home()
	assert_vector(_run.clem.global_position).is_equal(mark)
	assert_bool(_run.days.mate.along).is_false()
	assert_bool(_run.rowing.at_island()).is_false()
	assert_bool(_run.days.village.is_lent(&"Clem")).is_true()
	_run.days.story.finish()
	assert_bool(_run.days.village.is_lent(&"Clem")).is_false()


func test_loading_at_sea_leaves_one_clem() -> void:
	var days: VoyageDays = _run.days
	var bow: Node3D = _run.rowing.get_node(^"Rowboat/Clem") as Node3D
	await _row_out_with_clem()
	_run._save()
	assert_bool(_run._load_checkpoint()).is_true()
	assert_bool(_run.rowing.aboard and bow.visible).is_true()
	assert_bool(_run.clem.is_present()).is_false()
	assert_bool(days.village.is_lent(&"Clem")).is_true()
	# Now a voyage kept while rowing alone at night, had back while out with Clem.
	_run.rowing.recover()
	days.go_to(LATE)
	_run.player.global_position = DayRowing.WEST_PIER
	assert_bool(_run.rowing.board()).is_true()
	_run._save()
	_run.rowing.recover()
	await _row_out_with_clem()
	assert_bool(_run._load_checkpoint()).is_true()
	assert_bool(_run.rowing.aboard).is_true()
	assert_bool(bow.visible).is_false()
	assert_bool(days.village.is_indoors(&"Clem")).is_true()
	assert_bool(_run.clem.is_present()).is_false()
	_run.rowing.recover()
	await _check_tool_cleanup()


func test_resting_again_at_once_is_still_in_the_dark() -> void:
	var rest: DayRest = _run.days.rest
	var spot: RestSpot = _run.days.village.rest_spots()[0]
	_run.player.global_position = spot.stands_at()
	_run.player.reset_motion()
	await _ticks(20)
	var press: InputEventAction = InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	for i: int in 2:
		rest.use()
		rest.choose(press)
		while rest.is_busy and i == 0:
			await get_tree().process_frame
	await _run.days.rest.rested
	var seen: bool = false
	while rest.is_busy:
		seen = seen or not rest._shade.visible or rest._shade.color.a < 0.99
		await get_tree().process_frame
	assert_bool(seen).is_false()


func test_the_boat_is_never_shut_and_wakes_nobody() -> void:
	var days: VoyageDays = _run.days
	_run.hull.restore({"patch": "wax"})
	days.go_to(3 * 60)
	_run.player.global_position = DayRowing.WEST_PIER
	_run.player.reset_motion()
	await _ticks(20)
	assert_bool(_run.rowing.can_board()).is_true()
	days.mate.ask_along()
	assert_bool(_run.rowing.board()).is_true()
	assert_bool(days.mate.along).is_false()
	assert_bool(days.village.is_indoors(&"Clem")).is_true()
	assert_bool((_run.rowing.get_node(^"Rowboat/Clem") as Node3D).visible).is_false()


func test_bees_stirred_up_at_dusk_go_home_quiet() -> void:
	var swarm: BeeSwarm = null
	for node: Node in _run.world.find_children("*", "Node3D", true, false):
		if node is BeeSwarm:
			swarm = node as BeeSwarm
	assert_object(swarm).is_not_null()
	_run.days.go_to(NOON)
	_run.days.life.show_now()
	swarm.alarm = 1.0
	swarm.mood = BeeSwarm.Mood.STINGING
	swarm.angry.play()
	_run.days.go_to(LATE)
	_run.days.life.show_now()
	assert_bool(swarm.angry.playing).is_false()
	assert_float(swarm.alarm).is_equal(0.0)
	assert_float(swarm.angry.volume_db).is_equal(BeeSwarm.ANGRY_DB.x)


func test_the_cove_and_the_quay_are_joined_along_the_shore() -> void:
	var cove: Vector3 = DayRowing.BEACH
	var quay: Vector3 = Vector3(25.0, 1.62, 9.5)
	var length: float = 0.0
	var from: Vector3 = cove
	for point: Vector3 in _run.days.village.paths.route_in_world(cove, quay):
		length += from.distance_to(point)
		from = point
	assert_float(length).is_greater(0.0)
	assert_float(length).is_less(cove.distance_to(quay) * 1.6)


func test_the_lantern_fish_are_made_for_the_jetty() -> void:
	var plan: ReefSchoolPlan = null
	for school: ReefSchool in _run.world.life.schools:
		if school.plan.name == DayLife.SHOAL:
			plan = school.plan
	assert_object(plan).is_not_null()
	assert_vector(plan.leads_to).is_equal(DayLife.LANDING)
	assert_bool(plan.patient).is_true()
	assert_float(plan.calm).is_equal(DayLife.CALM)
	_run.days.life.show_now()
	var by_day: Vector3 = plan.home
	_run.days.go_to(LATE)
	_run.days.life.show_now()
	assert_vector(plan.home).is_equal(DayLife.UP)
	_run.days.go_to(NOON)
	_run.days.life.show_now()
	assert_vector(plan.home).is_equal(by_day)


func test_the_wax_can_be_had_while_the_bees_sleep() -> void:
	var swarm: BeeSwarm = (_run.world.get_node("AskTheBees") as AskTheBees).swarm
	_run.days.life.show_now()
	_run.player.global_position = swarm.global_position
	assert_str(_run.supplies.prompt()).is_not_equal("Take the wax")
	_run.days.go_to(LATE)
	_run.days.life.show_now()
	_run.player.global_position = swarm.global_position
	assert_str(_run.supplies.prompt()).is_equal("Take the wax")


func test_kept_at_midnight_and_had_back() -> void:
	var days: VoyageDays = _run.days
	days.clock.wait_until(0)
	days.village.settle()
	days.pages.write(DayPages.FISH)
	days.story.offer(&"stand_in")
	var kept: float = days.clock.total
	_run._save()
	days.go_to(NOON)
	days.pages.restore([])
	days.story.restore({})
	assert_bool(_run._load_checkpoint()).is_true()
	assert_float(days.clock.total).is_equal_approx(kept, 0.5)
	assert_bool(days.pages.written.has(DayPages.FISH)).is_true()
	assert_array(days.story.waiting).contains([&"stand_in"])
	assert_float(days.sky.dark).is_greater(0.9)
	assert_bool(days.village.is_indoors(&"Bea")).is_true()
	await _check_tool_cleanup()


func test_a_section_nobody_knows_is_kept() -> void:
	var book: Logbook = Logbook.new()
	book.prefix = "%s_other" % _run.book.prefix
	book.sections["somebody_elses"] = {"shells": 3}
	assert_bool(book.keep({}, {}, Vector3.ZERO)).is_true()
	var again: Logbook = Logbook.new()
	again.prefix = book.prefix
	again.resume()
	assert_dict(again.section("clock")).is_empty()
	assert_int(int(str(again.section("somebody_elses").get("shells")))).is_equal(3)
	_forget(book.prefix)


func test_there_is_one_nell_and_the_inn_has_them_in_the_day() -> void:
	var village: VillageDay = _run.days.village
	var nell: Crewmate = _run.inn_talk.nell
	for hour: int in 24:
		_run.days.go_to(hour * 60 + 30)
		var about: int = 0
		for node: Node in _run.world.find_children("Nell*", "Crewmate", true, false):
			about += 1 if (node as Crewmate).is_present() else 0
		assert_int(about).override_failure_message("%d Nells at %d:30." % [about, hour]) \
				.is_less_equal(1)
	_run.days.go_to(NOON)
	assert_bool(_at_the_inn(nell)).is_true()
	_run.days.go_to(LATE)
	assert_bool(village.is_indoors(&"Nell")).is_true()
	assert_bool(nell.is_present()).is_false()


func test_supper_has_a_place_each_and_ends() -> void:
	var village: VillageDay = _run.days.village
	_run.days.go_to(18 * 60 + 45)
	var guests: Array[Crewmate] = []
	for who: VillageDay.Resident in village.residents.values():
		if who.body.is_present() and _at_the_inn(who.body):
			for other: Crewmate in guests:
				assert_float(other.global_position.distance_to(who.body.global_position)) \
						.is_greater(0.7)
			guests.append(who.body)
			# In their seats already, not still to walk up to them, and staying put to be talked to.
			assert_object(who.routine.current_stop()).is_not_null()
			var facing: float = who.body.facing
			who.body.keeps_seat = true
			who.body.face_towards(who.body.to_global(Vector3(2.0, 0.0, 0.5)))
			assert_float(who.body.facing).is_equal(facing)
			who.body.keeps_seat = false
	assert_int(guests.size()).is_greater(1)
	_run.days.go_to(LATE)
	for guest: Crewmate in guests:
		assert_bool(guest.is_present() and _at_the_inn(guest)).is_false()


func test_the_bowls_are_where_the_hour_has_them() -> void:
	var basket: HeldProp = _run.days.village.get_node(^"InnThings/SupperBasket") as HeldProp
	var table: Node3D = _run.days.village.get_node(^"InnThings/OnTheTable") as Node3D
	var places: Node3D = _run.days.village.get_node(^"InnThings/Places") as Node3D
	var packed: Node3D = basket.get_node(^"Bowls") as Node3D
	_run.days.go_to(18 * 60 + 45)
	assert_float(basket.global_position.distance_to(table.global_position)).is_less(0.05)
	assert_bool(places.visible).is_true()
	assert_bool(packed.visible).is_false()
	_run._save()
	_run.days.go_to(NOON)
	assert_float(basket.global_position.distance_to(table.global_position)).is_greater(1.0)
	assert_bool(places.visible).is_false()
	assert_bool(packed.visible).is_true()
	assert_bool(_run._load_checkpoint()).is_true()
	assert_float(basket.global_position.distance_to(table.global_position)).is_less(0.05)
	await _check_tool_cleanup()


func test_nell_hears_you_out_before_going_home() -> void:
	var days: VoyageDays = _run.days
	var home: DayBlock = days.village.residents[&"Nell"].plan.blocks()[-1]
	days.go_to(home.minute() - 1)
	var nell: Crewmate = _run.inn_talk.nell
	_run.player.global_position = nell.global_position + Vector3(0.0, 0.05, 0.9)
	_run.player.reset_motion()
	await _ticks(5)
	assert_str(_run.inn_talk.prompt()).is_not_empty()
	_run.inn_talk.use()
	assert_bool(_run.inn_talk.is_talking()).is_true()
	assert_str(_run.inn_talk.prompt()).is_empty()
	days.clock.wait_until(home.minute())
	await _ticks(20)
	assert_object(days.village.doing(&"Nell")).is_not_same(home)
	Conversation.find(_run.world).stop()
	await _ticks(20)
	assert_bool(_run.inn_talk.is_talking()).is_false()
	assert_object(days.village.doing(&"Nell")).is_same(home)


func test_a_story_borrows_nell_from_behind_the_bar() -> void:
	var days: VoyageDays = _run.days
	var nell: Crewmate = _run.inn_talk.nell
	days.story.begin(&"stand_in", LATE, [&"Nell"])
	assert_bool(days.village.is_lent(&"Nell")).is_true()
	_run.player.global_position = nell.global_position + Vector3(0.0, 0.05, 0.9)
	assert_str(_run.inn_talk.prompt()).is_empty()
	days.story.finish()
	days.village.settle()
	assert_bool(_at_the_inn(nell) and nell.is_present()).is_true()
	# One that ends after closing leaves them at home, not at the bar.
	days.story.begin(&"stand_in", NOON, [&"Nell"])
	days.story.finish(LATE)
	days.village.settle()
	assert_bool(days.village.is_indoors(&"Nell")).is_true()
	assert_bool(nell.is_present()).is_false()


func test_a_voyage_kept_on_either_floor_of_the_inn_comes_back_there() -> void:
	_run.rowing.restore({"aboard": false})
	for spot: Vector3 in [Vector3(0.0, 0.1, 2.6), Vector3(0.0, 3.1, 2.6)] as Array[Vector3]:
		var there: Vector3 = _run.inn.to_global(spot)
		_run._place(there)
		await _ticks(30)
		assert_float(_run.player.global_position.distance_to(there)).is_less(0.4)
		_run._save()
		_run._place(IslandRun.LOOKOUT)
		await _ticks(5)
		assert_bool(_run._load_checkpoint()).is_true()
		await _ticks(30)
		assert_float(_run.player.global_position.distance_to(there)).is_less(0.4)
	await _check_tool_cleanup()


func test_loading_finds_everybody_where_the_hour_has_them() -> void:
	_run.rowing.restore({"aboard": false})
	var village: VillageDay = _run.days.village
	for minute: int in [NOON, 18 * 60 + 45, LATE] as Array[int]:
		_run.days.go_to(minute)
		var were: Dictionary[StringName, Vector3] = {}
		for who: VillageDay.Resident in village.residents.values():
			if village.is_about(who.name):
				were[who.name] = who.body.global_position
		_run._save()
		_run.days.go_to(9 * 60)
		assert_bool(_run._load_checkpoint()).is_true()
		for who: VillageDay.Resident in village.residents.values():
			assert_bool(village.is_about(who.name)).is_equal(were.has(who.name))
			if were.has(who.name):
				assert_float(who.body.global_position.distance_to(were[who.name])).is_less(0.5)
	await _check_tool_cleanup()


func _at_the_inn(who: Node3D) -> bool:
	return _run.inn.public_floor.covers(who.global_position)


func _row_out_with_clem() -> void:
	_run.hull.restore({"patch": "wax"})
	_run.rowing.restore({"aboard": false})
	_run.days.mate.place()
	_run.days.go_to(NOON)
	_run.player.global_position = DayRowing.WEST_PIER
	_run.player.reset_motion()
	await _ticks(20)
	_run.clem.global_position = _run.player.global_position + Vector3.RIGHT
	_run.days.mate.ask_along()
	assert_bool(_run.days.mate.along).is_true()
	assert_bool(_run.rowing.board()).is_true()


# Toolbar restoration queues the old model for deletion. Its children are still
# detached until the end of the frame. Check that the whole subtree actually goes.
func _check_tool_cleanup() -> void:
	var queued: Array[int] = []
	for id: int in get_tree().root.get_orphan_node_ids():
		var node: Node = instance_from_id(id) as Node
		if node != null and node.is_queued_for_deletion():
			queued.append(id)
	await _ticks(2)
	for id: int in queued:
		assert_bool(is_instance_id_valid(id)).is_false()


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _forget(prefix: String) -> void:
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)


func test_the_voyage_offers_every_listening_seat() -> void:
	# The voyage offers its own prompts, and the seats' own never show in it.
	var seats: Array[Node] = _run.get_tree().get_nodes_in_group(Sit.SEATS)
	assert_array(seats).is_not_empty()
	for node: Node in seats:
		var seat: Sit = node as Sit
		_run.player.global_position = (seat.get_node(^"Seat") as Node3D).global_position
		_run.player.reset_motion()
		await _ticks(20)
		assert_str(_run._action()).is_equal(seat.prompt_text)
		_run._use()
		assert_bool(seat.is_sitting()).is_true()
		await _ticks(ceili(seat.settle_seconds * 60.0) + 10)
		assert_str(_run._action()).is_not_empty()
		_run._use()
		assert_bool(seat.is_sitting()).is_false()
		assert_bool(_run.player.controls_enabled).is_true()

		# Long after the prompt has gone, the button itself still gets you up.
		_run._use()
		assert_bool(seat.is_sitting()).is_true()
		await _ticks(ceili(Sit.TELLS * 60.0) + 10)
		assert_str(_run._action()).is_empty()
		for down: bool in [true, false]:
			var press := InputEventAction.new()
			press.action = &"interact"
			press.pressed = down
			Input.parse_input_event(press)
			await _ticks(3)
		assert_bool(seat.is_sitting()).is_false()
		assert_bool(_run.player.controls_enabled).is_true()
