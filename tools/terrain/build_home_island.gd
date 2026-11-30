extends SceneTree
## Sculpts and paints the home island's terrain: samples
## [HomeIslandShape] into a heightmap, works out which texture each spot gets
## (grass on gentle ground, rock on steep, wet rock and shingle at the
## waterline, flagstones on the path) and a tint for it, and saves Terrain3D's
## region files, texture list and material under data/terrain/home_island/,
## with the plan of where the rock, trees and plants go ([IslandPlan]).
## LOCKED (#317): the island is hand-edited in the editor now, and running this
## would overwrite the sculpting, painting and the trees, rocks and cliffs that
## were placed by hand. It refuses to run unless given `-- --overwrite-hand-edits`
## (do that only on purpose, in a throwaway worktree). From the project
## folder:
##   godot_console.exe --headless --path . --script tools/terrain/build_home_island.gd \n##       -- --overwrite-hand-edits
## Add `-- --preview=C:/somewhere/island.png` to also save a top-down picture
## (height shading, coloured by texture) to check the layout without playing.

## The flag that unlocks the tool: without it, it does nothing (#317).
const OVERWRITE_FLAG: String = "--overwrite-hand-edits"
const DIRECTORY: String = "res://data/terrain/home_island"
const TEXTURES: String = "res://assets/placeholder/textures/terrain/"
## One vertex every half metre; each region is 256 of them, so 128 m square.
const SPACING: float = 0.5
const REGION_SIZE: int = 256
## What the heightmap covers, in metres: x from -128 to 128, z from -128 to
## 256 (six regions; the island grew past z 0 and 128 in #270).
const ORIGIN: Vector2 = Vector2(-128.0, -128.0)
const WIDTH: int = 512
const HEIGHT: int = 768
## How far (in vertices, half a metre each) the slope that picks rock or grass
## is read to one side, so rock edges are ragged.
const EDGE_JITTER: float = 3.0
## The rock texture's near repeat (its tile above) gives way to its far one
## (three times bigger) between these distances from the camera, in metres.
const ROCK_NEAR: Vector2 = Vector2(10.0, 26.0)
const ROCK_FAR_REDUCTION: float = 1.0 / 3.0
## Spikes and thin fins of ground left standing beside a path (between its
## cut and another drop) are cut down (#316, [GroundFinish]): anything
## narrower than about twice [constant SPIKE_RADIUS] vertices, fully within
## the first of [constant SPIKE_NEAR] metres of a path and not at all past
## the second, and never below the path's own height there.
const SPIKE_RADIUS: int = 6
const SPIKE_NEAR: Vector2 = Vector2(7.0, 11.0)
## Nothing is cut within the first of these metres of a fixed piece's footing
## (a shelf, a lamp's pad, the summit), and fully from the second.
const SPIKE_FOOTING: Vector2 = Vector2(0.8, 2.5)
## Rain wears the ground ([method GroundFinish.eroded], #316): this many
## drops for every square metre worn. It keeps off the paths (none within
## the first of [constant ERODE_PATH] metres, full from the second), the
## fixed pieces' footings ([constant ERODE_FOOTING]) and ground under
## [constant ERODE_FROM] metres above the sea.
const ERODE_DROPS: float = 20.0
## The rain never cuts deeper than the first of these (metres) nor piles
## rubble higher than the second, and afterwards its sharpest creases are
## eased this much, this many times ([method GroundFinish.softened]).
const ERODE_MOST: Vector2 = Vector2(3.0, 1.5)
const ERODE_SOFTEN: float = 0.5
const ERODE_SOFTEN_PASSES: int = 2
const ERODE_PATH: Vector2 = Vector2(1.6, 5.0)
const ERODE_FOOTING: Vector2 = Vector2(1.5, 5.0)
const ERODE_FROM: Vector2 = Vector2(0.4, 1.5)
const ERODE_SEED: int = 316
## A crop plot's level ground gives way to the slope round it over this many
## metres (its wall stands there), and the stream's banks rise this steeply
## from its bed (rise over run).
const PLOT_EDGE: float = 0.7
const STREAM_BANK_SLOPE: float = 0.55
## The stream's bed is worked out at points this far apart along it, metres.
const STREAM_STEP: float = 0.25
## Only steep ground is worn: not at all where it is gentler than the first
## of these (rise over run, about 20 degrees) and fully from the second
## (about 39), so cliffs and banks get gullies and the meadows, terraces and
## gardens stay smooth.
const ERODE_STEEP: Vector2 = Vector2(0.36, 0.8)

# How much of each heightmap spot is painted grass, 0 to 1, for the grass
# carpet's map (#281).
var _grass_share: PackedFloat32Array = PackedFloat32Array()
# What the rows are worked out from and into. Every row is worked out on its
# own, so they are shared out over the processor's cores (#316): each task
# only reads these and writes its own row's entries.
var _shape: HomeIslandShape = null
var _rules: HomeIslandPaint = null
var _jitter: FastNoiseLite = null
var _heights: PackedFloat32Array = PackedFloat32Array()
var _control: PackedFloat32Array = PackedFloat32Array()
# The tint (four bytes a spot) and the preview picture (three).
var _tints: PackedByteArray = PackedByteArray()
# For cutting spikes: how much each spot is cut (0 to 1) and the height it is
# never cut below.
var _weights: PackedFloat32Array = PackedFloat32Array()
var _floors: PackedFloat32Array = PackedFloat32Array()
var _erode_area: Rect2 = Rect2()
var _preview: PackedByteArray = PackedByteArray()

## The texture list, in the order the terrain numbers them (see
## [HomeIslandPaint]): name, how many metres one repeat covers (the texture's
## uv scale is its inverse) and how strongly its normal map shows. The rock is
## big and soft, so it reads as painted planes rather than a scan: 12 m a
## repeat from more than [constant ROCK_NEAR].y metres away, and three times
## finer close to (4 m, by Terrain3D's dual scaling, #281), so a cliff foot
## seen at eye height shows slabs and seams a hand's width across rather than
## a smooth skin. "relief" is how far its height map displaces the ground
## near the camera, top to bottom in metres (#281, Terrain3D's tessellation):
## a few centimetres on grass, more on rock and the path's stones.
## The last is the stream's bed (#316): the shingle's picture with no relief
## at all, because on the bed's steep stretches any texture's relief stood
## out over the water in lumps half a metre proud and hid the falls.
const LAYERS: Array[Dictionary] = [
	{"name": "grass", "title": "Grass", "tile": 7.0, "relief": 0.08},
	{"name": "rock", "title": "Grey-violet rock", "tile": 4.0, "normal": 0.4, "relief": 0.25},
	{"name": "wet_rock", "title": "Wet rock", "tile": 8.0, "relief": 0.2},
	{"name": "shingle", "title": "Shingle", "tile": 4.0, "relief": 0.12},
	{"name": "flagstone", "title": "Flagstones", "tile": 3.0, "relief": 0.12},
	{"name": "earth", "title": "Worn earth", "tile": 3.5, "relief": 0.06},
	{"name": "shingle", "title": "Stream bed", "tile": 4.0, "relief": 0.0},
]


func _initialize() -> void:
	if not OS.get_cmdline_user_args().has(OVERWRITE_FLAG):
		push_error(("build_home_island.gd is locked: the home island is hand-edited in the "
				+ "editor now (#317) and this would overwrite those edits. Nothing was "
				+ "changed. To rebuild on purpose, pass `-- %s`.") % OVERWRITE_FLAG)
		quit(1)
		return
	_run()


func _run() -> void:
	var started: int = Time.get_ticks_msec()
	_shape = HomeIslandShape.new()
	_sample_heights()
	print("BUILD_HOME_ISLAND heights %.1f s" % _seconds_since(started))
	started = Time.get_ticks_msec()
	_cut_spikes()
	print("BUILD_HOME_ISLAND spikes %.1f s" % _seconds_since(started))
	started = Time.get_ticks_msec()
	_erode()
	print("BUILD_HOME_ISLAND rain %.1f s" % _seconds_since(started))
	_level_plots()
	_carve_stream()
	started = Time.get_ticks_msec()
	_paint()
	print("BUILD_HOME_ISLAND paint %.1f s" % _seconds_since(started))
	started = Time.get_ticks_msec()
	var shape: HomeIslandShape = _shape
	var heights: PackedFloat32Array = _heights
	var colours: Image = Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8, _tints)
	var picture: Image = Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGB8, _preview)

	var height_image: Image = Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RF,
			heights.to_byte_array())
	var control_image: Image = Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RF,
			_control.to_byte_array())

	var terrain: Terrain3D = Terrain3D.new()
	terrain.region_size = Terrain3D.SIZE_256
	terrain.vertex_spacing = SPACING
	root.add_child(terrain)
	await process_frame
	var images: Array[Image] = [height_image, control_image, colours]
	terrain.data.import_images(images, Vector3(ORIGIN.x, 0.0, ORIGIN.y), 0.0, 1.0)
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	# Remove old region files first, so a smaller island leaves no stale ones.
	for file: String in DirAccess.get_files_at(DIRECTORY):
		if file.begins_with("terrain3d"):
			DirAccess.remove_absolute(DIRECTORY.path_join(file))
	terrain.data.save_directory(DIRECTORY)
	var assets: Terrain3DAssets = _make_assets()
	var saved_assets: Error = ResourceSaver.save(assets, DIRECTORY.path_join("assets.tres"))
	var material: Terrain3DMaterial = _make_material()
	# Its shader's own settings only exist once a terrain is using it (with
	# its textures, or it shows its "no textures" checkerboard).
	terrain.assets = assets
	terrain.material = material
	await process_frame
	_set_shader_params(material)
	material.show_checkered = false
	var saved_material: Error = ResourceSaver.save(material, DIRECTORY.path_join("material.tres"))
	# Where the rock, trees and plants go, from the heights just made (#270),
	# so the island needn't work it out each time it loads.
	var height: Callable = func(x: float, z: float) -> float:
		return GroundSnap.height_at(terrain, x, z)
	var plan: IslandPlan = IslandPlan.from_spots(IslandPlanner.new(height).plan())
	var saved_plan: Error = ResourceSaver.save(plan, IslandPlan.PATH)
	print("BUILD_HOME_ISLAND plan %d spots, %s, %.1f s" % [plan.kinds.size(),
			error_string(saved_plan), _seconds_since(started)])
	started = Time.get_ticks_msec()
	# How thick the near grass carpet grows everywhere (#281), from the same
	# paint and heights.
	var grass_map: IslandGrassMap = IslandGrassMap.bake(func(x: float, z: float) -> float:
		return _grass_at(shape, heights, x, z))
	var saved_grass: Error = ResourceSaver.save(grass_map, IslandGrassMap.PATH,
			ResourceSaver.FLAG_COMPRESS)
	print("BUILD_HOME_ISLAND grass map %dx%d, %s, %.1f s" % [grass_map.width, grass_map.height,
			error_string(saved_grass), _seconds_since(started)])
	print("BUILD_HOME_ISLAND regions %d, assets %s, material %s" % [
			terrain.data.get_region_count(), error_string(saved_assets),
			error_string(saved_material)])
	var preview: String = _preview_path()
	if preview != "":
		picture.save_png(preview)
		print("BUILD_HOME_ISLAND preview ", preview)
	terrain.free()
	quit(0)


func _seconds_since(started: int) -> float:
	return (Time.get_ticks_msec() - started) / 1000.0


## Runs [param row] once for every row of the heightmap, shared out over the
## processor's cores, and waits for them all.
func _in_rows(row: Callable) -> void:
	var task: int = WorkerThreadPool.add_group_task(row, HEIGHT)
	WorkerThreadPool.wait_for_group_task_completion(task)


func _sample_heights() -> void:
	_heights.resize(WIDTH * HEIGHT)
	_in_rows(_height_row)


func _height_row(j: int) -> void:
	for i: int in WIDTH:
		_heights[j * WIDTH + i] = _shape.height_at(ORIGIN.x + i * SPACING, ORIGIN.y + j * SPACING)


## Cuts down the spikes of ground beside the paths (see
## [constant SPIKE_RADIUS]).
func _cut_spikes() -> void:
	var cut: PackedFloat32Array = GroundFinish.opened(_heights, WIDTH, HEIGHT, SPIKE_RADIUS)
	_weights.resize(WIDTH * HEIGHT)
	_floors.resize(WIDTH * HEIGHT)
	_in_rows(_spike_row)
	var before: PackedFloat32Array = _heights
	_heights = GroundFinish.cut_down(before, cut, _weights, _floors)
	var changed: int = 0
	var most: float = 0.0
	for i: int in before.size():
		if before[i] - _heights[i] > 0.25:
			changed += 1
			most = maxf(most, before[i] - _heights[i])
	print("BUILD_HOME_ISLAND spikes cut at %d spots, by up to %.1f m" % [changed, most])


func _spike_row(j: int) -> void:
	for i: int in WIDTH:
		var x: float = ORIGIN.x + i * SPACING
		var z: float = ORIGIN.y + j * SPACING
		var path: Vector2 = _shape.path_within(x, z, SPIKE_NEAR.y)
		var index: int = j * WIDTH + i
		var weight: float = 0.0 if path.x == INF 				else 1.0 - smoothstep(SPIKE_NEAR.x, SPIKE_NEAR.y, path.x)
		# The fixed pieces' footings stay as the shape laid them.
		if weight > 0.0:
			weight *= smoothstep(SPIKE_FOOTING.x, SPIKE_FOOTING.y, _shape.footing_distance(x, z))
		_weights[index] = weight
		_floors[index] = path.y


## Wears the ground with rain (see [constant ERODE_DROPS]). With
## "-- --erode=x0,z0,x1,z1" only inside that rectangle (metres), to try it
## on one hillside; with "-- --erode=off" not at all.
func _erode() -> void:
	var area: Rect2 = Rect2(ORIGIN, Vector2(WIDTH, HEIGHT) * SPACING)
	var where: String = _argument("--erode=")
	if where == "off":
		return
	if where != "":
		var parts: PackedFloat64Array = where.split_floats(",")
		area = Rect2(parts[0], parts[1], parts[2] - parts[0], parts[3] - parts[1])
	_erode_area = area
	_weights.resize(WIDTH * HEIGHT)
	_in_rows(_erode_row)
	var worn: int = 0
	for weight: float in _weights:
		if weight > 0.5:
			worn += 1
	var drops: int = int(worn * SPACING * SPACING * ERODE_DROPS)
	var before: PackedFloat32Array = _heights
	var worn_grid: PackedFloat32Array = GroundFinish.eroded(before, WIDTH, HEIGHT, SPACING, _weights,
			drops, ERODE_SEED)
	for i: int in before.size():
		worn_grid[i] = clampf(worn_grid[i], before[i] - ERODE_MOST.x, before[i] + ERODE_MOST.y)
	_heights = GroundFinish.softened(worn_grid, WIDTH, HEIGHT, _weights, ERODE_SOFTEN,
			ERODE_SOFTEN_PASSES)
	var most_cut: float = 0.0
	var most_fill: float = 0.0
	for i: int in before.size():
		most_cut = maxf(most_cut, before[i] - _heights[i])
		most_fill = maxf(most_fill, _heights[i] - before[i])
	print("BUILD_HOME_ISLAND rain: %d drops on %d spots, cut up to %.1f m, filled up to %.1f m" % [
			drops, worn, most_cut, most_fill])


func _erode_row(j: int) -> void:
	for i: int in WIDTH:
		var x: float = ORIGIN.x + i * SPACING
		var z: float = ORIGIN.y + j * SPACING
		var index: int = j * WIDTH + i
		var weight: float = smoothstep(ERODE_FROM.x, ERODE_FROM.y, _heights[index])
		if weight > 0.0:
			var slope: float = Vector2(_at(_heights, i + 2, j) - _at(_heights, i - 2, j),
					_at(_heights, i, j + 2) - _at(_heights, i, j - 2)).length() / (4.0 * SPACING)
			weight *= smoothstep(ERODE_STEEP.x, ERODE_STEEP.y, slope)
		if weight > 0.0:
			# Soft at the rectangle's edge, over four metres.
			var inside: float = minf(minf(x - _erode_area.position.x, _erode_area.end.x - x),
					minf(z - _erode_area.position.y, _erode_area.end.y - z))
			weight *= smoothstep(0.0, 4.0, inside)
		if weight > 0.0:
			var path: Vector2 = _shape.path_within(x, z, ERODE_PATH.y)
			if path.x != INF:
				weight *= smoothstep(ERODE_PATH.x, ERODE_PATH.y, path.x)
			weight *= smoothstep(ERODE_FOOTING.x, ERODE_FOOTING.y, _shape.footing_distance(x, z))
		_weights[index] = weight


## Lays each crop plot ([constant HomeIslandShape.PLOTS]) level, at the
## ground's height at its centre: cut into the slope above it and built up
## below, where its drystone wall stands.
func _level_plots() -> void:
	for plot: Dictionary in HomeIslandShape.PLOTS:
		var centre: Vector2 = plot["centre"]
		var half: Vector2 = plot["half"]
		var level: float = _height_at(centre.x, centre.y)
		var reach: float = half.length() + PLOT_EDGE
		for j: int in range(_row_of(centre.y - reach), _row_of(centre.y + reach) + 1):
			for i: int in range(_column_of(centre.x - reach), _column_of(centre.x + reach) + 1):
				var x: float = ORIGIN.x + i * SPACING
				var z: float = ORIGIN.y + j * SPACING
				var outside: float = HomeIslandShape.outside_patch(plot, x, z)
				var share: float = 1.0 - smoothstep(0.0, PLOT_EDGE, outside)
				if share <= 0.0:
					continue
				# A path through or beside it keeps its own walkway.
				var path: Vector2 = _shape.path_within(x, z, 3.0)
				if path.x != INF:
					share *= smoothstep(HomeIslandShape.PATH_HALF_WIDTH + 0.1,
							HomeIslandShape.PATH_HALF_WIDTH + 0.9, path.x)
				var index: int = j * WIDTH + i
				_heights[index] = lerpf(_heights[index], level, share)
		print("BUILD_HOME_ISLAND plot %s level at %.2f m" % [plot["name"], level])


## Carves the stream's bed ([method HomeIslandShape.stream_course]). Its
## heights are worked out along the course first: under the ground it runs
## through, never climbing; on steep ground a staircase of level pools with
## falls between them; a shallow ford where it crosses a path. Then the bed
## is cut to them, as wide as the stream is there, with sloping banks.
func _carve_stream() -> void:
	var course: PackedVector2Array = HomeIslandShape.stream_course()
	# A point every quarter of a metre: where, how far along, the ground.
	var points: PackedVector2Array = PackedVector2Array()
	var far: PackedFloat32Array = PackedFloat32Array()
	var run: float = 0.0
	for s: int in course.size() - 1:
		var a: Vector2 = course[s]
		var b: Vector2 = course[s + 1]
		var steps: int = ceili(a.distance_to(b) / STREAM_STEP)
		for k: int in steps:
			points.append(a.lerp(b, float(k) / steps))
			far.append(run + a.distance_to(b) * k / steps)
		run += a.distance_to(b)
	# The bed: under the ground, never climbing, down to the sea.
	var beds: PackedFloat32Array = PackedFloat32Array()
	var lowest: float = INF
	for at: Vector2 in points:
		lowest = minf(lowest, _height_at(at.x, at.y) - HomeIslandShape.STREAM_DEEP)
		if lowest < 0.0:
			break
		beds.append(lowest)
	var count: int = beds.size()
	# No sheer drops: where the ground falls off an edge the bed is worn back
	# into it as a chute, no steeper than [constant HomeIslandShape.STREAM_CHUTE],
	# as a stream wears a gully. A sheer notch hid the fall at the back of it.
	for k: int in range(count - 2, -1, -1):
		beds[k] = minf(beds[k], beds[k + 1] + HomeIslandShape.STREAM_CHUTE * (far[k + 1] - far[k]))
	# Pools and ledges: each pool lies level at the height of its lower end,
	# so the water spills into it over a ledge at its head. Each ledge has
	# its own height; a pool runs on until levelling it any further would
	# make its ledge taller than that, or it reaches a cliff.
	var at_point: int = 0
	var pools: int = 0
	var one_metre: int = roundi(1.0 / STREAM_STEP)
	while at_point < count - 1:
		var ahead: int = mini(at_point + one_metre, count - 1)
		var slope: float = (beds[at_point] - beds[ahead]) / maxf(far[ahead] - far[at_point], 0.01)
		if slope < HomeIslandShape.STREAM_STEEP or slope > HomeIslandShape.STREAM_SHEER:
			at_point += 1
			continue
		var ledge: float = lerpf(HomeIslandShape.STREAM_FALL.x, HomeIslandShape.STREAM_FALL.y,
				fposmod(sin(pools * 12.9898 + 4.1) * 43758.5453, 1.0))
		var last: int = at_point
		while last < count - 1:
			var reach: float = far[last + 1] - far[at_point]
			if reach > HomeIslandShape.STREAM_POOL.y:
				break
			var beyond: int = mini(last + 1 + one_metre, count - 1)
			var cliff: bool = (beds[last + 1] - beds[beyond]) \
					/ maxf(far[beyond] - far[last + 1], 0.01) > HomeIslandShape.STREAM_SHEER
			if reach > HomeIslandShape.STREAM_POOL.x \
					and (beds[at_point] - beds[last + 1] > ledge or cliff):
				break
			last += 1
		for k: int in range(at_point, last):
			beds[k] = beds[last]
		at_point = maxi(last, at_point + 1)
		pools += 1
	# A ford where it crosses a path: the bed no lower than a little under
	# the walkway.
	for k: int in count:
		var path: Vector2 = _shape.path_within(points[k].x, points[k].y, 3.0)
		if path.x != INF and path.x < HomeIslandShape.PATH_HALF_WIDTH + 0.4:
			beds[k] = maxf(beds[k], path.y - HomeIslandShape.STREAM_FORD)
	# Still never climbing: whatever raised a stretch holds the water above
	# it up to it.
	for k: int in range(count - 2, -1, -1):
		beds[k] = maxf(beds[k], beds[k + 1])
	# A plunge pool at each fall's foot: the bed is wider there, narrowing
	# again downstream.
	var widen: PackedFloat32Array = PackedFloat32Array()
	var since_fall: float = INF
	for k: int in count:
		if k > 0 and beds[k - 1] - beds[k] > HomeIslandShape.STREAM_PLUNGE_FROM:
			since_fall = 0.0
		else:
			since_fall += STREAM_STEP
		widen.append(1.0 + HomeIslandShape.STREAM_PLUNGE_WIDER
				* clampf(1.0 - since_fall / HomeIslandShape.STREAM_PLUNGE_REACH, 0.0, 1.0))
	# Cut it. Each spot of ground takes its height from the nearest point of
	# the course only: cut with a round brush at every point, a deep pool
	# also scooped out the ground upstream of the fall above it, and the
	# water, which never runs uphill, then ran under the ground from there on.
	var nearest: Dictionary[int, float] = {}
	var targets: Dictionary[int, float] = {}
	for k: int in count:
		var at: Vector2 = points[k]
		var half: float = HomeIslandShape.STREAM_BED * HomeIslandShape.stream_width(far[k]) * widen[k]
		var reach: float = half + HomeIslandShape.STREAM_BANK
		for j: int in range(_row_of(at.y - reach), _row_of(at.y + reach) + 1):
			for i: int in range(_column_of(at.x - reach), _column_of(at.x + reach) + 1):
				var x: float = ORIGIN.x + i * SPACING
				var z: float = ORIGIN.y + j * SPACING
				var off: float = Vector2(x, z).distance_to(at)
				var index: int = j * WIDTH + i
				if off > reach or off >= nearest.get(index, INF):
					continue
				var target: float = beds[k] + maxf(off - half, 0.0) * STREAM_BANK_SLOPE
				# A path's walkway only dips into its ford, however deep the
				# pool below it; beyond the walkway its bank may fall away.
				var path: Vector2 = _shape.path_within(x, z, 3.0)
				if path.x != INF:
					target = maxf(target, path.y - HomeIslandShape.STREAM_FORD
							- maxf(path.x - HomeIslandShape.PATH_HALF_WIDTH - 0.1, 0.0) * 5.0)
				nearest[index] = off
				targets[index] = target
	for index: int in targets:
		_heights[index] = minf(_heights[index], targets[index])
	print("BUILD_HOME_ISLAND stream %.0f m, %d pools, from %.1f m to the sea" % [
			far[count - 1], pools, beds[0]])


func _column_of(x: float) -> int:
	return clampi(roundi((x - ORIGIN.x) / SPACING), 0, WIDTH - 1)


func _row_of(z: float) -> int:
	return clampi(roundi((z - ORIGIN.y) / SPACING), 0, HEIGHT - 1)


## The built ground's height at (x, z), between the grid's spots.
func _height_at(x: float, z: float) -> float:
	return _sample(_heights, x, z)


func _sample(heights: PackedFloat32Array, x: float, z: float) -> float:
	var fx: float = (x - ORIGIN.x) / SPACING
	var fz: float = (z - ORIGIN.y) / SPACING
	var i: int = floori(fx)
	var j: int = floori(fz)
	var tx: float = fx - i
	var tz: float = fz - j
	return lerpf(lerpf(_at(heights, i, j), _at(heights, i + 1, j), tx),
			lerpf(_at(heights, i, j + 1), _at(heights, i + 1, j + 1), tx), tz)


## Fills the control map (which texture, and the blend), the tints and the
## preview picture (for checking) from the heights, as [HomeIslandPaint] says.
func _paint() -> void:
	_rules = HomeIslandPaint.new(_shape)
	_grass_share.resize(WIDTH * HEIGHT)
	_control.resize(WIDTH * HEIGHT)
	_tints.resize(WIDTH * HEIGHT * 4)
	_preview.resize(WIDTH * HEIGHT * 3)
	# The slope that picks rock or grass is read a metre or so to one side,
	# wandering with this noise, and over a metre's width: so where grass meets
	# rock the edge is ragged and soft, never the straight rim of a shelf.
	_jitter = FastNoiseLite.new()
	_jitter.seed = 48
	_jitter.frequency = 0.35
	_in_rows(_paint_row)


func _paint_row(j: int) -> void:
	var heights: PackedFloat32Array = _heights
	var sun: Vector3 = Vector3(-0.3, 0.6, -0.5).normalized()
	for i: int in WIDTH:
		var x: float = ORIGIN.x + i * SPACING
		var z: float = ORIGIN.y + j * SPACING
		var h: float = heights[j * WIDTH + i]
		var gx: float = (_at(heights, i + 1, j) - _at(heights, i - 1, j)) / (2.0 * SPACING)
		var gz: float = (_at(heights, i, j + 1) - _at(heights, i, j - 1)) / (2.0 * SPACING)
		var si: int = i + roundi(_jitter.get_noise_2d(x, z) * EDGE_JITTER)
		var sj: int = j + roundi(_jitter.get_noise_2d(x + 300.0, z) * EDGE_JITTER)
		var wide: Vector2 = Vector2(_at(heights, si + 2, sj) - _at(heights, si - 2, sj),
				_at(heights, si, sj + 2) - _at(heights, si, sj - 2)) / (4.0 * SPACING)
		var spot: HomeIslandPaint.Spot = _rules.spot_at(x, z, h, wide.length(),
				_lip(heights, i, j, Vector2(gx, gz)))
		var packed: int = Terrain3DUtil.enc_base(spot.base) 				| Terrain3DUtil.enc_overlay(spot.overlay) 				| Terrain3DUtil.enc_blend(int(clampf(spot.blend, 0.0, 1.0) * 255.0))
		var index: int = j * WIDTH + i
		_control[index] = Terrain3DUtil.as_float(packed)
		_grass_share[index] = spot.share(HomeIslandPaint.GRASS)
		_put_colour(_tints, index * 4, spot.tint, true)

		# The preview: shaded relief, coloured by what's painted.
		var normal: Vector3 = Vector3(-gx, 1.0, -gz).normalized()
		var shade: float = clampf(normal.dot(sun) * 0.8 + 0.3, 0.1, 1.0)
		var key: Color = _preview_colour(spot.base, spot.overlay, spot.blend, h)
		_put_colour(_preview, index * 3, key * shade, false)


## Writes [param colour] into [param bytes] at [param at] as an image keeps it
## (each part cut down to a whole number from 0 to 255).
func _put_colour(bytes: PackedByteArray, at: int, colour: Color, alpha: bool) -> void:
	bytes[at] = int(clampf(colour.r * 255.0, 0.0, 255.0))
	bytes[at + 1] = int(clampf(colour.g * 255.0, 0.0, 255.0))
	bytes[at + 2] = int(clampf(colour.b * 255.0, 0.0, 255.0))
	if alpha:
		bytes[at + 3] = int(clampf(colour.a * 255.0, 0.0, 255.0))


## How close (i, j) is below the edge of gentler ground, 0 to 1: 1 when the
## ground a metre and a half uphill is gentle (under about 27 degrees),
## a little when only three metres up is: where grass spills over a lip.
func _lip(heights: PackedFloat32Array, i: int, j: int, gradient: Vector2) -> float:
	if gradient.length() < 0.6:
		return 0.0
	var up: Vector2 = gradient.normalized()
	var lip: float = 0.0
	for step: Vector2 in [Vector2(3.0, 1.0), Vector2(6.0, 0.8), Vector2(10.0, 0.5)]:
		var si: int = i + roundi(up.x * step.x)
		var sj: int = j + roundi(up.y * step.x)
		var slope: float = Vector2(_at(heights, si + 1, sj) - _at(heights, si - 1, sj),
				_at(heights, si, sj + 1) - _at(heights, si, sj - 1)).length() / (2.0 * SPACING)
		lip = maxf(lip, (1.0 - smoothstep(0.42, 0.65, slope)) * step.y)
	return lip


## How thick the grass carpet grows at (x, z), a spot on the heightmap's
## grid: see [method IslandGrassMap.density_rule].
func _grass_at(shape: HomeIslandShape, heights: PackedFloat32Array, x: float, z: float) -> float:
	var i: int = roundi((x - ORIGIN.x) / SPACING)
	var j: int = roundi((z - ORIGIN.y) / SPACING)
	var gx: float = (_at(heights, i + 1, j) - _at(heights, i - 1, j)) / (2.0 * SPACING)
	var gz: float = (_at(heights, i, j + 1) - _at(heights, i, j - 1)) / (2.0 * SPACING)
	var slope: float = rad_to_deg(atan(Vector2(gx, gz).length()))
	var grass: float = _grass_share[clampi(j, 0, HEIGHT - 1) * WIDTH + clampi(i, 0, WIDTH - 1)]
	return IslandGrassMap.density_rule(grass, slope, _at(heights, i, j), x, z, shape)


func _at(heights: PackedFloat32Array, i: int, j: int) -> float:
	return heights[clampi(j, 0, HEIGHT - 1) * WIDTH + clampi(i, 0, WIDTH - 1)]


func _preview_colour(base: int, overlay: int, blend: float, h: float) -> Color:
	if h < 0.0:
		return Color(0.15, 0.25, 0.5).lerp(Color(0.1, 0.12, 0.3), clampf(-h / 20.0, 0.0, 1.0))
	var colours: Array[Color] = [Color(0.45, 0.65, 0.3), Color(0.55, 0.45, 0.6),
			Color(0.3, 0.3, 0.45), Color(0.85, 0.8, 0.65), Color(0.95, 0.85, 0.4),
			Color(0.75, 0.5, 0.3), Color(0.6, 0.75, 0.85)]
	return colours[base].lerp(colours[overlay], blend)


func _make_assets() -> Terrain3DAssets:
	var assets: Terrain3DAssets = Terrain3DAssets.new()
	for i: int in LAYERS.size():
		var layer: Dictionary = LAYERS[i]
		var texture: Terrain3DTextureAsset = Terrain3DTextureAsset.new()
		texture.name = layer["title"]
		texture.id = i
		texture.albedo_texture = load(TEXTURES + "%s_albedo.webp" % layer["name"])
		texture.normal_texture = load(TEXTURES + "%s_normal.webp" % layer["name"])
		var tile: float = layer["tile"]
		texture.uv_scale = 1.0 / tile
		var depth: float = layer.get("normal", 0.8)
		texture.normal_depth = depth
		texture.detiling_rotation = 0.4
		texture.detiling_shift = 0.3
		# Relief near the camera (#281), from the height in the albedo's alpha,
		# centred on the ground so feet neither sink nor float on average.
		texture.displacement_scale = layer.get("relief", 0.0)
		texture.displacement_offset = -0.5
		assets.set_texture_asset(i, texture)
	return assets


func _make_material() -> Terrain3DMaterial:
	var material: Terrain3DMaterial = Terrain3DMaterial.new()
	# Nothing beyond the regions: the sea is drawn there.
	material.world_background = Terrain3DMaterial.NONE
	# Steep faces get their texture projected sideways, so rock isn't smeared.
	material.projection_enabled = true
	# Anisotropic, at the project's level (16x), so ground seen at a grazing
	# angle from the boat stays sharp rather than smearing.
	material.texture_filtering = Terrain3DMaterial.LINEAR_ANISOTROPIC
	# The grass and the rock vary in tint over the island, not just in repeats.
	material.macro_variation_enabled = true
	material.auto_shader_enabled = false
	# The rock is finer close to (#281): see LAYERS and _set_shader_params.
	material.dual_scaling_enabled = true
	return material


## The material's shader settings: the rock's near and far repeats (#281).
func _set_shader_params(material: Terrain3DMaterial) -> void:
	material.set_shader_param(&"dual_scale_texture", HomeIslandPaint.ROCK)
	material.set_shader_param(&"dual_scale_reduction", ROCK_FAR_REDUCTION)
	material.set_shader_param(&"dual_scale_near", ROCK_NEAR.x)
	material.set_shader_param(&"dual_scale_far", ROCK_NEAR.y)


func _preview_path() -> String:
	return _argument("--preview=")


## What follows [param prefix] on the command line, or "" if it isn't there.
func _argument(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""
