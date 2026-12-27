extends "res://scripts/first_voyage/bay_joinery.gd"
## A local terrain cut in the voyage's copy of Home Waters. Never save a terrain region.
const HIGH: Array[Vector3] = [
	Vector3(-39.5,21.29,83.45), Vector3(-40.5,19.54,88.5),
	Vector3(-42.2,16.32,94.4), Vector3(-44.6,15.05,95.6),
	Vector3(-47.6,12.8,93.15), Vector3(-48.5,9.22,87.7),
	Vector3(-51.8,6.68,85.36)]
const LOW: Array[Vector3] = [
	Vector3(-51.8,7.24,77.15), Vector3(-53.6,6,73.0),
	Vector3(-55.7,4.94,71.9), Vector3(-58.25,3.24,72.9),
	Vector3(-60.7,1.72,74.3), Vector3(-62.05,0.79,76.7)]
# The south beach has its own route back to the bridge, past the fishing lean-to.
const STRAND: Array[Vector3] = [
	Vector3(-51.8, 6.68, 85.36), Vector3(-51.6, 5.36, 89.2),
	Vector3(-52.5, 4.02, 92.5), Vector3(-55.1, 2.94, 93.4),
	Vector3(-57.3, 1.95, 91.35), Vector3(-58.1, 0.94, 87.95),
	Vector3(-61.8, 0.81, 87.1)]
# The upper pool drains around a spur before turning out to face the bridge.
const RILL: Array[Vector2] = [
	Vector2(-49.44, 72.35), Vector2(-49.54, 73.3), Vector2(-49.35, 74.5),
	Vector2(-48.81, 75.9), Vector2(-48.07, 77.25), Vector2(-47.16, 78.42),
	Vector2(-46.85, 79.56), Vector2(-47.46, 80.46)]
const JETTY: Vector3 = Vector3(-70.5,0.87,75.2)
const SHORE: Vector3 = Vector3(-66.3,0.8,76.5)
const FLAG: Texture2D = preload("res://assets/placeholder/twins_flag.svg")
const SAND: int = 8
const EARTH: int = 5
const POOL := Vector2(-43.1, 73.1)
const WATER := 21.15
const RADII := Vector2(3.55, 3.45)
const Life = preload("res://scripts/first_voyage/bay_life.gd")
const SHELTER := "res://assets/third_party/tripo/bay_shelter/model.glb"
const DRIFT := "res://assets/third_party/meshy/driftwood/model/model.glb"
const TREE: PackedScene = preload("res://scenes/props/home/nature/twisted_tree_1.tscn")
const ROCK: PackedScene = preload("res://scenes/props/home/nature/boulders.tscn")
const GRIP: PackedScene = preload("res://scenes/props/home/grip.tscn")
var _terrain: Terrain3D


func setup(world: HomeWaters) -> void:
	name = "WestBay"
	_terrain = world.get_node("Island/Terrain") as Terrain3D
	for path: String in ["Island/Headlands/WestShore/Boulders7", "Island/Objects/Rocks/RockMedium2_03",
			"Island/Headlands/WestShore/Boulders10","Island/Headlands/WestRidge/Boulders3",
			"Island/Headlands/WestRidge/CliffCorner2","Island/Headlands/WestRidge/Boulders4", "Island/Headlands/WestRidge/Boulders12", "Island/Objects/Trees/TreeWindbent_04",
			"Island/Headlands/WestShore/CliffCorner8","Island/Headlands/WestShore/Boulders9",
			"Island/Headlands/WestShore/Boulders11", "Island/Objects/Rocks/RockMedium2_01",
			"Island/Headlands/WestRidge/CliffA6", "Island/Objects/Trees/CommonTree5_05",
			"ShrineWood/Rocks/RockMedium2_12","ShrineWood/Rocks/RockMedium1_13",
			"ShrineWood/Rocks/Boulders_6","ShrineWood/Rocks/RockMedium3_5"]:
		var obstacle: Node3D = world.get_node(path) as Node3D
		obstacle.hide()
		for body: Node in obstacle.find_children("*","StaticBody3D",true,false):
			(body as StaticBody3D).collision_layer = 0
	_shape()
	_steps(HIGH)
	_rail()
	_steps(LOW)
	_steps(STRAND)
	_brook()
	_pier()
	_flags()
	_banks()
	_outcrops()
	_scrub()
	var life: Life = Life.new()
	add_child(life)
	life.setup(world as ReefWaters, _terrain)
	# A dry footpath reaches the pier even at the crest of a wave.
	spot("beach_arrival",JETTY)


# Closest distance to the footpath and elevation along it.
func _sample(at: Vector2, line: Array[Vector3]) -> Vector2:
	var best: Vector2 = Vector2(INF,0)
	var weighted: float = 0
	var total: float = 0
	for i: int in range(1,line.size()):
		var a: Vector3 = line[i-1]
		var b: Vector3 = line[i]
		var start: Vector2 = Vector2(a.x,a.z)
		var span: Vector2 = Vector2(b.x,b.z) - start
		var along: float = clampf((at-start).dot(span)/span.length_squared(),0,1)
		var gap: float = at.distance_to(start+span*along)
		# Blend the height across inside bends so the nearest segment never makes a lip.
		var weight: float = exp(-2.0*gap*gap)
		weighted += lerpf(a.y,b.y,along)*weight
		total += weight
		if gap < best.x:
			best = Vector2(gap,lerpf(a.y,b.y,along))
	if total > 0.00001:
		best.y = weighted/total
	return best


func _rill_level(z: float) -> float:
	return 13.05 - 2.49 * smoothstep(73.15, 79.95, z)


func _shape() -> void:
	var data: Terrain3DData = _terrain.data
	for at: Vector2 in IslandCurve.vertices_in(_terrain, Rect2(-85,52,51,55)):
		var here: Vector3 = Vector3(at.x,0,at.y)
		var h: float = data.get_height(here)
		if at.x < -43.8 and at.x > -55 and at.y > 66 and at.y < 85:
			data.set_control_auto(here, true)
		# Wide, gently concave tide line with projecting rocky ends and a deep launch lane.
		var z: float = absf(at.y - 76.5)
		var sand: float = smoothstep(-84, -77, at.x) * (1.0 - smoothstep(-57, -51, at.x))
		sand *= 1.0 - smoothstep(15.5, 23.5, z)
		var shore: float = at.x + 68.65 + 0.008 * z * z - 0.12 * pow(maxf(0, z - 11), 2) + 0.42 * sin(at.y * 0.7)
		var slope_at_sea: float = lerpf(0.205, 0.136, smoothstep(2.0, 6.0, z))
		var laid: float = minf(0.83 + 0.04 * sin(at.y + at.x * 0.6), shore * slope_at_sea)
		laid += minf(0.0, shore + 1.4) * (0.6 - 0.52 * smoothstep(2.0, 8.0, z))
		laid += smoothstep(-61, -54, at.x) * 0.8
		h = lerpf(h, laid, sand)
		var landing: float = 1.0 - smoothstep(0.9, 2.4, at.distance_to(Vector2(-65.7, 75.2)))
		h = lerpf(h, 0.855, landing)
		if sand > 0.35 and h < 1.84:
			IslandCurve.paint(data, at.x, at.y, SAND)
		var r: float = ((at - POOL) / RADII).length()
		if r < 1.55:
			var bowl: float = WATER - 1.84 + 2.34 * smoothstep(0.32, 1.2, r)
			# A shallow beach at the deck steps gives a clear way back out.
			var slope: float = smoothstep(-43.2, -40.0, at.x)
			bowl = lerpf(bowl, WATER - 1.76 + 2.14 * r, slope)
			h = lerpf(h, bowl, 1.0 - smoothstep(1.14, 1.55, r))
			if r < 0.81:
				IslandCurve.paint(data, at.x, at.y, 6)
		var path: Vector2 = _sample(at,HIGH) if at.y > 81 else _sample(at,LOW)
		if at.y > 83.5 and at.x < -50.0:
			var return_path: Vector2 = _sample(at, STRAND)
			if return_path.x < path.x:
				path = return_path
		var w: float = 1-smoothstep(1.23,3.55,path.x)
		if at.y > 77.2 and at.y < 85.2:
			w *= smoothstep(2.6,4.0,absf(at.y-81.2))
		h = lerpf(h,path.y,w)
		if w > 0.8 and path.x < 1.14:
			IslandCurve.paint(data,at.x,at.y,EARTH if h > 2 else SAND)
		# Build a continuous stone shoulder behind the falling water.
		if at.x > -52.0 and at.x < -44.4:
			var back: float = _bed(at.x) + 1.36
			var width: float = 1.0 - smoothstep(2.8, 7.0, absf(at.y - _course(at.x)))
			var rim: float = smoothstep(-52, -50, at.x) * (1.0 - smoothstep(-46.5, -44.4, at.x))
			h = lerpf(h, back, width * rim)
		var off: float = absf(at.y - _course(at.x))
		if at.x < -44.5 and at.x > -72 and off < 2.65:
			var stream: float = _bed(at.x)
			var weight: float = (1.0 - smoothstep(0.87, 2.62, off)) * smoothstep(-72, -67, at.x)
			h = lerpf(h, stream, weight * (1.0 - smoothstep(-45.8, -44.5, at.x)))
			if off < 0.84 and at.x < -55.0:
				IslandCurve.paint(data, at.x, at.y, 6)
		if at.x > -52.6 and at.x < -43.0 and at.y > 69 and at.y < 84.6:
			var distance: float = INF
			for j: int in range(1, RILL.size()):
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, RILL[j - 1], RILL[j])
				distance = minf(distance, at.distance_to(near))
			var margin: float = 1.0 - smoothstep(1.5, 3.02, distance)
			margin *= smoothstep(1.09, 1.37, r)
			var bank: float = _rill_level(at.y) - 0.5 + smoothstep(0.6, 1.6, distance) * 0.82
			# Leave a low sill on the beach side so the foam is visible from below.
			var edge: float = smoothstep(73.0, 74.1, at.y) * (1.0 - smoothstep(77.0, 78.5, at.y))
			bank -= 0.26 * edge * (1.0 - smoothstep(-49.3, -48.4, at.x))
			h = lerpf(h, bank, margin)
			# Only the low outflow crosses ShelfBridge. Keep the north approach dry.
			var inlet: float = smoothstep(-52.6, -51.4, at.x)
			inlet *= 1.0 - smoothstep(-48.75, -47.34, at.x)
			var bend: float = 81.1 + 0.19 * sin((at.x + 52.0) * 1.4)
			var hollow: float = 1.0 - smoothstep(1.36, 3.16, absf(at.y - bend))
			h = lerpf(h, 4.78, inlet * hollow)
			# Ease both approaches into the stream instead of leaving spikes next to the deck.
			var cut: float = smoothstep(-52.6, -51.5, at.x) * (1.0 - smoothstep(-49.4, -47.55, at.x))
			var gap: float = absf(at.y - 81.2)
			var rim_height: float = 4.79 + smoothstep(1.53, 3.82, gap) * (2.17 + 0.41 * (at.x + 51.8))
			h = lerpf(h, minf(h, rim_height), cut * (1.0 - smoothstep(3.4, 4.15, gap)))
		# Leave an open channel to the sea for players who drop past the headland.
		if at.x < -54.0 and at.y > 95.0:
			var channel: float = 1.0 - smoothstep(1.3, 4.0, absf(at.y - 100.0))
			h = lerpf(h, minf(h, -2.1), channel * (1.0 - smoothstep(-59, -54, at.x)))
		data.set_height(here,h)
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT,true,false)
	data.update_maps(Terrain3DRegion.TYPE_CONTROL,true,false)
	_terrain.collision.build()


func _steps(path: Array[Vector3]) -> void:
	for i: int in range(1,path.size()):
		var a: Vector3 = path[i-1]
		var b: Vector3 = path[i]
		var run: Vector3 = (b-a).slide(Vector3.UP)
		var count: int = ceili((a.y-b.y)/0.204)
		# Support the sand climb and the fork where the strand cuts into the upper stairs.
		if (path == LOW and i == 4) or (path == HIGH and i == HIGH.size() - 1):
			var pitch: float = atan2(a.y - b.y, run.length())
			solid((a + b) * 0.5 - Vector3.UP * 0.095, Vector3(1.61, 0.2, a.distance_to(b)),
					Vector3(pitch, atan2(run.x, run.z), 0))
		for j: int in count:
			if j == 0 or j == count-1:
				continue
			var at: Vector3 = a.lerp(b,(j+0.5)/count)
			var width: float = 1.65+0.14*sin(j*7.4+i)
			var stone: MeshInstance3D = box(at-Vector3.UP*0.125,
					Vector3(width,0.34,run.length()/count*0.97),STONE)
			stone.rotation.y = atan2(run.x,run.z) + sin(j*3.44)*0.031


func _course(x: float) -> float:
	var mouth: float = 81.05 + 0.46 * sin((x + 52) * 0.45)
	var upper: float = 71.6 + 1.5 * smoothstep(-47.6, -45.4, x)
	return lerpf(mouth, upper, smoothstep(-51.1, -47.9, x))


func _bed(x: float) -> float:
	var level: float = 0.34 + minf(x + 58, 0) * 0.056
	level += 1.25 * smoothstep(-58, -56.4, x)
	level += 2.15 * smoothstep(-55.8, -54, x)
	level += 1.08 * smoothstep(-54.0, -52, x)
	level += 7.9 * smoothstep(-51.1, -50.0, x)
	level += 8.08 * smoothstep(-48.6, -47.15, x)
	return level


func pool_level(point: Vector3) -> float:
	var local: Vector2 = (Vector2(point.x, point.z) - POOL) / RADII
	return WATER if local.length_squared() < 1.0 and point.y > WATER - 3.0 else -INF


func _brook() -> void:
	# The stream shader reads steepness, foam and curtain coverage from vertex colour.
	var face: SurfaceTool = SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 64:
		for point: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * i / 64.0),
				Vector2.from_angle(TAU * (i + 1) / 64.0)]:
			face.set_color(Color(0, 0, 0, 1))
			face.set_normal(Vector3.UP)
			face.set_uv(Vector2(point.y * 0.48 + 0.5, (1.0 - point.x) * RADII.x))
			face.add_vertex(Vector3(point.x * RADII.x, 0, point.y * RADII.y))
	face.generate_tangents()
	var pool: ArrayMesh = face.commit()
	var finish: ShaderMaterial = StreamWater.running_water()
	finish.set_shader_parameter(&"flow_speed", 0.055)
	finish.set_shader_parameter(&"full_depth", 1.6)
	finish.set_shader_parameter(&"opacity", 0.52)
	piece(Vector3(POOL.x, WATER, POOL.y), pool, finish)
	var water: StreamWater = StreamWater.new()
	# A turning basin lets the high spring cross the shelf before the second drop.
	_curtain(Vector2(-46.45, 72.45), Vector2(-49.68, 73.15), WATER, 13.05, 0.85)
	_curtain(RILL[-1], Vector2(-49.23, 81.24), _rill_level(RILL[-1].y), 5.04, 1.18)
	var channel := SurfaceTool.new()
	channel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in RILL.size() - 1:
		for k: int in [0, 1, 2, 1, 3, 2]:
			var row: int = i + (k >> 1)
			var t: float = float(row) / (RILL.size() - 1)
			var side: float = (k % 2) * 2.0 - 1.0
			var along: Vector2 = RILL[mini(row + 1, RILL.size() - 1)] - RILL[maxi(row - 1, 0)]
			var at: Vector2 = RILL[row] + along.normalized().orthogonal() * side * (0.99 + 0.24 * t)
			channel.set_color(Color(sin(t * PI) * 0.54, 0.58 + (1.0 - t) * 0.24, 0, 1))
			channel.set_normal(Vector3.UP)
			channel.set_uv(Vector2(k % 2, t * 10.0))
			channel.add_vertex(Vector3(at.x, _rill_level(at.y), at.y))
	channel.generate_tangents()
	piece(Vector3.ZERO, channel.commit(), StreamWater.running_water())
	for i: int in 47:
		var x: float = -49.1 - i * 0.5
		water.course.append(Vector2(x, _course(x) if x < -51.6 else 81.1))
	water.bed = 0.88
	water.spring_rocks = false
	water.path_distance = func(_x: float, _z: float) -> float:
		return 0.0
	water.running_db = -14
	water.falls_db = -12
	water.ground = func(x: float,z: float) -> float:
		return GroundSnap.height_at(_terrain,x,z)
	water.ground_over = func(x: float,z: float) -> float:
		return GroundSnap.height_over(_terrain,x,z)
	add_child(water)
	water.build(IslandPath.STONE_MATERIAL)
	# Use the hand-placed outcrops for banks on this much steeper cliff.
	water.get_node("BankStones").free()


func _curtain(start: Vector2, finish: Vector2, level: float, landing: float, half: float) -> void:
	var fall := Waterfall.new()
	add_child(fall)
	fall.build(PackedVector2Array([start, finish]), level, level - landing, half, int(level * 75))
	var sound := WaterSound.new()
	sound.position = fall.foot()
	sound.fall(fall.height, -14.0)
	add_child(sound)


func _pier() -> void:
	for i: int in 19:
		var plank: Vector3 = Vector3(-66.1-0.295*i,0.795,75.2)
		box(plank,Vector3(0.286,0.15,1.85+0.08*cos(i*17.0)),faded if i%4==0 else oak)
	solid(Vector3(-68.75,0.73,75.2),Vector3(5.62,0.28,1.85))
	for x: float in [-67.0,-69.0,-71.28]:
		for z: float in [74.4,76.0]:
			rod(Vector3(x,-2,z),Vector3(x,1.13,z),0.107,bark)
			for y: float in [0.98,1.03]:
				ring(Vector3(x,y,z),0.11,0.023,ROPE)
	# The player can stand here safely outside the west boat's boarding radius.
	spot("float_hook", Vector3(-68.64, 0.87, 74.23)).rotation.y = 1.22


func _flag(foot: Vector3, high: float) -> void:
	rod(foot-Vector3.UP*0.46,foot+Vector3.UP*high,0.055,bark)
	var top: Vector3 = foot+Vector3.UP*(high-0.1)
	rod(top,top+Vector3.BACK*1.18,0.034,oak)
	var cloth: StandardMaterial3D = StandardMaterial3D.new()
	cloth.albedo_texture = FLAG
	cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flag: QuadMesh = QuadMesh.new()
	flag.size = Vector2(1.06,0.7)
	piece(top+Vector3(0,-0.38,0.6),flag,cloth).rotation.y = -PI/2
	lamp(top + Vector3(0,-0.22,-0.12),glow)
	light_at(top-Vector3.UP*0.7,0.85,3.4)


func _flags() -> void:
	_flag(_ground(Vector2(-22.45,58.65)),2.4)
	_flag(_ground(Vector2(-31,70.8)),2.2)
	_flag(Vector3(-69,0.87,76.0),2.4)
	_flag(Vector3(-54.97,6.06,74.25),2.15)
	_flag(Vector3(-53.18,6.96,85.12),2.38)
	_flag(Vector3(-50.19,7.04,76.4),1.85)
	_flag(Vector3(-45.94,14.72,95.9),2.1)
	_flag(Vector3(-40.75,20.95,83.42),2.25)

func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x,GroundSnap.height_at(_terrain,at.x,at.y),at.y)


func _banks() -> void:
	for spec: Vector3 in [Vector3(-55.5,0.43,87.75),Vector3(-54,0.76,59),Vector3(-60.8,0.45,62.4),Vector3(-57.2,0.57,94.97),Vector3(-42,0.47,66),
			Vector3(-39.2,0.59,95),Vector3(-34.9,0.6,75),Vector3(-45.8,0.45,85)]:
		var tree: IslandPiece = TREE.instantiate() as IslandPiece
		tree.scale = Vector3.ONE*spec.y
		tree.on_the_ground = false
		tree.position = _ground(Vector2(spec.x, spec.z)) - Vector3.UP * 0.28
		tree.rotation.y = (1.7 if spec.z > 82 else -1.7)
		add_child(tree)
	for point: Vector2 in [Vector2(-60,58),Vector2(-58,83),Vector2(-59,95.5),Vector2(-69,95),
			Vector2(-58,68),Vector2(-64,58),Vector2(-46,90),Vector2(-44,87),Vector2(-58,85)]:
		var stone: IslandPiece = ROCK.instantiate() as IslandPiece
		stone.position = _ground(point)-Vector3.UP*0.36
		stone.on_the_ground = false
		stone.rotation.y = point.y
		stone.scale = Vector3.ONE*3.3
		add_child(stone)
	for point: Vector2 in [Vector2(-38,73.5),Vector2(-40.9,74.5),Vector2(-42,83.6),
			Vector2(-41.9,87),Vector2(-48.9,94.2),Vector2(-50,88),Vector2(-53.16,75.6),
			Vector2(-55,75),Vector2(-59.6,75.9),Vector2(-58,71),Vector2(-54.3,72.1)]:
		var clump: FlowerCluster = FlowerCluster.new()
		clump.kind = FlowerCluster.Kind.FOXGLOVE
		clump.height = 0.89
		clump.count = 13
		clump.position = _ground(point)
		add_child(clump)
	for point: Vector3 in [Vector3(-47.8,10.2,86.7),Vector3(-54.9,6.6,71.6),Vector3(-42.8,19.2,91.3),
			Vector3(-56.2, 4.12, 94.1), Vector3(-52.91, 6.51, 88.5)]:
		var post: Vector3 = point-Vector3.UP*0.63
		rod(_ground(Vector2(point.x,point.z))-Vector3.UP*0.25,post,0.084,bark)
		lamp(post+Vector3.UP*0.16,glow)
		light_at(point,1.8,4.7)
	# The grip is a shortcut back up. A missed shot lands by the normal trail.
	var grip: Grip = GRIP.instantiate() as Grip
	grip.position = Vector3(-42.9,20.8,82.25)
	(grip.get_node("PostFoot") as PostFoot).on_the_ground = false
	(grip.get_node("Landing") as Marker3D).position = Vector3(2.85,1.54,-2.15)
	add_child(grip)


# A low rail catches a straight run at the hairpin. Jumping it still leads to the shore.
func _rail() -> void:
	var last: Vector3
	for foot: Vector3 in [Vector3(-40.12, 17.65, 92.9), Vector3(-40.87, 16.4, 94.7),
			Vector3(-42.54, 15.52, 96.25), Vector3(-44.55, 15.0, 96.86)]:
		var top: Vector3 = foot + Vector3.UP * 1.42
		rod(foot - Vector3.UP * 4.0, top, 0.092, bark)
		ring(top - Vector3.UP * 0.08, 0.094, 0.026, ROPE)
		if last != Vector3.ZERO:
			var run: Vector3 = top - last
			var middle: Vector3 = (top + last) * 0.5
			rod(last - Vector3.UP * 0.14, top - Vector3.UP * 0.14, 0.066, oak)
			rod(last - Vector3.UP * 0.46, top - Vector3.UP * 0.46, 0.03, ROPE)
			middle.y = last.y - 1.22
			solid(middle, Vector3(0.26, 2.4, run.slide(Vector3.UP).length() + 0.1),
					Vector3(0, atan2(run.x, run.z), 0))
		last = top
	lamp(last + Vector3.UP * 0.16, glow)
	light_at(last, 1.0, 3.0)


func _art(path: String, at: Vector3, extent: Vector3, angle: float) -> ThirdPartyModel:
	var model: ThirdPartyModel = ThirdPartyModel.new()
	model.position = at
	model.path = path
	model.rotation.y = angle
	model.stretch = true
	model.fit_size = extent
	add_child(model)
	return model


func _outcrops() -> void:
	var shed: ThirdPartyModel = _art(SHELTER, _ground(Vector2(-60.9, 90.2)) - Vector3.UP * 0.17,
			Vector3(4.4, 2.84, 2.94), -3.02)
	if shed.model != null:
		for part: Node in shed.model.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).create_trimesh_collision()
	_art(DRIFT, _ground(Vector2(-65, 88)), Vector3(3.0, 0.58, 1.1), -1.36)
	_art(DRIFT, _ground(Vector2(-65.3, 63)), Vector3(2.25, 0.44, 0.9), 0.68)
	for shelf: Vector4 in [
			Vector4(-44.6, 19.94, 69.75, 1.08), Vector4(-46.38, 19.86, 72.4, 0.87),
			Vector4(-42.9, 19.94, 76.68, 0.91), Vector4(-41, 20.08, 70.3, 0.7),
			Vector4(-47.87, 11.15, 75.56, 0.61), Vector4(-50.14, 12.31, 72.21, 0.54),
			Vector4(-46.26, 10.14, 78.14, 0.55), Vector4(-46.12, 9.48, 81.42, 0.54),
			Vector4(-49.48, 4.28, 79.11, 0.7), Vector4(-49.1, 4.32, 83.18, 0.83),
			Vector4(-47.7, 3.5, 83.8, 1.54), Vector4(-54.7, 0.15, 84.4, 1.62)]:
		var rock: IslandPiece = preload("res://scenes/props/home/nature/rock_medium_1.tscn").instantiate() as IslandPiece
		rock.on_the_ground = false
		rock.position = Vector3(shelf.x, shelf.y, shelf.z)
		rock.rotation.y = shelf.z * 4.3
		rock.scale = Vector3.ONE * shelf.w
		add_child(rock)
	for centre: Vector2 in [Vector2(-58.8, 70), Vector2(-59, 66.8), Vector2(-56, 66.5),
			Vector2(-54, 86), Vector2(-58, 86), Vector2(-56, 90), Vector2(-61, 92),
			Vector2(-40.8, 70.8), Vector2(-42, 69.5), Vector2(-45, 70), Vector2(-42.5, 77)]:
		for i: int in 3:
			var at: Vector2 = centre + Vector2.from_angle(i * 2.1) * 0.6
			var flowers := FlowerCluster.new()
			flowers.kind = FlowerCluster.Kind.DAISY if i == 0 else FlowerCluster.Kind.HEATHER
			flowers.height = 0.42 + 0.12 * i
			flowers.count = 16
			flowers.position = _ground(at)
			add_child(flowers)


func _scrub() -> void:
	var clear := GrassClearing.new()
	clear.position = Vector3(-38.7, 22, 78.5)
	clear.half_extents = Vector2(2.62, 5.45)
	add_child(clear)
	for spec: Vector3 in [Vector3(-59.5, 0.86, 64), Vector3(-53, 0.7, 65), Vector3(-49, 0.63, 66),
			 Vector3(-54, 0.5, 87.4), Vector3(-50.1, 0.54, 94.8),
			Vector3(-44.5, 0.42, 82), Vector3(-43, 0.51, 87)]:
		var tree: IslandPiece = preload("res://scenes/props/home/nature/common_tree_3.tscn").instantiate() as IslandPiece
		tree.scale = Vector3.ONE * spec.y
		tree.on_the_ground = false
		tree.position = _ground(Vector2(spec.x, spec.z)) - Vector3.UP * 0.32
		tree.rotation.y = spec.z
		add_child(tree)
	var growth := UnderstoryPlanter.new()
	var random := RandomNumberGenerator.new()
	random.seed = 1154
	var plants: Array[Dictionary] = []
	for centre: Vector2 in [Vector2(-54, 68), Vector2(-58, 66), Vector2(-60, 62),
			Vector2(-58, 69), Vector2(-54, 74.8), Vector2(-52, 70), Vector2(-56, 84),
			Vector2(-55, 89), Vector2(-57, 92), Vector2(-63, 93.6), Vector2(-67, 58),
			Vector2(-49.82, 71.18), Vector2(-49.38, 77.21), Vector2(-45.6, 82.1),
			Vector2(-54.8, 83.3), Vector2(-56.1, 78.8), Vector2(-45, 69.8), Vector2(-42, 69), Vector2(-44, 84), Vector2(-45, 87)]:
		for i: int in 39:
			var at: Vector2 = centre + Vector2.from_angle(random.randf() * TAU) * random.randf_range(0.3, 2.22)
			if _sample(at, LOW).x < 1.3 or _sample(at, HIGH).x < 1.3 or _sample(at, STRAND).x < 1.2:
				continue
			if at.x > -51.5 and at.y > 71 and at.y < 84:
				var level: float = _ground(at).y
				if level < _rill_level(at.y) + 0.05 or level > _rill_level(at.y) + 1.03:
					continue
			var model := "res://assets/third_party/quaternius_stylized_nature/glTF/Grass_Wispy_Tall.gltf"
			if i % 4 == 0:
				model = "res://assets/third_party/quaternius_stylized_nature/glTF/Fern_1.gltf"
			if i % 8 == 0:
				model = "res://assets/third_party/quaternius_stylized_nature/glTF/Bush_Common_Flowers.gltf"
			plants.append({"model":model, "pos":Vector3(at.x, 0, at.y),
					"height":random.randf_range(0.35, 0.86), "yaw":random.randf() * 360.0})
	growth.heroes = plants
	add_child(growth)
	for at: Vector3 in [Vector3(-70, 1.4, 59), Vector3(-68, 0.85, 57),
			Vector3(-71.3, 0.72, 60), Vector3(-66, 1.7, 55), Vector3(-63.5, 1.3, 56),
			Vector3(-63, 1.6, 94), Vector3(-65.5, 1.35, 94.5), Vector3(-68, 1.5, 95),
			Vector3(-70.2, 1.12, 94.5), Vector3(-71, 0.65, 93.4), Vector3(-55.7, 0.78, 82.8),
			Vector3(-58.3, 0.46, 83.8), Vector3(-59.4, 0.56, 78.6), Vector3(-57, 0.48, 79.6)]:
		var rock: IslandPiece = preload("res://scenes/props/home/nature/rock_medium_2.tscn").instantiate() as IslandPiece
		rock.scale = Vector3.ONE * at.y
		rock.rotation.y = at.z
		rock.on_the_ground = false
		rock.position = _ground(Vector2(at.x, at.z)) - Vector3.UP * at.y * 0.52
		add_child(rock)
