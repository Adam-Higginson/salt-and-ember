extends GameTestSuite
## Tests for GroundSnap: dropping props onto a terrain so they never hover over
## a slope, and measuring how a prop meets the ground. Uses the home island's
## terrain (committed region files), never the art.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"

var _terrain: Terrain3D = null


func before_test() -> void:
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(island)
	auto_free(island)
	_terrain = island.get_node("Terrain") as Terrain3D


func test_drop_puts_the_base_just_under_the_lowest_ground() -> void:
	# A crate on a slope of the island, dropped from high above.
	var crate: MeshInstance3D = _box(Vector3(1.0, 1.0, 1.0), Vector3(-20.0, 40.0, 60.0))
	GroundSnap.drop(crate, _terrain, 0.1)
	var lowest: float = GroundSnap.ground_under(_terrain, GroundSnap.footprint(crate)).x
	assert_float(GroundSnap.bottom(crate)).is_equal_approx(lowest - 0.1, 0.01)
	assert_bool(crate.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()


func test_drop_raises_a_buried_prop() -> void:
	var crate: MeshInstance3D = _box(Vector3(1.0, 1.0, 1.0), Vector3(0.0, -10.0, 70.0))
	GroundSnap.drop(crate, _terrain, 0.05)
	assert_float(GroundSnap.measure(crate, _terrain).x).is_equal_approx(-0.05, 0.01)


func test_a_long_wall_is_measured_along_its_length() -> void:
	# A 7 m wall turned 90 degrees: its footprint runs along z, not x.
	var wall: MeshInstance3D = _box(Vector3(7.0, 1.0, 0.5), Vector3(0.0, 40.0, 70.0))
	wall.rotation.y = PI * 0.5
	var foot: PackedVector3Array = GroundSnap.footprint(wall)
	var span: Vector3 = foot[foot.size() - 1] - foot[0]
	assert_float(absf(span.z)).is_greater(absf(span.x) * 4.0)


func test_tilt_leans_the_prop_to_the_slope() -> void:
	var rock: MeshInstance3D = _box(Vector3(1.0, 1.0, 1.0), Vector3(-20.0, 40.0, 60.0))
	var normal: Vector3 = _terrain.data.get_normal(rock.global_position)
	GroundSnap.drop(rock, _terrain, 0.1, true)
	assert_float(rock.global_basis.y.normalized().dot(normal.normalized())).is_greater(0.99)


func test_a_snap_node_drops_its_parent_when_the_scene_starts() -> void:
	var pot: MeshInstance3D = _box(Vector3(0.5, 0.5, 0.5), Vector3(5.0, 50.0, 70.0))
	var snap: GroundSnap = GroundSnap.new()
	pot.add_child(snap)
	await get_tree().process_frame
	assert_bool(pot.is_in_group(GroundSnap.GROUNDED_GROUP)).is_true()
	assert_float(GroundSnap.measure(pot, _terrain).x).is_between(-0.2, 0.0)


func test_a_snap_node_does_nothing_if_the_scene_has_already_gone() -> void:
	# It snaps a frame after the scene starts. Starting a moment straight away
	# takes the scene out of the tree first (#350).
	var snap: GroundSnap = auto_free(GroundSnap.new())

	await assert_error(snap._snap).is_success()


func _box(size: Vector3, at: Vector3) -> MeshInstance3D:
	var box: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	add_child(box)
	auto_free(box)
	box.global_position = at
	return box
