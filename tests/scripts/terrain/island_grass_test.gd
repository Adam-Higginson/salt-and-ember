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

var _map: IslandGrassMap = null
var _island: Node3D = null
var _terrain: Terrain3D = null
var _grass: IslandGrass = null
var _shape: HomeIslandShape = HomeIslandShape.new()


func before() -> void:
	_map = IslandGrassMap.load_baked()
	_island = (load(ISLAND) as PackedScene).instantiate() as Node3D
	add_child(_island)
	_terrain = _island.get_node("Terrain") as Terrain3D
	_grass = _island.get_node("Grass") as IslandGrass
	# Grown by the tests, not by a camera.
	_grass.enabled = false


func after() -> void:
	_island.free()


func test_the_map_is_baked_over_the_whole_island() -> void:
	assert_object(_map).override_failure_message(
			"No grass map: run tools/terrain/build_home_island.gd").is_not_null()
	assert_int(_map.width).is_equal(int(IslandGrassMap.AREA.size.x / IslandGrassMap.STEP) + 1)
	assert_int(_map.height).is_equal(int(IslandGrassMap.AREA.size.y / IslandGrassMap.STEP) + 1)
	assert_int(_map.values.size()).is_equal(_map.width * _map.height)


func test_no_carpet_on_the_paths_stones() -> void:
	for path: PackedVector3Array in HomeIslandShape.walked(0.5):
		for i: int in path.size() - 1:
			var a: Vector2 = Vector2(path[i].x, path[i].z)
			var b: Vector2 = Vector2(path[i + 1].x, path[i + 1].z)
			var steps: int = ceili(a.distance_to(b) / 0.5)
			for k: int in steps + 1:
				var at: Vector2 = a.lerp(b, float(k) / maxi(steps, 1))
				assert_float(_map.density(at.x, at.y)).override_failure_message(
						"Grass on the path at %s" % at).is_equal(0.0)


func test_no_carpet_on_the_doorsteps_the_lamps_or_under_the_washing() -> void:
	for door: Vector2 in IslandPlanner.doors():
		assert_float(_map.density(door.x, door.y)).override_failure_message(
				"Grass on the doorstep at %s" % door).is_equal(0.0)
	for lamp: Vector3 in HomeIslandShape.LAMPS:
		assert_float(_map.density(lamp.x, lamp.z)).override_failure_message(
				"Grass at the lamp at %s" % lamp).is_equal(0.0)
	# Under the line between its poles.
	var shelf: Dictionary = HomeIslandShape.SHELVES[0]
	var pos: Vector3 = shelf["pos"]
	var yaw: float = shelf["yaw"]
	var a: Vector3 = pos + IslandPlanner.WASHING_FEET[0].rotated(Vector3.UP, yaw)
	var b: Vector3 = pos + IslandPlanner.WASHING_FEET[1].rotated(Vector3.UP, yaw)
	for k: int in 11:
		var at: Vector3 = a.lerp(b, k / 10.0)
		assert_float(_map.density(at.x, at.z)).override_failure_message(
				"Grass under the washing at %s" % at).is_less(0.05)


func test_no_carpet_inside_a_cottage() -> void:
	for shelf: Dictionary in HomeIslandShape.SHELVES:
		var pos: Vector3 = shelf["pos"]
		assert_float(_map.density(pos.x, pos.z)).is_equal(0.0)


func test_no_carpet_on_rock_or_steep_ground() -> void:
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	var checked: int = 0
	for i: int in range(0, _map.width, 5):
		for j: int in range(0, _map.height, 5):
			var x: float = _map.origin.x + i * _map.step
			var z: float = _map.origin.y + j * _map.step
			var h: float = _height(x, z)
			if h < 0.5:
				continue
			var gx: float = (_height(x + 0.5, z) - _height(x - 0.5, z))
			var gz: float = (_height(x, z + 0.5) - _height(x, z - 0.5))
			var slope: float = rad_to_deg(atan(Vector2(gx, gz).length()))
			var steep: bool = slope > IslandGrassMap.SLOPE.y + 4.0
			var rock: bool = paint.rock_at(x, z, Vector2(gx, gz).length()) > 0.95 \
					and slope > IslandGrassMap.SLOPE.y
			if steep or rock:
				checked += 1
				assert_float(_map.values[j * _map.width + i] / 255.0).override_failure_message(
						"Grass on %s ground at (%.1f, %.1f), %.0f degrees" % [
						"steep" if steep else "rock", x, z, slope]).is_less(0.05)
	assert_int(checked).is_greater(500)


func test_the_meadows_are_carpeted() -> void:
	# Most of the gentle grass away from the paths and cottages grows it.
	var paint: HomeIslandPaint = HomeIslandPaint.new(_shape)
	var meadow: int = 0
	var carpeted: int = 0
	for i: int in range(0, _map.width, 4):
		for j: int in range(0, _map.height, 4):
			var x: float = _map.origin.x + i * _map.step
			var z: float = _map.origin.y + j * _map.step
			var h: float = _height(x, z)
			if h < 3.0:
				continue
			var slope: Vector2 = Vector2(_height(x + 0.5, z) - _height(x - 0.5, z),
					_height(x, z + 0.5) - _height(x, z - 0.5))
			if rad_to_deg(atan(slope.length())) > 15.0 or paint.rock_at(x, z, slope.length()) > 0.0:
				continue
			if _shape.path_at(x, z).x < 3.0 or IslandPlanner.washing_gap(x, z) < 3.0:
				continue
			meadow += 1
			if _map.density(x, z) > 0.5:
				carpeted += 1
	assert_int(meadow).is_greater(200)
	assert_float(float(carpeted) / meadow).is_greater(0.7)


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


func test_tufts_stand_on_the_ground_where_the_map_says() -> void:
	var grown: IslandGrass.Growth = _grass.growth(Vector2i(0, 3))
	assert_int(grown.blades.size()).is_greater(50)
	for place: Transform3D in grown.blades:
		var at: Vector3 = place.origin
		assert_float(at.y - _height(at.x, at.z)).is_between(-0.05, 0.0)
		assert_float(_map.density(at.x, at.z)).is_greater(0.0)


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
	assert_float(far_share).is_less(0.4)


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
	assert_float(IslandGrassMap.SLOPE.y).is_greater_equal(45.0)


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
	return _terrain.data.get_height(Vector3(x, 0.0, z))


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
