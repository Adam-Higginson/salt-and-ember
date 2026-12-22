class_name HomeExploration
extends RefCounted
## The voyage remembers region IDs and visits to secret doors. Ordinary
## landmarks always follow the region at their current world position.

const ORIGIN: Vector2i = Vector2i(-96, -48)
const SIDE: int = 192
const BOUNDS: Rect2i = Rect2i(0, 0, SIDE, SIDE)
const REGIONS: MapRegions = preload("res://data/maps/home_regions.tres")

var _regions: Array[String] = []
var _doors: Array[String] = []
var _owners: Array[String] = []
var _last_cell: Vector2i = -Vector2i.ONE
var _wash: Image
var _last_page: Image


static func point(world: Vector3) -> Vector2:
	return Vector2(world.x, world.z) - Vector2(ORIGIN)


func visit(world: Vector3) -> void:
	var cell: Vector2i = Vector2i(point(world).round())
	if cell == _last_cell or not BOUNDS.has_point(cell):
		return
	_last_cell = cell
	_learn(REGIONS.region_at(cell + ORIGIN))


func reset() -> void:
	_regions.clear()
	_doors.clear()
	_last_cell = -Vector2i.ONE
	_wash = null
	_last_page = null


func save() -> Array[String]:
	return _regions.duplicate()


func discoveries() -> Dictionary:
	return {"regions": save(), "doors": _doors.duplicate()}


func restore(steps: Variant, details: Variant = null) -> void:
	reset()
	if details is Dictionary:
		var data: Dictionary = details
		var regions: Variant = data.get("regions")
		if regions is Array:
			for id: Variant in regions:
				if id is String and REGIONS.anchors.has(id):
					_learn(str(id))
		var doors: Variant = data.get("doors")
		if doors is Array:
			for key: Variant in doors:
				if key is String and not _doors.has(str(key)):
					_doors.append(str(key))
		_restore_visits(data.get("places"))
	# Older voyages saved metre-grid indices. A footprint counts as entry,
	# but ground seen from a distance doesn't.
	if steps is Array:
		for value: Variant in steps:
			if (value is float or value is int) and value >= 0 and value < SIDE * SIDE:
				var index: float = value
				var cell: Vector2i = Vector2i(int(index) % SIDE, floori(index / SIDE))
				_learn(REGIONS.region_at(cell + ORIGIN))
	if not _regions.is_empty():
		_last_page = wash()


func knows(mark: MapLandmark) -> bool:
	if mark.discovery == MapLandmark.Discovery.HIDDEN:
		return false
	if not mark.marked_when.is_empty():
		return Game.dialogue.is_set(mark.marked_when)
	if mark.discovery == MapLandmark.Discovery.APPROACH:
		return _doors.has(mark.key())
	return has_reached(mark)


## Whether you've been to the part of the island [param mark] is in.
func has_reached(mark: MapLandmark) -> bool:
	var cell: Vector2i = Vector2i(point(mark.global_position).round())
	return BOUNDS.has_point(cell) and _regions.has(REGIONS.region_at(cell + ORIGIN))


func remember_door(mark: MapLandmark) -> void:
	if not knows(mark):
		_doors.append(mark.key())


func wash() -> Image:
	if _wash != null:
		return _wash
	if _owners.is_empty():
		for y: int in SIDE:
			for x: int in SIDE:
				_owners.append(REGIONS.region_at(Vector2i(x, y) + ORIGIN))
	var ink: PackedByteArray = PackedByteArray()
	ink.resize(SIDE * SIDE)
	for i: int in ink.size():
		if _regions.has(_owners[i]):
			ink[i] = 255
	_wash = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_R8, ink)
	return _wash


## Immutable snapshots keep the old ink steady as the new clouds part.
func turn_page() -> Image:
	var previous: Image = _last_page
	_last_page = wash()
	if previous == null:
		return Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)
	return previous


func _learn(id: String) -> void:
	if not id.is_empty() and not _regions.has(id):
		_regions.append(id)
		_wash = null


func _restore_visits(saved: Variant) -> void:
	if saved is Dictionary:
		var entries: Dictionary = saved
		for key: Variant in entries:
			var value: Variant = entries[key]
			if key is String and (value is float or value is int):
				var level: float = value
				if level == 2.0:
					_doors.append(str(key))
