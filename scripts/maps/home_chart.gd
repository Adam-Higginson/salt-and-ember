class_name HomeChart
extends RefCounted
## Snapshot the loaded island on opening. Red stores elevation, green the
## walked paths and blue the stream. The reveal is a separate coat of ink.

const SIDE: int = HomeExploration.SIDE
const PLACES: Dictionary[String, String] = {
	"JettyCottage": "Jetty Cottage",
	"Cottage2": "Garden Cottage",
	"Cottage3": "Net-mender’s",
	"Cottage4": "Ada’s Porch",
	"Cottage5": "The Store",
	"Cottage6": "Ridge Cottage",
	"Jetty": "Jetty",
	"Mooring": "Great Chain",
}

var relief: Image
var wash: Image
var places: Dictionary[String, Vector2] = {}
var trees: PackedVector2Array = PackedVector2Array()
var position: Vector2
var heading: float


func _init(walk: HomeWalk, exploration: HomeExploration) -> void:
	position = HomeExploration.point(walk.player.global_position)
	var aim: Vector3 = walk.player.facing
	heading = Vector2(aim.x, aim.z).angle() + PI / 2.0
	wash = exploration.wash()
	relief = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var island: Node = walk.get_node_or_null(^"../Island")
	if island == null:
		return
	_paint_ground(island.get_node_or_null(^"Terrain") as Terrain3D)
	for path: PathLine in IslandPaths.lines(walk.get_tree()):
		for at: Vector3 in path.points:
			_stamp(HomeExploration.point(at), false)
	for node: Node in walk.get_tree().get_nodes_in_group(IslandStream.GROUP):
		if node is IslandStream:
			for at: Vector2 in (node as IslandStream).course():
				_stamp(at - Vector2(HomeExploration.ORIGIN), true)
	for id: String in PLACES:
		var place: Node3D = island.get_node_or_null(NodePath(id)) as Node3D
		if place != null and _known(place):
			places[PLACES[id]] = HomeExploration.point(place.global_position)
	var grove: Node = island.get_node_or_null(^"Objects/Trees")
	if grove != null:
		for tree: Node in grove.get_children():
			if tree is Node3D and _known(tree as Node3D):
				trees.append(HomeExploration.point((tree as Node3D).global_position))


func _known(node: Node3D) -> bool:
	var cell: Vector2i = Vector2i(HomeExploration.point(node.global_position).round())
	return Rect2i(0, 0, SIDE, SIDE).has_point(cell) and wash.get_pixelv(cell).r > 0.6


func _paint_ground(terrain: Terrain3D) -> void:
	if terrain == null or terrain.data == null:
		return
	for y: int in SIDE:
		for x: int in SIDE:
			if wash.get_pixel(x, y).r == 0.0:
				continue
			var at: Vector2i = HomeExploration.ORIGIN + Vector2i(x, y)
			var height: float = GroundSnap.height_at(terrain, at.x, at.y)
			if is_finite(height):
				relief.set_pixel(x, y, Color(clampf((height + 4.0) / 50.0, 0, 1), 0, 0))


func _stamp(at: Vector2, water: bool) -> void:
	var centre: Vector2i = Vector2i(at.round())
	for y: int in range(centre.y - 1, centre.y + 2):
		for x: int in range(centre.x - 1, centre.x + 2):
			if not Rect2i(0, 0, SIDE, SIDE).has_point(Vector2i(x, y)):
				continue
			var strength: float = 1.0 - 0.7 * at.distance_to(Vector2(x, y))
			var pixel: Color = relief.get_pixel(x, y)
			if water:
				pixel.b = maxf(pixel.b, strength)
			else:
				pixel.g = maxf(pixel.g, strength)
			relief.set_pixel(x, y, pixel)
