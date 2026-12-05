extends GameTestSuite

## Saving any scene in Godot also writes every loaded resource that has parts of
## its own ([code][sub_resource][/code]), edited or not. One that wasn't written
## by Godot then changes on disk though nobody touched it, so they're all kept as
## Godot writes them. A missing uid is the sign of one that isn't.

# The home island's own two have work in the user's workspace that isn't
# published yet; its copies already have their uids.
const WAITING: PackedStringArray = [
	"res://data/terrain/home_island/assets.tres",
	"res://data/terrain/home_island/material.tres",
]
const SKIPPED_FOLDERS: PackedStringArray = ["res://addons", "res://assets/third_party", "res://reports"]


func test_resources_with_parts_are_as_godot_writes_them() -> void:
	var by_hand: PackedStringArray = PackedStringArray()
	for path: String in _resources("res://"):
		if not WAITING.has(path) and _lacks_an_id(FileAccess.get_file_as_string(path)):
			by_hand.append(path)
	assert_array(by_hand).override_failure_message(
			"Open and save these in Godot, or saving any scene will change them:\n%s"
			% "\n".join(by_hand)).is_empty()


func test_a_resource_written_by_hand_is_noticed() -> void:
	var by_hand: String = '[gd_resource type="Environment" format=3]\n\n[sub_resource type="Sky" id="a"]\n'
	var saved: String = by_hand.replace("format=3", 'format=3 uid="uid://abc"')
	assert_bool(_lacks_an_id(by_hand)).is_true()
	assert_bool(_lacks_an_id(saved)).is_false()
	var refers: String = saved + "[ext_resource type=\"Script\" path=\"%s\" id=\"1\"]\n"
	var itself: Script = get_script()
	assert_bool(_lacks_an_id(refers % itself.resource_path)).is_true()
	assert_bool(_lacks_an_id(refers % "res://no_such_file.gd")).is_false()
	# Without parts of its own it is only written when somebody edits it.
	assert_bool(_lacks_an_id('[gd_resource type="Resource" format=3]\n')).is_false()


func _lacks_an_id(text: String) -> bool:
	if not "\n[sub_resource " in text:
		return false
	for line: String in text.split("\n"):
		if " uid=\"" in line:
			continue
		if line.begins_with("[gd_resource "):
			return true
		# Godot gives a reference an id only when what it refers to has one.
		if line.begins_with("[ext_resource "):
			var target: String = line.get_slice(" path=\"", 1).get_slice("\"", 0)
			if ResourceLoader.get_resource_uid(target) != ResourceUID.INVALID_ID:
				return true
	return false


func _resources(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for sub: String in DirAccess.get_directories_at(folder):
		var inner: String = folder.path_join(sub)
		if not sub.begins_with(".") and not SKIPPED_FOLDERS.has(inner):
			found.append_array(_resources(inner))
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			found.append(folder.path_join(file))
	return found
