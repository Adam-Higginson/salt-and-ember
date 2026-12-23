extends HomeKeeperSuite
## Nothing on the home island can change without somebody having decided what a save
## does about it (#878): everything the player can use joins [Kept], or is listed in
## [code]data/story/not_kept.txt[/code] with why it needn't.

const LIST: String = "res://data/story/not_kept.txt"
const HOW: String = "%s (%s) isn't in a save. Join Kept (see scripts/story/kept.gd), or list " \
		+ "its script in data/story/not_kept.txt with the reason."


func test_everything_you_can_use_at_home_is_kept_or_listed_with_a_reason() -> void:
	var listed: Dictionary[String, String] = _listed()
	for script: String in listed:
		assert_bool(ResourceLoader.exists(script)).override_failure_message(
				"%s is listed but doesn't exist" % script).is_true()
		assert_int(listed[script].length()).override_failure_message(
				"%s is listed without a reason" % script).is_greater(10)
	await open_at(ASKED, ^"NellsStepOut")
	var missing: Dictionary[String, String] = {}
	for spot: Node in _world.find_children("*", "Interactable3D", true, false):
		var prop: Node = _owner_of(spot)
		var source: Script = prop.get_script()
		var script: String = source.resource_path
		if not prop.is_in_group(Kept.GROUP) and not listed.has(script):
			missing[script] = String(_world.get_path_to(spot))
	for script: String in missing:
		fail(HOW % [missing[script], script])


# The nearest node round [param spot] with a script of its own.
func _owner_of(spot: Node) -> Node:
	var at: Node = spot
	while at != _world:
		var script: Script = at.get_script()
		if script != null and script.get_global_name() != &"Interactable3D":
			return at
		at = at.get_parent()
	return _world


func _listed() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for line: String in FileAccess.get_file_as_string(LIST).split("\n"):
		var entry: String = line.strip_edges()
		if entry.is_empty() or entry.begins_with("#"):
			continue
		var parts: PackedStringArray = entry.split(" ", false, 1)
		found["res://" + parts[0]] = parts[1].strip_edges() if parts.size() > 1 else ""
	return found
