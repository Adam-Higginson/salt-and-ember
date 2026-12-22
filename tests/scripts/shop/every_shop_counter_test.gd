extends GameTestSuite
## Every shop shows its real goods in 3D (#843), wherever a counter is put: each
## thing it sells has a place to stand and each thing it buys a clear spot.

const SCENES: String = "res://scenes"


func test_every_counter_in_the_game_has_a_place_for_all_it_trades() -> void:
	var counters: int = 0
	for path: String in ExportList.files_under(SCENES):
		if path.get_extension() != "tscn" \
				or not FileAccess.get_file_as_string(path).contains("/shop_counter.tscn"):
			continue
		var scene: Node = auto_free((load(path) as PackedScene).instantiate())
		for node: Node in scene.find_children("*", "Node3D", true, false):
			var counter: ShopCounter = node as ShopCounter
			if counter == null:
				continue
			counters += 1
			assert_array(counter._get_configuration_warnings()).override_failure_message(
					"%s, %s:\n%s" % [path, scene.get_path_to(counter),
					"\n".join(counter._get_configuration_warnings())]).is_empty()
	assert_int(counters).is_greater(1)
