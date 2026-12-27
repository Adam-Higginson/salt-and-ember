extends "res://scripts/first_voyage/bay_joinery.gd"
## The old den remains the anchor for story references. Everything here belongs to First Voyage.
const FRAME := "res://assets/third_party/tripo/bay_hideout/model.glb"
const CENTRE: Vector3 = Vector3(-39.0, 22.04, 78.4)
const TABLE: Vector3 = Vector3(2.47, 0, 1.96)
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
	_deck(world.walk.player)
	_roof()
	_furnish(old.get_node("Shelter") as Node3D)
	_outside()


func _deck(player: Node3D) -> void:
	var base: ThirdPartyModel = _prop("res://assets/third_party/tripo/bay_platform/model.glb",
			Vector3(0, -3.18, 0.2), Vector3(7.08, 3.08, 5.02), PI)
	if not base.model or not ResourceLoader.exists("res://assets/third_party/tripo/bay_panel/model.glb"):
		box(Vector3(0, -0.1, 0.2), Vector3(7, 0.2, 4.62), oak)
	solid(Vector3(0, -0.14, 0.2), Vector3(7, 0.28, 4.62))
	var panel_path: String = "res://assets/third_party/tripo/bay_panel/model.glb"
	if ResourceLoader.exists(panel_path):
		for row: int in 3:
			for col: int in 4:
				var panel := ThirdPartyModel.new()
				panel.path = panel_path
				panel.stretch = true
				panel.fit_size = Vector3(0.32, 1.78, 1.56)
				panel.rotation.z = -PI / 2
				panel.position = Vector3(-3.52 + col * 1.76, -0.143, -1.34 + row * 1.54)
				panel.tint = Color("abaaa2") if (row + col) % 3 else Color("9b978a")
				add_child(panel)
	for side: float in [-1.0, 1.0]:
		_prop("res://assets/third_party/tripo/stair_step/stair_step_light.fbx",
				Vector3(side * 1.75, -0.35, 2.42), Vector3(0.23, 0.35, 3.52), PI / 2)
		rod(Vector3(3.1 * side, -1.46, 2.21), Vector3(2.07 * side, -0.18, 2.21), 0.117, bark)
	for side: float in [-1.0, 1.0]:
		# Matched ramps under the stair treads for a continuous walk in either direction.
		for i: int in 5:
			var x: float = side * (3.68 + 0.36 * i)
			var at := Vector3(x, -0.37 - i * 0.16, 0.48)
			var step: ThirdPartyModel = _prop("res://assets/third_party/tripo/stair_step/stair_step_light.fbx",
					at, Vector3(0.39, 0.32, 1.98))
			if not step.model:
				box(at, Vector3(0.36, 0.18, 2.08), oak)
		for z: float in [-0.42, 1.36]:
			rod(Vector3(3.3 * side, -0.22, z), Vector3(5.36 * side, -1.05, z), 0.11, bark)
		solid(Vector3(side * 4.4, -0.49, 0.48), Vector3(2.12, 0.18, 2.1),
				Vector3(0, 0, -side * 0.418))
	var frame := ThirdPartyModel.new()
	frame.path = FRAME
	frame.fit_size = Vector3(5.57, 3.52, 4.51)
	frame.stretch = true
	frame.rotation.y = PI
	frame.position = Vector3(-0.11, -0.6, -0.13)
	add_child(frame)
	for x: float in [-2.46, 2.23]:
		for z: float in [-1.93, 1.69]:
			var foot := Vector3(x, 0, z)
			if not frame.model:
				rod(foot, foot + Vector3.UP * 2.96, 0.115, bark)
			solid(foot + Vector3.UP * 1.38, Vector3(0.22,2.76,0.22))
	if not frame.model:
		for i: int in 20:
			box(Vector3(-2.87 + i * 0.29,1.41,-1.72), Vector3(0.285,2.82,0.13),
					bark if i % 4 == 0 else oak)
	solid(Vector3(-0.14,1.41,-1.58), Vector3(5.85,2.82,0.13))
	var previous: Vector3
	for x: float in [-3.35, -1.6, 0.0, 1.6, 3.35]:
		var top := Vector3(x, 0.88 + 0.035 * cos(x * 2.0), 2.31)
		var post: Node3D = preload("res://scenes/prototype/dressing/newel_post.tscn").instantiate() as Node3D
		post.position = top - Vector3.UP * 1.15
		post.rotation.y = 0.08 * sin(3.0 * x)
		add_child(post)
		for i: int in 4:
			var binding: MeshInstance3D = ring(top - Vector3.UP * (0.18 + i * 0.035),
					0.104, 0.021, ROPE)
			binding.rotation.z = 0.08 * cos(x + i)
		if previous != Vector3.ZERO:
			var rope := preload("res://scripts/first_voyage/rail_rope.gd").new()
			add_child(rope)
			rope.hang(previous - Vector3.UP * 0.22, top - Vector3.UP * 0.22, player)
		previous = top
	solid(Vector3(0,0.35,2.31), Vector3(6.9,0.75,0.14))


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
	rod(Vector3(-3,2.73,1.26), Vector3(3,2.73,1.26), 0.085, bark)
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://shaders/den_paper.gdshader")
	for i: int in 5:
		var at: Vector3 = Vector3((i-2) * 0.82, 2.01 + 0.021 * (i-2)*(i-2), 2.21)
		var lantern := ThirdPartyModel.new()
		lantern.path = "res://assets/third_party/tripo/bay_lamp/model.glb"
		lantern.surface = paper
		lantern.fit_size = Vector3(0.34, 0.466, 0.34)
		lantern.tint = Color("ffb04a") if i % 2 == 0 else Color("ff6326")
		lantern.position = at - Vector3.UP * 0.19
		add_child(lantern)
		if not lantern.model:
			lamp(at, glow)
		rod(at + Vector3.UP * 0.13,Vector3(at.x,2.55,at.z),0.014,ROPE)
	light_at(Vector3(0,2.16,1.12),1.8,4.5).name = "porch_light"


func _prop(file: String, at: Vector3, size: Vector3, yaw: float = 0) -> ThirdPartyModel:
	var prop := ThirdPartyModel.new()
	prop.path = file
	prop.position = at
	prop.fit_size = size
	prop.rotation.y = yaw
	prop.stretch = true
	add_child(prop)
	return prop


func _furnish(shelter: Node3D) -> void:
	var flag: Node3D = shelter.get_node("OurFlag").duplicate() as Node3D
	add_child(flag)
	flag.position = Vector3(3.17,1.92,1.38)
	rod(Vector3(2.65,2.27,1.38),Vector3(3.85,2.27,1.38),0.038,oak)
	# A shared hideout before the twins have brought anything home.
	_prop("res://assets/third_party/tripo/blanket_stack/blanket_stack_light.fbx",
			Vector3(-1.87, 0.02, -0.88), Vector3(0.78, 0.29, 0.54), -0.16)
	var shelf: Node3D = preload("res://scenes/prototype/dressing/keepsake_shelf.tscn").instantiate() as Node3D
	shelf.position = Vector3(1.76, 1.135, -1.49)
	add_child(shelf)
	_prop("res://assets/third_party/tripo/wooden_bird/wooden_bird.fbx",
			Vector3(-1.24, 0.03, -0.78), Vector3(0.25, 0.29, 0.19), -0.61)
	# Reuse the twins' keepsakes without bringing the campaign interaction into the voyage.
	var tin := Node3D.new()
	tin.name = "TreasureTin"
	add_child(tin)
	tin.position = Vector3(-0.43, 0.32, -1.12)
	for child: Node in shelter.get_node("TreasureTin").get_children():
		if child is MeshInstance3D:
			tin.add_child(child.duplicate())
	var mug: Node3D = shelter.get_node("CupNeat").duplicate() as Node3D
	add_child(mug)
	mug.position = Vector3(0.83, 0.08, -0.82)
	var port: Vector3 = Vector3(-1.34,1.38,-1.48)
	rod(port,port+Vector3.BACK*0.05,0.41,glow)
	ring(port,0.43,0.068,brass).rotation.x = PI / 2
	for dir: Vector3 in [Vector3.UP,Vector3.RIGHT]:
		rod(port-dir*0.4+Vector3.BACK*0.06,port+dir*0.4+Vector3.BACK*0.06,0.026,bark)
	light_at(port+Vector3.BACK*0.32,1.15,2.9)
	for i: int in 3:
		spot("shelf_%d" % (i+1), Vector3(1.43 + i * 0.33, 1.39, -1.49))
	spot("window", port + Vector3.BACK * 0.16)
	spot("draught", port + Vector3.DOWN * 0.45)
	spot("bed", Vector3(-1.87, 0.04, -0.55))
	spot("seat",Vector3(0.52,0.49,-0.16))
	spot("roof_drip",Vector3(1.18, 2.5, -0.92))
	spot("arrival",Vector3(-2.26,0.03,0.62))


func _outside() -> void:
	_prop("res://assets/third_party/meshy/barrel/model/model.glb",
			Vector3(-3.08, -0.03, -1.15), Vector3(0.72, 0.93, 0.72))
	_prop("res://assets/third_party/meshy/deck_rope_coil/model/model.glb",
			Vector3(-2.85, 0, 1.83), Vector3(0.84, 0.16, 0.69))
	_prop("res://assets/third_party/meshy/yarn_basket/model/model.glb",
			Vector3(-3.09, 0, -0.32), Vector3(0.52, 0.47, 0.55))
	spot("plot",Vector3(0,0.13,2.07))
	spot("stove",Vector3(2.87,0,-0.78))
	spot("water_butt", Vector3(-3.08, 0.9, -1.15))
