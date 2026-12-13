extends GameTestSuite
## Every character recipe in data/characters/recipes/ is fit to build: the
## fields and options the build command (tools/character/character.py) knows,
## with the right count of numbers. The files a recipe names are art, which CI
## doesn't have, so they aren't looked for here.

const RECIPES: String = "res://data/characters/recipes"
const FIELDS: Array[String] = [
	"name", "brief", "reference", "person", "technique", "body", "face", "options", "notes",
]
## Each option and how many numbers it takes.
const OPTIONS: Dictionary[String, int] = {
	"fit": 1, "move": 3, "neck": 1, "reach": 1, "round": 2, "brow": 3, "blush": 1, "tone": 1,
	"eyes": 2, "chin": 1, "jaw_forward": 1, "nose": 2, "lines": 1, "brows": 1, "iris": 2,
	"face_window": 4, "beard_drop": 1, "beard_mouth": 3,
	"high_collar": 1, "native_neck": 1, "bare_scalp": 1, "neck_join": 1,
}


func test_there_are_recipes() -> void:
	assert_int(_names().size()).is_greater(0)


func test_every_recipe_has_the_fields_the_build_needs() -> void:
	for recipe_name: String in _names():
		var recipe: Dictionary = _read(recipe_name)
		for field: String in recipe.keys():
			assert_bool(FIELDS.has(field)).override_failure_message(
				"%s: unknown field '%s'" % [recipe_name, field]).is_true()
		assert_str(str(recipe.get("name", ""))).is_equal(recipe_name)
		assert_str(str(recipe.get("technique", ""))).is_equal("tucked_head")
		assert_bool(str(recipe.get("brief", "")).strip_edges() != "").override_failure_message(
			"%s: the brief is empty" % recipe_name).is_true()
		assert_bool(str(recipe.get("body", "")).ends_with(".glb")).is_true()
		assert_bool(str(recipe.get("face", "")).ends_with(".vrm")).is_true()


func test_every_option_is_known_and_takes_the_right_numbers() -> void:
	for recipe_name: String in _names():
		var options: Dictionary = _read(recipe_name).get("options", {})
		for option: String in options.keys():
			assert_bool(OPTIONS.has(option)).override_failure_message(
				"%s: unknown option '%s'" % [recipe_name, option]).is_true()
			if not OPTIONS.has(option):
				continue
			var count: int = _count(options[option])
			# VRoid's own brows take two numbers, or three to redraw them.
			var fits: bool = count == OPTIONS[option] or (option == "brow" and count == 2)
			assert_bool(fits).override_failure_message(
				"%s: option '%s' takes %d numbers, not %d" % [recipe_name, option, OPTIONS[option], count]
			).is_true()
		assert_bool(options.has("brow") and options.has("brows")).override_failure_message(
			"%s: use 'brows' or 'brow', not both" % recipe_name).is_false()


func test_a_recipes_person_exists() -> void:
	for recipe_name: String in _names():
		var person: String = str(_read(recipe_name).get("person", ""))
		if person != "":
			assert_bool(ResourceLoader.exists("res://data/people/%s.tres" % person)).override_failure_message(
				"%s: no data/people/%s.tres" % [recipe_name, person]).is_true()


func _names() -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(RECIPES):
		if file.ends_with(".json"):
			found.append(file.trim_suffix(".json"))
	return found


func _read(recipe_name: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string("%s/%s.json" % [RECIPES, recipe_name])
	var json: JSON = JSON.new()
	assert_int(json.parse(text)).override_failure_message("%s is not valid JSON" % recipe_name).is_equal(OK)
	var parsed: Dictionary = json.data if json.data is Dictionary else {}
	return parsed


func _count(value: Variant) -> int:
	if value is Array:
		var list: Array = value
		return list.size()
	return 1
