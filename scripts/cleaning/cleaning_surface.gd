extends RefCounted
## Red is soil, green moisture, blue suds. Alpha falls as brown grime builds up.
enum Tool { SPONGE, CLOTH }
const CAPACITY: float = .325
const RINSE_AT: float = .9
var washed: bool = false
var next_pane: int = 0
var last_check: int = -1
const SIDE: int = 192
const RADIUS: float = 15.0
var mask: Image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
## Dirt in the sponge and moisture in the cloth.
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
		dirt = minf(1.0, dirt + drained * CAPACITY)
	return drained


## Integrate the depth across a circular base. Heights measured from the base
## are capped at the rim on the low side and at zero on the high side.
const RADIUS_INNER: float = .937
const DEPTH: float = 1.44
const FULL_DEPTH: float = 1.18


func volume(slope: float, centre_depth: float) -> float:
	if slope < .0001:
		return clampf(centre_depth, 0., DEPTH) / FULL_DEPTH
	return (_wedge(slope, centre_depth) - _wedge(slope, centre_depth - DEPTH)) / FULL_DEPTH


func _wedge(slope: float, height: float) -> float:
	var z: float = clampf(-height / (RADIUS_INNER * slope), -1., 1.)
	var chord: float = sqrt(maxf(0., 1. - z*z))
	return (height * (acos(z) - z*chord) + 2./3. * slope * RADIUS_INNER * chord**3) / PI


func level(slope: float) -> float:
	var low: float = -slope * RADIUS_INNER
	var high: float = DEPTH + slope * RADIUS_INNER
	for i: int in 16:
		var middle: float = (high + low) * .5
		if volume(slope, middle) < water:
			low = middle
		else:
			high = middle
	return (high + low) * .5


func pour(tilt: float, delta: float) -> float:
	var slope: float = tan(tilt * 1.565)
	var capacity: float = volume(slope, DEPTH - RADIUS_INNER*slope) if tilt < .999 else 0.
	var excess: float = maxf(water - capacity, 0.)
	var rate: float = minf(.78, 1.55 * sqrt(excess) + .045 * tilt)
	var drained: float = minf(excess, delta * rate)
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
	if tool == Tool.SPONGE and washed:
		return
	revision += 1
	var dirty: bool = tool == Tool.SPONGE and used[tool] >= RINSE_AT
	var cleaning: float = 1.0 - .76 * smoothstep(.3, RINSE_AT, used[tool])
	var transferred: float = 0.0
	for y: int in range(maxi(0, int(point.y - RADIUS)), mini(SIDE, ceili(point.y + RADIUS))):
		for x: int in range(maxi(0, int(point.x - RADIUS)), mini(SIDE, ceili(point.x + RADIUS))):
			var d: float = Vector2(x, y).distance_to(point) / RADIUS
			if d >= 1.0:
				continue
			if (x < SIDE / 2) != (point.x < SIDE / 2) or (y < SIDE / 2) != (point.y < SIDE / 2):
				continue
			var amount: float = pressure * (1.0 - smoothstep(0.46, 1.0, d))
			var c: Color = mask.get_pixel(x, y)
			var before: Color = c
			if dirty:
				# Smearing never restores cleaning power. Only a rinse can do that.
				var grime: float = amount * .21
				c.r += grime
				c.a -= grime
				c.g += amount * .32
				c.b -= amount * .5
			elif tool == Tool.SPONGE:
				amount *= cleaning
				c.g += amount * 0.55
				c.b += amount * 0.36
				c.r = maxf(0., c.r - amount * (0.27 + 0.12 * before.g))
				# Quantising to RGBA8 can otherwise leave a tint on clean glass.
				c.a = 1.0 if c.r < 1.0 / 255.0 else minf(1., c.a + before.r - c.r)
				transferred += before.r - c.r
			else:
				c.g = maxf(0.0, c.g - amount * 0.48)
				c.b -= amount * 0.48
				transferred += before.g - c.g
			mask.set_pixel(x, y, c.clamp())
	var capacity: float = CAPACITY if tool == Tool.SPONGE else 1.0
	used[tool] = clampf(used[tool] + transferred / (SIDE * SIDE * capacity), 0.0, 1.0)


## Ignore woodwork and tolerate small smears. Check each pane independently.
func finish_if_clean() -> bool:
	if last_check == revision:
		return complete
	last_check = revision
	var salt_left: int = -1
	var wet: int = -1
	for row: int in 2:
		for col: int in 2:
			var salt: float = 0.0
			var moisture: float = 0.0
			for y: int in range(9, 87, 2):
				for x: int in range(9, 87, 2):
					var c: Color = mask.get_pixel(x + col * 96, y + row * 96)
					salt += c.r
					moisture += maxf(c.g, c.b)
			if salt > 1521.0 * .075 and salt_left < 0:
				salt_left = row*2 + col
			if moisture > 1521.0 * .075 and wet < 0:
				wet = row*2 + col
	next_pane = salt_left if salt_left >= 0 else wet
	if salt_left < 0 and not washed:
		washed = true
		for y: int in SIDE:
			for x: int in SIDE:
				var c: Color = mask.get_pixel(x, y)
				c.r = 0.
				c.a = 1.
				mask.set_pixel(x, y, c)
	complete = washed and wet < 0
	if complete:
		mask.fill(Color.BLACK)
	return complete
