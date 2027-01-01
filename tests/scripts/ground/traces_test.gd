extends GameTestSuite
## Everyone and everything that walks leaves prints in soft ground and is wetted by the water
## it stands in (#1210), and whoever is added next does too.

const LEFT_OUT: String = "res://data/ground/no_traces.txt"
## What only the script of a body in the world says: it walks about, or you can lock on to it.
const MOVES: PackedStringArray = ["extends CharacterBody3D", "\nfunc lock_point("]
## Where the animals are. Those take fright.
const CREATURES: PackedStringArray = ["res://scripts/life", "res://scripts/combat",
	"res://hollow"]


func test_prints_are_only_left_where_the_ground_is_soft() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var ground: Node = player.get_parent().get_child(0)
	ground.set_meta(&"step_surface", "wood")
	_add_camera(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var creature: Node3D = _animal(Vector2(0.1, 0.1))
	player.get_parent().add_child(creature)
	var treads: Treads = Traces.give(creature, GroundPrints.Shape.PAW, 0.2, 0.3)
	var prints: GroundPrints = GroundPrints.in_world(creature)

	treads.stand(Vector3.FORWARD)
	assert_int(prints.count()).is_zero()
	ground.set_meta(&"step_surface", "sand")
	treads.stand(Vector3.FORWARD)
	assert_int(prints.count()).is_equal(2)


func test_a_creature_leaves_a_trail_as_it_goes() -> void:
	var player: Player3D = new_player_3d_on_floor()
	player.get_parent().get_child(0).set_meta(&"step_surface", "sand")
	_add_camera(player)
	var creature: Node3D = _animal(Vector2(0.1, 0.1))
	player.get_parent().add_child(creature)
	creature.position = Vector3(2, 0, 0)
	Traces.give(creature, GroundPrints.Shape.PAW, 0.2, 0.3)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var prints: GroundPrints = GroundPrints.in_world(creature)
	assert_int(prints.count()).is_zero()

	for i: int in 30:
		creature.position.x += 0.03
		await physics_ticks(runner, 1)
	assert_int(prints.count()).is_greater(1)


func test_a_print_is_as_big_as_the_foot_that_made_it() -> void:
	for foot: Vector2 in [Vector2(0.1, 0.14), Vector2(0.24, 0.3)]:
		var animal: Node3D = _animal(foot)
		auto_free(animal)
		add_child(animal)
		var one: Rect2 = FootSize.foot_of(animal, GroundPrints.Shape.PAW)
		assert_vector(one.size).is_equal_approx(foot, Vector2(0.005, 0.005))
		var spread: Rect2 = FootSize.foot_of(animal, GroundPrints.Shape.PRICKS)
		assert_vector(spread.size).is_equal_approx(Vector2(0.6, 0.8) + foot, Vector2(0.005, 0.005))


func test_the_same_model_worn_smaller_leaves_smaller_prints() -> void:
	var big: Node3D = _animal(Vector2(0.2, 0.3))
	auto_free(big)
	add_child(big)
	var small: Node3D = Node3D.new()
	auto_free(small)
	add_child(small)
	var model: Node3D = big.duplicate() as Node3D
	model.scale = Vector3.ONE * 0.5
	small.add_child(model)

	assert_vector(FootSize.foot_of(big, GroundPrints.Shape.PAW).size) \
			.is_equal_approx(Vector2(0.2, 0.3), Vector2(0.005, 0.005))
	assert_vector(FootSize.foot_of(small, GroundPrints.Shape.PAW).size) \
			.is_equal_approx(Vector2(0.1, 0.15), Vector2(0.005, 0.005))


func test_wet_things_still_take_a_glow_and_give_it_back() -> void:
	var animal: Node3D = _animal(Vector2(0.1, 0.14))
	auto_free(animal)
	add_child(animal)
	var part: MeshInstance3D = animal.get_child(0) as MeshInstance3D
	var skin: StandardMaterial3D = StandardMaterial3D.new()
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	Traces.give(animal, GroundPrints.Shape.PAW, 0.2, 0.5)
	var soaking: Soaking = animal.find_children("*", "Soaking", true, false)[0] as Soaking
	soaking.set_process(false)
	Soaking.lay_over(part, skin)

	soaking.drench()
	soaking._show()
	soaking.redress()
	assert_object(part.material_overlay).is_not_same(skin)
	assert_object(Soaking.laid_over(part)).is_same(skin)
	Soaking.take_off(part, skin)
	Soaking.lay_over(part, glow)
	assert_object(Soaking.laid_over(part)).is_same(glow)

	soaking.soaked = 0.0
	soaking.streaming = 0.0
	soaking.dipped = 0.0
	soaking._show()
	assert_object(part.material_overlay).is_same(glow)
	Soaking.take_off(part, glow)
	assert_object(part.material_overlay).is_null()


func test_ripples_and_mist_round_it_are_not_its_feet() -> void:
	var animal: Node3D = _animal(Vector2(0.1, 0.14))
	var ripples: MeshInstance3D = MeshInstance3D.new()
	var water: PlaneMesh = PlaneMesh.new()
	water.size = Vector2(9.0, 9.0)
	ripples.mesh = water
	ripples.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	animal.add_child(ripples)
	auto_free(animal)
	add_child(animal)

	var one: Rect2 = FootSize.foot_of(animal, GroundPrints.Shape.PAW)
	assert_vector(one.size).is_equal_approx(Vector2(0.1, 0.14), Vector2(0.005, 0.005))


func test_the_picture_is_laid_so_the_print_in_it_fits() -> void:
	# Half the picture across and a quarter of it along is print.
	var image: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(8, 8, 16, 8), Color.BLACK)
	var laid: Vector2 = FootSize.picture_for(Vector2(0.1, 0.2), ImageTexture.create_from_image(image))

	assert_vector(laid).is_equal_approx(Vector2(0.2, 0.8), Vector2(0.001, 0.001))


func test_everyone_shares_one_pool_and_creatures_cannot_wipe_out_your_trail() -> void:
	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var prints: GroundPrints = GroundPrints.in_world(world)
	assert_object(GroundPrints.in_world(world)).is_same(prints)
	auto_free(prints)

	for i: int in 5:
		_press(prints, false)
	for i: int in GroundPrints.CREATURES * 2:
		_press(prints, true)
	assert_int(prints.count()).is_equal(5 + GroundPrints.CREATURES)
	for i: int in GroundPrints.PEOPLE * 2:
		_press(prints, false)
	assert_int(prints.count()).is_equal(GroundPrints.PEOPLE + GroundPrints.CREATURES)


func test_a_print_stays_a_while_and_then_goes() -> void:
	assert_float(GroundPrints.left_at(0.0)).is_equal(1.0)
	assert_float(GroundPrints.left_at(GroundPrints.STAYS)).is_equal(1.0)
	assert_float(GroundPrints.left_at(GroundPrints.STAYS + GroundPrints.FADES)).is_zero()

	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var prints: GroundPrints = GroundPrints.in_world(world)
	auto_free(prints)
	prints.set_process(false)
	for i: int in 20:
		_press(prints, false)
	_let_pass(prints, GroundPrints.STAYS * 0.9)
	assert_int(prints.count()).is_equal(20)
	# A new one takes an old one's place in time as well as on the sand.
	_let_pass(prints, GroundPrints.STAYS * 0.1 + GroundPrints.FADES * 0.5)
	_press(prints, false)
	_let_pass(prints, GroundPrints.FADES)
	assert_int(prints.count()).is_equal(1)


func test_water_wets_to_the_highest_it_reached_and_no_further() -> void:
	var soaking: Soaking = Soaking.new()
	auto_free(soaking)

	soaking.wade(0.3)
	soaking.wade(0.5)
	soaking.wade(0.2)

	assert_float(soaking.waterline).is_equal_approx(0.5, 0.001)
	assert_float(soaking.dipped).is_equal(1.0)
	assert_float(soaking.soaked).is_zero()


func test_water_over_their_head_soaks_all_of_them() -> void:
	var soaking: Soaking = Soaking.new()
	auto_free(soaking)

	soaking.wade(soaking.tall + 1.0)

	assert_float(soaking.waterline).is_equal_approx(soaking.tall, 0.001)
	assert_float(soaking.soaked).is_equal(1.0)


func test_they_dry_in_the_end_and_faster_by_a_fire() -> void:
	var soaking: Soaking = Soaking.new()
	auto_free(soaking)

	assert_float(soaking.dried(1.0, 10.0, true)).is_less(soaking.dried(1.0, 10.0, false))
	assert_float(soaking.dried(1.0, soaking.dip_dry_seconds, false)).is_zero()
	# The dripping is over long before they're dry.
	assert_float(Dripping.flow_of(1.0)).is_greater(0.9)
	assert_float(Dripping.flow_of(0.5)).is_zero()


func test_nearly_dry_a_paddle_does_not_bring_the_old_line_back() -> void:
	var soaking: Soaking = Soaking.new()
	auto_free(soaking)
	soaking.wade(0.8)
	soaking.dipped = 0.1

	soaking.wade(0.1)

	assert_float(soaking.waterline).is_equal_approx(0.1, 0.001)


func test_every_person_has_both() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var model: CharacterModel = player.get_node("Model/Character") as CharacterModel

	assert_object(model.treads).is_not_null()
	assert_object(model.soaking).is_not_null()


## If this fails, a creature was added without them. Call Traces.give once its model is on
## (scripts/ground/traces.gd), or list it with the reason in data/ground/no_traces.txt.
func test_no_kind_of_creature_is_left_out() -> void:
	var excused: PackedStringArray = []
	for line: String in FileAccess.get_file_as_string(LEFT_OUT).split("\n"):
		if line.begins_with("#") or line.strip_edges().is_empty():
			continue
		var words: PackedStringArray = line.strip_edges().split(" ", false, 1)
		assert_int(words.size()).override_failure_message(
				"%s needs a reason in no_traces.txt" % words[0]).is_equal(2)
		assert_bool(FileAccess.file_exists("res://" + words[0])).override_failure_message(
				"%s is in no_traces.txt but doesn't exist" % words[0]).is_true()
		excused.append("res://" + words[0])
	var left_out: PackedStringArray = []
	var looked_at: int = 0
	for root: String in ["res://scripts", "res://hollow"]:
		for path: String in _scripts_in(root):
			var words: String = FileAccess.get_file_as_string(path)
			if not _is_a_creature(path, words):
				continue
			looked_at += 1
			if not path in excused and not _has_traces(path):
				left_out.append(path)
	assert_int(looked_at).is_greater(5)
	assert_array(left_out).override_failure_message(
			"These leave no prints and never get wet: %s. Call Traces.give" % left_out).is_empty()


func _is_a_creature(path: String, words: String) -> bool:
	for sign_of_it: String in MOVES:
		if words.contains(sign_of_it):
			return true
	for folder: String in CREATURES:
		if path.begins_with(folder + "/") and words.contains("func startle("):
			return true
	return false


# Whether the script, or one it extends, gives them. People's come with CharacterModel.
func _has_traces(path: String) -> bool:
	var script: GDScript = load(path) as GDScript
	while script != null:
		if script.source_code.contains("Traces.give") or script.resource_path.ends_with("player_3d.gd"):
			return true
		script = script.get_base_script() as GDScript
	return false


func _scripts_in(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder + "/" + file)
	for inner: String in DirAccess.get_directories_at(folder):
		found.append_array(_scripts_in(folder + "/" + inner))
	return found


# Four straight legs under a body, each [param foot] wide and long.
func _animal(foot: Vector2) -> Node3D:
	var animal: Node3D = Node3D.new()
	for at: Vector3 in [Vector3(-0.3, 0.1, -0.4), Vector3(0.3, 0.1, -0.4), Vector3(-0.3, 0.1, 0.4),
			Vector3(0.3, 0.1, 0.4), Vector3(0.0, 0.4, 0.0)]:
		var part: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(foot.x, 0.2, foot.y) if at.x != 0.0 else Vector3(1.0, 0.4, 1.2)
		part.mesh = box
		part.position = at
		animal.add_child(part)
	return animal


func _let_pass(prints: GroundPrints, seconds: float) -> void:
	for i: int in 100:
		prints._process(seconds / 100.0)


func _press(prints: GroundPrints, creature: bool) -> void:
	prints.press(GroundPrints.Shape.PAW, Vector3.ZERO, Vector3.UP, Vector3.FORWARD,
			Vector2(0.1, 0.1), 1.0, false, creature)


func _add_camera(player: Player3D) -> void:
	var camera: Camera3D = Camera3D.new()
	player.get_parent().add_child(camera)
	camera.position = Vector3(0, 2, 4)
	camera.make_current()
