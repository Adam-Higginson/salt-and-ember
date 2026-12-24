extends GameTestSuite
## Tests for the shrine wood's building blocks (#631): the warm haze, the
## fireflies and the tree planter. They test what a builder relies on: that
## the exported settings take effect, and the planter's rules (every placement
## planted, trunks solid, far fewer draws than trees).


func _haze() -> WarmHaze:
	var haze: WarmHaze = auto_free((load("res://scenes/atmosphere/warm_haze.tscn")
			as PackedScene).instantiate() as WarmHaze)
	add_child(haze)
	return haze


func _flies() -> Fireflies:
	var flies: Fireflies = auto_free((load("res://scenes/atmosphere/fireflies.tscn")
			as PackedScene).instantiate() as Fireflies)
	return flies


func _planter(list: Array[Dictionary]) -> TreePlanter:
	var planter: TreePlanter = auto_free((load("res://scenes/atmosphere/tree_planter.tscn")
			as PackedScene).instantiate() as TreePlanter)
	planter.placements = list
	add_child(planter)
	return planter


func _grid(count: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var kinds: Array[String] = ["common_tree_1", "common_tree_3", "twisted_tree_2"]
	for i: int in count:
		list.append({"tree": kinds[i % kinds.size()],
				"pos": Vector3((i % 12) * 5.0, 0.0, (i / 12) * 5.0),
				"yaw": i * 37.0, "scale": 1.0 + (i % 3) * 0.1})
	return list


func test_the_hazes_settings_reach_its_shader_and_box() -> void:
	var haze: WarmHaze = _haze()
	haze.extents = Vector3(7.0, 3.0, 9.0)
	haze.density = 0.07
	haze.color = Color(1.0, 0.5, 0.2)
	haze.edge_falloff = 2.5
	assert_object(haze.shader_value(&"half_extents")).is_equal(Vector3(7.0, 3.0, 9.0))
	assert_float(haze.shader_value(&"density")).is_equal(0.07)
	assert_object(haze.shader_value(&"haze_color")).is_equal(Color(1.0, 0.5, 0.2))
	assert_float(haze.shader_value(&"edge_falloff")).is_equal(2.5)
	assert_object((haze.mesh as BoxMesh).size).is_equal(Vector3(14.0, 6.0, 18.0))


func test_fireflies_keep_to_their_area_and_height_band() -> void:
	var flies: Fireflies = _flies()
	flies.count = 60
	flies.area = Vector2(10.0, 6.0)
	flies.height_band = Vector2(0.5, 1.5)
	add_child(flies)
	assert_int(flies.anchors.size()).is_equal(60)
	assert_int(flies.multimesh.instance_count).is_equal(60)
	for anchor: Vector3 in flies.anchors:
		assert_float(absf(anchor.x)).is_less_equal(5.0)
		assert_float(absf(anchor.z)).is_less_equal(3.0)
		assert_float(anchor.y).is_between(0.5, 1.5)


func test_fireflies_are_the_same_every_run_and_gone_by_day() -> void:
	var a: Fireflies = _flies()
	add_child(a)
	var b: Fireflies = _flies()
	add_child(b)
	assert_array(a.anchors).is_equal(b.anchors)
	a.dusk = 0.0
	assert_bool(a.visible).is_false()
	assert_float(a.glow_at(0, 1.0)).is_equal(0.0)


func test_the_planter_plants_every_placement_and_draws_far_fewer_things() -> void:
	var list: Array[Dictionary] = _grid(150)
	var planter: TreePlanter = _planter(list)
	assert_int(planter.planted_count()).is_equal(150)
	assert_array(planter.problems()).is_empty()
	assert_int(planter.draw_count()).is_less(75)


func test_every_planted_trunk_is_solid_and_the_planter_says_what_it_couldnt_plant() -> void:
	var list: Array[Dictionary] = _grid(30)
	list.append({"tree": "no_such_tree", "pos": Vector3.ZERO})
	var planter: TreePlanter = _planter(list)
	assert_int(planter.planted_count()).is_equal(30)
	assert_int(planter.problems().size()).is_equal(1)
	var trunks: int = 0
	var thick: int = 0
	var in_the_lens: int = 0
	for child: Node in planter.get_children(true):
		var body: StaticBody3D = child as StaticBody3D
		if body == null:
			continue
		# The camera's own copies of the thick trunks, which nothing walks into.
		if body.collision_layer == TreePlanter.LENS_LAYER:
			in_the_lens += body.get_child_count()
			continue
		assert_int(body.collision_layer).is_equal(IslandPiece.SOLID_LAYER)
		trunks += body.get_child_count()
		for trunk: Node in body.get_children():
			var shape: CylinderShape3D = (trunk as CollisionShape3D).shape as CylinderShape3D
			if shape.radius >= TreePlanter.THICK:
				thick += 1
	assert_int(trunks).is_equal(30)
	assert_int(in_the_lens).is_equal(thick)


func test_a_trunk_sits_where_its_tree_was_placed() -> void:
	var planter: TreePlanter = _planter([{"tree": "common_tree_1",
			"pos": Vector3(40.0, 0.0, -25.0), "yaw": 0.0, "scale": 1.0}])
	var found: bool = false
	for child: Node in planter.get_children(true):
		var body: StaticBody3D = child as StaticBody3D
		if body != null:
			for shape: Node in body.get_children():
				found = found or (shape as Node3D).position.distance_to(
						Vector3(40.0, 3.0, -25.0)) < 3.0
	assert_bool(found).is_true()


func test_the_planter_names_the_trees_a_line_of_sight_passes_through() -> void:
	var planter: TreePlanter = _planter([{"tree": "common_tree_1",
			"pos": Vector3(0.0, 0.0, 0.0), "yaw": 0.0, "scale": 1.0}])
	assert_bool(planter.is_in_group(TreePlanter.OCCLUDER_GROUP)).is_true()
	# Through the crown, at the height of the tree's middle...
	var through: Array[String] = planter.occluders_across(Vector3(-20.0, 3.5, 0.0),
			Vector3(20.0, 3.5, 0.0))
	assert_int(through.size()).is_equal(1)
	assert_str(through[0]).contains("common_tree_1")
	# ...but not well over its top, nor far to one side.
	assert_array(planter.occluders_across(Vector3(-20.0, 30.0, 0.0),
			Vector3(20.0, 30.0, 0.0))).is_empty()
	assert_array(planter.occluders_across(Vector3(-20.0, 3.5, 30.0),
			Vector3(20.0, 3.5, 30.0))).is_empty()


func test_what_the_scripts_draw_is_never_saved_into_the_scene() -> void:
	var stored: int = PROPERTY_USAGE_STORAGE
	var flies: Fireflies = _flies()
	var haze: WarmHaze = _haze()
	for entry: Array in [[flies, "multimesh"], [haze, "mesh"], [haze, "material_override"]]:
		var node: Object = entry[0]
		for property: Dictionary in node.get_property_list():
			if property["name"] == entry[1]:
				var usage: int = property["usage"]
				assert_int(usage & stored).is_equal(0)


func test_the_landmark_tree_is_left_to_its_own_piece() -> void:
	var planter: TreePlanter = _planter([{"tree": "tree_windbent", "pos": Vector3.ZERO}])
	assert_int(planter.planted_count()).is_equal(0)
	assert_int(planter.problems().size()).is_equal(1)
