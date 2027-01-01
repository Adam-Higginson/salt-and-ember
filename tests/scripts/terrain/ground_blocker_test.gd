extends GameTestSuite
## The ground may only hide what is really behind it (#1215).


# A hill with a gully through it, narrower than one of the blocker's squares.
func _hill(x: float, z: float) -> float:
	var high: float = maxf(20.0 - Vector2(x - 60.0, z - 60.0).length() * 0.5, -3.0)
	return minf(high, 2.0) if absf(x - 57.3) < 0.8 else high


func _terrain() -> Terrain3D:
	return new_test_terrain(0.0, _hill, Rect2i(0, 0, 1, 1))


# How far the blocker stands out of the ground at its worst, everywhere it covers.
func _most_above(blocker: GroundBlocker, terrain: Terrain3D) -> float:
	var made: ArrayOccluder3D = blocker.occluder as ArrayOccluder3D
	var points: PackedVector3Array = made.vertices
	var order: PackedInt32Array = made.indices
	var most: float = -INF
	for i: int in range(0, order.size(), 3):
		for part: Vector3 in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1),
				Vector3.ONE / 3.0, Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.7, 0.2, 0.1)]:
			var at: Vector3 = points[order[i]] * part.x + points[order[i + 1]] * part.y \
					+ points[order[i + 2]] * part.z
			most = maxf(most, at.y - GroundSnap.height_at(terrain, at.x, at.z))
	return most


func test_it_covers_the_hill_and_never_stands_out_of_the_ground() -> void:
	var terrain: Terrain3D = _terrain()
	var blocker: GroundBlocker = GroundBlocker.under(terrain)
	blocker.rebuild()
	assert_int((blocker.occluder as ArrayOccluder3D).indices.size()).is_greater(300)
	assert_float(_most_above(blocker, terrain)).is_less(0.0)


func test_ground_dug_away_stops_hiding_things() -> void:
	var terrain: Terrain3D = _terrain()
	var blocker: GroundBlocker = GroundBlocker.under(terrain)
	await get_tree().process_frame
	await get_tree().process_frame
	for x: int in range(64, 80):
		for z: int in range(56, 72):
			terrain.data.set_height(Vector3(x, 0.0, z), 1.0)
			terrain.data.set_height(Vector3(x + 0.5, 0.0, z), 1.0)
	assert_float(_most_above(blocker, terrain)).is_greater(0.0)
	terrain.data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(_most_above(blocker, terrain)).is_less(0.0)


func test_only_a_place_with_ground_to_hide_behind_is_checked() -> void:
	assert_bool(get_viewport().use_occlusion_culling).is_false()
	var terrain: Terrain3D = _terrain()
	var one: GroundBlocker = GroundBlocker.under(terrain)
	var two: GroundBlocker = GroundBlocker.under(terrain)
	assert_bool(get_viewport().use_occlusion_culling).is_true()
	one.free()
	assert_bool(get_viewport().use_occlusion_culling).is_true()
	two.free()
	assert_bool(get_viewport().use_occlusion_culling).is_false()
