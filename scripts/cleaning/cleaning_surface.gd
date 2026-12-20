extends RefCounted
## Red is soil, green moisture, blue suds. Brushes operate in surface UVs.
enum Tool { SPONGE, CLOTH }
const SIDE: int = 192
const RADIUS: float = 15.0
var mask: Image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
## Salt in the sponge and moisture in the cloth.
var used: Array[float] = [0.0, 0.0]
var dirt: float = 0.0
var water: float = 1.0
var complete: bool = false
var revision: int = 0
var _previous: Vector2 = Vector2.INF


func _init() -> void:
	mask.fill(Color(1, 0, 0))


func lift() -> void:
	_previous = Vector2.INF


## Transfer what actually came off the glass, even for a partial squeeze.
func squeeze(tool: Tool, amount: float) -> float:
	lift()
	var drained: float = minf(used[tool], maxf(amount, 0.0))
	used[tool] -= drained
	if tool == Tool.SPONGE:
		dirt = minf(1.0, dirt + drained * 0.62)
	return drained


func pour(tilt: float, delta: float) -> float:
	var capacity: float = 1.0 - smoothstep(0.08, 0.96, tilt)
	var drained: float = minf(maxf(water - capacity, 0.0), delta * (0.15 + tilt * 0.46))
	water -= drained
	return drained


func refill() -> void:
	if water <= 0.0:
		water = 1.0
		dirt = 0.0


func stroke(uv: Vector2, tool: Tool, pressure: float = 1.0) -> void:
	if complete or not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		lift()
		return
	var point: Vector2 = uv * SIDE
	if _previous == Vector2.INF:
		_previous = point
		_dab(point, tool, pressure)
	while _previous.distance_to(point) >= 4.0:
		_previous = _previous.move_toward(point, 4.0)
		_dab(_previous, tool, pressure)


func _dab(point: Vector2, tool: Tool, pressure: float) -> void:
	if tool == Tool.CLOTH and used[tool] >= 1.0:
		return
	revision += 1
	var strength: float = pressure * (1.0 - 0.35 * used[tool])
	var transferred: float = 0.0
	for y: int in range(maxi(0, int(point.y - RADIUS)), mini(SIDE, ceili(point.y + RADIUS))):
		for x: int in range(maxi(0, int(point.x - RADIUS)), mini(SIDE, ceili(point.x + RADIUS))):
			var d: float = Vector2(x, y).distance_to(point) / RADIUS
			if d >= 1.0:
				continue
			if (x < SIDE / 2) != (point.x < SIDE / 2) or (y < SIDE / 2) != (point.y < SIDE / 2):
				continue
			var amount: float = strength * (1.0 - smoothstep(0.46, 1.0, d))
			var c: Color = mask.get_pixel(x, y)
			var before: Color = c
			if tool == Tool.SPONGE:
				c.g += amount * 0.55
				c.b += amount * 0.36
				# A loaded sponge drags a little salt back across clean glass.
				var smear: float = smoothstep(0.78, 1.0, used[tool]) * 0.32
				c.r = move_toward(c.r, smear, amount * (0.27 + 0.12 * before.g))
				transferred += before.r - c.r
			else:
				c.g = maxf(0.0, c.g - amount * 0.48)
				c.b -= amount * 0.48
				transferred += before.g - c.g
			mask.set_pixel(x, y, c.clamp())
	used[tool] = clampf(used[tool] + transferred / (SIDE * SIDE * 0.62), 0.0, 1.0)


## Ignore woodwork and tolerate small smears. Check each pane independently.
func finish_if_clean() -> bool:
	for row: int in 2:
		for col: int in 2:
			var residue: float = 0.0
			for y: int in range(9, 87, 2):
				for x: int in range(9, 87, 2):
					var c: Color = mask.get_pixel(x + col * 96, y + row * 96)
					residue += maxf(c.r, maxf(c.g, c.b))
			if residue > 1521.0 * 0.075:
				return false
	complete = true
	mask.fill(Color(0, 0, 0))
	return true
