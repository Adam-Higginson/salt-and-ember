extends GameTestSuite
## Where a new mark comes down in a real physics world: on the floor, past
## people and below walls.


## The editor bridge, looking into a room the test built.
class Rooted extends SeEditor:
	var root: Node = null

	func edited_root() -> Node:
		return root


var _editor: Rooted
var _room: Node3D


func before_test() -> void:
	_room = auto_free(Node3D.new())
	add_child(_room)
	_editor = Rooted.new()
	_editor.root = _room
	# A floor with its top at 0, and a wall whose near face is at z = -3.
	_solid(StaticBody3D.new(), Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	_solid(StaticBody3D.new(), Vector3(8, 4, 1), Vector3(0, 2, -3.5))


func test_a_mark_comes_down_on_the_floor() -> void:
	await _settle()

	var at: Vector3 = _editor.ground_hit(Vector3(2, 2, 2), Vector3(0, -1, -1))

	assert_vector(at).is_equal_approx(Vector3(2, 0, 0), Vector3.ONE * 0.01)


func test_people_are_looked_through() -> void:
	# An islander is a still body, the player a walking one.
	var still: StaticBody3D = StaticBody3D.new()
	_solid(still, Vector3(1, 2, 0.4), Vector3(0, 1, 2.5))
	var someone: Node3D = Node3D.new()
	_room.add_child(someone)
	var walking: CharacterBody3D = CharacterBody3D.new()
	_solid(walking, Vector3(1, 2, 0.4), Vector3(0, 1, 1.5))
	walking.reparent(someone)
	await _settle()

	var people: Array[Node] = [still, someone]
	var at: Vector3 = _editor.ground_hit(Vector3(0, 2, 4), Vector3(0, -1, -2), people)

	assert_vector(at).is_equal_approx(Vector3(0, 0, 0), Vector3.ONE * 0.01)


func test_looking_at_a_wall_comes_down_in_front_of_it() -> void:
	await _settle()

	var at: Vector3 = _editor.ground_hit(Vector3(0, 1.5, 2), Vector3(0, 0, -1))

	assert_vector(at).is_equal_approx(
			Vector3(0, 0, -3 + SeEditor.STEP_BACK), Vector3.ONE * 0.01)


func test_looking_at_nothing_meets_nothing() -> void:
	await _settle()

	assert_that(_editor.ground_hit(Vector3(0, 2, 2), Vector3.UP)).is_null()


func _solid(body: PhysicsBody3D, size: Vector3, at: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_room.add_child(body)


# Lets the bodies into the physics space.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
