extends GameTestSuite
## Tests for a roof ([ShelterZone]) saying which spots it covers, for anyone's
## hair to be out of the wind under it (#710), and for every room someone
## stands in to have one.

## The rooms built out of sight above the island, which you're faded into.
const ROOMS: Array[String] = [
	"res://scenes/prototype/intro/home_stew.tscn",
	"res://scenes/prototype/intro/nells_kitchen.tscn",
]
## How high above a mark a standing person's hair is.
const HAIR: Vector3 = Vector3(0.0, 1.25, 0.0)


func test_a_spot_inside_its_box_is_covered_and_one_outside_is_not() -> void:
	var zone: ShelterZone = _new_zone(Vector3(10.0, 0.0, 0.0), Vector3(4.0, 3.0, 2.0))
	# Turned a quarter, so the long side runs along z.
	zone.rotate_y(PI / 2.0)

	assert_bool(zone.covers(Vector3(10.0, 1.0, 1.8))).is_true()
	assert_bool(zone.covers(Vector3(11.8, 1.0, 0.0))).is_false()
	assert_bool(zone.covers(Vector3(10.0, 1.6, 0.0))).is_false()


func test_any_roof_in_the_tree_covers_what_it_covers() -> void:
	_new_zone(Vector3(0.0, 0.0, 0.0), Vector3(2.0, 2.0, 2.0))
	_new_zone(Vector3(20.0, 0.0, 0.0), Vector3(2.0, 2.0, 2.0))

	assert_bool(ShelterZone.any_covers(get_tree(), Vector3(20.5, 0.0, 0.0))).is_true()
	assert_bool(ShelterZone.any_covers(get_tree(), Vector3(10.0, 0.0, 0.0))).is_false()


func test_everyone_standing_in_a_room_is_under_its_roof() -> void:
	for path: String in ROOMS:
		var room: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		auto_free(room)
		add_child(room)
		room.global_position = Vector3(0.0, 300.0, 0.0)
		var spots: Array[Node3D] = []
		for node: Node in room.find_children("*", "Marker3D", true, false):
			if node.is_in_group(&"marks") or node.name == &"Entry":
				spots.append(node as Node3D)

		assert_array(spots).is_not_empty()
		for spot: Node3D in spots:
			assert_bool(ShelterZone.any_covers(get_tree(), spot.global_position + HAIR)) \
					.override_failure_message("%s: %s isn't under the roof" % [path, spot.name]) \
					.is_true()
		remove_child(room)


# A roof in the tree, freed after the test, at [param at] with a box of
# [param size].
func _new_zone(at: Vector3, size: Vector3) -> ShelterZone:
	var zone: ShelterZone = ShelterZone.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	zone.add_child(shape)
	auto_free(zone)
	add_child(zone)
	zone.global_position = at
	return zone
