extends GameTestSuite
## Tests for an islander's longer round (#885): the stops in order, the ones that
## are closed or taken, a cutscene in the middle, the footpaths, and the greetings
## as people pass.

const ISLANDER: PackedScene = preload("res://scenes/prototype/people/islander.tscn")
const VILLAGE: Array[PackedScene] = [
	preload("res://scenes/prototype/intro/home_neighbours.tscn"),
	preload("res://scenes/prototype/intro/home_islanders.tscn"),
]
const HOME: Vector3 = Vector3(0, 0, -3)
const NEAR: Vector3 = Vector3(0.1, 0.1, 0.1)

var _world: Node3D
var _player: Player3D


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_they_go_to_each_stop_in_turn_then_home() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(1, 0, -3), Vector3(2, 0, -3)])
	var runner: GdUnitSceneRunner = scene_runner(_world)
	(routine.stops.get_child(1) as IslanderStop).seconds = Vector2(1, 1)
	var seen: Array[String] = _record(routine)
	routine.set_off()
	await physics_ticks(runner, 9 * 60)
	assert_array(seen).is_equal(["Stop0", "Stop1", "home"])
	assert_vector(routine.crewmate.global_position).is_equal_approx(HOME, NEAR)


func test_a_stop_the_story_has_closed_is_passed_over() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(1, 0, -3), Vector3(2, 0, -3)])
	(routine.stops.get_child(0) as IslanderStop).when = &"home_crossing_reply"
	var runner: GdUnitSceneRunner = scene_runner(_world)
	routine.set_off()
	await physics_ticks(runner, 4 * 60)
	assert_str(_stop_name(routine)).is_equal("Stop1")


func test_a_stop_somebody_is_standing_at_is_passed_over() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(1.5, 0, -3), Vector3(1.5, 0, -5)])
	_islander(Vector3(1.6, 0, -3), [])
	var runner: GdUnitSceneRunner = scene_runner(_world)
	routine.set_off()
	await physics_ticks(runner, 5 * 60)
	assert_str(_stop_name(routine)).is_equal("Stop1")


func test_the_round_goes_on_after_a_cutscene_has_had_them() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(1, 0, -3), Vector3(2, 0, -3)])
	routine.retry_seconds = 0.2
	var runner: GdUnitSceneRunner = scene_runner(_world)
	routine.set_off()
	await physics_ticks(runner, 20)
	routine.crewmate.directed = true
	routine.walker.stop()
	await physics_ticks(runner, 60)
	assert_int(routine.place).is_equal(Islander.Place.HOME)
	routine.crewmate.directed = false
	await physics_ticks(runner, 6 * 60)
	assert_str(_stop_name(routine)).is_equal("Stop1")


func test_they_keep_to_the_footpath_round_a_corner() -> void:
	_build()
	var ways: Walkways = Walkways.new()
	ways.group = Walkways.FOOTPATHS
	var corner: Waypoint = _waypoint("Corner", Vector3(0, 0, 0))
	corner.links = [&"End"]
	ways.add_child(corner)
	ways.add_child(_waypoint("End", Vector3(4, 0, 0)))
	_world.add_child(ways)
	var routine: Islander = _islander(HOME, [Vector3(4, 0, -3)])
	scene_runner(_world)
	routine.set_off()
	var way: PackedVector3Array = routine.walker.remaining()
	assert_int(way.size()).is_greater(1)
	var highest: float = -INF
	for point: Vector3 in way:
		highest = maxf(highest, point.z)
	assert_float(highest).is_greater(-1.0)


func test_two_people_greet_once_as_they_pass_and_not_again_at_once() -> void:
	_build()
	var walking: Islander = _islander(HOME, [Vector3(3, 0, -3)])
	_islander(Vector3(1.5, 0, -4.5), [])
	var greetings: Greetings = Greetings.new()
	_world.add_child(greetings)
	var runner: GdUnitSceneRunner = scene_runner(_world)
	var met: Array[Node3D] = []
	greetings.greeted.connect(func(who: Crewmate, _whom: Node3D) -> void: met.append(who))
	walking.set_off()
	await physics_ticks(runner, 9 * 60)
	assert_array(met).has_size(1)
	assert_str(_stop_name(walking)).is_equal("Stop0")


func test_nobody_greets_you_from_inside_a_cutscene() -> void:
	_build()
	var routine: Islander = _islander(HOME, [])
	_player.position = HOME + Vector3(0, 0, -2)
	routine.crewmate.directed = true
	var greetings: Greetings = Greetings.new()
	_world.add_child(greetings)
	var runner: GdUnitSceneRunner = scene_runner(_world)
	var met: Array[Node3D] = []
	greetings.greeted.connect(func(_who: Crewmate, whom: Node3D) -> void: met.append(whom))
	await physics_ticks(runner, 60)
	assert_array(met).is_empty()
	routine.crewmate.directed = false
	await physics_ticks(runner, 60)
	assert_array(met).is_equal([_player])


func test_a_stop_that_needs_something_is_passed_over_with_empty_hands() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(1, 0, -3), Vector3(2, 0, -3)])
	var can: HeldProp = HeldProp.new()
	_world.add_child(can)
	(routine.stops.get_child(0) as IslanderStop).needs = can
	var runner: GdUnitSceneRunner = scene_runner(_world)
	routine.set_off()
	await physics_ticks(runner, 4 * 60)
	assert_str(_stop_name(routine)).is_equal("Stop1")


func test_starting_over_off_the_round_keeps_them_there_until_told() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(1, 0, -3)])
	routine.home_seconds = Vector2(0.1, 0.1)
	var runner: GdUnitSceneRunner = scene_runner(_world)
	routine.start_over(false)
	await physics_ticks(runner, 60)
	assert_vector(routine.crewmate.global_position).is_equal_approx(HOME, NEAR)
	routine.start_over()
	await physics_ticks(runner, 3 * 60)
	assert_str(_stop_name(routine)).is_equal("Stop0")


func test_somebody_given_a_new_place_ends_their_round_there() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(1, 0, -3)])
	(routine.stops.get_child(0) as IslanderStop).seconds = Vector2(0.5, 0.5)
	var post: Vector3 = Vector3(1, 0, -4.5)
	var runner: GdUnitSceneRunner = scene_runner(_world)
	routine.set_off()
	await physics_ticks(runner, 20)
	routine.move_home(Transform3D(Basis.IDENTITY, post))
	await physics_ticks(runner, 5 * 60)
	assert_int(routine.place).is_equal(Islander.Place.HOME)
	assert_vector(routine.crewmate.global_position).is_equal_approx(post, NEAR)


func test_somebody_in_a_hurry_runs_there_and_walks_home() -> void:
	_build()
	var routine: Islander = _islander(HOME, [Vector3(3, 0, -3)])
	(routine.stops.get_child(0) as IslanderStop).hurries = true
	scene_runner(_world)
	var stroll: float = routine.walker.speed
	routine.set_off()
	assert_float(routine.walker.speed).is_greater(stroll)
	routine.send_home()
	assert_float(routine.walker.speed).is_equal_approx(stroll, 0.001)


func test_a_thing_put_down_somewhere_new_stays_there() -> void:
	_build()
	var basket: HeldProp = HeldProp.new()
	_world.add_child(basket)
	var there: Marker3D = Marker3D.new()
	there.position = Vector3(2, 0, -3)
	_world.add_child(there)
	scene_runner(_world)
	basket.put_back(there)
	basket.drop()
	assert_vector(basket.global_position).is_equal_approx(there.position, NEAR)
	# A round begun again finds it where the round expects it.
	basket.start_again()
	assert_vector(basket.global_position).is_equal_approx(Vector3.ZERO, NEAR)


func test_they_go_down_to_low_things_and_lean_in_to_high_ones() -> void:
	assert_str(Islander.way_down_to(0.3)).is_equal(Islander.STOOP)
	assert_str(Islander.way_down_to(0.95)).is_equal(Islander.LEAN)
	assert_str(Islander.way_down_to(1.3)).is_equal(Islander.REACH)
	for way: StringName in [Islander.STOOP, Islander.LEAN, Islander.REACH]:
		assert_bool(Islander.GETS_THERE.has(way)).is_true()


# A stop's job is only a name. One their cast file doesn't have leaves them standing idle.
func test_every_job_on_a_round_is_a_move_that_person_has() -> void:
	var jobs: int = 0
	for scene: PackedScene in VILLAGE:
		var village: Node = scene.instantiate()
		auto_free(village)
		for node: Node in village.find_children("*", "", true, false):
			var routine: Islander = node as Islander
			if routine == null or routine.stops == null:
				continue
			var person: Node = routine.get_parent()
			var body: CharacterModel = person.get_node("Model/Character") as CharacterModel
			for place: Node in routine.stops.get_children():
				var stop: IslanderStop = place as IslanderStop
				if stop == null or stop.animation == &"":
					continue
				jobs += 1
				assert_bool(body.parts_override.whole_clips.has(stop.animation)) \
						.override_failure_message("%s has no %s for %s" % [
								person.name, stop.animation, stop.name]).is_true()
	assert_int(jobs).is_greater(0)


func test_somebody_still_coming_round_finishes_facing_what_they_reach_for() -> void:
	_build()
	var routine: Islander = _islander(HOME, [])
	var person: Crewmate = routine.crewmate if routine.crewmate != null \
			else routine.get_parent() as Crewmate
	var runner: GdUnitSceneRunner = scene_runner(_world)
	await physics_ticks(runner, 3)
	var thing: Vector3 = person.global_position + Vector3(-1, 0, 0)
	var reached: Array[bool] = [false]
	routine._face_then(thing, func() -> void: reached[0] = true)
	# Their arrival carries on turning them as they begin to look round to it.
	for i: int in 25:
		person.rotation.y += 0.04
		await physics_ticks(runner, 1)
	await physics_ticks(runner, 90)
	assert_bool(reached[0]).is_true()
	var turned: float = person.facing
	person.face_towards(thing)
	assert_float(absf(angle_difference(turned, person.facing))).is_less(Islander.FACED)


func test_a_conversation_cuts_off_what_was_being_said_in_passing() -> void:
	_build()
	var greetings: Greetings = Greetings.new()
	_world.add_child(greetings)
	var speaker: Crewmate = _islander(HOME, []).crewmate
	var runner: GdUnitSceneRunner = scene_runner(_world)
	await physics_ticks(runner, 5)
	speaker.head.who = &"fern"
	var remark: Remark = DialogueLibrary.remarks(&"home_greetings")[0]
	var speakers: Dictionary[StringName, Speaker] = {}
	for who: StringName in [&"fern", &"gardener", &"sol"]:
		speakers[who] = speaker.head
	assert_bool(greetings._playback.start(remark, speakers, Game.dialogue)).is_true()
	Conversation.find(greetings).started.emit(&"anything")
	assert_bool(greetings._playback.is_playing()).is_false()


func test_people_who_came_for_company_chat_with_whoever_is_facing_them() -> void:
	_build()
	var here: Islander = _islander(HOME, [Vector3(1, 0, -3)])
	(here.stops.get_child(0) as IslanderStop).company = true
	var friend: Islander = _islander(Vector3(1, 0, -4.6), [])
	friend.crewmate.rotation.y = PI
	var turned_away: Islander = _islander(Vector3(2.2, 0, -4.0), [])
	assert_dict(await _who_chats(here)).contains_keys([here.crewmate, friend.crewmate]) \
			.not_contains_keys([turned_away.crewmate])


func test_somebody_at_their_work_isnt_chatted_to() -> void:
	_build()
	var here: Islander = _islander(HOME, [Vector3(1, 0, -3)])
	(here.stops.get_child(0) as IslanderStop).company = true
	var working: Islander = _islander(Vector3(3, 0, -4.6), [Vector3(1, 0, -4.6)])
	(working.stops.get_child(0) as IslanderStop).rotation.y = PI
	working.set_off.call_deferred()
	assert_dict(await _who_chats(here)).is_empty()
	assert_str(_stop_name(working)).is_equal("Stop0")


# Sends [param here] to their stop, and returns everybody who talked or was
# talked to in the next few seconds.
func _who_chats(here: Islander) -> Dictionary[Crewmate, bool]:
	var greetings: Greetings = Greetings.new()
	greetings.chat_gap = Vector2(0.3, 0.3)
	_world.add_child(greetings)
	var runner: GdUnitSceneRunner = scene_runner(_world)
	var chatting: Dictionary[Crewmate, bool] = {}
	greetings.chatted.connect(func(who: Crewmate, whom: Crewmate) -> void:
		chatting[who] = true
		chatting[whom] = true)
	here.set_off()
	# They stop to say hello on the way.
	await physics_ticks(runner, 9 * 60)
	return chatting


# The world, with the player well out of the way.
func _build() -> void:
	_player = new_player_3d_on_floor()
	new_conversation(_player)
	_world = _player.get_parent() as Node3D
	_player.position = Vector3(-8, 0, 8)


# An islander at [param at] with a stop at each of [param places]:
# a moment at each, and a long stay at the last.
func _islander(at: Vector3, places: Array[Vector3]) -> Islander:
	var person: Crewmate = ISLANDER.instantiate() as Crewmate
	person.position = at
	var routine: Islander = person.get_node("Routine") as Islander
	routine.home_seconds = Vector2(60, 60)
	if not places.is_empty():
		var stops: Node3D = Node3D.new()
		for i: int in places.size():
			var stop: IslanderStop = IslanderStop.new()
			stop.name = "Stop%d" % i
			stop.position = places[i]
			stop.seconds = Vector2(1, 1) if i < places.size() - 1 else Vector2(30, 30)
			stops.add_child(stop)
		_world.add_child(stops)
		routine.stops = stops
	_world.add_child(person)
	return routine


func _waypoint(called: String, at: Vector3) -> Waypoint:
	var point: Waypoint = Waypoint.new()
	point.name = called
	point.position = at
	return point


func _record(routine: Islander) -> Array[String]:
	var seen: Array[String] = []
	routine.walker.walk_ended.connect(func() -> void: seen.append(_stop_name(routine)))
	return seen


func _stop_name(routine: Islander) -> String:
	var stop: IslanderStop = routine.current_stop()
	return "home" if stop == null else String(stop.name)
