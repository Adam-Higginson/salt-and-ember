extends GameTestSuite
## The reef gives back what it borrows (#1143): a swim, or a dive that comes to nothing, leaves
## the player as they were, and nothing it does reaches the island's own files.

const REEF: String = "res://scenes/prototype/intro/home_waters_reef.tscn"
const HOME: String = "res://scenes/prototype/intro/home_waters.tscn"


# The reef opens on an evening of its own: the next suite's player starts with nothing in hand.
func after_test() -> void:
	Game.dialogue.reset()


func test_the_reef_gives_back_what_it_borrows() -> void:
	# The island, held for as long as the reef runs, as it is when you go from one to the other.
	var home: PackedScene = load(HOME) as PackedScene
	var island_air: Environment = _written(home, "WorldEnvironment", "environment") as Environment
	var island_sea: Material = _written(home, "SeaSurface", "material_override") as Material
	var island_waves: WaveSettings = _written(home, "SeaSurface", "settings") as WaveSettings
	var swell: float = island_waves.layers[0].amplitude
	var sky: Dictionary[String, Variant] = _kept(island_air.sky.sky_material)
	var paint: Dictionary[String, Variant] = _kept(island_sea)
	var grade: Gradient = (island_air.adjustment_color_correction as GradientTexture1D).gradient
	var tones: PackedColorArray = grade.colors.duplicate()
	erase_test_save()

	var runner: GdUnitSceneRunner = scene_runner(REEF)
	var reef: ReefWaters = runner.scene() as ReefWaters
	hold_islanders_still(reef)
	await physics_ticks(runner, 150)
	var hero: Player3D = reef.walk.player
	var swimmer: ReefSwimmer = reef.swimmer

	# The hour's own swell stays: the opening's gentle sea would have come and gone by now.
	assert_float(reef.optics.look.swell).is_not_equal(1.0)
	assert_float(reef.sea.settings.layers[0].amplitude) \
			.is_equal_approx(swell * reef.optics.look.swell, 0.001)

	# The whale who goes by is left alone out here, and never set going without her model.
	assert_bool(reef.cut.passing.is_physics_processing()) \
			.is_equal(ResourceLoader.exists(Starback.MODEL))

	await _comes_back_from_a_swim(runner, hero, swimmer)
	await _swims_on_once_a_book_is_shut(runner, reef, hero, swimmer)
	await _lands_a_jump_on_the_jetty(runner, reef, hero, swimmer)
	await _spends_the_one_ring_and_drowns(runner, hero, swimmer)
	await _is_kept_out_of_the_deep(runner, hero, swimmer)
	await _is_sent_home_from_the_edge(runner, reef, hero, swimmer)

	assert_dict(_kept(island_air.sky.sky_material)).is_equal(sky)
	assert_dict(_kept(island_sea)).is_equal(paint)
	assert_array(grade.colors).is_equal(tones)
	assert_float(island_waves.layers[0].amplitude).is_equal(swell)
	assert_bool(VoyageSlots.being_played).is_false()
	assert_bool(FileAccess.file_exists(test_save)).is_false()


# The pause screen loads over the player's voyage once they say yes, so the reef keeps theirs out
# of its reach, and gives it back.
func test_the_reef_keeps_real_voyages_out_of_reach() -> void:
	use_test_saves()
	erase_test_save()
	var theirs: Dictionary = SaveGame.capture(null, 1.0)
	assert_bool(VoyageSlots.keep(VoyageSlots.Kind.QUICK, theirs, SaveGame.SHIP)).is_true()
	var quick: String = VoyageKeeper.quick_file()
	var main: String = SaveGame.path
	VoyageSlots.use(VoyageSlots.current, 500.0)
	var before: String = FileAccess.get_file_as_string(main)

	var reef: ReefWaters = (load(REEF) as PackedScene).instantiate() as ReefWaters
	add_child(reef)
	# What it puts off to the next frame has to happen, or it is left behind.
	hold_islanders_still(reef)
	for i: int in 5:
		await get_tree().physics_frame
	assert_bool(VoyageKeeper.has_quick_save()).is_false()
	assert_bool(VoyageSlots.summary(VoyageSlots.current).is_empty()).is_true()
	assert_str(SaveGame.path).is_not_equal(main)

	remove_child(reef)
	reef.free()
	assert_str(SaveGame.path).is_equal(main)
	assert_float(VoyageSlots.seconds_played()).is_greater_equal(500.0)
	assert_str(VoyageKeeper.quick_file()).is_equal(quick)
	assert_str(FileAccess.get_file_as_string(main)).is_equal(before)
	erase_test_save()


func _comes_back_from_a_swim(runner: GdUnitSceneRunner, hero: Player3D,
		swimmer: ReefSwimmer) -> void:
	var shape: CollisionShape3D = hero.get_node(^"Shape") as CollisionShape3D
	var round_them: Shape3D = shape.shape
	var held: int = hero.toolbar.selected_index
	var slides_at: float = hero.wall_min_slide_angle
	hero.global_position = Vector3(20.0, -4.0, -16.0)
	swimmer.begin_under(Vector3.FORWARD)
	assert_bool(swimmer.is_swimming()).is_true()
	assert_object(shape.shape).is_not_same(round_them)
	await physics_ticks(runner, 5)
	(runner.scene() as ReefWaters).go_to(ReefWaters.Start.JETTY)
	await physics_ticks(runner, 40)
	assert_bool(swimmer.is_swimming()).is_false()
	assert_object(shape.shape).is_same(round_them)
	assert_int(hero.motion_mode).is_equal(CharacterBody3D.MOTION_MODE_GROUNDED)
	assert_float(hero.wall_min_slide_angle).is_equal_approx(slides_at, 0.0001)
	assert_bool(hero.controls_enabled).is_true()
	assert_bool(hero.is_physics_processing()).is_true()
	assert_int(hero.toolbar.selected_index).is_equal(held)


# A book opened on the way down is still open under water, and shut there (Codex, PR 1169).
func _swims_on_once_a_book_is_shut(runner: GdUnitSceneRunner, reef: ReefWaters, hero: Player3D,
		swimmer: ReefSwimmer) -> void:
	hero.controls_enabled = false
	hero.global_position = Vector3(20.0, -4.0, -16.0)
	swimmer.begin_under(Vector3.FORWARD)
	assert_bool(swimmer.is_listening()).is_false()
	await physics_ticks(runner, 5)
	assert_bool(swimmer.is_listening()).is_false()
	hero.controls_enabled = true
	await physics_ticks(runner, 2)
	assert_bool(swimmer.is_swimming()).is_true()
	assert_bool(swimmer.is_listening()).is_true()
	# And one opened and shut while swimming.
	hero.controls_enabled = false
	await physics_ticks(runner, 2)
	assert_bool(swimmer.is_listening()).is_false()
	hero.controls_enabled = true
	await physics_ticks(runner, 2)
	assert_bool(swimmer.is_listening()).is_true()
	reef.go_to(ReefWaters.Start.JETTY)
	await physics_ticks(runner, 40)
	assert_bool(hero.controls_enabled).is_true()


func _lands_a_jump_on_the_jetty(runner: GdUnitSceneRunner, reef: ReefWaters, hero: Player3D,
		swimmer: ReefSwimmer) -> void:
	var body: CharacterModel = hero.get_node(^"Model/Character") as CharacterModel
	var held: int = hero.toolbar.selected_index
	reef.go_to(ReefWaters.Start.JETTY)
	await physics_ticks(runner, 20)
	hold(runner, "move_up")
	await physics_ticks(runner, 15)
	press(runner, "jump")
	var dived: bool = false
	var jumped: bool = false
	for tick: int in 90:
		await physics_ticks(runner, 1)
		dived = dived or swimmer.is_diving_in()
		jumped = jumped or not hero.is_on_floor()
		if tick > 10 and hero.is_on_floor():
			break
	release(runner, "move_up")
	await physics_ticks(runner, 30)
	assert_bool(hero.is_on_floor()).is_true()
	assert_bool(jumped).is_true()
	assert_bool(dived).is_false()

	# And one that had begun, and came down on something dry.
	hero.global_position += Vector3.UP * 0.6
	swimmer.set("_header", true)
	body.shown_clip = &"Reef_Header"
	swimmer.call("_empty_hands", true)
	swimmer.call("_empty_hands", true)
	await physics_ticks(runner, 60)
	assert_bool(swimmer.is_diving_in()).is_false()
	assert_str(String(body.shown_clip)).is_empty()
	assert_int(hero.toolbar.selected_index).is_equal(held)


# One ring for the crawl and for breath. The end of it costs hearts, until there is air again.
func _spends_the_one_ring_and_drowns(runner: GdUnitSceneRunner, hero: Player3D,
		swimmer: ReefSwimmer) -> void:
	var hearts: Hearts = duellist_of(hero).hearts
	hearts.refill()
	swimmer.feel.drown_after = 0.3
	swimmer.feel.drown_every = 0.5
	hero.camera_rig.look_along(Vector3.FORWARD)
	hero.global_position = Vector3(20.0, -2.5, -16.0)
	swimmer.begin_under(Vector3.FORWARD)
	assert_bool(hero.stamina.is_full()).is_true()
	await physics_ticks(runner, 60)
	assert_float(hero.stamina.left).is_less(1.0)
	assert_bool(hearts.is_full()).is_true()
	# The last of it: nobody brings them up, and it costs hearts to stay.
	hero.stamina.left = 0.001
	await physics_ticks(runner, 10)
	assert_bool(swimmer.helped).is_false()
	assert_bool(hearts.is_full()).is_true()
	await physics_ticks(runner, 60)
	assert_int(hearts.halves).is_less(hearts.max_halves)
	# Nor while something else has the stick.
	var before: int = hearts.halves
	hero.controls_enabled = false
	await physics_ticks(runner, 60)
	assert_int(hearts.halves).is_equal(before)
	hero.controls_enabled = true
	hearts.refill()
	# Up for air: one gasp, and no more harm comes of it.
	hold(runner, "jump")
	for tick: int in 200:
		await physics_ticks(runner, 1)
		if swimmer.state == ReefSwimmer.State.SURFACE:
			break
	release(runner, "jump")
	assert_int(swimmer.state).is_equal(ReefSwimmer.State.SURFACE)
	assert_bool(hero.stamina.is_winded).is_false()
	before = hearts.halves
	await physics_ticks(runner, 60)
	assert_int(hearts.halves).is_equal(before)

	# On top, swimming on with nothing left drowns them too, and they can't go down.
	hearts.refill()
	hero.stamina.left = 0.0
	hero.stamina.is_winded = true
	hold(runner, "move_up")
	hold(runner, "sprint")
	await physics_ticks(runner, 40)
	assert_int(hearts.halves).is_less(hearts.max_halves)
	assert_float(hero.stamina.left).is_equal(0.0)
	press(runner, "sneak")
	await physics_ticks(runner, 30)
	assert_int(swimmer.state).is_equal(ReefSwimmer.State.SURFACE)
	# Floating gets it back.
	release(runner, "move_up")
	before = hearts.halves
	await physics_ticks(runner, 150)
	assert_int(hearts.halves).is_equal(before)
	assert_bool(hero.stamina.is_winded).is_false()
	hearts.refill()
	hold(runner, "move_up")
	# With it back, the same buttons crawl, and that spends it.
	hero.stamina.refill()
	await physics_ticks(runner, 60)
	assert_float(hero.stamina.left).is_less(1.0)
	release(runner, "sprint")
	release(runner, "move_up")
	hero.stamina.left = 0.5
	await physics_ticks(runner, 120)
	assert_float(hero.stamina.left).is_greater(0.6)
	# Hopping along the top is no way round the slower swimming.
	hero.stamina.refill()
	var from: Vector3 = hero.global_position
	hold(runner, "move_up")
	hold(runner, "sprint")
	for hop: int in 8:
		press(runner, "jump")
		await physics_ticks(runner, 30)
	release(runner, "sprint")
	release(runner, "move_up")
	assert_float((hero.global_position - from).slide(Vector3.UP).length() / 4.0) \
			.is_less(swimmer.feel.kick_speed)
	assert_float(hero.wade_factor).is_equal(1.0 if swimmer.is_swimming() \
			else ReefSwimmer.STEERS_A_LEAP)


# Kicking straight down as hard as they can gets nobody without the gear past the early limit.
func _is_kept_out_of_the_deep(runner: GdUnitSceneRunner, hero: Player3D,
		swimmer: ReefSwimmer) -> void:
	swimmer.let_go()
	hero.global_position = Vector3(-13.0, -13.0, -84.0)
	swimmer.begin_under(Vector3.DOWN)
	hero.camera_rig.pitch = -1.2
	hold(runner, "sneak")
	hold(runner, "sprint")
	var deepest: float = 0.0
	for i: int in 8:
		await physics_ticks(runner, 30)
		deepest = maxf(deepest, -swimmer.middle().y)
	release(runner, "sneak")
	release(runner, "sprint")
	assert_float(deepest).is_between(ReefCurrents.EARLY.z, ReefCurrents.EARLY.w)


# What the scene's file gives one of its nodes, without building the scene.
func _written(scene: PackedScene, node: String, property: String) -> Resource:
	var state: SceneState = scene.get_state()
	for i: int in state.get_node_count():
		if state.get_node_name(i) != node:
			continue
		for j: int in state.get_node_property_count(i):
			if state.get_node_property_name(i, j) == property:
				var written: Resource = state.get_node_property_value(i, j)
				return written
	return null


# What a material is set to now, to compare with later.
func _kept(material: Material) -> Dictionary[String, Variant]:
	var kept: Dictionary[String, Variant] = {}
	var paint: ShaderMaterial = material as ShaderMaterial
	for uniform: Dictionary in paint.shader.get_shader_uniform_list():
		var uniform_name: String = uniform["name"]
		var value: Variant = paint.get_shader_parameter(uniform_name)
		if typeof(value) != TYPE_OBJECT:
			kept[uniform_name] = value
	return kept


# Holding on out to sea brings you back towards the island, and doesn't send you along the edge.
func _is_sent_home_from_the_edge(runner: GdUnitSceneRunner, reef: ReefWaters, hero: Player3D,
		swimmer: ReefSwimmer) -> void:
	swimmer.let_go()
	hero.global_position = Vector3(-13.0, -0.8, -102.0)
	hero.velocity = Vector3.ZERO
	hero.camera_rig.look_along(Vector3.FORWARD)
	await physics_ticks(runner, 30)
	assert_bool(swimmer.is_swimming()).is_true()
	Input.action_press(&"move_up")
	var furthest: float = 0.0
	for i: int in 16:
		await physics_ticks(runner, 60)
		furthest = maxf(furthest, ReefCurrents.past_the_lip(hero.global_position))
	Input.action_release(&"move_up")
	assert_float(ReefCurrents.past_the_lip(hero.global_position)).is_less(furthest - 8.0)
	var ahead: Vector3 = -hero.camera_rig.camera.global_basis.z
	var home: Vector2 = ReefCurrents.way_home(hero.global_position)
	assert_float(Vector2(ahead.x, ahead.z).normalized().dot(home)).is_greater(0.5)
	# Safe again, so what the edge did to the sea is gone with it.
	hero.global_position = ReefWaters.STANDS[ReefWaters.Start.SURFACE]
	await physics_ticks(runner, 420)
	assert_float(reef.edge.close).is_less(0.01)
