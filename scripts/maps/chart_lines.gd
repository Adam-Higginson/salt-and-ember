class_name ChartLines
extends RefCounted
## Red paths, green stream, blue walls, alpha paving. Repaint only if a
## visible curve or built ground changes, including moving its parent or
## duplicating a trail.

var _image: Image
var _signature: Array[int] = []


func sheet(root: Node) -> Image:
	var curves: Array[IslandCurve] = []
	var signature: Array[int] = []
	for node: Node in root.get_tree().get_nodes_in_group(IslandCurve.ALL_GROUP):
		var line: IslandCurve = node as IslandCurve
		if line == null or not root.is_ancestor_of(line) or not line.is_visible_in_tree() \
				or line.is_queued_for_deletion() or line.curve == null or line.curve.point_count < 2:
			continue
		curves.append(line)
		signature.append(hash([line.get_instance_id(), line.world_points()]))
		if line is IslandPath:
			signature.append(hash([(line as IslandPath).seed_value, (line as IslandPath).width]))
		elif line is IslandWall:
			signature.append(int((line as IslandWall).closed))
		elif line is IslandStream:
			signature.append((line as IslandStream).rounding_passes)
	var grounds: Array[MapGround] = MapGround.under(root)
	for ground: MapGround in grounds:
		signature.append(ground.signature())
	if _image != null and signature == _signature:
		return _image
	_signature = signature
	_image = Image.create_empty(HomeExploration.SIDE, HomeExploration.SIDE, false, Image.FORMAT_RGBA8)
	for ground: MapGround in grounds:
		_pave(ground, GroundSnap.terrain_in(root.get_tree()))
	for curve: IslandCurve in curves:
		_trace(curve)
	return _image


func _pave(ground: MapGround, terrain: Terrain3D) -> void:
	var outline: PackedVector2Array = ground.outline()
	if ground.paved:
		for cell: Vector2i in HomeSurvey.cells_inside(outline):
			var pixel: Color = _image.get_pixelv(cell)
			pixel.a = 1.0
			_image.set_pixelv(cell, pixel)
	if not ground.walled:
		return
	var sea: Array[bool] = ground.seaward(terrain)
	for i: int in outline.size():
		if sea[i]:
			_line(outline[i], outline[(i + 1) % outline.size()], 2, 0.9)


func _trace(curve: IslandCurve) -> void:
	var channel: int = 0
	var width: float = 1.0
	var points: PackedVector2Array = PackedVector2Array()
	if curve is IslandStream:
		channel = 1
		points = (curve as IslandStream).course()
	elif curve is IslandPath:
		var path: IslandPath = curve as IslandPath
		width = clampf(path.width * 0.6, 0.65, 2.0)
		var route: PathLine = PathLine.from_controls(path.world_points(), path.seed_value)
		for at: Vector3 in route.points:
			points.append(Vector2(at.x, at.z))
	elif curve is IslandWall:
		channel = 2
		width = 0.6
		for at: Vector3 in curve.world_points():
			points.append(Vector2(at.x, at.z))
		if (curve as IslandWall).closed:
			points.append(points[0])
	for i: int in range(1, points.size()):
		_line(points[i - 1], points[i], channel, width)


## Both ends are world X/Z points.
func _line(from: Vector2, to: Vector2, channel: int, width: float) -> void:
	var a: Vector2 = from - Vector2(HomeExploration.ORIGIN)
	var b: Vector2 = to - Vector2(HomeExploration.ORIGIN)
	var count: int = maxi(1, ceili(a.distance_to(b) * 2.0))
	for step: int in count + 1:
		_stamp(a.lerp(b, float(step) / count), channel, width)


func _stamp(at: Vector2, channel: int, width: float) -> void:
	var centre: Vector2i = Vector2i(at.round())
	var radius: int = ceili(width)
	for y: int in range(centre.y - radius, centre.y + radius + 1):
		for x: int in range(centre.x - radius, centre.x + radius + 1):
			if not HomeExploration.BOUNDS.has_point(Vector2i(x, y)):
				continue
			var strength: float = clampf(width + 0.5 - at.distance_to(Vector2(x, y)), 0, 1)
			var pixel: Color = _image.get_pixel(x, y)
			if strength > pixel[channel]:
				pixel[channel] = strength
				_image.set_pixel(x, y, pixel)
