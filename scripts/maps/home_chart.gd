class_name HomeChart
extends RefCounted
## Snapshot the world when the book opens. Coordinates belong to the
## live scene. Two cottages may share a name without sharing a symbol.

const TILT: float = 28.0 * PI / 180.0
const LIFT: float = 0.68
## True north on the home island, as a flat world direction: 23 degrees
## east of -Z, so the sun the jetty looks out on (SkySun) sets in the
## north-west, a midsummer evening. The page itself never turns.
const NORTH: Vector3 = Vector3(0.39073, 0.0, -0.92050)


class Place:
	var at: Vector2
	var caption: String
	var picture: MapLandmark.Picture
	var illustration: Texture2D
	## Somewhere you've been told about and not reached. The map opens with it
	## in view, and the way there drawn in.
	var pointed_out: bool = false
	## Somewhere you've been told about, been there or not: its name is always
	## written in.
	var told: bool = false
	var way: PackedVector2Array = PackedVector2Array()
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
## Where the offshore beacon stands, in survey cells, and whether it is
## burning. The map's fog keeps clear of it while it burns.
var beacon: Vector2
var has_beacon: bool = false
var beacon_lit: bool = false


func _init(walk: HomeWalk, exploration: HomeExploration) -> void:
	# A room built out of sight puts you at its house on the island.
	var island: Transform3D = MapInterior.island_transform(walk.get_tree(),
			walk.player.global_position)
	position = HomeExploration.point(island * walk.player.global_position)
	var aim: Vector3 = island.basis * walk.player.facing
	heading = page_angle(aim)
	wash = exploration.wash()
	previous = exploration.turn_page()
	var root: Node = walk.get_parent()
	var survey: HomeSurvey = walk.survey
	if survey == null:
		survey = HomeSurvey.new(GroundSnap.terrain_in(root.get_tree()))
	lines = survey.lines.sheet(root)
	places = landmarks(root, exploration)
	relief = survey.relief(root)
	_landscape(root)
	_find_beacon(root)


## How far clockwise from the top of the page a flat world direction
## points, foreshortened like the hills.
static func page_angle(direction: Vector3) -> float:
	return Vector2(direction.x, direction.z * cos(TILT)).angle() + PI / 2.0


## Same orthographic projection as the mesh camera. Sample between grid
## points so small player movements don't make the arrow jump up a step.
func project(at: Vector2) -> Vector2:
	return project_over(relief, at)


static func project_over(image: Image, at: Vector2) -> Vector2:
	var last: int = HomeExploration.SIDE - 1
	var origin: Vector2i = Vector2i(at.floor()).clampi(0, last - 1)
	var share: Vector2 = (at - Vector2(origin)).clampf(0, 1)
	var top: float = lerpf(_elevation(image, origin), _elevation(image, origin + Vector2i.RIGHT),
			share.x)
	var bottom: float = lerpf(_elevation(image, origin + Vector2i.DOWN),
			_elevation(image, origin + Vector2i.ONE), share.x)
	var height: float = lerpf(top, bottom, share.y)
	return Vector2(at.x, at.y * cos(TILT) - height * LIFT * sin(TILT))


static func landmarks(root: Node, exploration: HomeExploration) -> Array[Place]:
	var found: Array[Place] = []
	for node: Node in root.get_tree().get_nodes_in_group(MapLandmark.GROUP):
		var mark: MapLandmark = node as MapLandmark
		if mark == null or not root.is_ancestor_of(mark) or not mark.available():
			continue
		if not exploration.knows(mark):
			continue
		var place: Place = Place.new()
		place.at = HomeExploration.point(mark.global_position)
		place.caption = mark.caption()
		place.picture = mark.picture
		place.illustration = mark.illustration
		place.told = not mark.marked_when.is_empty()
		place.pointed_out = place.told and not exploration.has_reached(mark)
		if place.pointed_out:
			place.way = way_to(root, mark)
		place.extent = mark.size_on_page
		place.oriented = mark.follow_rotation
		place.angle = -mark.global_rotation.y if mark.follow_rotation else 0.0
		found.append(place)
	return found


## The footpaths [member MapLandmark.way_there] names, joined where they pass
## closest: a point about every metre, from the far end of the first to [param mark].
static func way_to(root: Node, mark: MapLandmark) -> PackedVector2Array:
	var paths: Array[PackedVector2Array] = []
	for path_name: StringName in mark.way_there:
		var path: Path3D = root.find_child(path_name, true, false) as Path3D
		if path == null or path.curve == null:
			push_warning("%s: no footpath called '%s'" % [mark.get_path(), path_name])
			continue
		var points: PackedVector2Array = PackedVector2Array()
		var steps: int = maxi(1, roundi(path.curve.get_baked_length()))
		for i: int in steps + 1:
			points.append(HomeExploration.point(path.to_global(
					path.curve.sample_baked(path.curve.get_baked_length() * i / steps))))
		paths.append(points)
	var way: PackedVector2Array = PackedVector2Array()
	var from: int = -1
	for i: int in paths.size():
		var next: PackedVector2Array = PackedVector2Array([HomeExploration.point(
				mark.global_position)]) if i == paths.size() - 1 else paths[i + 1]
		var join: Vector2i = _closest(paths[i], next)
		if from < 0:
			from = 0 if join.x * 2 > paths[i].size() else paths[i].size() - 1
		var step: int = 1 if join.x >= from else -1
		for at: int in range(from, join.x + step, step):
			way.append(paths[i][at])
		from = join.y
	return way


# Which point of [param a], and which of [param b], are nearest each other.
static func _closest(a: PackedVector2Array, b: PackedVector2Array) -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var nearest: float = INF
	for i: int in a.size():
		for j: int in b.size():
			var away: float = a[i].distance_squared_to(b[j])
			if away < nearest:
				nearest = away
				best = Vector2i(i, j)
	return best


static func _elevation(image: Image, cell: Vector2i) -> float:
	return maxf(0.0, image.get_pixelv(cell).r * 50.0 - 4.0)


func _landscape(root: Node) -> void:
	var tree: SceneTree = root.get_tree()
	var grounds: Array[MapGround] = MapGround.under(root)
	for node: Node in tree.get_nodes_in_group(IslandPiece.MAP_GROUP):
		var piece: IslandPiece = node as IslandPiece
		if piece == null or not _known(root, piece) or _buried(piece, grounds):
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


## A rock or tree under a built floor can't be seen from it.
static func _buried(piece: Node3D, grounds: Array[MapGround]) -> bool:
	var at: Vector2 = Vector2(piece.global_position.x, piece.global_position.z)
	for ground: MapGround in grounds:
		if piece.global_position.y < ground.height() \
				and Geometry2D.is_point_in_polygon(at, ground.outline()):
			return true
	return false


func _find_beacon(root: Node) -> void:
	var waters: HomeWaters = root as HomeWaters
	if waters == null or not is_instance_valid(waters.buoy) or not waters.buoy.is_inside_tree():
		return
	has_beacon = true
	beacon = HomeExploration.point(waters.buoy.global_position)
	beacon_lit = Game.dialogue.is_set(&"home_beacon_lit")


func _known(root: Node, node: Node3D) -> bool:
	if not root.is_ancestor_of(node) or not node.is_visible_in_tree() or node.is_queued_for_deletion():
		return false
	var cell: Vector2i = Vector2i(HomeExploration.point(node.global_position).round())
	return HomeExploration.BOUNDS.has_point(cell) and wash.get_pixelv(cell).r > 0.5
