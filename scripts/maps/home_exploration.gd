class_name HomeExploration
extends RefCounted
## World metres, east and south. An explored cell keeps the strongest
## wash seen from any viewpoint, even if the route back is later blocked.

const ORIGIN: Vector2i = Vector2i(-96, -48)
const SIDE: int = 192
const RADIUS: int = 11
const BOUNDS: Rect2i = Rect2i(0, 0, SIDE, SIDE)

var _steps: Dictionary[int, bool] = {}
var _places: Dictionary[String, int] = {}
var _recognised: Dictionary[int, int] = {}
var _wash: Image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)
var _last_page: Image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)


static func point(world: Vector3) -> Vector2:
	return Vector2(world.x, world.z) - Vector2(ORIGIN)


func visit(world: Vector3, survey: HomeSurvey = null) -> void:
	var cell: Vector2i = Vector2i(point(world).round())
	var index: int = cell.y * SIDE + cell.x
	if not BOUNDS.has_point(cell) or _steps.has(index):
		return
	_steps[index] = true
	_paint(cell, world.y + 1.5, survey)


func reset() -> void:
	_steps.clear()
	_places.clear()
	_recognised.clear()
	_wash.fill(Color.BLACK)
	_last_page.fill(Color.BLACK)


func save() -> Array[int]:
	return _steps.keys()


func discoveries() -> Dictionary:
	return {
		"ink": Marshalls.raw_to_base64(_wash.get_data()),
		"places": _places.duplicate(),
	}


func restore(saved: Variant, details: Variant = null) -> void:
	reset()
	if saved is Array:
		for value: Variant in saved:
			if (value is float or value is int) and value >= 0 and value < SIDE * SIDE:
				var index: float = value
				_steps[int(index)] = true
	if details is Dictionary:
		var data: Dictionary = details
		var ink: String = str(data.get("ink", ""))
		if ink.length() == ceili(float(SIDE * SIDE) / 3.0) * 4:
			var bytes: PackedByteArray = Marshalls.base64_to_raw(ink)
			if bytes.size() == SIDE * SIDE:
				_wash.set_data(SIDE, SIDE, false, Image.FORMAT_R8, bytes)
				_last_page.copy_from(_wash)
				_restore_places(data.get("places", {}))
				return
	for index: int in _steps:
		_paint(Vector2i(index % SIDE, floori(float(index) / SIDE)), 0.0, null)


func knowledge(mark: MapLandmark) -> int:
	var level: int = _places.get(mark.key(), 0)
	# Keep a familiar building when it moves within explored ground.
	# An undiscovered destination or a secret entrance still needs a visit.
	var cell: Vector2i = Vector2i(point(mark.global_position).round())
	if mark.discovery == MapLandmark.Discovery.SIGHT and BOUNDS.has_point(cell) \
			and _wash.get_pixelv(cell).r > 0.5:
		var remembered: int = _recognised.get(mark.get_instance_id(), 0)
		level = maxi(level, remembered)
	return level


func discover(mark: MapLandmark, level: int) -> void:
	var known: int = maxi(level, knowledge(mark))
	_places[mark.key()] = known
	_recognised[mark.get_instance_id()] = known


func wash() -> Image:
	return _wash


## Keep old ink steady while the latest discoveries spread across the page.
func turn_page() -> Image:
	var previous: Image = _last_page
	_last_page = _wash.duplicate()
	return previous


func _restore_places(saved: Variant) -> void:
	if saved is Dictionary:
		var entries: Dictionary = saved
		for key: Variant in entries:
			var value: Variant = entries[key]
			if key is String and (value is float or value is int):
				var level: float = value
				if level == 1.0 or level == 2.0:
					_places[str(key)] = int(level)


func _paint(centre: Vector2i, eye: float, survey: HomeSurvey) -> void:
	for y: int in range(maxi(0, centre.y - RADIUS), mini(SIDE, centre.y + RADIUS + 1)):
		for x: int in range(maxi(0, centre.x - RADIUS), mini(SIDE, centre.x + RADIUS + 1)):
			var cell: Vector2i = Vector2i(x, y)
			var strength: float = (RADIUS - centre.distance_to(cell)) / 4.0
			if minf(strength, 1.0) <= _wash.get_pixelv(cell).r:
				continue
			if survey != null and not _above_horizon(centre, cell, eye, survey):
				continue
			_wash.set_pixelv(cell, Color(minf(strength, 1.0), 0, 0))


# The first ridge is visible. Ground behind it must clear that ridge to show.
func _above_horizon(start: Vector2i, end: Vector2i, eye: float, survey: HomeSurvey) -> bool:
	var delta: Vector2i = (end - start).abs()
	var steps: int = maxi(delta.x, delta.y)
	var target: float = maxf(0.0, survey.height(end)) + 0.45
	for i: int in range(1, steps):
		var t: float = float(i) / steps
		var cell: Vector2i = Vector2i(Vector2(start).lerp(Vector2(end), t).round())
		if survey.height(cell) > lerpf(eye, target, t) + 0.25:
			return false
	return true
