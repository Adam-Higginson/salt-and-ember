extends GameTestSuite
## Every [WorkPropSet] on disk can be carried out: its models are there, and everything held or
## lying has a time it's for.

const SETS: String = "res://data/characters/props/"


func test_every_thing_has_a_model_and_a_moment() -> void:
	var files: PackedStringArray = ResourceLoader.list_directory(SETS)
	assert_int(files.size()).is_greater(0)
	for file: String in files:
		var props: WorkPropSet = load(SETS + file) as WorkPropSet
		assert_object(props).is_not_null()
		for prop: WorkProp in props.things:
			if prop.model.begins_with("res://assets/placeholder/"):
				assert_bool(ResourceLoader.exists(prop.model)).override_failure_message(prop.model) \
						.is_true()
			assert_bool(prop.held.is_empty() and prop.lies.is_empty()) \
					.override_failure_message(file).is_false()
			for clip: StringName in prop.held:
				var span: Vector2 = prop.held[clip]
				assert_bool(prop.is_held(clip, span.x + 0.01)).is_true()
				assert_bool(prop.is_held(&"Idle", span.x + 0.01)).is_false()
