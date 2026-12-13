class_name HomeChart
extends RefCounted
## Snapshot the world when the book opens. Coordinates belong to the
## live scene. Two cottages may share a name without sharing a symbol.

class Place:
	var at: Vector2
	var caption: String
	var picture: MapLandmark.Picture
	var illustration: Texture2D
	var extent: float
	var angle: float
	var oriented: bool


var relief: Image
var lines: Image
var wash: Image
var previous: Image
var places: Array[Place] = []
var trees: PackedVector2Array = PackedVector2Array()
var rocks: PackedVector2Array = PackedVector2Array()
var position: Vector2
var heading: float


func _init(walk: HomeWalk, exploration: HomeExploration) -> void:
	position = HomeExploration.point(walk.player.global_position)
	var aim: Vector3 = walk.player.facing
	heading = Vector2(aim.x, aim.z).angle() + PI / 2.0
	wash = exploration.wash()
	previous = exploration.turn_page()
	var root: Node = walk.get_parent()
	var survey: HomeSurvey = walk.survey
	if survey == null:
		survey = HomeSurvey.new(GroundSnap.terrain_in(root.get_tree()))
	relief = survey.relief(wash)
	lines = survey.lines.sheet(root)
	places = landmarks(root, exploration)
	_landscape(root)


static func landmarks(root: Node, exploration: HomeExploration) -> Array[Place]:
	var found: Array[Place] = []
	for node: Node in root.get_tree().get_nodes_in_group(MapLandmark.GROUP):
		var mark: MapLandmark = node as MapLandmark
		if mark == null or not root.is_ancestor_of(mark) or not mark.available():
			continue
		var level: int = exploration.knowledge(mark)
		if level == 0 or (level < 2 and mark.discovery == MapLandmark.Discovery.APPROACH):
			continue
		var place: Place = Place.new()
		place.at = HomeExploration.point(mark.global_position)
		place.caption = mark.caption() if level >= 2 else ""
		place.picture = mark.picture
		place.illustration = mark.illustration
		place.extent = mark.size_on_page
		place.oriented = mark.follow_rotation
		place.angle = -mark.global_rotation.y if mark.follow_rotation else 0.0
		found.append(place)
	return found


func _landscape(root: Node) -> void:
	var tree: SceneTree = root.get_tree()
	for node: Node in tree.get_nodes_in_group(IslandPiece.MAP_GROUP):
		var piece: IslandPiece = node as IslandPiece
		if piece == null or not _known(root, piece):
			continue
		var at: Vector2 = HomeExploration.point(piece.global_position)
		match piece.stand_in:
			"standin_tree", "standin_shrub":
				trees.append(at)
			"standin_rock", "standin_boulder", "standin_cliff":
				rocks.append(at)
	for node: Node in tree.get_nodes_in_group(&"crop_field"):
		var field: Node3D = node as Node3D
		if field == null or not _known(root, field):
			continue
		var place: Place = Place.new()
		place.at = HomeExploration.point(field.global_position)
		place.picture = MapLandmark.Picture.GARDEN
		place.extent = 21.0
		place.angle = -field.global_rotation.y
		places.push_front(place)


func _known(root: Node, node: Node3D) -> bool:
	if not root.is_ancestor_of(node) or not node.is_visible_in_tree() or node.is_queued_for_deletion():
		return false
	var cell: Vector2i = Vector2i(HomeExploration.point(node.global_position).round())
	return HomeExploration.BOUNDS.has_point(cell) and wash.get_pixelv(cell).r > 0.5
