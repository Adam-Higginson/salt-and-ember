class_name HomeSurvey
extends RefCounted
## Height samples belong to one loaded island. A terrain edit invalidates
## them without disturbing the player's saved discoveries.

const SIDE: int = HomeExploration.SIDE
const FRINGE: int = 14

var lines: ChartLines = ChartLines.new()

var _paint: Image
var _terrain: Terrain3D
var _until_scan: float = 0.0


func _init(terrain: Terrain3D) -> void:
	_terrain = terrain
	if terrain != null and terrain.data != null:
		terrain.data.height_maps_changed.connect(_clear)
		terrain.data.maps_edited.connect(_clear.unbind(1))


## Only run physics queries here, never from UI input or draw callbacks.
func observe(player: Player3D, home: HomeExploration, delta: float) -> void:
	# Indoors you're at the house, not under the room hanging in the sky.
	home.visit(MapInterior.island_transform(player.get_tree(), player.global_position)
			* player.global_position)
	_until_scan -= delta
	if _until_scan > 0.0:
		return
	_until_scan = 0.15
	for node: Node in player.get_tree().get_nodes_in_group(MapLandmark.GROUP):
		var mark: MapLandmark = node as MapLandmark
		if mark == null or mark.discovery != MapLandmark.Discovery.APPROACH or not mark.available():
			continue
		if player.global_position.distance_to(mark.global_position) <= mark.discovery_radius \
				and not home.knows(mark) and mark.visible_from(player):
			home.remember_door(mark)


## Red carries elevation. Green blends the shore into the open sea
## beyond the shore, independently of which regions have been visited.
func relief() -> Image:
	if _paint != null:
		return _paint
	var pixels: PackedByteArray = PackedByteArray()
	pixels.resize(SIDE * SIDE * 2)
	var water: PackedByteArray = PackedByteArray()
	water.resize(SIDE * SIDE)
	water.fill(3 * FRINGE)
	# Two passes estimate distance to land. A diagonal costs about 4/3 of a step.
	for y: int in SIDE:
		for x: int in SIDE:
			var i: int = y * SIDE + x
			var h: float = _read_height(Vector2i(x, y))
			pixels[i * 2] = roundi(clampf((h + 4.0) / 50.0, 0, 1) * 255.0)
			if h > 0.0:
				water[i] = 0
			if x > 0:
				water[i] = mini(water[i], water[i - 1] + 3)
			if y > 0:
				water[i] = mini(water[i], water[i - SIDE] + 3)
				if x > 0:
					water[i] = mini(water[i], water[i - SIDE - 1] + 4)
				if x < SIDE - 1:
					water[i] = mini(water[i], water[i - SIDE + 1] + 4)
	for i: int in range(water.size() - 1, -1, -1):
		if i % SIDE < SIDE - 1:
			water[i] = mini(water[i], water[i + 1] + 3)
		if i < water.size() - SIDE:
			water[i] = mini(water[i], water[i + SIDE] + 3)
			if i % SIDE > 0:
				water[i] = mini(water[i], water[i + SIDE - 1] + 4)
			if i % SIDE < SIDE - 1:
				water[i] = mini(water[i], water[i + SIDE + 1] + 4)
		pixels[i * 2 + 1] = mini(255, (3 * FRINGE - water[i]) * 10)
	_paint = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RG8, pixels)
	return _paint


func _read_height(cell: Vector2i) -> float:
	if not is_instance_valid(_terrain) or _terrain.data == null:
		return -4.0
	var at: Vector2i = cell + HomeExploration.ORIGIN
	var h: float = GroundSnap.height_at(_terrain, at.x, at.y)
	return h if is_finite(h) else -4.0


func _clear() -> void:
	_paint = null
