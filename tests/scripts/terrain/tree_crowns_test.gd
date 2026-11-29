extends GameTestSuite
## Tests for the landmark trees' leafy crowns (#306, TreeCrowns): a leaf
## picture with cut-out edges, and cards grouped in clumps over a canopy.


func test_the_leaf_picture_is_leaves_with_see_through_gaps() -> void:
	var image: Image = TreeCrowns.picture().get_image()
	var solid: int = 0
	var clear: int = 0
	for y: int in range(0, image.get_height(), 4):
		for x: int in range(0, image.get_width(), 4):
			if image.get_pixel(x, y).a > 0.5:
				solid += 1
			else:
				clear += 1
	# Mostly leaves in the middle, gaps round the ragged edge.
	assert_int(solid).is_greater(clear / 6)
	assert_int(clear).is_greater(solid / 4)
	assert_float(image.get_pixel(0, 0).a).is_less(0.5)


func test_a_canopy_gets_cards_in_clumps_facing_out() -> void:
	# A stand-in tree: a green ball (the canopy) on a brown stick, on one
	# texture split down the middle.
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 4, 8), Color(0.5, 0.35, 0.2))
	image.fill_rect(Rect2i(4, 0, 4, 8), Color(0.25, 0.5, 0.2))
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	var ball: SphereMesh = SphereMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(ball, 0)
	var arrays: Array = st.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = PackedVector2Array()
	for i: int in vertices.size():
		vertices[i] += Vector3(0, 3, 0)
		uvs.append(Vector2(0.8, 0.5))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var placements: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(20, 0, 0))]
	var cards: Dictionary = TreeCrowns.plan_cards(mesh, placements)
	var spots: Array[Transform3D] = cards["spots"]
	var customs: PackedColorArray = cards["customs"]
	# Both trees get a crown.
	assert_int(spots.size()).is_between(placements.size() * TreeCrowns.CARDS_RANGE.x,
			placements.size() * TreeCrowns.CARDS_RANGE.y * TreeCrowns.CLUMPS)
	var first_tree: int = 0
	for i: int in spots.size():
		var at: Vector3 = spots[i].origin
		if at.x > 10.0:
			continue
		first_tree += 1
		# Up in the canopy, not on the stick.
		assert_float(at.y).is_greater(2.0)
		# Lit from its clump's middle outwards: a direction, stored 0 to 1.
		var out: Vector3 = Vector3(customs[i].r, customs[i].g, customs[i].b) * 2.0 - Vector3.ONE
		assert_float(out.length()).is_between(0.9, 1.1)
		assert_float(customs[i].a).is_between(0.0, 1.0)
	assert_int(first_tree).is_greater(0)
	assert_int(first_tree).is_less(spots.size())
	# And it builds a node to draw them.
	var crowns: MultiMeshInstance3D = auto_free(TreeCrowns.build(mesh, placements, IslandPlants.LEAF_CARDS))
	assert_int(crowns.multimesh.instance_count).is_equal(spots.size())
