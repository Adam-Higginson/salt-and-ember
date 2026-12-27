extends "res://scripts/first_voyage/bay_joinery.gd"
## The old den remains the anchor for story references. Everything here belongs to First Voyage.
const CENTRE: Vector3 = Vector3(-39.0, 22.04, 78.4)
const TABLE: Vector3 = Vector3(2.47, 0, 2.07)
const ENTRY: Vector3 = Vector3(-38.4, 22.04, 74.8)


func setup(world: HomeWaters) -> void:
	name = "TwinsDen"
	global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), CENTRE)
	var old: Node3D = world.get_node("ShrineWood/Hideout") as Node3D
	old.hide()
	old.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in old.find_children("*", "CollisionObject3D", true, false):
		(node as CollisionObject3D).collision_layer = 0
	var trees: TreePlanter = world.get_node("ShrineWood/Trees") as TreePlanter
	var trimmed: Array[Dictionary] = []
	for tree: Dictionary in trees.placements:
		var pos: Vector3 = tree["pos"]
		if pos.x < -37.0 and pos.z > 67 and pos.z < 94:
			continue
		trimmed.append(tree)
	if trees.placements.size() != trimmed.size():
		trees.placements = trimmed
		trees.rebuild()
	for label: String in ["Understory","DeepUnderstory"]:
		var growth: UnderstoryPlanter = world.get_node("ShrineWood/"+label) as UnderstoryPlanter
		var free: Rect2 = Rect2(-43.9-growth.global_position.x,68-growth.global_position.z,9.7,18.0)
		if not growth.exclusions.has(free):
			growth.exclusions.append(free)
			growth.rebuild()
	_deck()
	_roof()
	_furnish(old.get_node("Shelter") as Node3D)
	_outside()


func _deck() -> void:
	for i: int in 21:
		var timber: Material = WOOD if i % 5 == 0 else faded
		box(Vector3(0, -0.08, -2.0 + i * 0.22), Vector3(7, 0.16, 0.214), timber)
	solid(Vector3(0, -0.14, 0.2), Vector3(7, 0.28, 4.62))
	for x: float in [-3.28, -1.6, 0.0, 1.6, 3.28]:
		box(Vector3(x,-0.25,0.2), Vector3(0.2,0.2,4.8), bark)
		for z: float in [-1.8, 2.24]:
			rod(Vector3(x,-2,z), Vector3(x,-0.08,z), 0.136, bark)
	for side: float in [-1.0, 1.0]:
		# Matched ramps under the stair treads for a continuous walk in either direction.
		for i: int in 5:
			var x: float = side * (3.68 + 0.36 * i)
			box(Vector3(x, -0.14 - i * 0.16, 0.48), Vector3(0.36, 0.18, 2.08), oak)
		solid(Vector3(side * 4.4, -0.49, 0.48), Vector3(2.12, 0.18, 2.1),
				Vector3(0, 0, -side * 0.418))
	for x: float in [-2.88, 2.65]:
		for z: float in [-1.66, 1.25]:
			var foot: Vector3 = Vector3(x, 0, z)
			rod(foot, foot + Vector3.UP * 2.96, 0.115, bark)
			solid(foot + Vector3.UP * 1.38, Vector3(0.22,2.76,0.22))
			for y: float in [0.25, 0.3, 2.35, 2.4, 2.45]:
				ring(foot + Vector3.UP * y, 0.119, 0.026, ROPE)
	for x: float in [-3.35, -1.6, 0.0, 1.6, 3.35]:
		box(Vector3(x,0.36,2.43), Vector3(0.115,0.86,0.115), bark)
	box(Vector3(0,0.73,2.43), Vector3(6.94,0.1,0.14), oak)
	solid(Vector3(0,0.35,2.43), Vector3(6.9,0.75,0.14))
	for i: int in 20:
		box(Vector3(-2.87 + i * 0.29,1.41,-1.72), Vector3(0.285,2.82,0.13),
				bark if i % 4 == 0 else oak)
	solid(Vector3(-0.14,1.41,-1.72), Vector3(5.85,2.82,0.13))
	for y: float in [0.16, 2.5]:
		box(Vector3(-0.14,y,-1.61), Vector3(5.9,0.12,0.1), bark)


# Each strake follows the narrowing bow and the raised keel of an upturned boat.
func _hull_point(u: float, theta: float) -> Vector3:
	var width: float = 2.64 * (1.0 - 0.36 * pow(u, 2) - 0.63 * pow(maxf(0, u), 4))
	return Vector3(u * 4.64, 2.78 + 0.38 * u * u + 1.15 * sin(theta) * width / 2.64,
			-0.21 + width * cos(theta))


func _fallback_roof() -> void:
	for course: int in 18:
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j: int in 28:
			for corner: int in [0, 1, 2, 1, 3, 2]:
				var u: float = (j + corner % 2) / 14.0 - 1.0
				var angle: float = PI * (course + (corner >> 1)) / 18.0
				var point: Vector3 = _hull_point(u, angle)
				surface.add_vertex(point)
		surface.generate_normals()
		var band: int = mini(course, 17 - course)
		var paint: Material = sea if band == 1 else (faded if band == 0 or band == 2 else WOOD)
		piece(Vector3.ZERO, surface.commit(), paint)
	for theta: float in [0.0, PI / 2, PI]:
		for j: int in 14:
			rod(_hull_point(j / 7.0 - 1, theta), _hull_point((j+1) / 7.0 - 1, theta), 0.069, bark)
	ring(Vector3(4.54,2.97,-0.2),0.16,0.036,brass).rotation.x = PI / 2
	# Curved rubbing strakes, copper fastenings and the towing ring.
	for angle: float in [PI / 18, PI / 6, PI * 5 / 6, PI * 17 / 18]:
		for j: int in 14:
			var first: Vector3 = _hull_point(j / 7.0 - 1, angle)
			var next: Vector3 = _hull_point((j+1) / 7.0 - 1, angle)
			rod(first, next, 0.024, bark)
			var face: Vector3 = Vector3(0, sin(angle), cos(angle))
			rod(first, first + face * 0.038, 0.019, brass)


func _roof() -> void:
	const HULL := "res://assets/third_party/meshy/rowboat_hull/model/model.glb"
	if ResourceLoader.exists(HULL):
		var hull: ThirdPartyModel = ThirdPartyModel.new()
		hull.path = HULL
		hull.fit_size = Vector3(10.2, 1.68, 5.38)
		hull.stretch = true
		hull.rotation.x = PI
		hull.position = Vector3(-0.16, 3.85, -0.21)
		add_child(hull)
	else:
		_fallback_roof()
	for x: float in [-2.88,2.65]:
		box(Vector3(x,2.72,-0.2),Vector3(0.19,0.2,4.25),bark)
		for side: float in [-1,1]:
			rod(Vector3(x,1.91,1.26),Vector3(x+side*0.8,2.73,1.26),0.076,oak)
	box(Vector3(-0.1,2.69,1.26),Vector3(7.1,0.17,0.18),bark)
	box(Vector3(-3.42,2.56,-0.22),Vector3(2.24,0.06,3.78),red).rotation.z = 0.41
	box(Vector3(-3.58,2.53,0.72),Vector3(0.62,0.05,0.77),oak).rotation.z = 0.41
	rod(Vector3(-4.45,2.12,-2),Vector3(-4.45,2.12,1.6),0.052,bark)
	var orange: StandardMaterial3D = colour("f45c23",1.8)
	for i: int in 5:
		var at: Vector3 = Vector3((i-2) * 0.82, 2.24 + 0.04 * (i-2)*(i-2), 1.36)
		lamp(at, glow if i%2 == 0 else orange)
		rod(at,Vector3(at.x,2.68,at.z),0.014,ROPE)
	light_at(Vector3(0,2.16,1.12),1.8,4.5).name = "porch_light"


func _furnish(shelter: Node3D) -> void:
	for label: String in ["Board", "IslandDrawings", "TreasureTin", "TinStand", "CupNeat",
			"CupChipped","Crate","OurFlag","HeightMarks","StringAndTin"]:
		var relic: Node3D = shelter.get_node(label).duplicate() as Node3D
		add_child(relic)
		match label:
			"OurFlag":
				relic.position = Vector3(3.17,1.92,1.38)
				rod(Vector3(2.65,2.27,1.38),Vector3(3.85,2.27,1.38),0.038,oak)
			"HeightMarks":
				relic.position = Vector3(-2.88,0.9,1.37)
			"TreasureTin", "TinStand":
				relic.position += Vector3(3.1,0.72,-1.0)
			"Board", "IslandDrawings":
				relic.position.x += 0.14
			"Crate", "CupNeat", "CupChipped":
				relic.position += Vector3(1.63,0,-1.93)
			"StringAndTin":
				relic.position = Vector3(-3.28,0.43,2.38)
	for x: float in [-0.37,0.56]:
		box(Vector3(x,1.35,-1.53),Vector3(0.79,0.69,0.018),CHART).rotation.z = x*0.21
	for x: float in [-2.06,-0.97]:
		var cloth: Material = red if x > -2 else sea
		box(Vector3(x,0.079,-0.69),Vector3(1.01,0.15,1.72),cloth)
		rod(Vector3(x-0.48,0.29,-1.22),Vector3(x+0.48,0.29,-1.22),0.21,cloth)
		for offset: float in [-0.3,0.3]:
			ring(Vector3(x+offset,0.29,-1.22),0.21,0.019,ROPE).rotation.z = PI / 2
	var port: Vector3 = Vector3(-2,1.48,-1.54)
	rod(port,port+Vector3.BACK*0.05,0.41,glow)
	ring(port,0.43,0.068,brass).rotation.x = PI / 2
	for dir: Vector3 in [Vector3.UP,Vector3.RIGHT]:
		rod(port-dir*0.4+Vector3.BACK*0.06,port+dir*0.4+Vector3.BACK*0.06,0.026,bark)
	light_at(port+Vector3.BACK*0.32,1.15,2.9)
	for y: float in [0.73,1.48]:
		box(Vector3(1.94,y,-1.39), Vector3(1.53,0.08,0.52),oak)
	for i: int in 3:
		spot("shelf_%d" % (i+1), Vector3(1.45+i*0.49,1.53,-1.36))
	for x: float in [0.16,1.98]:
		rod(Vector3(x,0.4,-0.47),Vector3(x,0.49,-0.47),0.26,oak)
		for a: float in [0.0,2.094,4.188]:
			var offset: Vector3 = Vector3(sin(a),0,cos(a))*0.16
			rod(Vector3(x,0,-0.47)+offset*1.35,Vector3(x,0.41,-0.47)+offset,0.04,bark)
	# Two tiny charts in the twins' own colours.
	for x: float in [-0.37,0.56]:
		for i: int in 3:
			var island: Vector3 = Vector3(x-0.21+i*0.19,1.33+sin(x*4+i)*0.12,-1.492)
			rod(island,island+Vector3.BACK*0.012,0.054+i*0.017,sea)
	spot("window", port + Vector3.BACK * 0.16)
	spot("draught", port + Vector3.DOWN * 0.45)
	spot("bed",Vector3(-1.45,0.04,0.53))
	spot("seat",Vector3(0.16,0.49,-0.47))
	spot("roof_drip",Vector3(1.18,2.61,-0.92))
	spot("arrival",Vector3(-2.26,0.03,0.62))


func _outside() -> void:
	box(Vector3(-3.38,0.81,-1.08),Vector3(1.38,0.13,0.82),oak)
	for x: float in [-3.96,-2.84]:
		for z: float in [-1.38,-0.83]:
			box(Vector3(x,0.13,z),Vector3(0.12,1.31,0.12),bark)
	solid(Vector3(-3.38,0.42,-1.08),Vector3(1.38,0.84,0.82))
	ring(Vector3(-3.5,0.91,-1.2),0.18,0.04,ROPE)
	ring(Vector3(-3.5,0.98,-1.2),0.18,0.04,ROPE)
	var braces: Array[Vector3] = [Vector3(-3.32,-1.3,2.26), Vector3(3.32,-1.3,2.26)]
	for foot: Vector3 in braces:
		rod(foot, Vector3(foot.x*0.64,-0.18,2.26),0.081,bark)
	var ground: StandardMaterial3D = colour("523622")
	for x: float in [-0.9,0.9]:
		var base: Vector3 = Vector3(x,0.06,2.07)
		box(base,Vector3(1.49,0.11,0.46),ground)
		for side: float in [-1.0,1.0]:
			box(base+Vector3.BACK*side*0.24,Vector3(1.59,0.26,0.055),oak)
			box(base+Vector3.RIGHT*side*0.754,Vector3(0.065,0.26,0.48),bark)
	spot("plot",Vector3(0,0.13,2.07))
	spot("stove",Vector3(2.87,0,-0.78))
	var cask: Vector3 = Vector3(-2.56,0,-1.15)
	rod(cask,cask+Vector3.UP*0.78,0.26,oak)
	for y: float in [0.08,0.64,0.79]:
		ring(cask+Vector3.UP*y,0.26,0.023,bark)
	rod(cask+Vector3.UP*0.78,cask+Vector3.UP*0.79,0.23,sea)
	spot("water_butt",cask+Vector3.UP*0.8)
