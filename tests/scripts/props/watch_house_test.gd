extends GameTestSuite
## The rules of the Imperial Watch's house: that everywhere somebody is sent can be got to and
## stood on, that its door never holds anybody up, and what its lamp does.

const HOUSE: PackedScene = preload("res://scenes/props/home/watch_house.tscn")
const ISLANDER: PackedScene = preload("res://scenes/prototype/people/islander.tscn")
const DAY: PackedScene = preload("res://scenes/prototype/first_voyage/days/watch_day.tscn")
## Where the relief and the signal send them, whatever the hour.
const SENT_TO: Array[StringName] = [&"Post", &"SignalLamp"]
## Half as wide as somebody walking, and about hip height.
const ELBOWS: float = 0.24
const HIPS: float = 0.75

var _world: Node3D
var _house: WatchHouse
var _player: Player3D


func test_every_mark_can_be_reached_and_stood_on() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	_player.position = Vector3(1.1, 0.1, 8.0)
	await physics_ticks(runner, 3)
	var space: PhysicsDirectSpaceState3D = _house.get_world_3d().direct_space_state
	var ways: Walkways = _house.get_node(^"Ways") as Walkways
	var start: Vector3 = (ways.get_node(^"Path") as Node3D).global_position
	var places: Dictionary[StringName, bool] = _everywhere_they_go()
	var indoors: int = 0
	for title: StringName in places:
		var mark: Marker3D = _house.mark(title)
		assert_object(mark).override_failure_message("There is no mark %s" % title).is_not_null()
		if mark == null or title.begins_with("Lie") or title == &"CapPeg":
			continue
		var at: Vector3 = mark.global_position
		# The hill's own ground isn't in this scene.
		if is_finite(RoomFloor.height_at(get_tree(), at)):
			indoors += 1
			var under: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.3)
			var floor_at: Vector3 = space.intersect_ray(under).get("position", Vector3.INF)
			if not places[title]:
				assert_float(floor_at.y).override_failure_message(
						"Nothing to stand on at %s" % title).is_equal_approx(at.y, 0.03)
			assert_float(RoomFloor.height_at(get_tree(), at)).is_equal_approx(at.y, 0.03)
		var way: PackedVector3Array = ways.route_in_world(start, at)
		assert_int(way.size()).override_failure_message("No way to %s" % title).is_greater(1)
		if way.size() < 2:
			continue
		var from: Vector3 = way[-2]
		var short: float = 0.62 if places[title] else 0.0
		assert_str(_in_the_way(space, from, at, short)).override_failure_message(
				"%s is blocked by %s" % [title, _in_the_way(space, from, at, short)]).is_empty()
	assert_int(indoors).is_greater(0)


func test_the_ways_are_clear() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	_player.position = Vector3(1.1, 0.1, 8.0)
	await physics_ticks(runner, 3)
	for door: NodePath in [^"Door", ^"BunkDoor", ^"CabinDoor"] as Array[NodePath]:
		(_house.get_node(door).get_node(^"Solid/Shape") as CollisionShape3D).disabled = true
	await physics_ticks(runner, 2)
	var ways: Walkways = _house.get_node(^"Ways") as Walkways
	var ends: PackedVector3Array = ways.link_ends()
	var space: PhysicsDirectSpaceState3D = _house.get_world_3d().direct_space_state
	for i: int in range(0, ends.size(), 2):
		var hit: String = _in_the_way(space, ways.to_global(ends[i]), ways.to_global(ends[i + 1]))
		assert_str(hit).override_failure_message(
				"%s stands between %s and %s" % [hit, ends[i], ends[i + 1]]).is_empty()


func test_the_player_walks_in_at_the_door_and_out_by_the_deck() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	await physics_ticks(runner, 5)
	assert_bool(_house.door.is_solid()).is_true()
	for stop: Vector3 in [Vector3(1.1, 0.0, -1.1), Vector3(2.4, 0.0, -2.4),
			Vector3(3.3, 0.0, -3.4), Vector3(5.1, 0.0, -3.2)] as Array[Vector3]:
		var got_there: bool = await walk_to_3d(runner, _player, stop, 300, 0.35)
		assert_bool(got_there).override_failure_message("Stuck at %s on the way to %s"
				% [_player.position, stop]).is_true()
	assert_bool(_house.door.is_solid()).is_true()
	assert_bool(await walk_to_3d(runner, _player, Vector3(5.05, 0.0, 0.4), 300, 0.35)).is_true()


func test_the_player_goes_through_to_the_bunks_and_the_cabin() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	_player.position = Vector3(1.1, 0.0, -1.1)
	await physics_ticks(runner, 5)
	for stop: Vector3 in [Vector3(-0.5, 0.0, -0.85), Vector3(-2.4, 0.0, -0.85),
			Vector3(-2.42, 0.0, -2.9), Vector3(-2.4, 0.0, -0.85), Vector3(-4.8, 0.0, -0.88),
			Vector3(-5.3, 0.0, -1.9), Vector3(-4.8, 0.0, -0.88),
			Vector3(-0.5, 0.0, -0.85)] as Array[Vector3]:
		var got_there: bool = await walk_to_3d(runner, _player, stop, 300, 0.3)
		assert_bool(got_there).override_failure_message("Stuck at %s on the way to %s"
				% [_player.position, stop]).is_true()


func test_you_never_lose_sight_of_yourself_going_through_the_house() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	_player.position = Vector3(1.1, 0.0, -1.1)
	await physics_ticks(runner, 5)
	var rig: CameraRig = _player.camera_rig
	rig.look_along(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(40.0)))
	for stop: Vector3 in [Vector3(-0.5, 0.0, -0.85), Vector3(-2.4, 0.0, -0.85),
			Vector3(-2.42, 0.0, -2.9), Vector3(-2.4, 0.0, -0.85), Vector3(-4.8, 0.0, -0.88),
			Vector3(-0.5, 0.0, -0.85)] as Array[Vector3]:
		assert_bool(await walk_to_3d(runner, _player, stop, 300, 0.3)).is_true()
		await physics_ticks(runner, 40)
		var lens: Vector3 = get_viewport().get_camera_3d().global_position
		var head: Vector3 = _player.global_position + Vector3.UP * rig.height
		assert_float(lens.distance_to(head)).override_failure_message(
				"The camera is on top of you at %s" % stop).is_greater(rig.fade_start + 0.1)


func test_the_door_is_never_solid_with_somebody_in_it() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	await physics_ticks(runner, 3)
	_player.set_physics_process(false)
	for z: float in [1.9, 0.9, 0.0, -0.8]:
		_player.position = Vector3(1.1, 0.0, z)
		await physics_ticks(runner, 1)
		for i: int in 40:
			await physics_ticks(runner, 1)
			assert_bool(_house.door.is_solid()).is_false()
	_player.position = Vector3(1.1, 0.0, 8.0)
	await physics_ticks(runner, 60)
	assert_bool(_house.door.is_solid()).is_true()


func test_two_at_the_door_take_turns() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	_player.position = Vector3(1.1, 0.1, 8.0)
	await physics_ticks(runner, 3)
	# By the front door, by the deck's arch, and by the deck's stair, the second a little later.
	for ends: Array in [[&"Path", &"South", 0], [&"South", &"Path", 60],
			[&"ByDesk", &"DeckEast", 0], [&"DeckEast", &"ByDesk", 60],
			[&"DeckEast", &"Terrace", 0], [&"InCabin", &"ByDoor", 0], [&"ByDoor", &"CabinMid", 60],
			[&"BetweenBunks", &"ByDoor", 0], [&"ByDoor", &"BetweenBunks", 60],
			[&"BetweenBunks", &"CabinMid", 0]]:
		var first: StringName = ends[0]
		var second: StringName = ends[1]
		var later: int = ends[2]
		var pair: Array[GroundWalker] = [_somebody_from(first, second)]
		await physics_ticks(runner, later)
		pair.append(_somebody_from(second, first))
		var one: Node3D = pair[0].get_parent() as Node3D
		var other: Node3D = pair[1].get_parent() as Node3D
		var nearest: float = INF
		var ticks: int = 0
		while (pair[0].is_walking or pair[1].is_walking) and ticks < 2400:
			await physics_ticks(runner, 5)
			ticks += 5
			nearest = minf(nearest, one.global_position.distance_to(other.global_position))
		assert_int(ticks).override_failure_message("Stuck between %s" % [ends]).is_less(2400)
		assert_float(nearest).override_failure_message(
				"They passed %.2f m apart between %s" % [nearest, ends]).is_greater(0.45)
		one.queue_free()
		other.queue_free()
		await physics_ticks(runner, 2)


func test_three_at_the_passage_all_get_by() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	_player.position = Vector3(1.1, 0.1, 8.0)
	await physics_ticks(runner, 3)
	var three: Array[GroundWalker] = [_somebody_from(&"BetweenBunks", &"ByDoor"),
			_somebody_from(&"CabinMid", &"BetweenBunks"), _somebody_from(&"ByDoor", &"CabinMid")]
	var ticks: int = 0
	while three.any(func(walker: GroundWalker) -> bool: return walker.is_walking) and ticks < 3000:
		await physics_ticks(runner, 5)
		ticks += 5
	assert_int(ticks).is_less(3000)


func test_nobody_waits_at_the_door_for_ever() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	await physics_ticks(runner, 3)
	# The player stands in the doorway, so whoever is coming out can't.
	_player.set_physics_process(false)
	_player.position = Vector3(1.1, 0.0, 0.2)
	var coming_out: GroundWalker = _somebody_from(&"South", &"Path")
	await physics_ticks(runner, 240)
	var going_in: GroundWalker = _somebody_from(&"Path", &"South")
	await physics_ticks(runner, 500)
	var manners: OneAtATime = _house.get_node(^"DoorManners") as OneAtATime
	assert_object(manners.who_is_going()).is_same(coming_out)
	assert_bool(going_in.is_waiting).is_true()
	_player.position = Vector3(1.1, 0.0, 8.0)
	await physics_ticks(runner, 1500)
	assert_bool(coming_out.is_walking or going_in.is_walking).is_false()


func test_the_lamp_sends_what_it_is_given() -> void:
	var beats: Array[Vector2] = WatchHouse.beats_of(".- -")
	var lit: Array[float] = []
	for beat: Vector2 in beats:
		if beat.x > 0.5:
			lit.append(snappedf(beat.y / WatchHouse.DOT, 0.01))
	assert_array(lit).is_equal([1.0, 3.0, 3.0])
	assert_float(beats[3].y).is_greater(beats[1].y)
	var runner: GdUnitSceneRunner = _open_house()
	await physics_ticks(runner, 1)
	_house.flash(".")
	assert_bool(_house.is_lamp_on()).is_true()
	assert_bool(await signal_within_ticks(runner, _house.flashed, 120)).is_true()
	assert_bool(_house.is_lamp_on()).is_false()


func test_the_flag_is_in_by_night() -> void:
	_open_house()
	_house.set_hour(720.0, 0.0)
	assert_bool(_house.are_colours_up()).is_true()
	_house.set_hour(1350.0, 1.0)
	assert_bool(_house.are_colours_up()).is_false()


func test_a_blanket_is_drawn_up_over_whoever_sleeps_there() -> void:
	var runner: GdUnitSceneRunner = _open_house()
	var blanket: BunkBlanket = BunkBlanket.on(_house.mark(&"LieSarr"))
	assert_object(blanket).is_not_null()
	assert_object(BunkBlanket.on(_house.mark(&"LieBram"))).is_not_same(blanket)
	var who: Crewmate = ISLANDER.instantiate() as Crewmate
	_world.add_child(who)
	await physics_ticks(runner, 2)
	var rest: BedRest = BedRest.lie_down(who, who.get_node(^"Walker") as GroundWalker,
			who.get_node(^"Animator") as CrewAnimator, _house.mark(&"BunkSarr").global_transform,
			_house.mark(&"LieSarr"), false)
	assert_int(blanket.lies).is_equal(BunkBlanket.Lies.TURNED_BACK)
	await physics_ticks(runner, ceili(BedRest.PLAINLY * 60.0) + 5)
	assert_int(blanket.lies).is_equal(BunkBlanket.Lies.DRAWN_UP)
	rest.leave_at_once()
	assert_int(blanket.lies).is_equal(BunkBlanket.Lies.MADE)


# An islander at one of the ways' posts, setting off for another.
func _somebody_from(from: StringName, to: StringName) -> GroundWalker:
	var ways: Walkways = _house.get_node(^"Ways") as Walkways
	var start: Vector3 = (ways.get_node(NodePath(from)) as Node3D).global_position
	var end: Vector3 = (ways.get_node(NodePath(to)) as Node3D).global_position
	var who: Crewmate = ISLANDER.instantiate() as Crewmate
	who.position = start
	_world.add_child(who)
	var walker: GroundWalker = who.get_node(^"Walker") as GroundWalker
	walker.walk_via(ways.route_in_world(start, end).slice(1))
	return walker


# The house, with somebody outside its front door, and running.
func _open_house() -> GdUnitSceneRunner:
	_player = new_player_3d_on_floor()
	_world = _player.get_parent() as Node3D
	for child: Node in _world.get_children():
		if child is StaticBody3D:
			child.free()
	_player.position = Vector3(1.1, 0.1, 4.5)
	_house = HOUSE.instantiate() as WatchHouse
	_world.add_child(_house)
	_world.add_child(static_box(Vector3(3.6, 1.0, 8.0), Vector3(1.1, -0.8, 5.1)))
	return scene_runner(_world)


# What somebody going from one point to the other would walk into, or "". They stop [param short]
# metres before the end.
func _in_the_way(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3,
		short: float = 0.0) -> String:
	var along: Vector3 = to - from
	if along.length() <= short + 0.01:
		return ""
	along = along.normalized() * (along.length() - short)
	var body: SphereShape3D = SphereShape3D.new()
	body.radius = ELBOWS
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	for i: int in ceili(along.length() / 0.1) + 1:
		var t: float = minf(float(i) * 0.1 / along.length(), 1.0)
		query.transform = Transform3D(Basis.IDENTITY, from + along * t + Vector3.UP * HIPS)
		for hit: Dictionary in space.intersect_shape(query):
			var solid: CollisionObject3D = hit["collider"]
			if solid == _player:
				continue
			var shape: int = hit["shape"]
			return (solid.shape_owner_get_owner(solid.shape_find_owner(shape)) as Node).name
	return ""


func test_an_old_voyage_kept_where_the_house_now_stands_begins_outside() -> void:
	_open_house()
	for under: Vector3 in [Vector3(0.0, -0.9, -2.9), Vector3(-5.6, -1.2, -2.0)] as Array[Vector3]:
		assert_vector(WatchHouse.clear_of(get_tree(), _house.to_global(under))) \
				.is_equal(_house.mark(&"Terrace1").global_position)
	# In the room, out on the path, and down on the quay, they're left where they were.
	for fine: Vector3 in [Vector3(0.0, 0.0, -2.9), Vector3(1.1, -0.4, 4.0),
			Vector3(0.0, -8.0, -2.9)] as Array[Vector3]:
		var there: Vector3 = _house.to_global(fine)
		assert_vector(WatchHouse.clear_of(get_tree(), there)).is_equal(there)


# Every mark the timetable, the campaign's evening, the relief or the signal sends somebody to, and
# whether they sit or lie down there, when the last step is down onto it.
func _everywhere_they_go() -> Dictionary[StringName, bool]:
	var places: Dictionary[StringName, bool] = {}
	for title: StringName in SENT_TO:
		places[title] = false
	var day: Node = DAY.instantiate()
	auto_free(day)
	for node: Node in day.find_children("*", "Node3D", true, false):
		var does: String = "clip" if "clip" in node else "animation"
		for field: String in ["mark", "lies_on"] as Array[String]:
			if field in node:
				_add(places, StringName(str(node.get(field))), StringName(str(node.get(does))))
	for beat: WatchEvening.Beat in WatchEvening.DUTIES:
		for duty: Array in WatchEvening.DUTIES[beat].values():
			for entry: Array in duty:
				var title: StringName = entry[0]
				var clip: StringName = entry[1]
				_add(places, title, clip)
	return places


func _add(places: Dictionary[StringName, bool], title: StringName, clip: StringName) -> void:
	if title != &"":
		var sits: bool = clip in CrewAnimator.SEATED or clip == BedRest.SLEEP
		places[title] = sits or places.get(title, false)
