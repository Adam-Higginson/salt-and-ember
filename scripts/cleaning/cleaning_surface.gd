extends RefCounted
## Red is soil, green moisture, blue suds. Brushes operate in surface UVs.
enum Tool { SPONGE, SOAP, RINSE, CLOTH }
const SIDE: int = 192
const RADIUS: float = 15.0
var mask: Image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
## Salt in the sponge, water poured from the jug, water absorbed by linen.
var used: Array[float] = [0.0, 0.0, 0.0, 0.0]
var complete: bool = false
var revision: int = 0
var _previous: Vector2 = Vector2.INF


func _init() -> void:
	mask.fill(Color(1, 0, 0))


func lift() -> void:
	_previous = Vector2.INF


func refresh(tool: Tool) -> void:
	lift()
	used[tool] = 0.0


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
	if used[tool] >= 1.0:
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
			match tool:
				Tool.SPONGE:
					c.g += amount * 0.5
					c.r -= amount * (0.12 * maxf(c.r - 0.48, 0.0) + c.b * 0.28)
				Tool.SOAP:
					c.b += amount * c.g * 0.44
				Tool.RINSE:
					c.g += amount * 0.6
					c.b -= amount * 0.45
				Tool.CLOTH:
					c.g -= amount * 0.46 * (1.0 - c.b)
			c = c.clamp()
			mask.set_pixel(x, y, c)
			if tool == Tool.SPONGE:
				transferred += before.r - c.r
			elif tool == Tool.CLOTH:
				transferred += before.g - c.g
	if tool == Tool.RINSE:
		used[tool] = minf(1.0, used[tool] + 0.0014 * pressure)
	else:
		used[tool] = minf(1.0, used[tool] + transferred / (SIDE * SIDE * 0.62))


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
