extends GameTestSuite
## Sounds from outside come through a house's walls quieter, and come back as you
## step out. A sound made in the room is left alone.

const BELLS: String = "res://assets/audio/intro/island_bells.mp3"


# A room, a camera to hear from, and one sound outside the room and one in it.
func _place() -> Dictionary[String, Node3D]:
	var root: Node3D = Node3D.new()
	auto_free(root)
	var house: Marker3D = Marker3D.new()
	root.add_child(house)
	var room: MapInterior = MapInterior.new()
	room.position = Vector3(0.0, 300.0, 0.0)
	room.bounds = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	room.outside = house
	root.add_child(room)
	var camera: Camera3D = Camera3D.new()
	camera.current = true
	root.add_child(camera)
	var outside: SoundSpot = _spot(root, Vector3(10.0, 0.0, 0.0))
	var inside: SoundSpot = _spot(root, Vector3(1.0, 301.0, 0.0))
	return {"root": root, "camera": camera, "outside": outside, "inside": inside}


func _spot(root: Node3D, at: Vector3) -> SoundSpot:
	var spot: SoundSpot = SoundSpot.new()
	spot.automatic = false
	spot.recordings = [BELLS]
	spot.position = at
	root.add_child(spot)
	return spot


func test_an_outdoor_sound_drops_indoors_and_comes_back_outside() -> void:
	var place: Dictionary[String, Node3D] = _place()
	var runner: GdUnitSceneRunner = scene_runner(place["root"])
	await physics_ticks(runner, 1)
	var camera: Camera3D = place["camera"] as Camera3D
	var outside: SoundSpot = place["outside"] as SoundSpot
	var inside: SoundSpot = place["inside"] as SoundSpot
	outside.play_now()
	inside.play_now()
	outside._process(1.0)
	inside._process(1.0)
	var open_air: float = outside.volume_db
	var in_the_room: float = inside.volume_db

	camera.global_position = Vector3(0.0, 301.5, 0.0)
	outside._process(0.1)
	assert_float(outside.volume_db).is_less(open_air)
	assert_float(outside.volume_db).override_failure_message("cut dead at the door") \
			.is_greater(open_air + Indoors.WALLS_DB)
	outside._process(5.0)
	inside._process(5.0)
	assert_float(outside.volume_db).is_equal_approx(open_air + Indoors.WALLS_DB, 0.01)
	assert_float(inside.volume_db).is_equal_approx(in_the_room, 0.01)

	camera.global_position = Vector3.ZERO
	outside._process(5.0)
	assert_float(outside.volume_db).is_equal_approx(open_air, 0.01)
