extends GameTestSuite
## No film camera on the home island goes under the ground, where the terrain
## isn't drawn and the shot sees through it (#1062). Every shot's camera, and
## every place a move takes one, is checked against the island's own ground.

const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
## The least a camera stands above the ground, in metres.
const CLEAR: float = 0.1
## Places checked between two keys of a move.
const STEPS: int = 20


func test_no_film_camera_goes_under_the_ground() -> void:
	var packed: PackedScene = load(HOME_WATERS) as PackedScene
	var scene: Node3D = packed.instantiate() as Node3D
	auto_free(scene)
	var island: Node3D = scene.get_node(^"Island") as Node3D
	scene.remove_child(island)
	auto_free(island)
	add_child(island)
	await get_tree().process_frame
	var terrain: Terrain3D = island.get_node(^"Terrain") as Terrain3D
	var moves: AnimationPlayer = scene.get_node(^"Moves") as AnimationPlayer
	var checked: int = 0
	for node: Node in scene.get_node(^"Shots").get_children():
		var camera: Camera3D = node as Camera3D
		if camera == null:
			continue
		for place: Vector3 in _places(camera, moves):
			var ground: float = GroundSnap.height_over(terrain, place.x, place.z)
			if is_nan(ground):
				continue
			checked += 1
			assert_float(place.y - ground) \
					.override_failure_message("%s is under the ground at %s" % [camera.name, place]) \
					.is_greater(CLEAR)
	# Ground that failed to load would answer NaN everywhere and pass.
	assert_int(checked).is_greater(0)


# Where [param camera] stands, and everywhere a move carries it.
func _places(camera: Camera3D, moves: AnimationPlayer) -> Array[Vector3]:
	var places: Array[Vector3] = [camera.position]
	for named: StringName in moves.get_animation_list():
		var move: Animation = moves.get_animation(named)
		var track: int = move.find_track(NodePath("Shots/%s:position" % camera.name),
				Animation.TYPE_VALUE)
		if track < 0:
			continue
		for key: int in move.track_get_key_count(track) - 1:
			var from: Vector3 = move.track_get_key_value(track, key)
			var to: Vector3 = move.track_get_key_value(track, key + 1)
			for step: int in STEPS + 1:
				places.append(from.lerp(to, float(step) / STEPS))
	return places
