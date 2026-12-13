class_name HomeSurvey
extends RefCounted
## Height samples belong to one loaded island. A terrain edit invalidates
## them without disturbing the player's saved discoveries.

var _terrain: Terrain3D
var _heights: Dictionary[Vector2i, float] = {}
var _until_scan: float = 0.0


func _init(terrain: Terrain3D) -> void:
	_terrain = terrain
	if terrain != null and terrain.data != null:
		terrain.data.height_maps_changed.connect(_clear)
		terrain.data.maps_edited.connect(_clear.unbind(1))


func height(cell: Vector2i) -> float:
	if not is_instance_valid(_terrain) or _terrain.data == null:
		return 0.0
	if not _heights.has(cell):
		var at: Vector2i = cell + HomeExploration.ORIGIN
		var h: float = GroundSnap.height_at(_terrain, at.x, at.y)
		_heights[cell] = h if is_finite(h) else -4.0
	return _heights[cell]


## Only run physics queries here, never from UI input or draw callbacks.
func observe(player: Player3D, home: HomeExploration, delta: float) -> void:
	home.visit(player.global_position, self)
	_until_scan -= delta
	if _until_scan > 0.0:
		return
	_until_scan = 0.15
	for node: Node in player.get_tree().get_nodes_in_group(MapLandmark.GROUP):
		var mark: MapLandmark = node as MapLandmark
		if mark == null or not mark.available():
			continue
		var distance: float = player.global_position.distance_to(mark.global_position)
		var near: bool = distance <= mark.discovery_radius
		if not near and (distance > 18.0 or mark.discovery != MapLandmark.Discovery.SIGHT):
			continue
		var level: int = 2 if near else 1
		if home.knowledge(mark) < level and mark.visible_from(player):
			home.discover(mark, level)


func _clear() -> void:
	_heights.clear()
