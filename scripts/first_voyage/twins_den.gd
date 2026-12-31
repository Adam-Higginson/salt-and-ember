extends "res://scripts/first_voyage/bay_joinery.gd"
## The old den remains the anchor for story references. Everything here belongs to First Voyage.
const Crockery = preload("res://scripts/first_voyage/den_crockery.gd")
const Nest = preload("res://scripts/first_voyage/crows_nest.gd")
const FRAME := "res://assets/third_party/tripo/bay_hut/model.glb"
## The middle of the deck, on the headland (18.5 right of the painter, 60 ahead).
const CENTRE: Vector3 = Vector3(-55.21, 15.35, 115.8)
## The hut's model, front to back, tall and wide, and how high its boards are off the ground.
const SIZE: Vector3 = Vector3(4.6, 4.3, 7.0)
const DECK: float = 0.724
const TREAD := "res://assets/third_party/tripo/stair_step/stair_step_light.fbx"
const BEAM := "res://assets/third_party/tripo/ceiling_beam/ceiling_beam_light.fbx"
const BUTT := Vector3(-2.18, -0.012, -0.84)
## The posts along the front of the deck (across, out), and the stones they stand on.
const POSTS: Array[Vector2] = [
	Vector2(-2.63, 1.6), Vector2(-1.02, 1.9), Vector2(1.0, 2.0), Vector2(2.75, 1.95)]
const FOOTING: String = "res://assets/third_party/tripo/bay_stone_step/model.glb"
const FOOTING_TINT: Color = Color(0.78, 0.84, 0.92)
const TABLE: Vector3 = Vector3(1.98, -0.012, 0.34)
const ENTRY: Vector3 = Vector3(-57.57, 14.6, 111.53)

var nest: Nest
var _terrain: Terrain3D


func setup(world: HomeWaters) -> void:
	name = "TwinsDen"
	_terrain = world.get_node("Island/Terrain") as Terrain3D
	global_transform = Transform3D(Basis(Vector3.UP, BayFrame.FACING), CENTRE)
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
	_lanterns()
	_furnish(old.get_node("Shelter") as Node3D)
	_outside()
	nest = Nest.new()
	add_child(nest)
	nest.observer = world.walk.player
	nest.build()


func _deck() -> void:
	var hut: ThirdPartyModel = art(FRAME, Vector3(0, -DECK, 0), SIZE, -PI / 2)
	# Level the painted deck with the walking plane. The imported planks fall
	# by roughly 5 cm per metre towards the stairs.
	hut.rotate(Vector3.RIGHT, -0.05)
	solid(Vector3(0, -0.14, 0), Vector3(SIZE.z * 0.94, 0.28, SIZE.x * 0.94))
	if hut.model != null:
		for part: Node in hut.model.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).create_trimesh_collision()
	else:
		box(Vector3(0, -0.1, 0), Vector3(SIZE.z, 0.2, SIZE.x), oak)
		solid(Vector3(0, 1.3, -1.9), Vector3(5.6, 2.6, 0.16))
		_fallback_roof()
	# Broad steps in the gap in the rail, as many as it takes to reach the hill.
	# Flare the outside edge towards the bend so both twins can step onto
	# the stair from the diagonal path without meeting the side of the ramp.
	var centre: float = -1.67
	var width: float = 2.34
	var foot: float = SIZE.x * 0.5 + 0.18
	var count: int = 3
	while count < 7 and -0.22 - count * 0.24 > _ground(Vector3(-1.15, 0, foot + count * 0.3)) + 0.08:
		count += 1
	for i: int in count:
		var step := Vector3(centre, -0.16 - i * 0.24, foot + i * 0.3)
		var plank: ThirdPartyModel = art(TREAD, step - Vector3.UP * 0.189,
				Vector3(0.405, 0.189, width), PI * 0.5 if i % 2 else -PI * 0.5,
				Color("f1cfaf") if i % 2 else Color("ffdfba"))
		if not plank.model:
			box(step - Vector3.UP * 0.08, Vector3(width, 0.16, 0.4), oak)
		for side: float in [-0.94, 0.94]:
			var peg: Vector3 = step + Vector3(side, 0, -0.045)
			rod(peg - Vector3.UP * 0.045, peg - Vector3.UP * 0.012, 0.025, bark)
	var run: float = 1.62 + (count - 3) * 0.38
	var down: Vector3 = Vector3(0, -sin(0.66), cos(0.66))
	solid(Vector3(centre, -0.02, foot - 0.2) + down * run * 0.5, Vector3(width, 0.14, run),
			Vector3(0.66, 0, 0))
	for side: float in [-0.94, 0.94]:
		var start := Vector3(centre + side, -0.301, foot - 0.22)
		var beam: ThirdPartyModel = art(BEAM, start + down * run * 0.5,
				Vector3(run, 0.22, 0.18), 0, Color("ddb18e"))
		beam.basis = Basis(Vector3.RIGHT, 0.66) * Basis(Vector3.UP, -PI / 2.0)
		if not beam.model:
			box(beam.position, Vector3(0.18, 0.22, run), bark).rotation.x = 0.66
		var brace: Vector3 = start + down * (run * 0.46)
		var bed: float = _ground(brace)
		if bed < brace.y:
			art(BEAM, Vector3(brace.x, (bed + brace.y) * 0.5, brace.z),
					Vector3(brace.y - bed + 0.18, 0.16, 0.18), 0).rotation.z = PI * 0.5
	# The hill falls away under the front of the deck, so each post stands on a stone.
	for post: Vector2 in POSTS:
		var ground: float = _ground(Vector3(post.x, 0, post.y))
		var top: float = -DECK + 0.31
		if top - ground > 0.1:
			art(FOOTING, Vector3(post.x, ground - 0.3, post.y),
					Vector3(0.94, top - ground + 0.3, 1.08), post.x * 0.4, FOOTING_TINT)


# How high the hill is under a spot, from here.
func _ground(at: Vector3) -> float:
	var there: Vector3 = to_global(at)
	return GroundSnap.height_at(_terrain, there.x, there.z) - global_position.y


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


func _lanterns() -> void:
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://shaders/den_paper.gdshader")
	for i: int in 5:
		var at: Vector3 = Vector3((i - 2) * 0.78, 1.86 + 0.03 * (i - 2) * (i - 2), 1.0)
		var lantern := ThirdPartyModel.new()
		lantern.path = "res://assets/third_party/tripo/bay_lamp/model.glb"
		lantern.surface = paper
		lantern.fit_size = Vector3(0.44, 0.52, 0.44)
		lantern.tint = Color("ffb04a") if i % 2 == 0 else Color("ff6326")
		lantern.position = at - Vector3.UP * 0.19
		add_child(lantern)
		if not lantern.model:
			lamp(at, glow)
		rod(at + Vector3.UP * 0.13, Vector3(at.x, 2.5, at.z), 0.014, ROPE)
	light_at(Vector3(0, 1.7, 0.7), 1.7, 5.0).name = "porch_light"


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
	flag.position = Vector3(0.5, 1.75, -1.5)
	# A shared hideout before the twins have brought anything home.
	_prop("res://assets/third_party/tripo/blanket_stack/blanket_stack_light.fbx",
			Vector3(-1.35, -0.018, -0.93), Vector3(0.78, 0.29, 0.54), -0.16)
	var shelf: Node3D = preload("res://scenes/prototype/dressing/keepsake_shelf.tscn").instantiate() as Node3D
	shelf.position = Vector3(1.76, 1.135, -1.49)
	add_child(shelf)
	_prop("res://assets/third_party/tripo/wooden_bird/wooden_bird.fbx",
			Vector3(-0.87, -0.008, -0.8), Vector3(0.25, 0.29, 0.19), -0.61)
	# Reuse the twins' keepsakes without bringing the campaign interaction into the voyage.
	var tin: ThirdPartyModel = _prop(
			"res://assets/third_party/tripo/sea_chest_tripo/sea_chest_tripo_light.fbx",
			Vector3(-0.35, -0.01, -1.03), Vector3(0.55, 0.36, 0.39), -0.15)
	tin.name = "TreasureTin"
	var mug: Node3D
	if ResourceLoader.exists(Crockery.CUP):
		mug = Crockery.mug()
		mug.position = Vector3(0.83, 0.075, -0.82)
	else:
		mug = shelter.get_node("CupNeat").duplicate() as Node3D
		if mug is MeshInstance3D:
			(mug as MeshInstance3D).material_override = sea
		mug.position = Vector3(0.83, 0.053, -0.82)
	mug.name = "CupNeat"
	add_child(mug)
	if ResourceLoader.exists(Crockery.PAIL):
		var pail: Node3D = Crockery.bucket()
		pail.name = "RainPail"
		add_child(pail)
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
	spot("bed", Vector3(-1.35, 0.04, -0.55))
	spot("seat",Vector3(0.52,0.49,-0.16))
	spot("roof_drip",Vector3(1.18, 2.5, -0.92))
	spot("arrival",Vector3(-2.26,0.03,0.62))


func _outside() -> void:
	_prop("res://assets/third_party/meshy/barrel/model/model.glb",
			BUTT, Vector3(0.65, 0.82, 0.65))
	_prop("res://assets/third_party/meshy/deck_rope_coil/model/model.glb",
			Vector3(-2.31, -0.025, 1.13), Vector3(0.55, 0.12, 0.46))
	_prop("res://assets/third_party/meshy/yarn_basket/model/model.glb",
			Vector3(-2.22, -0.015, -0.16), Vector3(0.52, 0.47, 0.55))
	spot("plot",Vector3(0,0.13,2.07))
	spot("stove",Vector3(2.87,0,-0.78))
	spot("water_butt", BUTT + Vector3.UP * 0.82)
