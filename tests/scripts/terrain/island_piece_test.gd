extends GameTestSuite
## One hand-placed island piece (#317): its own surface, when given one, is
## drawn over every mesh instead of the island's look.


func _drawn(piece: IslandPiece) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child: Node in piece.get_children(true):
		if child is MeshInstance3D:
			found.append(child as MeshInstance3D)
	return found


func _piece() -> IslandPiece:
	var piece: IslandPiece = IslandPiece.new()
	auto_free(piece)
	piece.stand_in = "standin_rock"
	add_child(piece)
	return piece


func test_a_surface_is_drawn_over_every_mesh() -> void:
	var piece: IslandPiece = _piece()
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	piece.surface = stone
	var drawn: Array[MeshInstance3D] = _drawn(piece)
	assert_int(drawn.size()).is_greater(0)
	for mesh: MeshInstance3D in drawn:
		assert_object(mesh.material_override).is_same(stone)


func test_without_a_surface_the_island_look_stays() -> void:
	var piece: IslandPiece = _piece()
	piece.surface = StandardMaterial3D.new()
	piece.surface = null
	for mesh: MeshInstance3D in _drawn(piece):
		assert_object(mesh.material_override).is_null()


# A stand-in rock [param size] metres across, placed in the world.
func _sized(size: float, far: float = 0.0) -> IslandPiece:
	var piece: IslandPiece = IslandPiece.new()
	auto_free(piece)
	piece.stand_in = "standin_rock"
	piece.model_box = AABB(Vector3.ZERO, Vector3(size, size * 0.5, size))
	piece.far_range = far
	add_child(piece)
	return piece


func test_a_small_piece_stops_being_drawn_far_away_and_a_bigger_one_later() -> void:
	var pebble: IslandPiece = _sized(0.5)
	var boulder: IslandPiece = _sized(4.0)
	assert_float(pebble.draw_range()).is_greater(0.0)
	assert_float(boulder.draw_range()).is_greater(pebble.draw_range())
	for mesh: MeshInstance3D in _drawn(pebble):
		assert_float(mesh.visibility_range_end).is_equal_approx(pebble.draw_range(), 0.01)


func test_a_nearer_draw_distance_draws_pieces_nearer_at_once() -> void:
	var rock: IslandPiece = _sized(1.0)
	var far: float = rock.draw_range()
	GameSettings.set_draw_distance(GameSettings.DRAW_DISTANCES.size() - 1)
	assert_float(rock.draw_range()).is_less(far)
	for mesh: MeshInstance3D in _drawn(rock):
		assert_float(mesh.visibility_range_end).is_equal_approx(rock.draw_range(), 0.01)
	GameSettings.set_draw_distance(0)
	assert_float(rock.draw_range()).is_equal_approx(far, 0.01)


func test_a_range_set_by_hand_holds_when_it_is_nearer() -> void:
	var rock: IslandPiece = _sized(1.0, 20.0)
	assert_float(rock.draw_range()).is_equal_approx(20.0, 0.01)
	var lone: IslandPiece = _sized(1.0, 1.0e6)
	assert_float(lone.draw_range()).is_equal_approx(_sized(1.0).draw_range(), 0.01)
