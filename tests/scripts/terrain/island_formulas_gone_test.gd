extends GameTestSuite
## The island's formulas are gone for good (#330): nothing reads them, and
## every model the meadow plants with is named in full where a build can find
## it.

const GONE: PackedStringArray = ["HomeIslandShape", "IslandPlanner.new", "IslandGrassMap",
		"HomeIslandPaint", "IslandDressing", "GroundFinish", "IslandPlan.load_baked"]
const FOLDERS: PackedStringArray = ["res://scripts", "res://tools", "res://tests"]
const MODEL_LISTS: Array[PackedStringArray] = [IslandModels.SHRUBS, IslandModels.SCRUB,
		IslandModels.FLOWERS, IslandModels.GRASS, IslandModels.PATH_PEBBLES, IslandModels.TUFTS,
		IslandModels.PEBBLES, IslandModels.ROCKS]


func test_no_script_mentions_the_deleted_formulas() -> void:
	var found: Array[String] = []
	for folder: String in FOLDERS:
		for path: String in ExportList.files_under(folder):
			if path.get_extension() != "gd" or path == get_script().resource_path:
				continue
			var text: String = FileAccess.get_file_as_string(path)
			for word: String in GONE:
				if text.contains(word):
					found.append("%s: %s" % [path, word])
	assert_array(found).override_failure_message("Still mentioned: %s" % [found]).is_empty()


func test_every_model_the_plants_use_is_found_by_the_export_list() -> void:
	# The export list finds a pack's file only where its whole path is written in
	# a script, scene or resource: a path built up in code would ship without it.
	# Our own models it finds by walking the project's folders.
	var named: PackedStringArray = ExportList.named_in(
			FileAccess.get_file_as_string("res://scripts/terrain/island_models.gd"))
	var missing: Array[String] = []
	for models: PackedStringArray in MODEL_LISTS:
		for model: String in models:
			var found: bool = named.has(model)
			if not model.begins_with(ExportList.THIRD_PARTY):
				found = ResourceLoader.exists(model) and not ExportList.is_left_out(model)
			if not found:
				missing.append(model)
	assert_array(missing).override_failure_message("Not named in full: %s" % [missing]).is_empty()
	assert_bool(named.has(IslandModels.LANDMARK)).is_true()
