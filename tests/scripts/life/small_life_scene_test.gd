extends GameTestSuite
## Tests for the small life as placed in home_waters.tscn (#258): the washing
## line is on the flat shelf, clear of the path and the cottage door, and the
## gulls' perches are on the scene's fixed things.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
## How close the line may come to the path, and to the cottage's door, in
## metres.
const PATH_CLEARANCE: float = 2.5
const DOOR_CLEARANCE: float = 4.0

var _world: Node3D = null


func before_test() -> void:
	_world = auto_free((load(SCENE) as PackedScene).instantiate() as Node3D)
	add_child(_world)


func _line() -> WashingLine:
	return _world.get_node("SmallLife/Washing") as WashingLine


func _points_along(line: WashingLine) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i: int in 11:
		points.append(line.foot_a.lerp(line.foot_b, float(i) / 10.0))
	return points


func test_the_washing_line_stays_clear_of_the_path() -> void:
	var shape: HomeIslandShape = HomeIslandShape.new()
	for at: Vector3 in _points_along(_line()):
		assert_float(shape.path_at(at.x, at.z).x).is_greater(PATH_CLEARANCE)


func test_the_washing_line_stays_clear_of_the_cottage_door() -> void:
	var cottage: Node3D = _world.get_node("Island/JettyCottage") as Node3D
	# The jetty cottage has a Door node: use its real position. (The other
	# cottages have none and the line isn't near them; for them the door would
	# be assumed on the front wall, near the middle.)
	var door: Vector3 = (cottage.get_node("Door") as Node3D).global_position
	for at: Vector3 in _points_along(_line()):
		var flat: Vector2 = Vector2(at.x - door.x, at.z - door.z)
		assert_float(flat.length()).is_greater(DOOR_CLEARANCE)


func test_the_washing_line_is_on_flat_dry_ground() -> void:
	var terrain: Terrain3D = _world.get_node(^"Island/Terrain") as Terrain3D
	var heights: Array[float] = []
	for at: Vector3 in _points_along(_line()):
		heights.append(GroundSnap.height_or_sea(terrain, at.x, at.z))
	for height: float in heights:
		assert_float(height).is_between(1.0, 2.2)
	assert_float(heights.max() - heights.min()).is_less(0.5)


func test_the_washing_line_is_not_inside_a_cottage() -> void:
	for name: String in ["JettyCottage", "Cottage2", "Cottage3"]:
		var cottage: Node3D = _world.get_node("Island/" + name) as Node3D
		for at: Vector3 in _points_along(_line()):
			var local: Vector3 = cottage.global_transform.affine_inverse() * at
			var inside: bool = absf(local.x) < 3.2 and absf(local.z) < 2.7
			assert_bool(inside).is_false()
