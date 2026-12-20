extends RefCounted
## Supply local UV strokes and render the mask on any material.
## Red is soil, green moisture, blue suds. Alpha falls as brown grime builds up.
const Kit := preload("res://scripts/cleaning/cleaning_kit.gd")
var kit: Kit
var mask: Image
var radius: float
var tool: Kit.Tool = Kit.Tool.SPONGE
var washed: bool = false
var complete: bool = false
var revision: int = 0
var next_region: int = 0
var _last_check: int = -1
var _previous: Vector2 = Vector2.INF
var _regions: Array[Rect2i] = []
var _inset: int
var _area: float = 0.0
var soil_load: float
var smear_fraction: float = 1.0
var soil_limit: float = .075
var moisture_limit: float = .075


## Regions are separate brush boundaries in mask pixels. Inset excludes covered
## edges from completion checks. An unpartitioned surface needs neither.
func _init(size: Vector2i = Vector2i(192, 192), brush_radius: float = 15.,
		regions: Array[Rect2i] = [], inset: int = 0, equipment: Kit = null) -> void:
	assert(size.x > 0 and size.y > 0 and brush_radius > 0. and inset >= 0)
	kit = Kit.new() if equipment == null else equipment
	mask = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	mask.fill(Color(1, 0, 0))
	radius = brush_radius
	_inset = inset
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, size)
	_regions.assign(regions)
	if _regions.is_empty():
		_regions.append(bounds)
	for region: Rect2i in _regions:
		assert(bounds.encloses(region) and region.grow(-inset).has_area())
		_area += region.get_area()
	soil_load = _area


func lift() -> void:
	_previous = Vector2.INF


func select_tool(choice: Kit.Tool) -> void:
	lift()
	tool = Kit.Tool.CLOTH if washed else choice


func squeeze(held: Kit.Tool, amount: float) -> float:
	lift()
	return kit.squeeze(held, amount)


func stroke(uv: Vector2, held: Kit.Tool = tool, pressure: float = 1.0) -> void:
	if complete or not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		lift()
		return
	var point: Vector2 = uv * Vector2(mask.get_size())
	if _previous == Vector2.INF:
		_previous = point
		_dab(point, held, pressure)
	var spacing: float = minf(4., radius * .4)
	while _previous.distance_to(point) >= spacing:
		_previous = _previous.move_toward(point, spacing)
		_dab(_previous, held, pressure)


func _dab(point: Vector2, held: Kit.Tool, pressure: float) -> void:
	if held == Kit.Tool.SPONGE and washed:
		return
	var bounds: Rect2i
	for region: Rect2i in _regions:
		if region.has_point(Vector2i(point)):
			bounds = region
			break
	if not bounds.has_area():
		return
	revision += 1
	var dirty: bool = held == Kit.Tool.SPONGE and kit.used[held] >= Kit.RINSE_AT
	var capacity: float = soil_load * Kit.CAPACITY if held == Kit.Tool.SPONGE else _area
	var remaining: float = maxf(0., kit.used[held] * smear_fraction - kit.deposited) * capacity
	# Spread the remaining loose grime over a few strokes instead of dumping
	# a whole brushful on the first pixels touched.
	var smear: float = minf(.21, remaining / (PI * radius * radius * 2.))
	var deposited: float = 0.
	var cleaning: float = 1.0 - .76 * smoothstep(.3, Kit.RINSE_AT, kit.used[held])
	var transferred: float = 0.0
	var start: Vector2i = Vector2i(point - Vector2.ONE * radius).max(bounds.position)
	var end: Vector2i = Vector2i((point + Vector2.ONE * radius).ceil()).min(bounds.end)
	for y: int in range(start.y, end.y):
		for x: int in range(start.x, end.x):
			var d: float = Vector2(x, y).distance_to(point) / radius
			if d >= 1.0:
				continue
			var amount: float = pressure * (1.0 - smoothstep(0.46, 1.0, d))
			var c: Color = mask.get_pixel(x, y)
			var before: Color = c
			if dirty:
				# Smearing never restores cleaning power. Only a rinse can do that.
				var grime: float = minf(1. - c.r, amount * smear)
				deposited += grime
				c.r += grime
				c.a -= amount * smear
				c.g += amount * .32
				c.b -= amount * .5
			elif held == Kit.Tool.SPONGE:
				c = _scrub(before, amount * cleaning)
				transferred += before.r - c.r
			else:
				c.g = _wipe_moisture(Vector2i(x,y), before.g, amount)
				c.b -= amount * 0.48
				transferred += before.g - c.g
			mask.set_pixel(x, y, c.clamp())
	kit.deposited += deposited / capacity
	kit.used[held] = clampf(kit.used[held] + transferred / capacity, 0.0, 1.0)


func _wipe_moisture(_pixel: Vector2i, moisture: float, amount: float) -> float:
	return maxf(0., moisture - amount * .48)


func _scrub(before: Color, amount: float) -> Color:
	var c: Color = before
	c.g += amount * 0.55
	c.b += amount * 0.36
	c.r = maxf(0., c.r - amount * (0.27 + 0.12 * before.g))
	# Quantising to RGBA8 can otherwise leave a tint on clean glass.
	c.a = 1.0 if c.r < 1.0 / 255.0 else minf(1., c.a + before.r - c.r)
	return c


## Each region must meet the tolerance, even when it is a tiny part of the surface.
func finish_if_clean() -> bool:
	if _last_check == revision:
		return complete
	_last_check = revision
	var dirty: int = -1
	var wet: int = -1
	for i: int in _regions.size():
		var area: Rect2i = _regions[i].grow(-_inset)
		var soil: float = 0.
		var moisture: float = 0.
		var samples: int = 0
		for y: int in range(area.position.y, area.end.y, 2):
			for x: int in range(area.position.x, area.end.x, 2):
				var c: Color = mask.get_pixel(x, y)
				soil += c.r
				moisture += maxf(c.g, c.b)
				samples += 1
		if soil > samples * soil_limit and dirty < 0:
			dirty = i
		if moisture > samples * moisture_limit and wet < 0:
			wet = i
	next_region = dirty if dirty >= 0 else wet
	if dirty < 0 and not washed:
		washed = true
		select_tool(Kit.Tool.CLOTH)
		for y: int in mask.get_height():
			for x: int in mask.get_width():
				var c: Color = mask.get_pixel(x, y)
				c.r = 0.
				c.a = 1.
				mask.set_pixel(x, y, c)
	complete = washed and wet < 0
	if complete:
		mask.fill(Color.BLACK)
	return complete
