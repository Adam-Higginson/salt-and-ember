extends "res://scripts/first_voyage/bay_joinery.gd"
## A way down the hive bluff and the twins' sign where the home path forks.
## The village walkers still use the long way around the mill.

const Bay = preload("res://scripts/first_voyage/west_bay.gd")
const HomeShelf = preload("res://scripts/first_voyage/home_shelf/home_shelf.gd")
## Broad shelves close enough to step off without jumping. The last one breaks the stream.
const SHELVES: Array[Vector3] = [
	Vector3(-14.95, 33.3, 58.95), Vector3(-16.0, 31.55, 57.85),
	Vector3(-16.95, 29.7, 56.65), Vector3(-18.15, 27.95, 55.9),
	Vector3(-19.25, 26.38, 55.45)]


## A rabbit on the verge of the woodland path, with cover on the uphill side of the fork.
class ForkWildlife extends "res://scripts/first_voyage/bay_wildlife.gd":
	func setup(player: Player3D, terrain: Terrain3D) -> void:
		_player = player
		_terrain = terrain
		_rabbit(Vector4(7.35, 54.5, 11.65, 55.8), RABBITS.size())


func setup(world: ReefWaters, home: HomeShelf) -> void:
	name = "TwinsTrail"
	var terrain: Terrain3D = world.get_node(^"Island/Terrain") as Terrain3D
	# Clear the diagonal from the mill corner to the bridge.
	var pots: Node3D = world.get_node(^"Island/Objects/Props/Pots5R") as Node3D
	pots.position += Vector3(1.38, 0.0, 0.92)
	for i: int in SHELVES.size():
		_shelf(terrain, i)
	# Keep the existing find, so its glow goes away with it on pickup and on load.
	var amber: HomeShelf.Finds.Source = home.finds.source("amber")
	amber.at = SHELVES[-1] + Vector3.UP * 0.035
	amber.shown.global_position = amber.at
	amber.shown.scale = Vector3.ONE * 1.35
	var gleam: OmniLight3D = OmniLight3D.new()
	gleam.light_color = Color("ffb641")
	gleam.light_energy = 1.3
	gleam.omni_range = 1.05
	gleam.position.y = 0.16
	amber.shown.add_child(gleam)
	_sign(terrain, BayFrame.spot(9.15, 52.9), 1.74)
	# Give the garden a clear exit even when the twins arrive from the stream.
	_gateway(terrain, Vector2(-22.4, 60.3), Vector2(0.78, 0.63))
	_gateway(terrain, BayFrame.spot(11.6, 54.15), BayFrame.AHEAD)
	_sign(terrain, Vector2(-25.8, 62.15), -0.7)
	var fork: ForkWildlife = ForkWildlife.new()
	add_child(fork)
	fork.setup(world.walk.player, terrain)


func _shelf(terrain: Terrain3D, index: int) -> void:
	var top: Vector3 = SHELVES[index]
	var yaw: float = -0.84 + 0.14 * sin(index * 2.7)
	var width: float = 2.4 if index < SHELVES.size() - 1 else 1.35
	var tread: float = 1.85 if index < SHELVES.size() - 1 else 1.22
	var deep: float = 0.55
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var edge: Vector3 = top + Basis(Vector3.UP, yaw) * Vector3(
					x * tread * 0.45, 0, z * width * 0.45)
			deep = maxf(deep, top.y - GroundSnap.height_at(terrain, edge.x, edge.z) + 0.2)
	# A low lip of flat stone over a mossy outcrop. Keep the treads shallow even where
	# the ground drops sharply beneath one end.
	var foot: Vector3 = top - Vector3.UP * deep
	if deep > 0.65:
		var crag: ThirdPartyModel = art(Bay.Planting.BOULDERS[index % 4], foot,
				Vector3(tread * 1.15, deep - 0.15, width * 1.14), yaw)
		if crag.model != null:
			var slate: ShaderMaterial = ShaderMaterial.new()
			slate.shader = Bay.Planting.PAINTED_SLATE
			slate.set_shader_parameter(&"mossy", 0.65)
			for part: Node in crag.model.find_children("*", "MeshInstance3D", true, false):
				(part as MeshInstance3D).material_override = slate
	var cap: ThirdPartyModel = art(Bay.STONE_STEP, top - Vector3.UP * 0.45,
			Vector3(tread, 0.5, width), yaw, Color(0.54, 0.62, 0.64))
	if cap.model == null:
		box(top - Vector3.UP * 0.22, Vector3(tread, 0.44, width), STONE).rotation.y = yaw
	solid(top - Vector3.UP * deep * 0.5, Vector3(tread * 0.9, deep, width * 0.88),
			Vector3.UP * yaw)


func _sign(terrain: Terrain3D, xy: Vector2, yaw: float) -> void:
	# Face the approach. The painted end points downhill towards the bridge.
	var foot: Vector3 = Vector3(xy.x, GroundSnap.height_at(terrain, xy.x, xy.y), xy.y)
	var post: Vector3 = foot + Vector3.UP * 1.45
	rod(foot - Vector3.UP * 0.4, post + Vector3.UP * 0.46, 0.085, oak)
	var along: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var front: Vector3 = Vector3.BACK.rotated(Vector3.UP, yaw)
	var centre: Vector3 = post + front * 0.12
	box(centre, Vector3(1.29, 0.67, 0.09), bark).rotation.y = yaw
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_texture = Bay.BAY_FLAG
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var emblem: QuadMesh = QuadMesh.new()
	emblem.size = Vector2(1.0, 0.63)
	piece(centre + front * 0.049 - along * 0.11, emblem, paint).rotation.y = yaw
	for side: int in [-1, 1]:
		rod(centre + along * 0.41 + front * 0.052 + Vector3.UP * side * 0.17,
				centre + along * 0.59 + front * 0.052, 0.027, faded)


# A bit of the porch seen from either side of the path. The rope sags between
# the two knots, with the lights just high enough to walk under.
func _gateway(terrain: Terrain3D, at: Vector2, across: Vector2) -> void:
	var mid: Vector3 = Vector3(at.x, GroundSnap.height_at(terrain, at.x, at.y), at.y)
	var axis: Vector3 = Vector3(across.x, 0, across.y).normalized()
	var top: Vector3 = mid + Vector3.UP * 3.64
	var paper := ShaderMaterial.new()
	paper.shader = preload("res://shaders/den_paper.gdshader")
	for side: int in [-1, 1]:
		var end: Vector3 = top + axis * side * 1.68
		var foot: Vector3 = Vector3(end.x, GroundSnap.height_at(terrain, end.x, end.z), end.z)
		rod(foot - Vector3.UP * 0.25, end + Vector3.UP * 0.22, 0.087, oak)
		for turn: int in range(-2, 3):
			var knot: Vector3 = end + Vector3.UP * turn * 0.044
			rod(knot, knot + Vector3.UP * 0.041, 0.108, ROPE)
		var tie: Vector3 = top + axis * side * 0.54 - Vector3.UP * 0.35
		rod(end, tie, 0.028, ROPE)
		rod(tie, top - Vector3.UP * 0.39, 0.028, ROPE)
		var hook: Vector3 = tie - Vector3.UP * (0.31 + side * 0.09)
		rod(tie, hook, 0.019, ROPE)
		var lantern := ThirdPartyModel.new()
		lantern.path = "res://assets/third_party/tripo/bay_lamp/model.glb"
		lantern.surface = paper
		lantern.fit_size = Vector3(0.57, 0.68, 0.57)
		lantern.tint = Color("ffb04a") if side < 0 else Color("ff6326")
		lantern.position = hook - Vector3.UP * 0.34
		add_child(lantern)
		if not lantern.model:
			lamp(lantern.position, glow)
	light_at(mid + Vector3.UP * 2.15, 1.9, 4.5)
