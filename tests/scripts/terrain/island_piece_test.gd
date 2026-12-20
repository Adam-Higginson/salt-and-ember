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
