extends GameTestSuite
## Tests for the near grass carpet on the home island (#281): the baked map
## keeps it off the paths, the doors, the lamps, the washing line, the
## cottages, the rock and steep ground; it is thickest round the camera and
## gone by its reach; it keeps to its budget; and the same square always
## grows the same grass. They use the island's terrain and the baked map
## (committed), never the art.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
const MEADOW_SHADER: String = "res://shaders/meadow_grass.gdshader"
## Spots the boat's camera and the close-ups see the island from: the jetty's
## land end, the jetty cottage's garden, the middle meadow and the second
## cottage's terrace.
const LOOKS: Array[Vector3] = [Vector3(38.0, 3.0, 12.0), Vector3(41.0, 3.2, 17.0),
		Vector3(1.0, 16.0, 30.6), Vector3(26.0, 12.0, 33.0)]

var _island: Node3D = null
var _terrain: Terrain3D = null
var _grass: IslandGrass = null


func before() -> void:
	_island = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(_island)
	_terrain = _island.get_node("Terrain") as Terrain3D
	_grass = _island.get_node("Grass") as IslandGrass
	# Grown by the tests, not by a camera.
	_grass.enabled = false


func after() -> void:
	_island.free()


func test_cultivated_beds_and_their_working_aisles_stay_clear() -> void:
	var fields: Array[Node] = get_tree().get_nodes_in_group(&"crop_field")
	assert_int(fields.size()).is_equal(3)
	for node: Node in fields:
		var at: Vector3 = (node as Node3D).global_position
		for x: float in [-3.25, 0.0, 3.25]:
			for z: float in [-2.3, 0.0, 2.3]:
				assert_float(_grass.density(at.x + x, at.z + z)).is_zero()
				var ground: float = GroundSnap.height_at(_terrain, at.x + x, at.z + z)
				assert_float(ground).is_equal_approx(at.y, 0.01)


func test_no_carpet_on_the_paths_stones() -> void:
	for path: PackedVector3Array in IslandPaths.walked(get_tree(), 0.5):
		for at: Vector3 in path:
			assert_float(_grass.density(at.x, at.z)).override_failure_message(
					"Grass on the path at %s" % at).is_equal(0.0)


func test_no_carpet_under_the_lamps_or_inside_a_cottage() -> void:
	for node: Node in get_tree().get_nodes_in_group(IslandGrass.LAMP_GROUP):
		var lamp: Node3D = node as Node3D
		assert_float(_grass.density(lamp.global_position.x, lamp.global_position.z)) \
				.override_failure_message("Grass under %s" % lamp.name).is_equal(0.0)
	for node: Node in get_tree().get_nodes_in_group(IslandGrass.COTTAGE_GROUP):
		var cottage: Node3D = node as Node3D
		assert_float(_grass.density(cottage.global_position.x, cottage.global_position.z)) \
				.is_equal(0.0)


func test_grass_grows_only_where_grass_or_meadow_is_painted() -> void:
	var grown: int = 0
	var x: float = -60.0
	while x < 70.0:
		var z: float = 0.0
		while z < 140.0:
			var thick: float = _grass.density(x, z)
			if thick > 0.0:
				grown += 1
				var id: int = _terrain.data.get_control_base_id(Vector3(x, 0.0, z))
				assert_bool(id == IslandGrass.GRASS or id == IslandGrass.MEADOW) \
						.override_failure_message("Grass on texture %d at %f, %f" % [id, x, z]) \
								.is_true()
			z += 4.0
		x += 4.0
	assert_int(grown).is_greater(150)


func test_the_carpet_keeps_off_steep_ground() -> void:
	var steep_seen: int = 0
	for i: int in range(-60, 70, 3):
		for j: int in range(0, 140, 3):
			var normal: Vector3 = _terrain.data.get_normal(Vector3(i, 0.0, j))
			if is_nan(normal.x):
				continue
			if rad_to_deg(acos(clampf(normal.y, -1.0, 1.0))) > IslandGrass.SLOPE.y + 1.0:
				steep_seen += 1
				assert_float(_grass.density(i, j)).is_equal(0.0)
	assert_int(steep_seen).is_greater(20)


func test_a_path_moved_onto_grass_clears_it() -> void:
	# Find a grassy spot well away from every path, then lay a path across it.
	var spot: Vector2 = Vector2.ZERO
	for i: int in range(-50, 60, 2):
		for j: int in range(10, 130, 2):
			if spot == Vector2.ZERO and _grass.density(i, j) > 0.95 \
					and IslandPaths.nearest(get_tree(), i, j).x > 8.0:
				spot = Vector2(i, j)
	assert_vector(spot).is_not_equal(Vector2.ZERO)
	var path: IslandPath = auto_free(IslandPath.new())
	path.curve = Curve3D.new()
	var height: float = GroundSnap.height_at(_terrain, spot.x, spot.y)
	path.curve.add_point(Vector3(spot.x - 4.0, height, spot.y))
	path.curve.add_point(Vector3(spot.x + 4.0, height, spot.y))
	_island.add_child(path)
	assert_float(_grass.density(spot.x, spot.y)).is_equal(0.0)


func test_both_grass_layers_keep_the_jetty_steps_clear() -> void:
	var jetty: Node3D = _island.get_node("Jetty") as Node3D
	var far: IslandGrass = _island.get_node("FarGrass") as IslandGrass
	for nameplate: String in ["LandingShape", "Bank", "Verge"]:
		var steps: CollisionShape3D = jetty.get_node("Walkway/" + nameplate) as CollisionShape3D
		var shape: BoxShape3D = steps.shape as BoxShape3D
		var box: AABB = AABB(-shape.size * 0.5, shape.size)
		for corner: int in 8:
			var at: Vector3 = steps.to_global(box.get_endpoint(corner))
			assert_float(_grass.density(at.x, at.z)).is_equal(0.0)
			assert_float(far.density(at.x, at.z)).is_equal(0.0)


func test_a_new_path_shortens_the_verge_but_keeps_the_outer_meadow() -> void:
	var cell: Vector2i = Vector2i(5, 3)
	var before_path: Dictionary[Vector3, float] = {}
	for tuft: Transform3D in _grass.growth(cell).blades:
		before_path[tuft.origin] = tuft.basis.y.length()
	var path: IslandPath = auto_free(IslandPath.new())
	path.curve = Curve3D.new()
	for x: float in [39.0, 49.0]:
		path.curve.add_point(Vector3(x, _height(x, 28.0), 28.0))
	_island.add_child(path)
	var shorter: int = 0
	var unchanged: int = 0
	for tuft: Transform3D in _grass.growth(cell).blades:
		var distance: float = IslandPaths.nearest(get_tree(), tuft.origin.x, tuft.origin.z).x
		var ratio: float = tuft.basis.y.length() / before_path[tuft.origin]
		if distance > 1.5 and distance < 1.8 and ratio < 0.75:
			shorter += 1
		if distance > 2.6:
			assert_float(ratio).is_equal_approx(1.0, 0.001)
			unchanged += 1
	assert_int(shorter).is_greater(0)
	assert_int(unchanged).is_greater(0)


func test_the_same_square_always_grows_the_same_grass() -> void:
	var cell: Vector2i = Vector2i(4, 2)
	var first: IslandGrass.Growth = _grass.growth(cell)
	var again: IslandGrass.Growth = _grass.growth(cell)
	assert_int(first.blades.size()).is_greater(100)
	assert_int(again.blades.size()).is_equal(first.blades.size())
	assert_int(again.flowers.size()).is_equal(first.flowers.size())
	for i: int in first.blades.size():
		assert_bool(first.blades[i].is_equal_approx(again.blades[i])).is_true()
	# Lowest rank first, so a thinner square draws the first so many.
	for i: int in range(1, first.blade_ranks.size()):
		assert_int(int(first.blade_ranks[i] * IslandGrass.RANKS)).is_greater_equal(
				int(first.blade_ranks[i - 1] * IslandGrass.RANKS))


func test_tufts_stand_on_the_ground_where_the_ground_is_grass() -> void:
	var grown: IslandGrass.Growth = _grass.growth(Vector2i(0, 3))
	assert_int(grown.blades.size()).is_greater(50)
	for place: Transform3D in grown.blades:
		var at: Vector3 = place.origin
		assert_float(at.y - _height(at.x, at.z)).is_between(-0.05, 0.0)
		assert_float(_grass.density(at.x, at.z)).is_greater(0.0)


func test_the_carpet_is_thickest_near_the_camera_and_gone_by_its_reach() -> void:
	assert_float(_grass.thickness_at(0.0)).is_equal(1.0)
	assert_float(_grass.thickness_at(_grass.fade_full)).is_equal(1.0)
	assert_float(_grass.thickness_at(_grass.fade_gone)).is_equal(0.0)
	assert_float(_grass.thickness_at(_grass.fade_gone * 0.75)).is_between(0.01, 0.6)
	# Fading out between 25 and 40 m, as asked.
	assert_float(_grass.fade_gone).is_between(25.0, 40.0)
	# The shader thins it by the same numbers.
	for child: Node in _carpet_at(LOOKS[2]):
		var material: ShaderMaterial = (child as MultiMeshInstance3D).material_override as ShaderMaterial
		var full: float = material.get_shader_parameter(&"fade_full")
		var gone: float = material.get_shader_parameter(&"fade_gone")
		assert_float(full).is_equal(_grass.fade_full)
		assert_float(gone).is_equal(_grass.fade_gone)
	# Close squares draw all their tufts, far ones a few, none past its reach.
	var at: Vector3 = LOOKS[2]
	var near_share: float = 0.0
	var far_share: float = 0.0
	for cell: Vector2i in _grass.chunks:
		var chunk: IslandGrass.Chunk = _grass.chunks[cell]
		if chunk.blades == null:
			continue
		var multi: MultiMesh = chunk.blades.multimesh
		var share: float = float(multi.visible_instance_count) / multi.instance_count
		var low: Vector2 = Vector2(cell) * IslandGrass.CHUNK
		var nearest: Vector2 = Vector2(clampf(at.x, low.x, low.x + IslandGrass.CHUNK),
				clampf(at.z, low.y, low.y + IslandGrass.CHUNK))
		var away: float = nearest.distance_to(Vector2(at.x, at.z))
		assert_float(away).is_less_equal(_grass.fade_gone + IslandGrass.CHUNK)
		if away < _grass.fade_full:
			near_share = maxf(near_share, share)
			assert_float(share).is_equal(1.0)
		elif away > _grass.fade_gone * 0.8:
			far_share = maxf(far_share, share)
	assert_float(near_share).is_equal(1.0)
	assert_float(far_share).is_less_equal(0.42)


func test_the_carpet_keeps_to_its_budget() -> void:
	for at: Vector3 in LOOKS:
		_carpet_at(at)
		assert_int(_grass.drawn()).override_failure_message(
				"%d tufts drawn round %s" % [_grass.drawn(), at]).is_less_equal(IslandGrass.BUDGET)
		assert_int(_grass.drawn()).is_greater(300)


func test_the_far_grass_takes_over_where_the_carpet_thins() -> void:
	var far: IslandGrass = _island.get_node("FarGrass") as IslandGrass
	far.enabled = false
	# None close by, where the near carpet is full; full beyond it, and on out
	# further than the carpet reaches.
	assert_float(far.thickness_at(_grass.fade_full)).is_equal(0.0)
	assert_float(far.thickness_at(far.fade_in.y)).is_equal(1.0)
	assert_float(far.fade_in.x).is_less(_grass.fade_gone)
	assert_float(far.fade_in.y).is_less_equal(_grass.fade_gone)
	assert_float(far.fade_gone).is_greater(_grass.fade_gone + 25.0)
	# Bigger, sparser tufts: cheaper per metre.
	assert_float(far.spacing).is_greater(_grass.spacing * 2.0)
	assert_float(far.blade_height).is_greater(_grass.blade_height)
	# It grows no squares wholly inside its own start, and none on bare ground.
	far.update(LOOKS[2])
	assert_int(far.chunks.size()).is_greater(0)
	for cell: Vector2i in far.chunks:
		var low: Vector2 = Vector2(cell) * IslandGrass.CHUNK
		var corner_far: float = 0.0
		for corner: Vector2 in [low, low + Vector2(IslandGrass.CHUNK, 0.0),
				low + Vector2(0.0, IslandGrass.CHUNK), low + Vector2.ONE * IslandGrass.CHUNK]:
			corner_far = maxf(corner_far, corner.distance_to(Vector2(LOOKS[2].x, LOOKS[2].z)))
		assert_float(corner_far).is_greater_equal(far.fade_in.x - IslandGrass.CHUNK)
	# Its shader fades it in by the same numbers.
	var any: MultiMeshInstance3D = null
	for child: Node in far.get_children():
		if child is MultiMeshInstance3D:
			any = child as MultiMeshInstance3D
			break
	var material: ShaderMaterial = any.material_override as ShaderMaterial
	assert_float(material.get_shader_parameter(&"fade_in_from")).is_equal(far.fade_in.x)
	assert_float(material.get_shader_parameter(&"fade_in_to")).is_equal(far.fade_in.y)


func test_height_over_the_ground_changes_neither_the_squares_nor_the_fade() -> void:
	# The shader fades by distance across the ground (x, z), the same as the
	# squares and tufts are picked by, so a camera high over a lower terrace
	# neither loses squares the shader would draw nor sees a bare patch.
	for grass: IslandGrass in [_grass, _island.get_node("FarGrass") as IslandGrass]:
		var low: Vector3 = Vector3(1.0, 3.0, 30.6)
		var high: Vector3 = Vector3(1.0, 60.0, 30.6)
		assert_array(grass.squares_near(high)).is_equal(grass.squares_near(low))
	var source: String = FileAccess.get_file_as_string(MEADOW_SHADER)
	assert_str(source).contains("length(origin.xz - CAMERA_POSITION_WORLD.xz)")


func test_the_near_carpet_is_dense_enough_to_hide_the_ground() -> void:
	# At least 20 tufts a square metre at full thickness, each of 10 or more
	# blades (#281: the ground texture shouldn't show through).
	assert_float(1.0 / (_grass.spacing * _grass.spacing)).is_greater_equal(20.0)
	assert_int(_grass.tuft_blades).is_greater_equal(10)
	# And it grows on the grassy banks as well as the flat, up to the painted
	# grass's own edge.
	assert_float(IslandGrass.SLOPE.y).is_greater_equal(45.0)


func test_a_nearer_grass_setting_ends_both_layers_sooner_and_leaves_no_gap() -> void:
	var far: IslandGrass = _island.get_node("FarGrass") as IslandGrass
	var at: Vector3 = LOOKS[2]
	_grass.update(at)
	var full: int = _grass.drawn()
	for level: int in range(1, GameSettings.GRASS_REACHES.size()):
		GameSettings.set_grass(level)
		_grass.update(at)
		assert_int(_grass.drawn()).is_between(1, full - 1)
		var ends: float = far.fade_gone * PictureDetail.grass_share()
		assert_float(far.thickness_at(ends)).is_zero()
		assert_float(_grass.thickness_at(0.0)).is_equal(1.0)
		# One layer or the other is growing all the way out to where it ends.
		for step: int in 18:
			var distance: float = ends * step / 20.0
			assert_float(maxf(_grass.thickness_at(distance), far.thickness_at(distance))) \
					.is_greater(0.1)
	GameSettings.set_grass(0)
	_grass.update(at)
	assert_int(_grass.drawn()).is_equal(full)


func test_grass_set_farther_behind_the_pause_menu_shows_without_unpausing() -> void:
	var camera: Camera3D = Camera3D.new()
	auto_free(camera)
	add_child(camera)
	camera.global_position = LOOKS[2]
	camera.make_current()
	GameSettings.set_grass(2)
	_grass.enabled = true
	IslandGrass.grows_by_itself = true
	_grass.update(LOOKS[2])
	var near: int = _grass.chunks.size()
	get_tree().paused = true
	GameSettings.set_grass(0)
	var far: int = _grass.chunks.size()
	get_tree().paused = false
	IslandGrass.grows_by_itself = false
	_grass.enabled = false
	assert_int(far).is_greater(near)


func test_squares_out_of_reach_are_freed() -> void:
	_carpet_at(LOOKS[0])
	var first: Array[Vector2i] = []
	for cell: Vector2i in _grass.chunks:
		first.append(cell)
	_carpet_at(Vector3(-40.0, 10.0, 100.0))
	for cell: Vector2i in first:
		var low: Vector2 = Vector2(cell) * IslandGrass.CHUNK
		if low.distance_to(Vector2(-40.0, 100.0)) > _grass.fade_gone + IslandGrass.CHUNK * 2.0:
			assert_bool(_grass.chunks.has(cell)).is_false()


func test_a_patch_is_blades_scattered_over_the_ground() -> void:
	# #319: each tuft is a patch with its blades' roots spread across it (no
	# fan from one point), each a strip of segments narrowing to a tip.
	var count: int = 12
	var across: float = 0.4
	var segments: int = 4
	var mesh: ArrayMesh = IslandGrass.patch_mesh(count, across, segments, false)
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var customs: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	assert_int(points.size()).is_equal(count * (segments * 2 + 1))
	assert_int(indices.size()).is_equal(count * ((segments - 1) * 6 + 3))
	assert_int(customs.size()).is_equal(points.size() * 4)
	var roots: Dictionary[Vector2, bool] = {}
	for i: int in points.size():
		var side: float = customs[i * 4]
		var up: float = customs[i * 4 + 1]
		var root: Vector2 = Vector2(customs[i * 4 + 2], customs[i * 4 + 3])
		assert_float(side).is_between(-1.0, 1.0)
		assert_float(up).is_between(0.0, 1.0)
		assert_float(absf(root.x)).is_less_equal(across * 0.5)
		assert_float(absf(root.y)).is_less_equal(across * 0.5)
		roots[root] = true
	assert_int(roots.size()).is_equal(count)
	# Its bounds cover a blade leaning right over, so it isn't culled early.
	var bounds: AABB = mesh.custom_aabb
	assert_float(bounds.position.x).is_less_equal(-(across * 0.5 + IslandGrass.REACH))
	assert_float(bounds.end.x).is_greater_equal(across * 0.5 + IslandGrass.REACH)
	assert_float(bounds.end.y).is_greater_equal(1.5)


func test_flowers_are_stems_with_round_blooms() -> void:
	var mesh: ArrayMesh = IslandGrass.patch_mesh(4, 0.2, 3, true)
	var arrays: Array = mesh.surface_get_arrays(0)
	var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bloom: int = 0
	for i: int in uv2s.size():
		if uv2s[i].x > 0.5:
			bloom += 1
			# A few centimetres across, no more.
			assert_float(uvs[i].length()).is_less(0.05)
	# A middle and a rim of ten petals' points on each of the four stems.
	assert_int(bloom).is_equal(4 * 11)


func test_tufts_know_the_slope_they_stand_on() -> void:
	# So blades scattered across a patch sit on a bank instead of floating.
	var grown: IslandGrass.Growth = _grass.growth(Vector2i(-4, 10))
	assert_int(grown.blade_slopes.size()).is_equal(grown.blades.size())
	assert_int(grown.blades.size()).is_greater(100)
	var checked: int = 0
	for i: int in mini(grown.blades.size(), 200):
		var at: Vector3 = grown.blades[i].origin
		var rise: Vector2 = Vector2(_height(at.x + 0.3, at.z) - _height(at.x - 0.3, at.z),
				_height(at.x, at.z + 0.3) - _height(at.x, at.z - 0.3)) / 0.6
		if is_nan(rise.x) or is_nan(rise.y) or rise.length() > 1.5:
			continue
		assert_float(grown.blade_slopes[i].distance_to(rise)).is_less(0.35)
		checked += 1
	assert_int(checked).is_greater(50)


func test_the_player_pushes_the_grass_aside() -> void:
	# The group IslandGrass looks for is the player's.
	assert_str(String(IslandGrass.PUSHER_GROUP)).is_equal(String(Player3D.GROUP))
	_carpet_at(LOOKS[2])
	_grass.push_from(Vector3(1.0, 14.3, 30.0))
	var seen: int = 0
	for child: Node in _grass.get_children():
		if child is MultiMeshInstance3D:
			var material: ShaderMaterial = (child as MultiMeshInstance3D).material_override as ShaderMaterial
			var at: Vector3 = material.get_shader_parameter(&"push_at")
			assert_vector(at).is_equal(Vector3(1.0, 14.3, 30.0))
			assert_float(material.get_shader_parameter(&"push_radius")).is_greater(0.3)
			seen += 1
	assert_int(seen).is_greater(0)


func test_the_island_grass_uses_the_meadow_shader_and_the_cove_keeps_its_own() -> void:
	for child: Node in _carpet_at(LOOKS[2]):
		var material: ShaderMaterial = (child as MultiMeshInstance3D).material_override as ShaderMaterial
		assert_str(material.shader.resource_path).is_equal(MEADOW_SHADER)
	# The cove's grass (GrassPatch) is drawn as it always was.
	var cove: String = FileAccess.get_file_as_string("res://scenes/prototype/islands/cove.tscn")
	assert_str(cove).contains("res://shaders/grass_blade.gdshader")
	assert_str(cove).not_contains("meadow_grass")


## Grows the carpet round [param at] all at once and returns its drawn nodes.
func _carpet_at(at: Vector3) -> Array[Node]:
	_grass.update(at)
	var nodes: Array[Node] = []
	for child: Node in _grass.get_children():
		if child is MultiMeshInstance3D and not child.is_queued_for_deletion():
			nodes.append(child)
	return nodes


func _height(x: float, z: float) -> float:
	return GroundSnap.height_at(_terrain, x, z)


func test_it_grows_round_the_camera_by_itself_unless_tests_turn_that_off() -> void:
	# The test base turns growing by itself off (#333); the game leaves it on.
	assert_bool(IslandGrass.grows_by_itself).is_false()
	var island: Node3D = auto_free((load(ISLAND) as PackedScene).instantiate() as Node3D)
	var camera: Camera3D = Camera3D.new()
	camera.position = LOOKS[2]
	island.add_child(camera)
	add_child(island)
	camera.make_current()
	var grass: IslandGrass = island.get_node("Grass") as IslandGrass
	for i: int in 3:
		await get_tree().process_frame
	assert_int(grass.chunks.size()).is_equal(0)
	IslandGrass.grows_by_itself = true
	for i: int in 3:
		await get_tree().process_frame
	IslandGrass.grows_by_itself = false
	assert_int(grass.chunks.size()).is_greater(0)


func test_a_square_grown_in_the_background_is_the_square_grown_whole() -> void:
	# The camera's squares grow on another thread, so no frame waits for one;
	# what grows is the same as growing it in one go.
	var at: Vector3 = LOOKS[2]
	_grass.regrow()
	_grass.tend(at)
	var wanted: Array[Vector2i] = _grass.squares_near(at)
	assert_bool(_all_grown(wanted)).is_false()
	await _tend_until_grown(at, wanted)
	assert_bool(_all_grown(wanted)).is_true()
	# What each square grew (headless tests can't read a MultiMesh back).
	for cell: Vector2i in wanted:
		var whole: IslandGrass.Growth = _grass.growth(cell)
		var chunk: IslandGrass.Chunk = _grass.chunks[cell]
		var count: int = chunk.blades.multimesh.instance_count if chunk.blades != null else 0
		assert_int(count).is_equal(whole.blades.size())
		var grown: IslandGrass.Growth = _grass._grown[cell]
		assert_int(grown.flowers.size()).is_equal(whole.flowers.size())
		assert_bool(grown.blades == whole.blades).is_true()
		assert_array(grown.blade_tints).is_equal(whole.blade_tints)


func test_grass_growing_when_the_ground_is_cleared_is_thrown_away() -> void:
	# A clearing laid while a square is part grown on the other thread: what that
	# thread brings back knew nothing of it.
	var at: Vector3 = LOOKS[2]
	_grass.regrow()
	_grass.tend(at)
	assert_object(_grass._growing).is_not_null()
	var cell: Vector2i = _grass._growing.cell
	var clearing: GrassClearing = auto_free(GrassClearing.new())
	clearing.half_extents = Vector2.ONE * IslandGrass.CHUNK
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * IslandGrass.CHUNK
	clearing.position = Vector3(middle.x, 0.0, middle.y)
	_island.add_child(clearing)
	await _tend_until_grown(at, [cell])
	assert_bool(_grass.chunks.has(cell)).is_true()
	assert_object(_grass.chunks[cell].blades).is_null()
	assert_object(_grass.chunks[cell].flowers).is_null()


func test_taking_the_grass_away_waits_for_what_is_growing() -> void:
	_grass.regrow()
	_grass.tend(LOOKS[2])
	assert_object(_grass._growing).is_not_null()
	_island.remove_child(_grass)
	assert_object(_grass._growing).is_null()
	_island.add_child(_grass)


func test_grass_does_not_queue_behind_scenes_loading_in_the_background() -> void:
	# Background loading fills the few threads kept for slow jobs. Grass stuck
	# behind it would freeze the game the moment it was needed.
	var gate: Semaphore = Semaphore.new()
	var jobs: Array[int] = []
	for i: int in OS.get_processor_count():
		jobs.append(WorkerThreadPool.add_task(gate.wait, false))
	_grass.regrow()
	_grass.tend(LOOKS[2])
	var task: int = _grass._task
	for i: int in 1000:
		if WorkerThreadPool.is_task_completed(task):
			break
		OS.delay_msec(5)
	var grew: bool = WorkerThreadPool.is_task_completed(task)
	for job: int in jobs:
		gate.post()
	for job: int in jobs:
		WorkerThreadPool.wait_for_task_completion(job)
	assert_bool(grew).is_true()


func test_the_two_layers_work_out_their_squares_in_different_frames() -> void:
	var far: IslandGrass = _island.get_node("FarGrass") as IslandGrass
	far.enabled = false
	var layers: Array[IslandGrass] = [_grass, far]
	for grass: IslandGrass in layers:
		grass.tend(LOOKS[2])
	await get_tree().process_frame
	var on: Vector3 = LOOKS[2] + Vector3(IslandGrass.STILL + 0.1, 0.0, 0.0)
	for grass: IslandGrass in layers:
		grass.tend(on)
	assert_vector(_grass._tended_at).is_equal(on)
	assert_vector(far._tended_at).is_equal(LOOKS[2])
	await get_tree().process_frame
	far.tend(on)
	assert_vector(far._tended_at).is_equal(on)


func test_a_square_copies_the_ground_as_the_terrain_answers_it() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	for cell: Vector2i in [Vector2i(4, 2), Vector2i(-4, 10), Vector2i(0, 3)]:
		var plot: GrassPlot = _grass._plot(cell)
		for i: int in 100:
			var at: Vector2 = (Vector2(cell) + Vector2(random.randf(), random.randf())) \
					* IslandGrass.CHUNK
			var normal: Vector3 = _terrain.data.get_normal(Vector3(at.x, 0.0, at.y))
			if is_nan(_height(at.x, at.y)) or is_nan(normal.x):
				continue
			assert_float(plot.height(at.x, at.y)).is_equal_approx(_height(at.x, at.y), 0.001)
			assert_float(plot.normal_at(at.x, at.y).distance_to(normal)).is_less(0.05)


func test_squares_thick_enough_to_show_grow_at_once_and_the_rest_wait() -> void:
	# After a cut (or on arriving) the grass round the camera is there in the
	# first frame; the thin far squares come in over the next ones.
	var at: Vector3 = LOOKS[2]
	_grass.regrow()
	_grass.tend(at)
	var waiting: int = 0
	for cell: Vector2i in _grass.squares_near(at):
		var low: Vector2 = Vector2(cell) * IslandGrass.CHUNK
		var nearest: Vector2 = Vector2(clampf(at.x, low.x, low.x + IslandGrass.CHUNK),
				clampf(at.z, low.y, low.y + IslandGrass.CHUNK))
		var away: float = nearest.distance_to(Vector2(at.x, at.z))
		if away <= _grass.fade_full:
			assert_bool(_grass.chunks.has(cell)).override_failure_message(
					"square %s, %.1f m away, wasn't grown at once" % [cell, away]).is_true()
		elif not _grass.chunks.has(cell):
			waiting += 1
	assert_int(waiting).is_greater(0)


func test_asking_only_the_nearby_paths_and_clearings_changes_nothing() -> void:
	# #669: each square asks only the modifiers that reach it, and gets the
	# same answer as asking about the one spot.
	var cell: Vector2i = Vector2i(4, 2)
	var plot: GrassPlot = _grass._plot(cell)
	for j: int in 16:
		for i: int in 16:
			var at: Vector2 = Vector2(cell) * IslandGrass.CHUNK \
					+ (Vector2(i, j) + Vector2(0.3, 0.7)) * 0.5
			var alone: GrassPlot = _grass._plot_over(Rect2(at, Vector2.ZERO))
			assert_vector(plot.cover(at.x, at.y)).is_equal(alone.cover(at.x, at.y))
			assert_vector(plot.pressed(at, 0.5)).is_equal(alone.pressed(at, 0.5))


func test_no_tuft_hangs_over_the_lip_of_a_bank_when_told_not_to() -> void:
	var over: int = 0
	for look: Vector3 in LOOKS:
		var cell: Vector2i = Vector2i(floori(look.x / IslandGrass.CHUNK),
				floori(look.z / IslandGrass.CHUNK))
		var free: IslandGrass.Growth = _grass.growth(cell)
		_grass.overhang = 0.05
		var held: IslandGrass.Growth = _grass.growth(cell)
		_grass.overhang = INF
		over += free.blades.size() - held.blades.size()
		for i: int in held.blades.size():
			var at: Vector3 = held.blades[i].origin
			var slope: Vector2 = held.blade_slopes[i]
			for turn: int in 8:
				var way: Vector2 = Vector2.from_angle(turn * TAU / 8.0) * 0.42
				var ground: float = GroundSnap.height_at(_terrain, at.x + way.x, at.z + way.y)
				if ground < at.y + slope.dot(way) - 0.1:
					fail("A tuft hangs over at %s" % at)
					return
	assert_int(over).is_greater(0)


## Tends the grass at [param at], a frame at a time, until all of
## [param cells] have grown (or half a minute has gone). Test frames go by far
## faster than real time, so each one here gives the other thread a moment.
func _tend_until_grown(at: Vector3, cells: Array[Vector2i]) -> void:
	var until: int = Time.get_ticks_msec() + 30000
	while not _all_grown(cells) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		OS.delay_msec(5)
		_grass.tend(at)


func _all_grown(cells: Array[Vector2i]) -> bool:
	for cell: Vector2i in cells:
		if not _grass.chunks.has(cell):
			return false
	return true
