extends GameTestSuite
## Tests for previewing a character's performance on a double, so the real one
## and the scene are never changed. The models are made up here: the real art
## isn't in CI.

## Unique to this run, because user:// is shared by every worktree and run.
static var _model: String = "user://preview_model%s_%d.scn" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]

var _world: Node3D
var _figure: ThirdPartyModel
var _greybox: MeshInstance3D
var _preview: PerformancePreview


func before() -> void:
	var figure: Node3D = Node3D.new()
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = BoxMesh.new()
	figure.add_child(mesh)
	mesh.owner = figure
	var animator: AnimationPlayer = AnimationPlayer.new()
	animator.name = "Animator"
	figure.add_child(animator)
	animator.owner = figure
	var library: AnimationLibrary = AnimationLibrary.new()
	var wave: Animation = Animation.new()
	wave.length = 2.0
	library.add_animation(&"Wave", wave)
	animator.add_animation_library(&"", library)
	var scene: PackedScene = PackedScene.new()
	scene.pack(figure)
	ResourceSaver.save(scene, _model)
	figure.free()


func after() -> void:
	DirAccess.remove_absolute(_model)


func test_a_double_is_built_beside_the_character_and_never_belongs_to_the_scene() -> void:
	_build()
	# Its model is showing, so it has hidden its own greybox already.
	var shown: bool = _greybox.visible

	assert_bool(_preview.show_on(_figure)).is_true()

	var double: Node3D = _preview.double_node()
	assert_object(double.get_parent()).is_same(_world)
	assert_object(double.owner).is_null()
	# Only the renderer hides the real one: its nodes are as they were.
	assert_bool(_figure.visible).is_true()
	assert_bool(_greybox.visible).is_equal(shown)


func test_the_double_plays_a_clip_round_without_changing_the_shared_one() -> void:
	_build()
	_preview.show_on(_figure)

	assert_bool(_preview.play(&"Wave")).is_true()

	var animator: AnimationPlayer = _preview.double_node().find_children(
			"*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	assert_bool(animator.is_playing()).is_true()
	assert_int(animator.get_animation(animator.current_animation).loop_mode) \
			.is_equal(Animation.LOOP_LINEAR)
	assert_int(animator.get_animation(&"Wave").loop_mode).is_equal(Animation.LOOP_NONE)


func test_the_double_plays_even_where_its_place_is_frozen() -> void:
	_build()
	# As the kitchen's twin is while the island is what you are playing.
	_world.process_mode = Node.PROCESS_MODE_DISABLED

	_preview.show_on(_figure)

	var double: Node3D = _preview.double_node()
	assert_bool(double.can_process()).is_true()
	# Its own walk-and-idle code stays out of the way of the clip.
	assert_bool(double.is_processing()).is_false()


func test_stopping_removes_the_double_and_is_safe_to_repeat() -> void:
	_build()
	_preview.show_on(_figure)
	var double: Node3D = _preview.double_node()

	_preview.stop()
	_preview.stop()

	assert_bool(is_instance_valid(double)).is_false()
	assert_bool(_preview.is_showing()).is_false()
	assert_int(_world.get_child_count()).is_equal(2)


func test_a_crewmates_borrowed_clips_are_on_the_double() -> void:
	_build()
	var animator: CrewAnimator = CrewAnimator.new()
	auto_free(animator)
	animator.walk_animation = &"Walk"
	animator.walk_animation_from = _model
	animator.borrowed = {&"Drink": "%s#Wave" % _model}

	_preview.show_on(_figure, animator)

	assert_array(Array(_preview.clips())).contains(["Drink", "Walk", "Wave"])
	assert_bool(_preview.play(&"Drink")).is_true()


func test_a_clip_it_hasnt_got_doesnt_play() -> void:
	_build()
	_preview.show_on(_figure)

	assert_bool(_preview.play(&"Dance")).is_false()


func test_a_character_without_its_art_shows_nothing() -> void:
	_build()
	_figure.path = "res://assets/third_party/not_here.glb"

	assert_bool(_preview.show_on(_figure)).is_false()
	assert_bool(_preview.is_showing()).is_false()
	assert_int(_world.get_child_count()).is_equal(2)


func test_the_figure_is_found_under_a_person() -> void:
	_build()
	assert_object(PerformancePreview.figure_in(_world)).is_same(_figure)


# A world with a made-up character (its greybox beside it) and the preview.
func _build() -> void:
	_world = Node3D.new()
	auto_free(_world)
	add_child(_world)
	_greybox = MeshInstance3D.new()
	_world.add_child(_greybox)
	_figure = ThirdPartyModel.new()
	_figure.path = _model
	var stand_ins: Array[VisualInstance3D] = [_greybox]
	_figure.stand_ins = stand_ins
	_world.add_child(_figure)
	_preview = PerformancePreview.new()
	add_child(_preview)
	auto_free(_preview)
