extends GameTestSuite
## What every animal on every island keeps to (#1238). If one of these fails for an animal you
## have added, read docs/gdd/architecture.md, "Animals".

const ANIMALS: String = "res://scenes/wildlife/"
const WILD: String = "res://scripts/life/wild/"
const LIFE: String = "res://scripts/life/"
const NO_BODY: String = "res://data/life/no_body.txt"
## The bay's own animals are put out by BayWildlife, from before there were scenes.
const BAY: String = "res://scripts/life/bay/"
## What belongs to one island or one chapter of the story, by where its script is.
const PLACES: PackedStringArray = ["res://scripts/first_voyage/", "res://scripts/intro/",
	"res://scripts/ship/", "res://scripts/reef/", "res://hollow/"]


func test_every_animal_has_a_scene_that_lives_without_the_art() -> void:
	var scenes: Dictionary[String, PackedScene] = {}
	for path: String in _files(ANIMALS, ".tscn"):
		var packed: PackedScene = load(path) as PackedScene
		var root: Node = packed.instantiate() as Node
		auto_free(root)
		if root is WildAnimal:
			var made_by: Script = root.get_script()
			scenes[made_by.resource_path] = packed
	for path: String in _files(LIFE, ".gd"):
		if path.begins_with(BAY) or not _is_an_animal(path) or _is_a_base(path):
			continue
		assert_bool(scenes.has(path)).override_failure_message(
				"%s has no scene in %s to drag in" % [path, ANIMALS]).is_true()
	for path: String in scenes:
		var animal: WildAnimal = scenes[path].instantiate() as WildAnimal
		auto_free(animal)
		var body: ThirdPartyModel = animal.get_node_or_null(WildAnimal.BODY) as ThirdPartyModel
		assert_object(body).override_failure_message(
				"%s needs its model under it, named Body" % path).is_not_null()
		body.path = "res://assets/third_party/none/none.glb"
		add_child(animal)
		for tick: int in 30:
			animal.step(0.1, animal.global_position + Vector3(3, 0, 0), 2.0)
		animal.startle(animal.global_position + Vector3.RIGHT)
		animal.step(0.1, animal.global_position + Vector3(3, 0, 0), 6.0)
		assert_bool(animal.is_inside_tree()).is_true()


func test_an_animals_voice_is_nobody_elses() -> void:
	var voices: PackedStringArray = []
	var called_from: Dictionary[String, String] = {}
	for path: String in _files(ANIMALS, ".tscn"):
		var root: Node = (load(path) as PackedScene).instantiate() as Node
		auto_free(root)
		for node: Node in root.find_children("*", "", true, false):
			if node is WildVoice:
				for recording: String in (node as WildVoice).recordings:
					voices.append(recording)
					called_from[recording] = path
	assert_array(voices).is_not_empty()
	for path: String in _files("res://scenes/", ".tscn") + _files("res://scripts/", ".gd"):
		var words: String = FileAccess.get_file_as_string(path)
		for recording: String in voices:
			if path != called_from[recording]:
				assert_bool(words.contains(recording)).override_failure_message(
						"%s plays %s, which is the voice of %s: a call comes from a body" % [
						path, recording, called_from[recording]]).is_false()


func test_a_living_sound_with_no_body_says_why() -> void:
	var listed: Dictionary[String, bool] = {}
	for line: String in FileAccess.get_file_as_string(NO_BODY).split("\n"):
		if line.strip_edges().is_empty() or line.begins_with("#"):
			continue
		var words: PackedStringArray = line.split(" ", false, 2)
		assert_int(words.size()).override_failure_message(
				"%s needs a reason in no_body.txt" % line).is_equal(3)
		listed["%s %s" % [words[0], words[1]]] = false
	for path: String in _files("res://scenes/", ".tscn"):
		for part: String in FileAccess.get_file_as_string(path).split("\n[node name=\"").slice(1):
			if part.contains("\nliving = true"):
				_tick_off(listed, path, part.get_slice("\"", 0))
	for path: String in _files("res://scripts/", ".gd"):
		for part: String in FileAccess.get_file_as_string(path).split("\nfunc ").slice(1):
			if part.contains(".living = true"):
				_tick_off(listed, path, part.get_slice("(", 0))
	for entry: String in listed:
		assert_bool(listed[entry]).override_failure_message(
				"%s is in no_body.txt but isn't a living sound" % entry).is_true()


func test_the_shared_parts_know_no_island() -> void:
	var names: PackedStringArray = []
	for listed: Dictionary in ProjectSettings.get_global_class_list():
		for place: String in PLACES:
			if str(listed["path"]).begins_with(place):
				names.append(str(listed["class"]))
	assert_array(names).is_not_empty()
	var word: RegEx = RegEx.create_from_string("\\b(%s)\\b" % "|".join(names))
	for path: String in _files(WILD, ".gd"):
		var found: RegExMatch = word.search(FileAccess.get_file_as_string(path))
		assert_str(found.get_string() if found != null else "").override_failure_message(
				"%s names %s, so no other island could use it" % [
				path, found.get_string() if found != null else ""]).is_empty()


func test_whatever_takes_fright_is_one_of_ours() -> void:
	for path: String in _files(LIFE, ".gd"):
		if FileAccess.get_file_as_string(path).contains("\nfunc startle("):
			assert_bool(_is_an_animal(path) or _comes_from(path, LIFE + "gull.gd")) \
					.override_failure_message("%s should extend WildAnimal" % path).is_true()


func _tick_off(listed: Dictionary[String, bool], path: String, sound: String) -> void:
	var entry: String = "%s %s" % [path.trim_prefix("res://"), sound]
	assert_bool(listed.has(entry)).override_failure_message(
			"%s is alive with no body: say why in no_body.txt, or use a WildVoice" % entry).is_true()
	listed[entry] = true


func _is_an_animal(path: String) -> bool:
	return _comes_from(path, WILD + "wild_animal.gd")


func _comes_from(path: String, base: String) -> bool:
	var script: Script = load(path) as Script
	while script != null:
		if script.resource_path == base:
			return true
		script = script.get_base_script() as Script
	return false


# Something others are made from, and never met itself.
func _is_a_base(path: String) -> bool:
	for other: String in _files(LIFE, ".gd"):
		var above: Script = (load(other) as Script).get_base_script()
		if above != null and above.resource_path == path:
			return true
	return false


func _files(folder: String, ending: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(ending):
			found.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(inner), ending))
	return found
