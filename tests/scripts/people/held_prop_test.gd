extends GameTestSuite
## A thing picked up comes to the hand and never jumps there (#885), however far
## short of it the arm falls.

const FERN: CharacterParts = preload("res://data/characters/cast/fern.tres")
## Quicker than any arm brings a thing, in metres a tick.
const A_JUMP: float = 0.2
## As far as a thing within reach is ever seen from the hand that carries it, in metres.
const IN_HAND: float = 0.06


func after_test() -> void:
	CharacterModel.packs_enabled = false


# Only with the real art are there fingers to hold it with (not in CI).
func test_with_the_art_a_thing_out_of_reach_comes_to_the_hand_without_a_jump() -> void:
	await _take_and_put_back(false)


func test_with_the_art_a_thing_that_walks_upright_does_too() -> void:
	await _take_and_put_back(true)


func test_with_the_art_a_thing_within_reach_stays_in_the_hand_until_it_is_down() -> void:
	CharacterModel.packs_enabled = true
	var world: Node3D = auto_free(Node3D.new())
	var model: CharacterModel = CharacterModel.new()
	model.parts_override = FERN
	world.add_child(model)
	var prop: HeldProp = HeldProp.new()
	var grip: Marker3D = Marker3D.new()
	prop.add_child(grip)
	prop.grip = grip
	prop.position = Vector3(-0.2, 1.0, 0.3)
	world.add_child(prop)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	if model.skeleton == null or model.finger_bones().is_empty():
		return
	assert_bool(prop.take(model)).is_true()
	await physics_ticks(runner, 90)
	var furthest: Array[float] = [0.0]
	var clasp: HandClasp = prop.leading_clasp()
	clasp.modification_processed.connect(func() -> void:
		if clasp.leads:
			furthest[0] = maxf(furthest[0], clasp.handle_in_hand().origin.distance_to(
					grip.global_position)))
	prop.put_back()
	await physics_ticks(runner, 24)
	assert_float(furthest[0]).is_between(0.000001, IN_HAND)


func _take_and_put_back(upright: bool) -> void:
	CharacterModel.packs_enabled = true
	var world: Node3D = auto_free(Node3D.new())
	var model: CharacterModel = CharacterModel.new()
	model.parts_override = FERN
	world.add_child(model)
	var prop: HeldProp = HeldProp.new()
	var grip: Marker3D = Marker3D.new()
	prop.add_child(grip)
	prop.grip = grip
	prop.walks_upright = upright
	prop.position = Vector3(0, 0.3, 0.9)
	world.add_child(prop)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	if model.skeleton == null or model.finger_bones().is_empty():
		return
	var rests: Vector3 = prop.global_position
	assert_bool(prop.take(model)).is_true()
	assert_float(await _furthest_step(runner, grip, 90)).is_less(A_JUMP)
	assert_float(prop.global_position.distance_to(rests)).is_greater(0.3)
	# Only while the skeleton is updating is the arm where it is drawn.
	await model.skeleton.skeleton_updated
	assert_float(grip.global_position.distance_to(
			prop.leading_clasp().handle_in_hand().origin)).is_less(0.1)
	prop.put_back()
	assert_float(await _furthest_step(runner, grip, 120)).is_less(A_JUMP)
	assert_vector(prop.global_position).is_equal_approx(rests, Vector3.ONE * 0.01)


# The furthest [param thing] goes in any one of the next [param ticks].
func _furthest_step(runner: GdUnitSceneRunner, thing: Node3D, ticks: int) -> float:
	var furthest: float = 0.0
	var was: Vector3 = thing.global_position
	for tick: int in ticks:
		await physics_ticks(runner, 1)
		furthest = maxf(furthest, thing.global_position.distance_to(was))
		was = thing.global_position
	return furthest
