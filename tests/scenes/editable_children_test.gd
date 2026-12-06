extends GameTestSuite
## Guards "Editable Children" (#410).
##
## A scene can be written as text with nodes added or changed inside a placed
## (instanced) scene: a node with parent="Rowboat/BowPole" where Rowboat is an
## instance, or an override like [node name="Walker" parent="Twin"]. The game
## loads those fine. But when Godot packs the scene (any editor save, and a
## plain headless repack) it drops every such entry unless the file also has
## [editable path="Rowboat"]: the "Editable Children" tick in the editor. The
## first test reads every scene's text and fails on a missing line. The rest pin
## that rule to what Godot really does, with small scenes written to user://
## (not committed, so the first test never sees their deliberate mistakes).

const INNER_NAME: String = "inner.tscn"

## One placed scene, [code]Inner[/code], which has a child, [code]Child[/code].
const INNER: String = """[gd_scene format=3]

[node name="Inner" type="Node3D"]

[node name="Child" type="Node3D" parent="."]
position = Vector3(1, 0, 0)
"""

## The outer scene, in three forms: [code]%s[/code] is the path to the inner
## scene. Changes inside Inner: Child's position is overridden and a node is
## added under Child.
const OUTER_INSIDE: String = """[gd_scene format=3]

[ext_resource type="PackedScene" path="%s" id="1_inner"]

[node name="Outer" type="Node3D"]

[node name="Inner" parent="." instance=ExtResource("1_inner")]

[node name="Child" parent="Inner"]
position = Vector3(5, 0, 0)

[node name="Added" type="Node3D" parent="Inner/Child"]
"""

## A new node straight under the placed scene's root: no tick needed.
const OUTER_NEW_CHILD: String = """[gd_scene format=3]

[ext_resource type="PackedScene" path="%s" id="1_inner"]

[node name="Outer" type="Node3D"]

[node name="Inner" parent="." instance=ExtResource("1_inner")]

[node name="Extra" type="Node3D" parent="Inner"]
"""

const EDITABLE_LINE: String = "\n[editable path=\"Inner\"]\n"

## Folders whose scenes aren't ours to fix: the plugins (the editor's own and
## third-party) and the gitignored third-party art. Every folder starting with a
## dot is skipped too: Godot's cache, and [code].claude[/code], which in the
## main checkout holds a whole copy of the repo for each worktree. (On Windows
## the folder listing includes dot folders; on Linux it doesn't.)
const SKIPPED_FOLDERS: Array[String] = ["res://addons", "res://assets/third_party"]

var _folder: String = ""
var _inner_path: String = ""


func before() -> void:
	_folder = "user://editable_children%s_%d" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(_folder)
	_inner_path = _write(INNER_NAME, INNER)


func after() -> void:
	_remove_all(_folder)


## Deletes [param dir] and everything in it.
static func _remove_all(dir: String) -> void:
	for file: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(file)))
	for sub: String in DirAccess.get_directories_at(dir):
		_remove_all(dir.path_join(sub))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


# --- The scan of the project's own scenes (text only, no scene loading) ---

func test_every_scene_declares_editable_children_for_what_it_changes_inside() -> void:
	var scenes: Array[String] = []
	_collect_scenes("res://", scenes)
	assert_array(scenes).is_not_empty()

	var problems: Array[String] = []
	for path: String in scenes:
		for line: String in missing_editable_lines(FileAccess.get_file_as_string(path)):
			problems.append("%s needs this line added at the end of the file:  %s" % [path, line])
	assert_array(problems).override_failure_message(
		"These scenes change nodes inside a placed scene without an [editable] line, so "
		+ "Godot drops those changes the next time the scene is saved. Add the line at "
		+ "the end of the file (in the editor: right-click the placed scene > Editable "
		+ "Children, before changing anything inside):\n%s" % ["\n".join(problems)]
	).is_empty()


func test_the_scene_list_skips_folders_starting_with_a_dot() -> void:
	var listing: String = _folder.path_join("listing")
	DirAccess.make_dir_recursive_absolute(listing.path_join("sub"))
	DirAccess.make_dir_recursive_absolute(listing.path_join(".claude/worktrees"))
	_write("listing/kept.tscn", "")
	_write("listing/sub/also_kept.tscn", "")
	_write("listing/.claude/worktrees/not_ours.tscn", "")

	var scenes: Array[String] = []
	_collect_scenes(listing, scenes)
	scenes.sort()
	assert_array(scenes).contains_exactly([
		listing.path_join("kept.tscn"), listing.path_join("sub/also_kept.tscn"),
	])


func test_scan_flags_an_override_inside_a_placed_scene() -> void:
	var text: String = _scene_text(["""[node name="Twin" parent="." instance=ExtResource("a")]""",
		"""[node name="Walker" parent="Twin"]""", "x = 1"])
	assert_array(missing_editable_lines(text)).contains_exactly(["[editable path=\"Twin\"]"])


func test_scan_flags_a_node_added_deeper_than_the_placed_scenes_root() -> void:
	var text: String = _scene_text(["""[node name="Rowboat" parent="." instance=ExtResource("a")]""",
		"""[node name="Lantern" type="Node3D" parent="Rowboat/BowPole"]"""])
	assert_array(missing_editable_lines(text)).contains_exactly(["[editable path=\"Rowboat\"]"])


func test_scan_accepts_a_new_node_straight_under_the_placed_scenes_root() -> void:
	var text: String = _scene_text(["""[node name="Rowboat" parent="." instance=ExtResource("a")]""",
		"""[node name="Flag" type="Node3D" parent="Rowboat"]""",
		"""[node name="Crew" parent="Rowboat" instance=ExtResource("b")]"""])
	assert_array(missing_editable_lines(text)).is_empty()


func test_scan_accepts_a_scene_that_has_the_editable_line() -> void:
	var text: String = _scene_text(["""[node name="Twin" parent="." instance=ExtResource("a")]""",
		"""[node name="Walker" parent="Twin"]""", "x = 1", "",
		"""[editable path="Twin"]"""])
	assert_array(missing_editable_lines(text)).is_empty()


func test_scan_asks_for_the_innermost_placed_scene() -> void:
	# Voice is placed inside the (editable) Rowboat, and changed in turn.
	var text: String = _scene_text(["""[node name="Rowboat" parent="." instance=ExtResource("a")]""",
		"""[node name="Voice" parent="Rowboat/BowPole" instance=ExtResource("b")]""",
		"""[node name="Label" parent="Rowboat/BowPole/Voice"]""", "x = 1", "",
		"""[editable path="Rowboat"]"""])
	# The Voice instance itself sits inside Rowboat, which has its line; what is
	# changed inside Voice needs Voice's own.
	assert_array(missing_editable_lines(text)).contains_exactly(
			["[editable path=\"Rowboat/BowPole/Voice\"]"])


func test_scan_ignores_the_root_and_its_direct_children() -> void:
	# An inherited scene's root is itself a placed scene; nothing here needs a line.
	var text: String = _scene_text(["""[node name="Boat" instance=ExtResource("a")]""",
		"""[node name="Hull" parent="." index="0"]""", "x = 1",
		"""[node name="Mast" type="Node3D" parent="."]"""])
	assert_array(missing_editable_lines(text)).is_empty()


func test_scan_lists_each_placed_scene_once_in_order() -> void:
	var text: String = _scene_text(["""[node name="B" parent="." instance=ExtResource("a")]""",
		"""[node name="A" parent="." instance=ExtResource("a")]""",
		"""[node name="X" parent="B"]""", """[node name="Y" parent="B"]""",
		"""[node name="X" parent="A"]"""])
	assert_array(missing_editable_lines(text)).contains_exactly(
			["[editable path=\"A\"]", "[editable path=\"B\"]"])


# --- What Godot really does (the rule above is pinned to this) ---

func test_a_change_inside_a_placed_scene_loads_but_is_dropped_by_a_save_without_the_line() -> void:
	var path: String = _write("outer_no_line.tscn", OUTER_INSIDE % _inner_path)

	var loaded: Node = _load(path)
	assert_float(_child_x(loaded)).is_equal(5.0)
	assert_object(loaded.get_node_or_null("Inner/Child/Added")).is_not_null()
	loaded.free()

	var saved: Node = _repack(path)
	assert_float(_child_x(saved)).is_equal(1.0)
	assert_object(saved.get_node_or_null("Inner/Child/Added")).is_null()
	saved.free()

	assert_array(missing_editable_lines(OUTER_INSIDE)).contains_exactly(
			["[editable path=\"Inner\"]"])


func test_a_change_inside_a_placed_scene_survives_a_save_with_the_line() -> void:
	var path: String = _write("outer_with_line.tscn", (OUTER_INSIDE % _inner_path) + EDITABLE_LINE)

	var saved: Node = _repack(path)
	assert_float(_child_x(saved)).is_equal(5.0)
	assert_object(saved.get_node_or_null("Inner/Child/Added")).is_not_null()
	saved.free()

	assert_array(missing_editable_lines(OUTER_INSIDE + EDITABLE_LINE)).is_empty()


func test_a_new_node_straight_under_a_placed_scenes_root_survives_without_the_line() -> void:
	var path: String = _write("outer_new_child.tscn", OUTER_NEW_CHILD % _inner_path)

	var saved: Node = _repack(path)
	assert_object(saved.get_node_or_null("Inner/Extra")).is_not_null()
	saved.free()

	assert_array(missing_editable_lines(OUTER_NEW_CHILD)).is_empty()


## The [editable] lines [param text] (a .tscn file's text) needs and doesn't
## have, each ready to paste, in order: one for every placed scene that the
## file adds to or changes below its root. A new node straight under the placed
## scene's root needs none; an override (a node entry with no type) does, and so
## does a node added deeper. Reads lines only, so it takes milliseconds.
static func missing_editable_lines(text: String) -> PackedStringArray:
	if not text.contains(" instance="):
		return PackedStringArray()
	var instances: Dictionary = {}
	var editable: Dictionary = {}
	var needed: Dictionary = {}
	for line: String in text.split("\n"):
		if line.begins_with("[editable path=\""):
			editable[_quoted(line, " path=\"")] = true
		elif line.begins_with("[node "):
			var parent: String = _quoted(line, " parent=\"")
			if parent.is_empty():
				continue # the scene's own root
			var node_name: String = _quoted(line, " name=\"")
			var path: String = node_name if parent == "." else parent + "/" + node_name
			var inner: String = _innermost(parent, instances)
			if not inner.is_empty():
				var is_new: bool = line.contains(" type=\"") or line.contains(" instance=")
				if not (is_new and parent == inner):
					needed[inner] = true
			if line.contains(" instance="):
				instances[path] = true
	var missing: PackedStringArray = PackedStringArray()
	for inner: String in needed:
		if not editable.has(inner):
			missing.append("[editable path=\"%s\"]" % inner)
	missing.sort()
	return missing


## The value of [param key] (like [code] name="[/code]) up to the closing quote.
static func _quoted(line: String, key: String) -> String:
	var start: int = line.find(key)
	if start < 0:
		return ""
	start += key.length()
	return line.substr(start, line.find("\"", start) - start)


## The placed scene [param parent] is, or is inside, with the longest path;
## empty if it isn't inside one.
static func _innermost(parent: String, instances: Dictionary) -> String:
	var path: String = parent
	while path != "." and not path.is_empty():
		if instances.has(path):
			return path
		var slash: int = path.rfind("/")
		if slash < 0:
			break
		path = path.substr(0, slash)
	return ""


static func _collect_scenes(dir: String, out: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn"):
			out.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		var path: String = dir.path_join(sub)
		if not sub.begins_with(".") and not SKIPPED_FOLDERS.has(path):
			_collect_scenes(path, out)


## A scene file's text from [param lines] (a header, a root, then these).
static func _scene_text(lines: Array[String]) -> String:
	return "[gd_scene format=3]\n\n[node name=\"Root\" type=\"Node3D\"]\n\n" \
			+ "\n".join(lines) + "\n"


func _write(file_name: String, text: String) -> String:
	var path: String = _folder.path_join(file_name)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path


func _load(path: String) -> Node:
	var scene: PackedScene = ResourceLoader.load(
			path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	return scene.instantiate()


## What an editor save does: load for editing, pack, and read it back.
func _repack(path: String) -> Node:
	var scene: PackedScene = ResourceLoader.load(
			path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var root: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var packed: PackedScene = PackedScene.new()
	assert_int(packed.pack(root)).is_equal(OK)
	root.free()
	return packed.instantiate()


func _child_x(root: Node) -> float:
	var child: Node3D = root.get_node("Inner/Child") as Node3D
	return child.position.x
