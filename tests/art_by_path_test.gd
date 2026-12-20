extends GameTestSuite
## Third-party art is gitignored (assets/third_party/), so it isn't there in CI
## or on a fresh clone. A scene or resource that names a file of it directly, as
## an [code][ext_resource][/code], then fails to load, and takes every scene that
## holds it with it: the whole island, for one prop in Nell's kitchen. So art is
## always loaded by path, only when it is there ([ThirdPartyModel],
## [ThirdPartyTexture]).

const ART: String = "res://assets/third_party/"
const SKIPPED_FOLDERS: PackedStringArray = ["res://addons", "res://assets/third_party", "res://reports"]


func test_no_scene_or_resource_names_third_party_art_directly() -> void:
	var naming: PackedStringArray = PackedStringArray()
	for path: String in _scenes_and_resources("res://"):
		var named: String = _art_named(FileAccess.get_file_as_string(path))
		if not named.is_empty():
			naming.append("%s names %s" % [path, named])
	assert_array(naming).override_failure_message(
			"Load these by path instead (ThirdPartyModel, ThirdPartyTexture), or the scene"
			+ " won't load without the art:\n%s" % "\n".join(naming)).is_empty()


func test_a_scene_naming_art_directly_is_noticed() -> void:
	var direct: String = ('[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="%s'
			+ 'pack/chair.gltf" id="1"]\n') % ART
	var by_path: String = '[gd_scene format=3]\n\n[node name="Chair" type="Node3D"]\npath = "%s' \
			% ART + 'pack/chair.gltf"\n'
	assert_str(_art_named(direct)).is_equal(ART + "pack/chair.gltf")
	assert_str(_art_named(by_path)).is_empty()


# The first third-party file [param text] names as an [ext_resource], or "".
func _art_named(text: String) -> String:
	for line: String in text.split("\n"):
		if not line.begins_with("[ext_resource "):
			continue
		var target: String = line.get_slice(" path=\"", 1).get_slice("\"", 0)
		if target.begins_with(ART):
			return target
	return ""


func _scenes_and_resources(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for sub: String in DirAccess.get_directories_at(folder):
		var inner: String = folder.path_join(sub)
		if not sub.begins_with(".") and not SKIPPED_FOLDERS.has(inner):
			found.append_array(_scenes_and_resources(inner))
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tscn") or file.ends_with(".tres"):
			found.append(folder.path_join(file))
	return found
