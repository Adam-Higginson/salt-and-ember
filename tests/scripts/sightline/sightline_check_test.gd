extends GameTestSuite
## Tests for the sightline check (#632): a target behind a wall is hidden, in
## the open it is seen, whatever a stand-in occluder says is in the way counts,
## and a viewpoint's expectation is what fails.

const DEMO: String = "res://scenes/tools/sightline_demo.tscn"
const NPC: String = "res://scenes/story/npc.tscn"


## Something that says the line is blocked, like [TreePlanter]'s crowns.
class Haze extends Node:
	func occluders_across(_from: Vector3, _to: Vector3) -> Array[String]:
		return ["Wood/tree#1"]


func _demo() -> Node3D:
	var world: Node3D = auto_free((load(DEMO) as PackedScene).instantiate() as Node3D)
	add_child(world)
	return world


func _results(world: Node3D) -> Dictionary[String, Dictionary]:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var by_name: Dictionary[String, Dictionary] = {}
	for one: Dictionary in SightlineCheck.run(world, space):
		by_name[str(one["viewpoint"])] = one
	return by_name


# The physics space only knows a body after a tick or two.
func _settle(world: Node3D) -> void:
	for _tick: int in 3:
		await get_tree().physics_frame


func test_a_target_behind_a_wall_is_hidden_and_the_wall_is_named() -> void:
	var world: Node3D = _demo()
	await _settle(world)
	var behind: Dictionary = _results(world)["BehindTheWall"]
	assert_str(behind["verdict"]).is_equal("hidden")
	assert_bool(behind["ok"]).is_true()
	assert_str(str(behind["blocked_by"])).contains("Wall")


func test_a_target_in_the_open_is_visible() -> void:
	var world: Node3D = _demo()
	await _settle(world)
	var open: Dictionary = _results(world)["AtTheSide"]
	assert_str(open["verdict"]).is_equal("visible")
	assert_array(open["blocked_by"]).is_empty()
	# Its own stone is a collider on every line; it never counts against it.
	assert_int(open["seen"]).is_equal(open["of"])


func test_an_occluder_without_a_collider_hides_the_target() -> void:
	var world: Node3D = _demo()
	var haze: Haze = Haze.new()
	world.add_child(haze)
	haze.add_to_group(&"sight_occluders")
	await _settle(world)
	var open: Dictionary = _results(world)["AtTheSide"]
	assert_str(open["verdict"]).is_equal("hidden")
	assert_str(str(open["blocked_by"])).contains("Wood/tree#1")
	# And so the viewpoint that must see it fails.
	assert_bool(open["ok"]).is_false()


func test_a_viewpoint_that_must_not_see_the_target_fails_when_it_can() -> void:
	var world: Node3D = _demo()
	(world.get_node("BehindTheWall") as SightViewpoint).position = Vector3(12.0, 0.0, 6.0)
	await _settle(world)
	var found: Dictionary = _results(world)["BehindTheWall"]
	assert_str(found["verdict"]).is_equal("visible")
	assert_bool(found["ok"]).is_false()


func test_a_person_standing_in_the_way_does_not_hide_the_target() -> void:
	var world: Node3D = _demo()
	var person: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	person.add_child(shape)
	world.add_child(person)
	person.global_position = Vector3(6.0, 1.0, 10.0)
	await _settle(world)
	assert_str(_results(world)["AtTheSide"]["verdict"]).is_equal("visible")


func test_an_islander_standing_in_the_way_does_not_hide_the_target() -> void:
	var world: Node3D = _demo()
	var islander: Node3D = (load(NPC) as PackedScene).instantiate() as Node3D
	world.add_child(islander)
	islander.global_position = Vector3(6.0, 0.0, 10.0)
	await _settle(world)
	assert_bool(islander is Crewmate).is_true()
	assert_str(_results(world)["AtTheSide"]["verdict"]).is_equal("visible")


func test_the_verdict_follows_the_targets_thresholds() -> void:
	assert_str(SightlineCheck.verdict(0.0, 0.1, 0.5)).is_equal("hidden")
	assert_str(SightlineCheck.verdict(0.3, 0.1, 0.5)).is_equal("partly")
	assert_str(SightlineCheck.verdict(0.9, 0.1, 0.5)).is_equal("visible")


func test_a_target_whose_own_collider_is_an_internal_child_does_not_hide_itself() -> void:
	# An island piece (the shrine's stone) keeps its solid body as an internal
	# child, which plain get_children() doesn't list.
	var world: Node3D = _demo()
	var stone: StaticBody3D = world.get_node("Stone") as StaticBody3D
	var piece: Node3D = Node3D.new()
	piece.name = "Piece"
	world.add_child(piece)
	world.remove_child(stone)
	piece.add_child(stone, false, Node.INTERNAL_MODE_BACK)
	(world.get_node("Shrine") as SightTarget).own_bodies = NodePath("../Piece")
	await _settle(world)
	var open: Dictionary = _results(world)["AtTheSide"]
	assert_str(open["verdict"]).is_equal("visible")
	assert_int(open["seen"]).is_equal(open["of"])


func test_an_expectation_about_one_target_is_not_claimed_for_another() -> void:
	var world: Node3D = _demo()
	var other: SightTarget = SightTarget.new()
	other.name = "Other"
	other.position = Vector3(0.0, 0.0, 14.0)
	world.add_child(other)
	var view: SightViewpoint = world.get_node("BehindTheWall") as SightViewpoint
	view.target_name = "Shrine"
	await _settle(world)
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for one: Dictionary in SightlineCheck.run(world, space):
		if one["viewpoint"] == "BehindTheWall" and one["target"] == "Other":
			assert_str(one["expect"]).is_equal("any")
