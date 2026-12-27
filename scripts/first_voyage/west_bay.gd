extends "res://scripts/first_voyage/bay_joinery.gd"
## A local terrain cut in the voyage's copy of Home Waters. Never save a terrain region.
const HIGH: Array[Vector3] = [
	Vector3(-39.5,21.29,83.45), Vector3(-40.5,19.54,88.5),
	Vector3(-42.2,16.32,94.4), Vector3(-44.6,15.05,95.6),
	Vector3(-47.6,12.8,93.15), Vector3(-48.5,9.22,87.7),
	Vector3(-51.8,6.68,85.36)]
const LOW: Array[Vector3] = [
	Vector3(-51.8,7.24,77.15), Vector3(-53.6,6,73.0),
	Vector3(-55.7,4.94,71.9), Vector3(-57.5,3.48,73.35),
	Vector3(-57.9,1.55,76.42), Vector3(-60.35,0.79,77.8)]
const JETTY: Vector3 = Vector3(-70.5,0.87,75.2)
const SHORE: Vector3 = Vector3(-66.3,0.8,76.5)
const FLAG: Texture2D = preload("res://assets/placeholder/twins_flag.svg")
const SAND: int = 8
const EARTH: int = 5
const TREE: PackedScene = preload("res://scenes/props/home/nature/twisted_tree_1.tscn")
const ROCK: PackedScene = preload("res://scenes/props/home/nature/boulders.tscn")
const GRIP: PackedScene = preload("res://scenes/props/home/grip.tscn")
var _terrain: Terrain3D


func setup(world: HomeWaters) -> void:
	name = "WestBay"
	_terrain = world.get_node("Island/Terrain") as Terrain3D
	for path: String in ["Island/Headlands/WestRidge/Boulders4", "Island/Headlands/WestRidge/Boulders12", "Island/Objects/Trees/TreeWindbent_04",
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
	_brook()
	_pier()
	_flags()
	_banks()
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
		var weight: float = exp(-1.2*gap*gap)
		weighted += lerpf(a.y,b.y,along)*weight
		total += weight
		if gap < best.x:
			best = Vector2(gap,lerpf(a.y,b.y,along))
	if total > 0.00001:
		best.y = weighted/total
	return best


func _shape() -> void:
	var data: Terrain3DData = _terrain.data
	for at: Vector2 in IslandCurve.vertices_in(_terrain, Rect2(-84,64,50,43)):
		var here: Vector3 = Vector3(at.x,0,at.y)
		var h: float = data.get_height(here)
		var z: float = absf(at.y-76.5)
		var sand: float = smoothstep(-84,-77,at.x) * (1-smoothstep(-58,-54,at.x))
		sand *= 1-smoothstep(5.6,10.8,z)
		var shore: float = at.x + 68.9 + 0.062*z*z
		var laid: float = minf(0.82 + maxf(0,at.x+65)*0.047,shore*0.26)
		laid += minf(0,shore+4)*0.46
		h = lerpf(h,laid,sand)
		if sand > 0.4:
			IslandCurve.paint(data,at.x,at.y,SAND)
		var path: Vector2 = _sample(at,HIGH) if at.y > 81 else _sample(at,LOW)
		var w: float = 1-smoothstep(1.23,3.55,path.x)
		if at.y > 77.2 and at.y < 85.2:
			w *= smoothstep(2.6,4.0,absf(at.y-81.2))
		h = lerpf(h,path.y,w)
		if w > 0.8 and path.x < 1.14:
			IslandCurve.paint(data,at.x,at.y,EARTH if h > 2 else SAND)
		# The spring leaves a narrow gully under the old bridge and cuts the sand.
		var off: float = absf(at.y - 81.05 - 0.46*sin((at.x+52)*0.45))
		if at.x < -50 and at.x > -71 and off < 1.85:
			var bed: float = 0.28 + maxf(at.x+58,0)*0.24 + minf(at.x+60,0)*0.065
			var influence: float = (1-smoothstep(0.44,1.78,off))*smoothstep(-71,-66,at.x)
			h = lerpf(h,bed,influence*(1-smoothstep(-51.5,-50,at.x)))
			if off < 0.75:
				IslandCurve.paint(data,at.x,at.y,6)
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
		for j: int in count:
			if j == 0 or j == count-1:
				continue
			var at: Vector3 = a.lerp(b,(j+0.5)/count)
			var width: float = 1.65+0.14*sin(j*7.4+i)
			var stone: MeshInstance3D = box(at-Vector3.UP*0.125,
					Vector3(width,0.34,run.length()/count*0.97),STONE)
			stone.rotation.y = atan2(run.x,run.z) + sin(j*3.44)*0.031


func _brook() -> void:
	var water: StreamWater = StreamWater.new()
	for i: int in 18:
		var x: float = -51.8-i
		water.course.append(Vector2(x,81.05 + 0.46*sin((x+52)*0.45)))
	water.bed = 0.48
	water.running_db = -14
	water.falls_db = -12
	water.ground = func(x: float,z: float) -> float:
		return GroundSnap.height_at(_terrain,x,z)
	water.ground_over = func(x: float,z: float) -> float:
		return GroundSnap.height_over(_terrain,x,z)
	add_child(water)
	water.build(IslandPath.STONE_MATERIAL)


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
	spot("float_hook",Vector3(-71.4,1.05,74.37))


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
	for spec: Vector3 in [Vector3(-64,0.52,65),Vector3(-57,0.48,91.3),Vector3(-44,0.45,70),
			Vector3(-39.2,0.59,95),Vector3(-34.9,0.6,75),Vector3(-63.4,0.47,86)]:
		var tree: IslandPiece = TREE.instantiate() as IslandPiece
		tree.scale = Vector3.ONE*spec.y
		tree.position = Vector3(spec.x,0,spec.z)
		tree.rotation.y = (1.7 if spec.z > 82 else -1.7)
		add_child(tree)
	for point: Vector2 in [Vector2(-62,69),Vector2(-59,82),Vector2(-60,85),Vector2(-67,85),
			Vector2(-57,69),Vector2(-60,68),Vector2(-46,90),Vector2(-44,87),Vector2(-59,84)]:
		var stone: IslandPiece = ROCK.instantiate() as IslandPiece
		stone.position = _ground(point)-Vector3.UP*0.36
		stone.on_the_ground = false
		stone.rotation.y = point.y
		stone.scale = Vector3.ONE*3.3
		add_child(stone)
	for point: Vector2 in [Vector2(-38,73.5),Vector2(-40.9,74.5),Vector2(-42,83.6),
			Vector2(-41.9,87),Vector2(-48.9,94.2),Vector2(-50,88),Vector2(-50.42,76.6),
			Vector2(-55,75),Vector2(-56.6,77.2),Vector2(-57.2,71),Vector2(-52.1,71.8)]:
		var clump: FlowerCluster = FlowerCluster.new()
		clump.kind = FlowerCluster.Kind.FOXGLOVE
		clump.height = 0.89
		clump.count = 13
		clump.position = _ground(point)
		add_child(clump)
	for point: Vector3 in [Vector3(-47.8,10.2,86.7),Vector3(-54.9,6.6,71.6),Vector3(-42.8,19.2,91.3)]:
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
