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


func test_something_drawn_into_its_place_is_out_of_the_way_before_and_after() -> void:
	var prop: WorkProp = WorkProp.new()
	prop.lies_at = Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0))
	prop.heap = Transform3D(Basis.from_scale(Vector3(1.0, 0.1, 1.0)), Vector3(0, 0, -0.3))
	prop.lifted = 0.1
	prop.comes = {&"Work_Down": Vector2(1.0, 2.0), &"Work_Up": Vector2(2.0, 1.0)}
	assert_bool(prop.lies_now(&"Work_Down", 0.5).is_equal_approx(prop.heap)).is_true()
	assert_bool(prop.lies_now(&"Work_Down", 2.5).is_equal_approx(prop.lies_at)).is_true()
	assert_bool(prop.lies_now(&"Work", 0.0).is_equal_approx(prop.lies_at)).is_true()
	assert_bool(prop.lies_now(&"Work_Up", 0.5).is_equal_approx(prop.lies_at)).is_true()
	assert_bool(prop.lies_now(&"Work_Up", 2.5).is_equal_approx(prop.heap)).is_true()
