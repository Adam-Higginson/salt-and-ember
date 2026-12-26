extends GameTestSuite
## Tests for the home island's terrain: the island scene loading, and every prop in home waters standing on the ground rather
## than floating above it or buried in it. They need Terrain3D (committed, in
## addons/) and the saved region files, never the art.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
## How far a building may be from the ground's height at its middle: its shelf
## is flat, but the heightmap is a vertex every half metre.
const TOLERANCE: float = 0.6
## How far above the ground a cottage's origin may stand, hand-raised (#317).
const COTTAGE_RAISE: float = 2.5
## The pieces that never move: the ground is shaped to meet them.
const FIXED: PackedStringArray = ["Island/JettyCottage", "Island/Cottage2",
		"Island/Cottage3", "Island/Cottage4", "Island/Cottage5", "Island/Cottage6",
		"Island/Mooring", "Island/Lamps/Lamp3", "Island/Lamps/Lamp4", "Island/Lamps/Lamp5", "Island/Lamps/Lamp6", "Island/Lamps/Lamp7", "Island/Lamps/Lamp8", "Island/Lamps/Lamp9", "Island/Lamps/Lamp10", "Island/Lamps/Lamp11", "Island/Lamps/Lamp12", "Island/Lamps/Lamp13"]
## How far a fixed piece's lowest point may be above the lowest ground under
## it before you'd see a gap (the heightmap is a vertex every half metre).
const HOVER: float = 0.1























func test_the_island_scene_loads_with_its_regions() -> void:
	var island: Node3D = _new_scene(ISLAND) as Node3D
	var terrain: Terrain3D = island.get_node("Terrain") as Terrain3D
	# Six 128 m regions: the island grew past z 0 and z 128 (#270).
	assert_int(terrain.data.get_region_count()).is_equal(6)
	# The summit, under the mooring, is the island's highest ground.
	assert_float(GroundSnap.height_at(terrain, 0.0, 70.0)).is_greater(35.0)
	for name: String in ["Lines/Paths", "Lines/Walls", "Lines/Stream", "Meadow", "Grass"]:
		assert_bool(island.has_node(NodePath(name))).override_failure_message(name).is_true()
	# Nothing of the old formulas is left in it.
	assert_bool(island.has_node(^"Dressing")).is_false()
	assert_bool(terrain.is_in_group(GroundSnap.GROUND_GROUP)).is_true()


func test_the_pots_at_the_doors_are_real_nodes_standing_on_the_ground() -> void:
	var island: Node3D = _new_scene(ISLAND) as Node3D
	var terrain: Terrain3D = island.get_node("Terrain") as Terrain3D
	var pots: Array[Node] = island.get_node("Objects/Props").get_children().filter(
			func(node: Node) -> bool: return node.name.begins_with("Pots"))
	assert_int(pots.size()).is_greater(8)
	for node: Node in pots:
		var pot: Node3D = node as Node3D
		assert_float(pot.global_position.y - GroundSnap.height_at(terrain, pot.global_position.x,
				pot.global_position.z)).override_failure_message("%s floats or sinks" % pot.name) \
				.is_between(-1.0, 1.0)


func test_grounded_props_meet_the_ground() -> void:
	# Every prop dropped onto the ground, wherever it is in home waters (the
	# dressing, anything with a GroundSnap): no gap under any edge, not sunk
	# deeper than it needs, and not swallowed.
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	await get_tree().process_frame
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	var grounded: Array[Node] = get_tree().get_nodes_in_group(GroundSnap.GROUNDED_GROUP)
	assert_int(grounded.size()).is_greater(10)
	for node: Node in grounded:
		var prop: Node3D = node as Node3D
		var meets: Vector2 = GroundSnap.measure(prop, terrain)
		assert_float(meets.x).override_failure_message("%s is %.2f m off the ground" % [
				world.get_path_to(prop), meets.x]).is_between(-0.6, 0.02)
		assert_float(meets.y).override_failure_message(
				"%s is buried" % world.get_path_to(prop)).is_greater(0.0)


func test_the_islanders_and_their_spots_stand_on_the_ground() -> void:
	# The islanders' marks were once typed by hand and left some of them in a
	# hillside or hovering: each mark and each person (settled) is on the ground.
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	for i: int in 3:
		await get_tree().physics_frame
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	var islanders: Node3D = world.get_node("Islanders") as Node3D
	var spots: Array[Node] = islanders.get_node("Spots").get_children()
	# The places on their rounds too (#885).
	for mark: Node in islanders.find_children("*", "Marker3D", true, false):
		if mark is IslanderStop:
			spots.append(mark)
	assert_int(spots.size()).is_greater(5)
	var standing: Array[Node3D] = []
	for spot: Node in spots:
		standing.append(spot as Node3D)
	for name: String in ["Fisherman", "Gardener", "BellRinger", "Twin"]:
		standing.append(islanders.get_node(name) as Node3D)
	for node: Node3D in standing:
		var ground: float = GroundSnap.height_at(terrain, (node.global_position).x, (node.global_position).z)
		if node is IslanderStop:
			ground = _underfoot(node, ground)
		assert_float(node.global_position.y - ground).override_failure_message(
				"%s is %.2f m off the ground" % [node.name, node.global_position.y - ground]
				).is_between(-0.05, 0.05)


func test_rounds_put_everything_down_and_bring_people_face_to_face() -> void:
	# A thing taken and never put down would go round in their hands for good (#885),
	# and a round with nowhere open would leave them standing at home. Both when
	# the work is on and once it's done for the evening.
	var islanders: Node3D = _new_scene(HOME_WATERS).get_node("Islanders") as Node3D
	for flag: StringName in [&"", &"home_supper_served", &"home_bells"]:
		Game.dialogue.reset()
		if flag != &"":
			Game.dialogue.set_flag(flag)
		var rounds: int = 0
		for node: Node in islanders.find_children("*", "Node", true, false):
			var routine: Islander = node as Islander
			if routine != null and routine.stops != null:
				rounds += 1
				_check_round(routine, " after '%s'" % flag)
		assert_int(rounds).is_greater(0)
	Game.dialogue.reset()
	# On the same island, since each one takes seconds to build.
	_check_supper_ending_mid_job(islanders)
	_check_company_lines(islanders)


# Goes round the stops that are open now, minding what's in their hands.
func _check_round(routine: Islander, now: String) -> void:
	var holding: HeldProp = null
	var open: int = 0
	var lying: Dictionary[HeldProp, Marker3D] = {}
	for child: Node in routine.stops.get_children():
		var stop: IslanderStop = child as IslanderStop
		if not stop.is_open(Game.dialogue):
			continue
		var at: String = "%s/%s%s" % [routine.stops.name, stop.name, now]
		if stop.needs != null and stop.needs != holding:
			# In the evening it's only there for whoever still had it out.
			assert_bool(Game.dialogue.is_set(&"home_work_done") and holding == null
					).override_failure_message(
					"%s needs something they haven't got" % at).is_true()
			continue
		open += 1
		if stop.takes != null:
			assert_object(holding).override_failure_message(
					"%s takes something with their hands full" % at).is_null()
			holding = stop.takes
			var moved_to: Marker3D = lying[holding] if lying.has(holding) else null
			_check_the_reach(stop, holding, moved_to, at)
		if stop.puts_down != null and stop.puts_down == holding:
			_check_the_reach(stop, holding, stop.puts_at, at)
			if stop.puts_at != null:
				lying[holding] = stop.puts_at
			holding = null
	assert_object(holding).override_failure_message(
			"%s ends with something still in their hands%s" % [routine.stops.name, now]).is_null()
	assert_int(open).override_failure_message(
			"%s has nowhere to go%s" % [routine.stops.name, now]).is_greater(0)


# The hand gets right to the handle, or the thing floats the rest of the way.
func _check_the_reach(stop: IslanderStop, thing: HeldProp, lies_at: Marker3D, at: String) -> void:
	var gap: Vector3 = thing.handle_at_rest(lies_at) - stop.global_position
	assert_float(Vector2(gap.x, gap.z).length()).override_failure_message(
			"%s: the handle of %s is too far off to touch" % [at, thing.name]) \
			.is_less_equal(Islander.TOUCHES)


# Supper can end with a tool in anybody's hand: it still gets put down.
func _check_supper_ending_mid_job(islanders: Node3D) -> void:
	var taken: int = 0
	for node: Node in islanders.find_children("*", "Node", true, false):
		var routine: Islander = node as Islander
		if routine == null or routine.stops == null:
			continue
		var stops: Array[Node] = routine.stops.get_children()
		for i: int in stops.size():
			var held: HeldProp = (stops[i] as IslanderStop).takes
			if held == null:
				continue
			taken += 1
			assert_bool(_is_put_down(stops, i, held)).override_failure_message(
					"%s is never put down if supper ends at %s" % [held.name, stops[i].name]).is_true()
	assert_int(taken).is_greater(0)
	Game.dialogue.reset()


# Whether [param held], taken at stop [param from] just before the work ended,
# is put down by the end of the round.
func _is_put_down(stops: Array[Node], from: int, held: HeldProp) -> bool:
	Game.dialogue.reset()
	Game.dialogue.set_flag(&"home_supper_served")
	for i: int in range(from, stops.size()):
		var stop: IslanderStop = stops[i] as IslanderStop
		if stop.puts_down == held and (i == from or stop.is_open(Game.dialogue)):
			return true
	return false


# Everybody with a line for company goes to stand facing who they say it to.
func _check_company_lines(islanders: Node3D) -> void:
	var greetings: Greetings = islanders.get_node(^"Greetings") as Greetings
	var places: Dictionary[StringName, IslanderStop] = {}
	for node: Node in islanders.find_children("*", "Node", true, false):
		var routine: Islander = node as Islander
		if routine == null or routine.stops == null:
			continue
		for child: Node in routine.stops.get_children():
			var stop: IslanderStop = child as IslanderStop
			if stop.company:
				places[(routine.get_parent() as Crewmate).person.id] = stop
	for remark: Remark in DialogueLibrary.remarks(greetings.company_file):
		for one: StringName in remark.speakers:
			assert_bool(places.has(one)).override_failure_message(
					"%s: %s never goes to stand with anyone" % [remark.section, one]).is_true()
			for other: StringName in remark.speakers:
				if one == other or not places.has(one) or not places.has(other):
					continue
				var way: Vector3 = places[other].global_position - places[one].global_position
				assert_float(way.length()).override_failure_message(
						"%s: %s is too far from %s" % [remark.section, one, other]
						).is_less_equal(greetings.company_near)
				assert_float(-places[one].global_basis.z.dot(way.normalized())
						).override_failure_message(
						"%s: %s has their back to %s" % [remark.section, one, other]
						).is_greater(0.0)


func test_nobodys_round_stands_them_inside_the_furniture() -> void:
	# May's table and Ada's chair move as the evening goes on (#885).
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	for flag: StringName in [&"", &"home_notice", &"home_help_may"]:
		if flag != &"":
			Game.dialogue.set_flag(flag)
		for i: int in 3:
			await get_tree().physics_frame
		for mark: Node in world.get_node("Islanders").find_children("*", "Marker3D", true, false):
			var stop: IslanderStop = mark as IslanderStop
			if stop != null:
				assert_str(_in_the_way(stop)).override_failure_message("%s/%s is inside %s, after '%s'"
						% [stop.get_parent().name, stop.name, _in_the_way(stop), flag]).is_empty()
	Game.dialogue.reset()


func test_the_flower_pots_are_grounded() -> void:
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	await get_tree().process_frame
	var pots: Node3D = world.get_node("Island/JettyCottage/HydrangeaPots") as Node3D
	assert_bool(pots.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()


func test_home_waters_props_sit_on_the_terrain() -> void:
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	for path: String in FIXED:
		var prop: Node3D = world.get_node(path) as Node3D
		var ground: float = GroundSnap.height_at(terrain, (prop.global_position).x, (prop.global_position).z)
		# The cottages were raised by hand (#317) so their doors clear the
		# ground: their foundations go deep, so their origins stand above it.
		var up: float = COTTAGE_RAISE if path.contains("Cottage") else TOLERANCE
		assert_float(prop.global_position.y - ground).override_failure_message(
				"%s is %.2f m off the ground" % [path, prop.global_position.y - ground]
				).is_between(-TOLERANCE, up)


func test_no_fixed_piece_hangs_over_the_ground() -> void:
	# The ground comes up to meet every edge of a fixed piece's footprint, so
	# no corner of a cottage, the mooring's ring or a lamp's foot hovers.
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	for path: String in FIXED:
		var prop: Node3D = world.get_node(path) as Node3D
		var gap: float = GroundSnap.measure(prop, terrain).x
		if path.contains("Lamp"):
			# A lamp post's model takes in its arm, which reaches out over the
			# stair path below (#273): only the post's own foot must meet the
			# ground.
			var foot: PackedVector3Array = PackedVector3Array()
			for corner: Vector2 in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
				foot.append(prop.global_position + Vector3(corner.x, 0.0, corner.y))
			gap = GroundSnap.bottom(prop) - GroundSnap.ground_under(terrain, foot).x
		assert_float(gap).override_failure_message("%s hangs %.2f m over the ground" % [
				path, gap]).is_less(HOVER)


func test_the_jetty_stands_in_water_beside_the_beach() -> void:
	var world: Node3D = _new_scene(HOME_WATERS) as Node3D
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	var jetty: Node3D = world.get_node("Island/Jetty") as Node3D
	# Its sea end is in deep enough water for the boat, its land end is dry.
	var sea_end: Vector3 = jetty.global_position + Vector3(0.0, 0.0, -4.0)
	var land_end: Vector3 = jetty.global_position + Vector3(0.0, 0.0, 5.0)
	assert_float(GroundSnap.height_at(terrain, (sea_end).x, (sea_end).z)).is_less(-0.5)
	assert_float(GroundSnap.height_at(terrain, (land_end).x, (land_end).z)).is_greater_equal(-0.5)
	# The sea floor comes up to its piles' feet, so they don't stop short.
	for z: float in [-6.0, -3.0, 0.0]:
		var under: float = GroundSnap.height_at(terrain, (jetty.global_position + Vector3(0.0, 0.0, z)).x, (jetty.global_position + Vector3(0.0, 0.0, z)).z)
		assert_float(under).is_equal_approx(-3.2, 0.3)






# What solid thing fills the place somebody at [param stop] would stand, if any.
func _in_the_way(stop: Node3D) -> String:
	var body: SphereShape3D = SphereShape3D.new()
	body.radius = 0.15
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = stop.global_position + Vector3.UP * 0.6
	for hit: Dictionary in stop.get_world_3d().direct_space_state.intersect_shape(query):
		var thing: Node = hit["collider"]
		if not thing is CharacterBody3D and not thing is Crewmate:
			return String(thing.get_path())
	return ""


# What somebody at [param stop] would stand on: paving laid over the ground, as
# the quay has, or [param ground] itself. People and what they use don't count.
func _underfoot(stop: Node3D, ground: float) -> float:
	var from: Vector3 = stop.global_position + Vector3.UP * 0.5
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN)
	for body: Node in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		query.exclude += [(body as CollisionObject3D).get_rid()]
	var hit: Dictionary = stop.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ground
	var point: Vector3 = hit["position"]
	return maxf(ground, point.y)


func _new_scene(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	add_child(node)
	auto_free(node)
	return node
