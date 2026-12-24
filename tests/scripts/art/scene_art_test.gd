extends GameTestSuite
## Tests for finding a scene's art before it's made, and reading it ahead (#964).

const OUTER: String = "res://tests/fixtures/art_outer.tscn"
const PACK: String = "res://assets/third_party/no_such_pack/"
const MODEL: String = "res://tests/fixtures/box_model.tscn"


func test_it_finds_the_art_of_scenes_inside_and_of_resources() -> void:
	var named: PackedStringArray = SceneArt.named_in(load(OUTER) as PackedScene)
	for file: String in ["table.gltf", "chair.glb", "cook.glb", "cloth.png", "moves.glb"]:
		assert_bool(named.has(PACK + file)).override_failure_message(file).is_true()


func test_it_lists_each_file_once_and_only_pack_models_and_pictures() -> void:
	var named: PackedStringArray = SceneArt.named_in(load(OUTER) as PackedScene)
	var once: Dictionary[String, bool] = {}
	for file: String in named:
		assert_bool(once.has(file)).override_failure_message(file).is_false()
		once[file] = true
		assert_str(file).starts_with(SceneArt.THIRD_PARTY)
		assert_bool(SceneArt.KINDS.has(file.get_extension())).is_true()


func test_a_scene_that_is_not_there_has_no_art() -> void:
	assert_array(SceneArt.named_in(null)).is_empty()


func test_files_are_read_ahead_and_missing_ones_passed_over() -> void:
	var art: SceneArt = SceneArt.new()
	art.start([PACK + "table.gltf", MODEL])
	for _tick: int in 600:
		if art.is_done():
			break
		await get_tree().process_frame
	assert_bool(art.is_done()).is_true()
	assert_float(art.progress()).is_equal(1.0)
	assert_bool(ResourceLoader.has_cached(MODEL)).is_true()


func test_leaving_part_way_waits_for_what_is_being_read() -> void:
	var art: SceneArt = SceneArt.new()
	art.start([MODEL])
	art.finish()
	assert_bool(art.is_done()).is_true()


func test_nothing_to_read_is_done_at_once() -> void:
	var art: SceneArt = SceneArt.new()
	art.start([])
	assert_bool(art.is_done()).is_true()
	assert_float(art.progress()).is_equal(1.0)


func test_only_everything_takes_in_what_scripts_name() -> void:
	var gulls: Node = Node.new()
	gulls.set_script(load("res://tests/fixtures/names_art.gd"))
	var scene: PackedScene = PackedScene.new()
	scene.pack(gulls)
	gulls.free()
	assert_array(SceneArt.named_in(scene)).is_empty()
	var all: PackedStringArray = SceneArt.everything_in(scene)
	for file: String in ["gull.glb", "cry.ogg", "listed.png"]:
		assert_bool(all.has(PACK + file)).override_failure_message(file).is_true()


func test_what_home_reads_ahead_by_script_is_in_its_list() -> void:
	var all: PackedStringArray = SceneArt.everything_in(
			load(OpeningFlow.HOME_WATERS_SCENE) as PackedScene)
	assert_int(all.size()).is_greater(SceneArt.named_in(
			load(OpeningFlow.HOME_WATERS_SCENE) as PackedScene).size())
