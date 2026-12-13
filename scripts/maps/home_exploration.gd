class_name HomeExploration
extends RefCounted
## One sample per metre walked, east and south in world space. Keep only the
## footprints in the save so the ink can follow edits to the island.

const ORIGIN: Vector2i = Vector2i(-96, -48)
const SIDE: int = 192
const RADIUS: int = 11

var _steps: Dictionary[int, bool] = {}


static func point(world: Vector3) -> Vector2:
	return Vector2(world.x, world.z) - Vector2(ORIGIN)


func visit(world: Vector3) -> void:
	var cell: Vector2i = Vector2i(point(world).round())
	if Rect2i(0, 0, SIDE, SIDE).has_point(cell):
		_steps[cell.y * SIDE + cell.x] = true


func reset() -> void:
	_steps.clear()


func save() -> Array[int]:
	return _steps.keys()


func restore(saved: Variant) -> void:
	reset()
	if saved is Array:
		for value: Variant in saved:
			if (value is float or value is int) and value >= 0 and value < SIDE * SIDE:
				var index: float = value
				_steps[int(index)] = true


## Soft edge to the wash. Overlapping steps take the strongest ink.
func wash() -> Image:
	var image: Image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)
	for index: int in _steps:
		var centre: Vector2i = Vector2i(index % SIDE, floori(float(index) / SIDE))
		for y: int in range(maxi(0, centre.y - RADIUS), mini(SIDE, centre.y + RADIUS + 1)):
			for x: int in range(maxi(0, centre.x - RADIUS), mini(SIDE, centre.x + RADIUS + 1)):
				var strength: float = (RADIUS - centre.distance_to(Vector2i(x, y))) / 4.0
				if strength > image.get_pixel(x, y).r:
					image.set_pixel(x, y, Color(minf(strength, 1.0), 0, 0))
	return image
