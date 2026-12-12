extends GameTestSuite
## Check the neighbours in the actual home scene, including their second conversations.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"


func test_neighbours_remember_their_own_households_events() -> void:
	var world: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	var neighbours: Node = world.get_node("Islanders/Neighbours")
	var events: Dictionary[StringName, StringName] = {
		&"nell": &"home_asked", &"kit": &"job_crabs", &"fern": &"job_veg",
		&"may": &"job_veg", &"len": &"job_veg", &"tess": &"home_spice_seen",
		&"mara": &"home_chain", &"sol": &"home_herbs",
	}
	for id: StringName in events:
		var neighbour: Crewmate = neighbours.get_node(String(id).capitalize()) as Crewmate
		assert_str(neighbour.person.id).is_equal(id)
		assert_str(neighbour.head.who).is_equal(id)
		assert_str(neighbour.talk).is_equal(id)
		assert_str(neighbour.prompt()).starts_with("Talk to")
		var tree: DialogueTree = DialogueLibrary.find(id)
		var state: DialogueState = DialogueState.new()
		var talk: DialogueRunner = DialogueRunner.new()
		assert_bool(talk.start(tree, state)).is_true()
		assert_bool(talk.visited_sections().has(&"later")).is_false()
		_finish(talk)
		state.set_flag(events[id], 3 if events[id].begins_with("job_") else 1)
		assert_bool(talk.start(tree, state)).is_true()
		assert_str(talk.section()).is_equal(&"later")
		_finish(talk)
		_check_ground(world, neighbour)


func _check_ground(world: Node3D, neighbour: Crewmate) -> void:
	var terrain: Terrain3D = get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) as Terrain3D
	var here: Vector3 = neighbour.global_position
	for i: int in 8:
		var p: Vector3 = here + Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4) * 0.85
		var slope: float = absf(GroundSnap.height_at(terrain, p.x, p.z) - here.y)
		assert_float(slope).override_failure_message("%s stands on a drop" % neighbour.name) \
				.is_less(0.45)
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.32
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = neighbour.global_position + Vector3.UP * 0.85
	query.exclude = [neighbour.get_rid()]
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	assert_bool(space.intersect_shape(query).is_empty()).is_true()


func _finish(talk: DialogueRunner) -> void:
	for step: int in 6:
		if not talk.is_active():
			break
		talk.advance()
	assert_bool(talk.is_active()).is_false()
