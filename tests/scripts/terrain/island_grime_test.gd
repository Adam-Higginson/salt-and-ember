extends GameTestSuite
## Tests for the home island's contact grime (#281): dirt at every cottage's
## wall foot, worn earth along the paths and moss at the rocks' feet, each a
## decal sitting on the ground, with pictures that fade out at their edges.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"

var _island: Node3D = null
var _terrain: Terrain3D = null
var _grime: IslandGrime = null


func before() -> void:
	_island = (load(ISLAND) as PackedScene).instantiate() as Node3D
	(_island.get_node("Grass") as IslandGrass).enabled = false
	(_island.get_node("FarGrass") as IslandGrass).enabled = false
	add_child(_island)
	_terrain = _island.get_node("Terrain") as Terrain3D
	_grime = _island.get_node("Grime") as IslandGrime


func after() -> void:
	_island.free()


func test_every_cottage_has_dirt_at_its_wall_foot() -> void:
	var walls: Node = _grime.get_node("WallDirt")
	var cottages: Array[Node] = get_tree().get_nodes_in_group(IslandGrass.COTTAGE_GROUP)
	assert_int(cottages.size()).is_equal(6)
	assert_int(walls.get_child_count()).is_equal(cottages.size())
	for i: int in cottages.size():
		var decal: Decal = walls.get_child(i) as Decal
		var at: Vector3 = (cottages[i] as Node3D).global_position
		assert_float(Vector2(decal.position.x, decal.position.z).distance_to(Vector2(at.x, at.z))).is_less(0.01)
		# Wider than the walls, so it reaches out onto the ground round them.
		assert_float(decal.size.x).is_greater(IslandGrime.WALLS.x)
		assert_float(decal.size.z).is_greater(IslandGrime.WALLS.y)


func test_the_paths_are_worn_along_their_edges() -> void:
	var wear: Node = _grime.get_node("PathWear")
	assert_int(wear.get_child_count()).is_greater(40)
	for child: Node in wear.get_children():
		var decal: Decal = child as Decal
		# Beside the path, not out in the meadow.
		assert_float(IslandPaths.nearest(get_tree(), decal.position.x, decal.position.z).x) \
				.is_less(2.5)


func test_every_decal_sits_on_the_ground() -> void:
	assert_int(_grime.laid()).is_greater(50)
	for group: Node in _grime.get_children():
		for child: Node in group.get_children():
			var decal: Decal = child as Decal
			var ground: float = GroundSnap.height_at(_terrain, (decal.position).x, (decal.position).z)
			# The ground passes through the decal's box.
			assert_float(absf(decal.position.y - ground)).is_less(decal.size.y * 0.5)


func test_the_pictures_fade_out_at_their_edges() -> void:
	var blot: Image = IslandGrime.blot_picture(Color.BROWN, 0.6, 4.0).get_image()
	var middle: float = blot.get_pixel(IslandGrime.PICTURE / 2, IslandGrime.PICTURE / 2).a
	assert_float(blot.get_pixel(0, 0).a).is_less(0.02)
	assert_float(middle).is_greater(0.1)
	var frame: Image = IslandGrime.frame_picture(Color.BROWN, IslandGrime.WALLS,
			IslandGrime.WALL_SPREAD).get_image()
	# Darkest at the wall line, nothing at the box's own edge.
	assert_float(frame.get_pixel(0, IslandGrime.PICTURE / 2).a).is_less(0.05)
	var wall_x: int = roundi((IslandGrime.WALL_SPREAD / (IslandGrime.WALLS.x + IslandGrime.WALL_SPREAD * 2.0))
			* IslandGrime.PICTURE)
	assert_float(frame.get_pixel(wall_x + 1, IslandGrime.PICTURE / 2).a).is_greater(0.3)
