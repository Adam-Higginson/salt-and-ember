extends GameTestSuite
## Tests for the cache of shot pictures: which file holds which, and what is
## thrown away when a shot moves.

const SCENE: String = "res://scenes/x.tscn"

## Unique to this run, because user:// is shared by every worktree and run.
static var _folder: String = "user://thumbs_test%s_%d" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func after() -> void:
	if not DirAccess.dir_exists_absolute(_folder):
		return
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func test_the_same_shot_standing_still_keeps_its_name() -> void:
	var pose: ShotPose = ShotPose.new(Transform3D(Basis.IDENTITY, Vector3(1, 2, 3)), 40.0)
	var nudged: ShotPose = ShotPose.new(
			Transform3D(Basis.IDENTITY, Vector3(1.00001, 2, 3)), 40.0)

	assert_str(ShotThumbs.file_name(SCENE, "Shots/Wide", pose)) \
			.is_equal(ShotThumbs.file_name(SCENE, "Shots/Wide", nudged))


func test_a_moved_or_zoomed_shot_asks_for_a_new_picture_of_the_same_shot() -> void:
	var pose: ShotPose = ShotPose.new(Transform3D.IDENTITY, 40.0)
	var moved: ShotPose = ShotPose.new(Transform3D(Basis.IDENTITY, Vector3(1, 0, 0)), 40.0)
	var zoomed: ShotPose = ShotPose.new(Transform3D.IDENTITY, 30.0)
	var first: String = ShotThumbs.file_name(SCENE, "Shots/Wide", pose)

	var changes: Array[ShotPose] = [moved, zoomed]
	for changed: ShotPose in changes:
		var name: String = ShotThumbs.file_name(SCENE, "Shots/Wide", changed)
		assert_str(name).is_not_equal(first)
		assert_str(name.get_slice("-", 0)).is_equal(first.get_slice("-", 0))


func test_another_scene_or_node_is_another_shot() -> void:
	var wide: String = ShotThumbs.shot_id(SCENE, "Shots/Wide")

	assert_str(ShotThumbs.shot_id(SCENE, "Shots/Close")).is_not_equal(wide)
	assert_str(ShotThumbs.shot_id("res://scenes/y.tscn", "Shots/Wide")).is_not_equal(wide)


func test_only_the_same_shots_other_pictures_are_stale() -> void:
	var names: PackedStringArray = ["aaa-1.webp", "aaa-2.webp", "bbb-1.webp"]

	assert_array(Array(ShotThumbs.stale(names, "aaa-2.webp"))).contains_exactly(["aaa-1.webp"])


func test_storing_a_picture_removes_the_old_one_and_it_loads_again() -> void:
	var picture: Image = Image.create_empty(ShotThumbs.SIZE.x, ShotThumbs.SIZE.y, false,
			Image.FORMAT_RGB8)
	assert_int(ShotThumbs.store(picture, "aaa-1.webp", _folder)).is_equal(OK)

	assert_int(ShotThumbs.store(picture, "aaa-2.webp", _folder)).is_equal(OK)

	assert_array(Array(DirAccess.get_files_at(_folder))).contains_exactly(["aaa-2.webp"])
	assert_object(ShotThumbs.load_picture("aaa-1.webp", _folder)).is_null()
	var back: Image = ShotThumbs.load_picture("aaa-2.webp", _folder)
	assert_vector(Vector2(back.get_size())).is_equal(Vector2(ShotThumbs.SIZE))
