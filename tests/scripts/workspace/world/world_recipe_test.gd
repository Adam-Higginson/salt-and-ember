extends GameTestSuite
## A copy of somebody who has no scene of their own gets the settings they
## have where they already stand.

const STANDING: String = "res://tests/fixtures/world/standing.gd"
const TWIN: String = "res://data/people/twin.tres"
const HERON: String = "res://data/people/heron.tres"


func test_the_settings_of_a_person_are_read_and_given_to_a_copy() -> void:
	var state: SceneState = _stored()
	var index: int = WorldRecipe.find_person(state, TWIN)
	assert_int(index).is_greater(0)

	var recipe: Dictionary[String, Dictionary] = WorldRecipe.read(state, index)
	var copy: Node3D = _somebody("Copy")
	var head: Marker3D = Marker3D.new()
	head.name = "Head"
	copy.add_child(head)
	var below: bool = WorldRecipe.apply(copy, recipe)

	assert_bool(below).is_true()
	assert_object(copy.get(&"person")).is_same(load(TWIN))
	assert_float(head.gizmo_extents).is_equal_approx(0.75, 0.001)
	# Where they stood isn't part of who they are.
	assert_vector(copy.position).is_equal(Vector3.ZERO)


func test_somebody_who_is_not_there_is_not_found() -> void:
	assert_int(WorldRecipe.find_person(_stored(), HERON)).is_equal(-1)


func _stored() -> SceneState:
	var root: Node3D = auto_free(Node3D.new())
	var who: Node3D = Node3D.new()
	who.set_script(load(STANDING))
	who.name = "Bob"
	who.position = Vector3(1, 2, 3)
	who.set(&"person", load(TWIN))
	root.add_child(who)
	who.owner = root
	var head: Marker3D = Marker3D.new()
	head.name = "Head"
	head.gizmo_extents = 0.75
	who.add_child(head)
	head.owner = root
	var packed: PackedScene = PackedScene.new()
	packed.pack(root)
	return packed.get_state()


func _somebody(node_name: String) -> Node3D:
	var who: Node3D = auto_free(Node3D.new())
	who.set_script(load(STANDING))
	who.name = node_name
	return who
