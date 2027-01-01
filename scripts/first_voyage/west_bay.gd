extends "res://scripts/first_voyage/bay_joinery.gd"
## The woodland bay, laid out from its painting (#1154): sand, the brook and its bridge, the
## headland and the way up to the twins' hut. The land is shaped by tools/terrain/bay and laid
## over this voyage's copy of the island only. Never save a terrain region from here.

const Pool = preload("res://scripts/first_voyage/oak_brook.gd")
const Life = preload("res://scripts/first_voyage/bay_life.gd")
const Planting = preload("res://scripts/first_voyage/bay_planting.gd")
const ShrineTrail = preload("res://scripts/first_voyage/shrine_trail.gd")
const LAND: Image = preload("res://data/terrain/bay/bay_land.res")
## Where the land's first corner is, and how far apart its heights are.
const CORNER: Vector2 = Vector2(-124.0, 20.0)
const STEP: float = 0.5
## The sand in [constant LAND], and the painting's amber laid over it, dry and under the sea.
const SAND: int = 8
const AMBER: Color = Color(0.95, 0.75, 0.58, 0.5)
const PLAIN: Color = Color(1, 1, 1, 0.5)
const SUNK_AMBER: Color = Color(0.36, 0.48, 0.36, 0.5)
## The painting's own evening: a low sun over the headland and a peach sky.
const LIGHT: ReefLook = preload("res://data/reef/looks/bay_sunset.tres")
const FLAG: Texture2D = preload("res://assets/placeholder/twins_flag.svg")
## The one-sailed flag the painting flies on the beach and at the hut.
const BAY_FLAG: Texture2D = preload("res://assets/placeholder/bay_flag.svg")
const MAST := "res://assets/third_party/tripo/newel_post/newel_post_light.fbx"
const YARD := "res://assets/third_party/tripo/ceiling_beam/ceiling_beam_light.fbx"
const BRIDGE: String = "res://assets/third_party/tripo/bay_bridge/model.glb"
const JETTY_ART: String = "res://assets/third_party/tripo/bay_jetty/model.glb"
const STONE_STEP: String = "res://assets/third_party/tripo/bay_stone_step/model.glb"
## Standing room at the head of the jetty, and on the sand beside it.
const JETTY: Vector3 = Vector3(-66.8, 1.45, 70.4)
const SHORE: Vector3 = Vector3(-61.6, 1.7, 71.7)
## The brook's course, spring to sea (metres right, metres ahead).
const BROOK: Array[Vector2] = [
	Vector2(-6.4, 50), Vector2(-5.6, 47.6), Vector2(-4.6, 44.5), Vector2(-4.2, 41), Vector2(-3.8, 40.2), Vector2(-3, 38.7),
	Vector2(-2.6, 37.9), Vector2(-1.5, 36.9), Vector2(-1, 36.1), Vector2(-0.2, 35.2),
	Vector2(0.1, 34.4), Vector2(0.3, 33.2), Vector2(0.7, 32), Vector2(0.7, 30.8),
	Vector2(0.3, 29.6), Vector2(0.4, 28.4), Vector2(0.9, 27.2), Vector2(1.2, 25.6)]
## The stone stair, bottom to top (right, ahead, height).
const STAIR: Array[Vector3] = [
	Vector3(-9.0, 31.5, 2.8), Vector3(-9.6, 33.5, 3.7), Vector3(-11.1, 36, 5.0),
	Vector3(-12.1, 38.5, 6.4), Vector3(-12.1, 40.6, 7.25), Vector3(-10.8, 41.9, 7.5),
	Vector3(-8.9, 42, 7.65)]
## Round about here (metres right, metres ahead) and this far, the hill is not as it was.
const MIDDLE: Vector2 = Vector2(0, 42)
const REACH: float = 48.0
## The bridge's two ends.
const NEAR_END: Vector3 = Vector3(-8.5, 42.0, 7.6)
const FAR_END: Vector3 = Vector3(-0.1, 42.0, 7.6)

var trail := ShrineTrail.new()
var _terrain: Terrain3D
var _pool: bool = false
var bridge_near: Vector3 = NEAR_END
var bridge_far: Vector3 = FAR_END


func setup(world: HomeWaters, pool: bool = false) -> void:
	_pool = pool
	if pool:
		bridge_near = Vector3(-9.25, 42.98, 7.84)
		bridge_far = Vector3(-1.66, 41.20, 7.84)
	name = "WestBay"
	_terrain = world.get_node("Island/Terrain") as Terrain3D
	_clear(world)
	_shape()
	_brook()
	_stair()
	_bridge()
	_pier()
	_flags()
	var planting: Planting = Planting.new()
	add_child(planting)
	planting.setup(world, _terrain, _pool)
	_settle_the_meadow(world.get_node("Island/Meadow"))
	var life: Life = Life.new()
	add_child(life)
	life.setup(world as ReefWaters, _terrain)
	spot("beach_arrival", JETTY)
	var sheltered: Vector2 = BayFrame.spot(3.0, 15.0)
	world.sea.shelter(Vector3(sheltered.x, 0.0, sheltered.y), 11.0, 27.0)
	(world as ReefWaters).show_look(LIGHT)
	# The post balloon hangs right over the hut from here.
	(world.get_node("FarWorld/Post") as Node3D).hide()
	_part_the_fog(world.get_node("HorizonFog") as GeometryInstance3D)
	_green(world)


# The banks along the horizon stand back from the sunset, as they do from the jetty's.
func _part_the_fog(banks: GeometryInstance3D) -> void:
	var paint: ShaderMaterial = banks.material_override as ShaderMaterial
	var sun: Vector2 = Vector2(LIGHT.sun_towards.x, LIGHT.sun_towards.z).normalized()
	paint.set_shader_parameter(&"sun_way", sun)
	paint.set_shader_parameter(&"parting", 0.2)
	paint.set_shader_parameter(&"cleared", 1.0)


# With the sun behind it the island's grass glows like straw. The bay's keeps its green.
func _green(world: HomeWaters) -> void:
	for path: String in ["Island/Grass", "Island/FarGrass"]:
		var grass: IslandGrass = world.get_node(path) as IslandGrass
		grass.tip_lush = Color(0.36, 0.5, 0.14)
		grass.tip_dry = Color(0.56, 0.54, 0.16)
		grass.body_color = Color(0.17, 0.3, 0.1)
		grass.sheen_color = Color(0.52, 0.56, 0.24)
		grass.backlight = 0.3
		grass.rooted = 1.0
		grass.overhang = 0.05
		grass.repaint()


## How far the bay's land is from the island's own at [param at]: 0 where it is left alone.
func _moved(at: Vector3) -> float:
	var cell: Vector2i = Vector2i(((Vector2(at.x, at.z) - CORNER) / STEP).round())
	if not Rect2i(Vector2i.ZERO, LAND.get_size()).has_point(cell):
		return 0.0
	var land: Color = LAND.get_pixelv(cell)
	if land.g < 0.0:
		return 0.0
	return absf(land.r - GroundSnap.height_at(_terrain, at.x, at.z))


# Rocks, trees and the shelf's trail stood on ground that isn't there any more.
func _clear(world: HomeWaters) -> void:
	var stood: Array[Node3D] = []
	for path: String in ["Island/Headlands/WestShore", "Island/Headlands/WestRidge",
			"Island/Headlands/BackShore", "Island/Headlands/BackRidge", "Island/Objects/Rocks",
			"Island/Objects/Trees", "Island/Objects/Cliffs", "ShrineWood/Rocks",
			"ShrineWood/Glade/GreatTrees", "ShrineWood/Glade"]:
		for child: Node in world.get_node(path).get_children():
			var piece_here: Node3D = child as Node3D
			if piece_here != null and _moved(piece_here.global_position) > 0.45:
				stood.append(piece_here)
	stood.append(world.get_node("Island/ShelfBridge") as Node3D)
	stood.append(world.get_node("Island/Headlands/WesternLedges") as Node3D)
	stood.append_array(_on_the_way_up(world))
	for gone: Node3D in stood:
		gone.hide()
		for body: Node in gone.find_children("*", "CollisionObject3D", true, false):
			(body as CollisionObject3D).collision_layer = 0
		if gone is CollisionObject3D:
			(gone as CollisionObject3D).collision_layer = 0
	var old_trail: Node = world.get_node_or_null("Island/Lines/Paths/ShelfTrail")
	if old_trail != null:
		old_trail.get_parent().remove_child(old_trail)
		old_trail.queue_free()
		IslandPaths.invalidate()
	var trees: TreePlanter = world.get_node("ShrineWood/Trees") as TreePlanter
	var kept: Array[Dictionary] = []
	for tree: Dictionary in trees.placements:
		var at: Vector3 = tree["pos"]
		if _moved(trees.to_global(at)) < 0.45 and _from_path(trees.to_global(at)) > 2.6:
			kept.append(tree)
	ShrineTrail.extend_wood(kept)
	trees.placements = kept
	trees.rebuild()
	for path: String in ["ShrineWood/Understory", "ShrineWood/DeepUnderstory"]:
		_open_the_way(world.get_node(path) as UnderstoryPlanter)


# How far a place in the world is from the bay's paths.
func _from_path(at: Vector3) -> float:
	return Planting.off_paths(BayFrame.seen(at))


# The path down to the hut, as closely spaced spots in the world.
func _way_up() -> Array[Vector2]:
	var way: Array[Vector2] = []
	for i: int in range(1, Planting.WOOD_PATH.size()):
		for part: int in 12:
			var at: Vector2 = Planting.WOOD_PATH[i - 1].lerp(Planting.WOOD_PATH[i], part / 12.0)
			way.append(BayFrame.spot(at.x, at.y))
	return way


# Ferns that covered the hill before there was a path keep off it.
func _open_the_way(ferns: UnderstoryPlanter) -> void:
	var clear: Array[Rect2] = ferns.exclusions.duplicate()
	for at: Vector2 in _way_up():
		var here: Vector3 = ferns.to_local(Vector3(at.x, 0.0, at.y))
		clear.append(Rect2(here.x - 1.5, here.z - 1.5, 3.0, 3.0))
	ferns.exclusions = clear
	var kept: Array[Dictionary] = []
	for plant: Dictionary in ferns.heroes:
		var at: Vector3 = plant["pos"]
		if _from_path(ferns.to_global(at)) > 1.8:
			kept.append(plant)
	ferns.heroes = kept
	ferns.rebuild()


# The island's own wild plants were set on the hill as it was. They come down, or up, to the
# hill as it is now, and are gone where it is no longer turf.
func _settle_the_meadow(meadow: Node) -> void:
	for part: Node in meadow.find_children("*", "MultiMeshInstance3D", true, false):
		var drawn: MultiMeshInstance3D = part as MultiMeshInstance3D
		for i: int in drawn.multimesh.instance_count:
			var stands: Transform3D = drawn.multimesh.get_instance_transform(i)
			var at: Vector3 = drawn.global_transform * stands.origin
			if BayFrame.seen(at).distance_to(MIDDLE) > REACH:
				continue
			var gap: float = at.y - GroundSnap.height_at(_terrain, at.x, at.z)
			var local: Vector2 = BayFrame.seen(at) - Pool.CENTRE
			if _pool and absf(local.x) < 5.5 and absf(local.y - 0.3) < 2.85:
				stands = stands.scaled_local(Vector3.ONE * 0.001)
				stands.origin.y -= gap + 2.0
				drawn.multimesh.set_instance_transform(i, stands)
				continue
			if absf(gap) < 0.3:
				continue
			var turf: bool = _terrain.data.get_control_base_id(at) == IslandGrass.GRASS
			if turf and _from_path(at) > 1.6:
				stands.origin.y -= gap + 0.05
			else:
				stands = stands.scaled_local(Vector3.ONE * 0.001)
				stands.origin.y -= gap + 1.0
			drawn.multimesh.set_instance_transform(i, stands)


# The shrine wood's rocks and bushes that the path down to the hut now runs through.
func _on_the_way_up(world: HomeWaters) -> Array[Node3D]:
	var way: Array[Vector2] = _way_up()
	var found: Array[Node3D] = []
	for tree: Node in world.get_node("Island/Objects/Trees").get_children():
		if tree is Node3D and _from_path((tree as Node3D).global_position) < 3.0:
			found.append(tree as Node3D)
	for path: String in ["ShrineWood/Rocks", "ShrineWood/Undergrowth/SeaEdge",
			"ShrineWood/Undergrowth/Clearing", "ShrineWood/Glade"]:
		for child: Node in world.get_node(path).get_children():
			if child.name == &"GreatTrees":
				continue
			for part: Node in child.find_children("*", "MeshInstance3D", true, false):
				var mesh: MeshInstance3D = part as MeshInstance3D
				var box: AABB = mesh.global_transform * mesh.get_aabb()
				var plan: Rect2 = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
				if way.any(func(at: Vector2) -> bool: return plan.grow(0.6).has_point(at)):
					found.append(child as Node3D)
					break
	return found


func _shape() -> void:
	var data: Terrain3DData = _terrain.data
	var size: Vector2 = Vector2(LAND.get_size() - Vector2i.ONE) * STEP
	for at: Vector2 in IslandCurve.vertices_in(_terrain, Rect2(CORNER, size)):
		var cell: Vector2i = Vector2i(((at - CORNER) / STEP).round())
		if not Rect2i(Vector2i.ZERO, LAND.get_size()).has_point(cell):
			continue
		var land: Color = LAND.get_pixelv(cell)
		if land.g < 0.0:
			continue
		var here: Vector3 = Vector3(at.x, 0.0, at.y)
		if _pool:
			var patch: Vector2 = BayFrame.seen(here)
			land.r = Pool.shape(patch, land.r)
			var lip: Vector2 = patch - Pool.CENTRE
			if lip.length() < 3.4 or (lip.x > 0 and lip.x < 5.4 and absf(lip.y) < 1.94):
				land.g = SAND
		if land.g > 200.0:
			data.set_control_auto(here, true)
		else:
			IslandCurve.paint(data, at.x, at.y, roundi(land.g))
			if roundi(land.g) == SAND:
				var tint: Color = AMBER.lerp(SUNK_AMBER, smoothstep(0.05, -0.2, land.r))
				# Further out the water does the darkening.
				tint = tint.lerp(PLAIN, 0.8 * smoothstep(-0.45, -1.1, land.r))
				# Up the hill the paths are trodden earth, and keep more of their own colour.
				var paint: Color = tint.lerp(PLAIN, 0.75 * smoothstep(1.8, 3.2, land.r))
				if _pool:
					var shade: Vector2 = BayFrame.seen(here) - Pool.CENTRE
					var under: float = shade.distance_to(Vector2(-3.48, 0.5))
					paint = paint.lerp(Color("48514a"), smoothstep(2.9, 0.66, under))
				data.set_color(here, paint)
		data.set_height(here, land.r)
	add_child(trail)
	trail.wear_path(_terrain)
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	data.update_maps(Terrain3DRegion.TYPE_CONTROL, true, false)
	data.update_maps(Terrain3DRegion.TYPE_COLOR, true, false)
	_terrain.collision.build()


# The same water as the island's main falls: it finds each drop in the carved bed and lays
# a [Waterfall], its rocks and its spray there.
func _brook() -> void:
	var water: StreamWater = Pool.new() if _pool else StreamWater.new()
	for mark: Vector2 in BROOK:
		water.course.append(BayFrame.spot(mark.x, mark.y))
	water.bed = 0.8
	water.runnel = 7.4
	water.runnel_half = 0.62
	water.runnel_fan = 0.75
	water.spring_rocks = true
	water.seed_value = 1154
	water.running_db = -14.0
	water.falls_db = -10.0
	water.path_distance = func(_x: float, _z: float) -> float:
		return INF
	water.ground = func(x: float, z: float) -> float:
		return GroundSnap.height_at(_terrain, x, z)
	water.ground_over = func(x: float, z: float) -> float:
		return GroundSnap.height_over(_terrain, x, z)
	# Resolve the painted replacement before registering any of the brook
	# with the renderer. Hiding live slabs during setup leaves stale light pairs.
	water.hide()
	add_child(water)
	water.build(IslandPath.STONE_MATERIAL)
	if _pool:
		for child: Node in water.get_children():
			var ribbon := child as MeshInstance3D
			if ribbon == null:
				continue
			var paint := ribbon.material_override as ShaderMaterial
			if paint != null and paint.shader == StreamWater.SHADER:
				paint.set_shader_parameter(&"woodland_pool", true)
				paint.set_shader_parameter(&"pool_net", ReefOptics.NET)
	# These falls are low ones, which get plain slabs. The bay's painted rocks stand there instead.
	for slabs: Node in water.find_children("WetShale*", "MeshInstance3D", true, false):
		(slabs as MeshInstance3D).visible = false
	water.show()


func _stair() -> void:
	var line: Array[Vector3] = BayFrame.line(STAIR)
	_underfoot(line, 2.9)
	for i: int in range(1, line.size()):
		var low: Vector3 = line[i - 1]
		var high: Vector3 = line[i]
		var run: Vector3 = (high - low).slide(Vector3.UP)
		# Nearly level, it is only path.
		if high.y - low.y < run.length() * 0.2:
			continue
		var yaw: float = atan2(run.x, run.z)
		var count: int = maxi(1, roundi((high.y - low.y) / 0.4))
		for j: int in count:
			var at: Vector3 = low.lerp(high, (j + 0.5) / count) + Vector3.UP * 0.05
			var turn: float = yaw + 0.17 * sin(j * 3.4 + i * 2.3)
			var wide: float = 2.85 + 0.6 * sin(j * 7.4 + i * 1.9)
			at += run.normalized().cross(Vector3.UP) * 0.24 * sin(j * 5.1 + i * 2.7)
			# Deep enough to reach the ground at both ends, where the hill falls away.
			var deep: float = 0.46
			var tread: float = run.length() / count * 1.5
			for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				var end: Vector3 = at + Basis(Vector3.UP, turn) \
						* Vector3(corner.x * wide * 0.5, 0.0, corner.y * tread * 0.5)
				deep = maxf(deep, at.y + 0.12 - GroundSnap.height_at(_terrain, end.x, end.z))
			var stone: ThirdPartyModel = art(STONE_STEP, at + Vector3.UP * (0.04 - deep),
					Vector3(tread, deep, wide), turn + PI / 2,
					Color(0.72, 0.72, 0.74) * (1.0 + 0.09 * sin(j * 2.9 + i)))
			if stone.model == null:
				box(at - Vector3.UP * 0.16, Vector3(wide, 0.34, run.length() / count), STONE) \
						.rotation.y = turn


# One unbroken slope for feet, mitred where the stair turns, so no corner of it stands proud.
func _underfoot(line: Array[Vector3], wide: float) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i: int in line.size():
		var before: Vector3 = line[maxi(i - 1, 0)]
		var after: Vector3 = line[mini(i + 1, line.size() - 1)]
		var out: Vector3 = (after - before).slide(Vector3.UP).normalized().cross(Vector3.UP)
		left.append(line[i] - out * wide * 0.5 + Vector3.UP * 0.04)
		right.append(line[i] + out * wide * 0.5 + Vector3.UP * 0.04)
	var faces: PackedVector3Array = PackedVector3Array()
	for i: int in range(1, line.size()):
		faces.append_array([left[i - 1], left[i], right[i - 1], right[i - 1], left[i], right[i]])
	var slope: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	slope.backface_collision = true
	slope.set_faces(faces)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = slope
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "StairSlope"
	body.collision_layer = IslandPiece.SOLID_LAYER
	body.add_child(shape)
	add_child(body)


func _bridge() -> void:
	var a: Vector3 = BayFrame.point(bridge_near.x, bridge_near.y, bridge_near.z)
	var b: Vector3 = BayFrame.point(bridge_far.x, bridge_far.y, bridge_far.z)
	var middle: Vector3 = (a + b) * 0.5
	var long: float = a.distance_to(b)
	var angle: float = atan2(bridge_far.y - bridge_near.y, bridge_far.x - bridge_near.x)
	var model: ThirdPartyModel = art(BRIDGE, middle - Vector3.UP * 0.42,
			Vector3(2.5, 2.05, long + 0.5), BayFrame.FACING - PI / 2 + angle, Color(1.35, 1.5, 1.4))
	var deck: StaticBody3D = StaticBody3D.new()
	deck.name = "BridgeDeck"
	deck.collision_layer = IslandPiece.SOLID_LAYER
	add_child(deck)
	var spans: int = 6
	for i: int in spans:
		var from: Vector3 = a.lerp(b, float(i) / spans) + Vector3.UP * _arch(float(i) / spans)
		var to: Vector3 = a.lerp(b, float(i + 1) / spans) + Vector3.UP * _arch(float(i + 1) / spans)
		var run: Vector3 = to - from
		var shape: CollisionShape3D = CollisionShape3D.new()
		var plank: BoxShape3D = BoxShape3D.new()
		plank.size = Vector3(1.9, 0.16, run.length() + 0.04)
		shape.shape = plank
		shape.position = (from + to) * 0.5 - Vector3.UP * 0.08
		shape.rotation = Vector3(-atan2(run.y, run.slide(Vector3.UP).length()),
				atan2(run.x, run.z), 0)
		deck.add_child(shape)
		if model.model == null:
			box(shape.position, plank.size, oak).rotation = shape.rotation
	for side: float in [-0.98, 0.98]:
		var out: Vector3 = (b - a).normalized().cross(Vector3.UP) * side
		solid(middle + out + Vector3.UP * 0.85, Vector3(0.12, 1.3, long - 0.9),
				Vector3(0, atan2(b.x - a.x, b.z - a.z), 0))


## How far the bridge's deck rises above its ends, [param along] from 0 to 1.
func _arch(along: float) -> float:
	return 0.42 * sin(along * PI)


func _pier() -> void:
	var land_end: Vector3 = BayFrame.point(-8.07, 22.34, 1.3)
	var sea_end: Vector3 = BayFrame.point(-3.85, 17.8, 1.3)
	var run: Vector3 = sea_end - land_end
	var yaw: float = atan2(run.x, run.z)
	var middle: Vector3 = (land_end + sea_end) * 0.5
	var model: ThirdPartyModel = art(JETTY_ART, middle - Vector3.UP * 1.73,
			Vector3(run.length() + 0.3, 2.3, 2.1), yaw - PI / 2)
	solid(middle - Vector3.UP * 0.1, Vector3(1.95, 0.2, run.length()), Vector3(0, yaw, 0))
	if model.model == null:
		box(middle - Vector3.UP * 0.1, Vector3(1.95, 0.2, run.length()), oak).rotation.y = yaw
	# A plank up from the sand.
	var sand: Vector3 = land_end - run.normalized() * 1.6
	sand.y = _ground(Vector2(sand.x, sand.z)).y
	var up: Vector3 = land_end - sand
	var ramp: Vector3 = (sand + land_end) * 0.5 - Vector3.UP * 0.08
	var lean: Vector3 = Vector3(-atan2(up.y, up.slide(Vector3.UP).length()), yaw, 0)
	solid(ramp, Vector3(1.5, 0.12, up.length() + 0.1), lean)
	for i: int in 3:
		var across: Vector3 = Vector3(cos(yaw), 0, -sin(yaw)) * (i - 1) * 0.44
		box(ramp + across, Vector3(0.4, 0.09, up.length() + 0.2), oak if i % 2 else faded) \
				.rotation = lean
	spot("float_hook", middle + Vector3(-0.45, 0.2, -0.88)).rotation.y = yaw


# A spar lashed to the post. The hoist is tied at the eyelets, the free
# corner twists away from the hut. Keep the stitched emblem at its native aspect.
func _porch_colours(foot: Vector3, high: float, wide: float) -> void:
	var out := Vector3(BayFrame.RIGHT.x, 0, BayFrame.RIGHT.y)
	var top: Vector3 = foot + Vector3.UP * (high - 0.16)
	var mast: ThirdPartyModel = art(MAST, foot - Vector3.UP * 0.25,
			Vector3(0.22, high + 0.31, 0.22), BayFrame.FACING)
	if not mast.model:
		rod(foot, top + Vector3.UP * 0.16, 0.078, oak)
	var yard: ThirdPartyModel = art(YARD, top + out * (wide * 0.49) - Vector3.UP * 0.047,
			Vector3(wide + 0.48, 0.094, 0.088), BayFrame.FACING)
	if not yard.model:
		rod(top - out * 0.2, top + out * (wide + 0.18), 0.044, oak)
	for turn: int in 5:
		ring(top + Vector3.UP * (0.033 * turn - 0.092), 0.116, 0.018, ROPE)
	for along: float in [0.19, wide * 0.5 + 0.13, wide + 0.075]:
		var loop: MeshInstance3D = ring(top + out * along - Vector3.UP * 0.063, 0.108, 0.016, ROPE)
		loop.quaternion = Quaternion(Vector3.UP, out)
	# The two embroidered eyelets in bay_flag.svg take short turns around the mast.
	var front: Vector3 = Vector3.BACK.rotated(Vector3.UP, BayFrame.FACING)
	for v: float in [80.0 / 480.0, 371.0 / 480.0]:
		var eye: Vector3 = top + out * (0.13 + wide * 0.052) \
				- Vector3.UP * (0.065 + wide * 0.65 * v)
		var collar: Vector3 = top - Vector3.UP * (top.y - eye.y)
		ring(collar, 0.09, 0.014, ROPE)
		for side: float in [-1.0, 1.0]:
			rod(collar + front * (side * 0.087), eye + front * (0.025 + side * 0.009),
					0.011, ROPE)
		ring(eye + front * 0.035, 0.022, 0.006, brass).quaternion = Quaternion(Vector3.UP, front)
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://shaders/den_colours.gdshader")
	cloth.set_shader_parameter(&"emblem", BAY_FLAG)
	cloth.set_shader_parameter(&"canvas", preload("res://assets/placeholder/ship/cloth_paint.png"))
	cloth.set_shader_parameter(&"relief", preload("res://assets/placeholder/ship/cloth_relief.png"))
	var sail := SurfaceTool.new()
	sail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in 16:
		for col: int in 32:
			for k: int in [0, 1, 2, 1, 3, 2]:
				var u: float = (col + k % 2) / 32.0
				var v: float = (row + (k >> 1)) / 16.0
				var fold: float = 0.068 * sin(u * 13.7 + v * 1.6) + 0.023 * sin(u * 29.0 - v)
				var pull: float = sin(u * TAU) ** 2
				var drop: float = v * wide * 0.65 + 0.044 * pull * (1.0 - v)
				var billow: float = fold * (0.26 + v) + u * v * v * 0.23
				sail.set_uv(Vector2(u, v))
				sail.set_color(Color.WHITE * (0.94 + 2.55 * fold))
				sail.add_vertex(Vector3(u * wide, -drop + billow * 0.27, billow))
	sail.index()
	sail.generate_normals()
	sail.generate_tangents()
	piece(top + out * 0.13 - Vector3.UP * 0.065, sail.commit(), cloth).rotation.y = BayFrame.FACING


func _flag(foot: Vector3, high: float, wide: float, lit: bool = true,
		stout: float = 1.0, art: Texture2D = FLAG) -> void:
	rod(foot - Vector3.UP * 0.46, foot + Vector3.UP * high, 0.08 * stout, oak)
	var out: Vector3 = Vector3(BayFrame.RIGHT.x, 0, BayFrame.RIGHT.y)
	var top: Vector3 = foot + Vector3.UP * (high - 0.16)
	rod(top - out * 0.12 * stout, top + out * (wide + 0.16), 0.034 * stout, oak)
	if stout > 1.0:
		# Lashed on, and the cloth tied up at its corners.
		for turn: int in 3:
			rod(top + Vector3.UP * (turn * 0.06 - 0.09), top + Vector3.UP * (turn * 0.06 - 0.04),
					0.1 * stout, ROPE)
		for along: float in [0.14, wide]:
			rod(top + out * (along - 0.03), top + out * (along + 0.03), 0.05 * stout, ROPE)
	var cloth: StandardMaterial3D = StandardMaterial3D.new()
	cloth.albedo_texture = art
	cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flag: QuadMesh = QuadMesh.new()
	flag.size = Vector2(wide, wide * 0.86)
	piece(top + out * (wide * 0.5 + 0.08) - Vector3.UP * (wide * 0.4 + 0.05), flag, cloth) \
			.rotation.y = BayFrame.FACING
	if lit:
		lamp(top + Vector3(0, -0.22, 0) - out * 0.14, glow)
		light_at(top - Vector3.UP * 0.7, 0.85, 3.4)


# The twins mark the way: through the wood, past the hut, down to the sand.
func _flags() -> void:
	_flag(_ground(Vector2(-31, 70.8)), 2.2, 1.0)
	_flag(_ground(BayFrame.spot(-20.2, 53.4)), 2.2, 1.0)
	# The fork is seen from both paths. The embroidered sail sits above the
	# verge, clear of the camera as it turns from the den towards the shrine.
	for post: Vector2 in [Vector2(6.0, 52.9), Vector2(-3.4, 64.1)]:
		var foot := _ground(BayFrame.spot(post.x, post.y))
		_porch_colours(foot, 2.32, .93)
		var hook := foot + Vector3(.16, 1.88, -.14)
		rod(hook + Vector3.UP * .14, hook + Vector3.UP * .28, .018, ROPE)
		lamp(hook, glow)
		light_at(hook, .68, 2.9)
	_flag(_ground(BayFrame.spot(-4.15, 19.95)), 4.1, 1.35, false, 1.5, BAY_FLAG)
	_porch_colours(_ground(BayFrame.spot(20.8, 57.4)), 3.5, 1.25)


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, GroundSnap.height_at(_terrain, at.x, at.y), at.y)
