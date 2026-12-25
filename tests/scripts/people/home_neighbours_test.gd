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
		&"kit": &"job_crabs", &"fern": &"talked.fern.ordinary",
		&"may": &"talked.may.ordinary", &"len": &"talked.len", &"tess": &"home_wood_unlocked",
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
		# Tess's other line is about the gate she says is locked.
		var after: StringName = &"open" if id == &"tess" else &"later"
		assert_bool(talk.visited_sections().has(after)).is_false()
		_finish(talk)
		state.set_flag(events[id], 3 if events[id].begins_with("job_") else 1)
		assert_bool(talk.start(tree, state)).is_true()
		assert_str(talk.section()).is_equal(after)
		_finish(talk)
		_check_ground(world, neighbour)


func test_nell_is_off_the_island_outside_her_kitchen() -> void:
	var world: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	var nell: Crewmate = world.get_node("Islanders/Neighbours/Nell") as Crewmate
	assert_bool(nell.is_present()).is_false()
	assert_str(String(nell.talk)).is_empty()


func _check_ground(world: Node3D, neighbour: Crewmate) -> void:
	var terrain: Terrain3D = get_tree().get_first_node_in_group(GroundSnap.GROUND_GROUP) as Terrain3D
	var here: Vector3 = neighbour.global_position
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for i: int in 8:
		var p: Vector3 = here + Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4) * 0.85
		var slope: float = absf(_ground_at(space, terrain, p, neighbour) - here.y)
		assert_float(slope).override_failure_message("%s stands on a drop: %.2f m at %s" % [neighbour.name, slope, p]) \
				.is_less(0.45)
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.32
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = neighbour.global_position + Vector3.UP * 0.85
	query.exclude = [neighbour.get_rid()]
	assert_bool(space.intersect_shape(query).is_empty()).is_true()


# What a foot would land on there: a deck such as the promenade's walkway
# stands over the terrain, so the terrain's own height is only the fallback.
# The ray starts no higher than the step allowed, so a wall or a prop beside
# someone is not ground, as it never was when only the terrain was read.
func _ground_at(space: PhysicsDirectSpaceState3D, terrain: Terrain3D, p: Vector3,
		neighbour: Crewmate) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			p + Vector3.UP * 0.45, p + Vector3.DOWN * 1.5)
	ray.exclude = [neighbour.get_rid()]
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		return GroundSnap.height_at(terrain, p.x, p.z)
	var landed: Vector3 = hit["position"]
	return landed.y


func _finish(talk: DialogueRunner) -> void:
	for step: int in 6:
		if not talk.is_active():
			break
		talk.advance()
	assert_bool(talk.is_active()).is_false()


func test_five_households_have_an_exchange_in_earshot_before_supper() -> void:
	var world: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	auto_free(world)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	var neighbours: Node = world.get_node(^"Islanders/Neighbours")
	var chatter: Chatter = neighbours.get_node(^"PorchTalk") as Chatter
	var picker: RemarkPicker = RemarkPicker.new()
	picker.near = chatter.near
	var state: DialogueState = DialogueState.new()
	var places: Dictionary[StringName, Vector3] = {}
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		if not neighbours.get_parent().is_ancestor_of(node):
			continue
		var speaker: Speaker = node as Speaker
		places[speaker.who] = speaker.global_position
	for child: String in ["Otis", "Dot", "Ash", "Ada"]:
		var resident: Crewmate = neighbours.get_node(child) as Crewmate
		assert_str(resident.prompt()).is_equal("Talk to " + child)
		_check_ground(world, resident)
		var talk: DialogueRunner = DialogueRunner.new()
		assert_bool(talk.start(DialogueLibrary.find(resident.talk), state)).is_true()
		_finish(talk)
	var hear: Array[StringName] = []
	for remark: Remark in chatter.remarks:
		if picker.can_say(remark, places, state, 0.0):
			hear.append(remark.section)
	# Kit mends at the back nets, out of the film (#761), too far from Otis for
	# their own exchange.
	for moment: StringName in [&"stand_still", &"passage", &"dumplings",
			&"receipt", &"bedtime"]:
		assert_array(hear).contains([moment])


func test_household_help_changes_what_you_overhear() -> void:
	var state: DialogueState = DialogueState.new()
	var picker: RemarkPicker = RemarkPicker.new()
	var places: Dictionary[StringName, Vector3] = {&"ash": Vector3.ZERO, &"mara": Vector3.ONE}
	var lines: Array[Remark] = DialogueLibrary.remarks(&"home_ambient")
	assert_str(picker.pick(lines, places, state, 0.0).section).is_equal("bedtime")
	state.set_flag(&"home_help_mara")
	assert_str(picker.pick(lines, places, state, 0.0).section).is_equal("extra")


func test_the_twin_keeps_stew_thoughts_out_of_the_first_walk() -> void:
	var state: DialogueState = DialogueState.new()
	var places: Dictionary[StringName, Vector3] = {&"twin": Vector3.ZERO}
	var lines: Array[Remark] = DialogueLibrary.remarks(&"home_ambient")
	var picker: RemarkPicker = RemarkPicker.new()
	state.set_flag(&"home_first_watch")
	assert_object(picker.pick(lines, places, state, 0.0)).is_null()
	state.set_flag(&"find_hideout_spyglass")
	assert_str(picker.pick(lines, places, state, 0.0).section).is_equal("twin_stew")
	state.set_flag(&"home_stew")
	assert_object(picker.pick(lines, places, state, 0.0)).is_null()


# A new player asks the people by the hives first (#1007).
func test_ash_and_mara_help_with_the_bees_while_the_thyme_is_wanted() -> void:
	var state: DialogueState = DialogueState.new()
	assert_str(_section_of(&"ash", state)).is_equal("start")
	state.set_flag(&"home_bees_told")
	assert_str(_section_of(&"mara", state)).is_equal("hives")
	assert_str(_section_of(&"ash", state)).is_equal("bees")
	assert_bool(state.is_set(&"home_bees_smoke_known")).is_true()
	# Once the bees have risen at you, or stung you, Ash says what to do about it.
	for met: StringName in [&"home_bees_warned", &"home_bees_first_sting"]:
		var after: DialogueState = DialogueState.new()
		after.set_flag(&"home_bees_told")
		after.set_flag(met)
		assert_str(_section_of(&"ash", after)).is_equal("bees_met")
		assert_str(_section_of(&"mara", after)).is_equal("bees_met")
		assert_bool(after.is_set(&"home_bees_smoke_known")).is_true()
	state.set_flag(&"home_supper_thyme")
	assert_str(_section_of(&"ash", state)).is_equal("start")


# Has [param who]'s talk out, and says which part of it was played.
func _section_of(who: StringName, state: DialogueState) -> String:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(who), state)).is_true()
	var section: String = String(talk.section())
	_finish(talk)
	return section
