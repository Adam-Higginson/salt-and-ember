class_name HomeSurvey
extends RefCounted
## Height samples belong to one loaded island. A terrain edit invalidates
## them without disturbing the player's saved discoveries.

var lines: ChartLines = ChartLines.new()

var _paint: Image = Image.create_empty(HomeExploration.SIDE, HomeExploration.SIDE,
		false, Image.FORMAT_R8)
var _painted: int = 0
var _rim: Dictionary[Vector2i, bool] = {}
var _terrain: Terrain3D
var _heights: Dictionary[Vector2i, float] = {}
var _until_scan: float = 0.0


func _init(terrain: Terrain3D) -> void:
	_terrain = terrain
	if terrain != null and terrain.data != null:
		terrain.data.height_maps_changed.connect(_clear)
		terrain.data.maps_edited.connect(_clear.unbind(1))


func height(cell: Vector2i) -> float:
	if not _heights.has(cell):
		_heights[cell] = _read_height(cell)
	return _heights[cell]


func _read_height(cell: Vector2i) -> float:
	if not is_instance_valid(_terrain) or _terrain.data == null:
		return 0.0
	var at: Vector2i = cell + HomeExploration.ORIGIN
	var h: float = GroundSnap.height_at(_terrain, at.x, at.y)
	return h if is_finite(h) else -4.0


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


## A narrow hidden rim keeps the mesh from dropping to sea level at
## the edge of the ink. Only the discovery texture controls visibility.
func sample_rim(centre: Vector2i) -> void:
	for y: int in range(centre.y - 1, centre.y + 2):
		for x: int in range(centre.x - 1, centre.x + 2):
			if HomeExploration.BOUNDS.has_point(Vector2i(x, y)):
				height(Vector2i(x, y))


## Restored ink may precede the first survey.
func relief(wash: Image) -> Image:
	for y: int in HomeExploration.SIDE:
		for x: int in HomeExploration.SIDE:
			if wash.get_pixel(x, y).r <= 0.0:
				continue
			var at: Vector2i = Vector2i(x, y)
			if not _rim.has(at):
				sample_rim(at)
				_rim[at] = true
	var cells: Array[Vector2i] = _heights.keys()
	for i: int in range(_painted, cells.size()):
		var cell: Vector2i = cells[i]
		var level: float = clampf((_heights[cell] + 4.0) / 50.0, 0, 1)
		_paint.set_pixelv(cell, Color(level, 0, 0))
	_painted = cells.size()
	return _paint


func _clear() -> void:
	_heights.clear()
	_rim.clear()
	_painted = 0
	_paint.fill(Color.BLACK)
