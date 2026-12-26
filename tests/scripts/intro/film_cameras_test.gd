extends GameTestSuite
## No film camera on the home island goes under the ground, where the terrain
## isn't drawn and the shot sees through it (#1062). Every shot's camera, and
## every place a move takes one, is checked against the island's own ground.

const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
## The island as home_waters places it, unmoved.
const ISLAND: String = "res://scenes/props/home/home_island.tscn"
## The least a camera stands above the ground, in metres.
const CLEAR: float = 0.1
## Places checked between two keys of a move.
const STEPS: int = 20


func test_no_film_camera_goes_under_the_ground() -> void:
	# Home waters is read and never built: most of it never enters the tree here,
	# and would leave its nodes behind.
	var state: SceneState = (load(HOME_WATERS) as PackedScene).get_state()
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate() as Node3D
	auto_free(island)
	add_child(island)
	await get_tree().process_frame
	var terrain: Terrain3D = island.get_node(^"Terrain") as Terrain3D
	var cameras: Dictionary[String, Vector3] = {}
	var moves: AnimationLibrary = null
	for index: int in state.get_node_count():
		var path: String = String(state.get_node_path(index))
		for property: int in state.get_node_property_count(index):
			var named: StringName = state.get_node_property_name(index, property)
			var value: Variant = state.get_node_property_value(index, property)
			if path == "./Moves" and named == &"libraries/":
				moves = value
			elif path.begins_with("./Shots/") and named == &"transform":
				var placed: Transform3D = value
				cameras[path.get_file()] = placed.origin
			elif path.begins_with("./Shots/") and named == &"position":
				cameras[path.get_file()] = value
	var checked: int = 0
	for camera: String in cameras:
		for place: Vector3 in _places(camera, cameras[camera], moves):
			var ground: float = GroundSnap.height_over(terrain, place.x, place.z)
			if is_nan(ground):
				continue
			checked += 1
			assert_float(place.y - ground) \
					.override_failure_message("%s is under the ground at %s" % [camera, place]) \
					.is_greater(CLEAR)
	# Ground that failed to load would answer NaN everywhere and pass.
	assert_int(checked).is_greater(0)


# Where [param camera] stands, and everywhere a move carries it.
func _places(camera: String, stands: Vector3, moves: AnimationLibrary) -> Array[Vector3]:
	var places: Array[Vector3] = [stands]
	for named: StringName in moves.get_animation_list():
		var move: Animation = moves.get_animation(named)
		var track: int = move.find_track(NodePath("Shots/%s:position" % camera),
				Animation.TYPE_VALUE)
		if track < 0:
			continue
		for key: int in move.track_get_key_count(track) - 1:
			var from: Vector3 = move.track_get_key_value(track, key)
			var to: Vector3 = move.track_get_key_value(track, key + 1)
			for step: int in STEPS + 1:
				places.append(from.lerp(to, float(step) / STEPS))
	return places
