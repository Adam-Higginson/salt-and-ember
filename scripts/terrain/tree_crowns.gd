@tool
class_name TreeCrowns
extends RefCounted
## Leafy crowns for the home island's wind-bent landmark trees (#306). The
## Meshy tree's canopy is solid painted blobs, which up close read as lumps,
## not leaves. This finds the canopy in the model (its green paint), groups it
## into a dozen or so clumps, and covers each clump's surface with cards of
## painted leaves (cut out, so their edges are leaves and the sky shows between
## clumps). Each card's light comes from its clump's middle outwards, so a
## clump shades as one soft mass: dark under, olive through the body, gold on
## the lit tips, as in the painted reference. The blobs stay underneath as the
## crown's shaded inside. One MultiMesh for every tree.

## How many clumps a crown is grouped into.
const CLUMPS: int = 16
## How many cards a clump gets for every canopy point found in it, and the
## most and fewest.
const CARDS_PER_POINT: float = 0.9
const CARDS_RANGE: Vector2i = Vector2i(30, 120)
## How big a card is (metres across, before the tree's own scale is applied
## the world size is between these) and how far out from the canopy's
## surface it stands.
const CARD_SIZE: Vector2 = Vector2(0.7, 1.2)
const CARD_OUT: Vector2 = Vector2(-0.1, 0.2)
## Only the upper part of the model is crown (its foot is a grassy mound,
## painted green too): this share of its height and up.
const CROWN_FROM: float = 0.42
## The leaf picture's size, in pixels, and how many leaves are painted on it.
const PICTURE_SIZE: int = 256
const LEAVES: int = 220

## The canopy, worked out once from the model: clump middles and the canopy
## points (model space) with the clump each belongs to.
static var _centres: PackedVector3Array = PackedVector3Array()
static var _points: PackedVector3Array = PackedVector3Array()
static var _owners: PackedInt32Array = PackedInt32Array()
static var _picture: ImageTexture = null
## The model the canopy was worked out from.
static var _source: Mesh = null


## A MultiMeshInstance3D of leaf cards for trees at [param placements] (each
## a landmark tree's transform), from the canopy in [param mesh] (the
## landmark model's mesh, its paint telling leaves from wood), drawn with
## [param material]. Null if no canopy is found.
static func build(mesh: Mesh, placements: Array[Transform3D], material: ShaderMaterial) -> MultiMeshInstance3D:
	var cards: Dictionary = plan_cards(mesh, placements)
	var spots: Array[Transform3D] = cards["spots"]
	var customs: PackedColorArray = cards["customs"]
	if spots.is_empty():
		return null
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = spots.size()
	for i: int in spots.size():
		multi.set_instance_transform(i, spots[i])
		multi.set_instance_custom_data(i, customs[i])
	var crowns: MultiMeshInstance3D = MultiMeshInstance3D.new()
	crowns.name = "TreeCrowns"
	crowns.multimesh = multi
	var drawn: ShaderMaterial = material.duplicate() as ShaderMaterial
	drawn.set_shader_parameter(&"leaves", picture())
	crowns.material_override = drawn
	FoliageFade.track(drawn)
	return crowns


## Where every card goes for trees at [param placements]: "spots", each
## card's transform, and "customs", each card's outward direction (rgb, as
## 0 to 1) and how high in its clump it is (a).
static func plan_cards(mesh: Mesh, placements: Array[Transform3D]) -> Dictionary:
	if _source != mesh:
		_source = mesh
		_centres.clear()
		_points.clear()
		_owners.clear()
		_find_canopy(mesh)
	var spots: Array[Transform3D] = []
	var customs: PackedColorArray = PackedColorArray()
	if _points.is_empty() or placements.is_empty():
		return {"spots": spots, "customs": customs}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 306
	# The canopy's points by clump.
	var by_clump: Array[PackedInt32Array] = []
	for k: int in _centres.size():
		by_clump.append(PackedInt32Array())
	for i: int in _points.size():
		by_clump[_owners[i]].append(i)
	# Each clump's height range, for its shading from under to top.
	var spans: PackedVector2Array = PackedVector2Array()
	for k: int in _centres.size():
		var span: Vector2 = Vector2(INF, -INF)
		for i: int in by_clump[k]:
			span = Vector2(minf(span.x, _points[i].y), maxf(span.y, _points[i].y))
		spans.append(span)
	for placed: Transform3D in placements:
		var scale: float = placed.basis.get_scale().length() / sqrt(3.0)
		for k: int in _centres.size():
			var members: PackedInt32Array = by_clump[k]
			if members.is_empty():
				continue
			var cards: int = clampi(roundi(members.size() * CARDS_PER_POINT), CARDS_RANGE.x, CARDS_RANGE.y)
			var centre: Vector3 = placed * _centres[k]
			for c: int in cards:
				var point: Vector3 = _points[members[rng.randi() % members.size()]]
				var world: Vector3 = placed * point
				var out: Vector3 = (world - centre).normalized()
				if out.length() < 0.5:
					out = Vector3.UP
				world += out * rng.randf_range(CARD_OUT.x, CARD_OUT.y)
				# Facing out, give or take, turned any way about that.
				var facing: Vector3 = (out + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.5),
						rng.randf_range(-0.5, 0.5))).normalized()
				var side: Vector3 = facing.cross(Vector3.UP if absf(facing.y) < 0.95 else Vector3.RIGHT).normalized()
				var up: Vector3 = side.cross(facing).normalized()
				var spin: Basis = Basis(facing, rng.randf() * TAU)
				var size: float = rng.randf_range(CARD_SIZE.x, CARD_SIZE.y) * clampf(scale / 1.5, 0.6, 1.4)
				var basis: Basis = spin * Basis(side, up, facing) * Basis.from_scale(Vector3(size, size, size))
				spots.append(Transform3D(basis, world))
				var span: Vector2 = spans[k]
				var height: float = inverse_lerp(span.x, span.y, point.y) if span.y > span.x else 0.5
				customs.append(Color(out.x * 0.5 + 0.5, out.y * 0.5 + 0.5, out.z * 0.5 + 0.5,
						clampf(height, 0.0, 1.0)))
	return {"spots": spots, "customs": customs}


## The painted leaves on one card: a loose spray of pointed leaves, white
## where there is leaf (the shader colours it), see-through elsewhere.
static func picture() -> ImageTexture:
	if _picture != null:
		return _picture
	var image: Image = Image.create(PICTURE_SIZE, PICTURE_SIZE, true, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3061
	var middle: Vector2 = Vector2.ONE * PICTURE_SIZE * 0.5
	for n: int in LEAVES:
		# Leaves crowd the middle and thin out to the edge, so a card's outline
		# is ragged.
		var reach: float = pow(rng.randf(), 0.75) * PICTURE_SIZE * 0.42
		var at: Vector2 = middle + Vector2.from_angle(rng.randf() * TAU) * reach
		var angle: float = rng.randf() * TAU
		var length: float = rng.randf_range(11.0, 20.0)
		var width: float = length * rng.randf_range(0.32, 0.45)
		var shade: float = rng.randf_range(0.55, 1.0)
		var along: Vector2 = Vector2.from_angle(angle)
		var across: Vector2 = along.orthogonal()
		var box: int = ceili(length)
		for y: int in range(int(at.y) - box, int(at.y) + box + 1):
			for x: int in range(int(at.x) - box, int(at.x) + box + 1):
				if x < 0 or y < 0 or x >= PICTURE_SIZE or y >= PICTURE_SIZE:
					continue
				var d: Vector2 = Vector2(x, y) - at
				var u: float = d.dot(along) / (length * 0.5)
				var v: float = d.dot(across) / (width * 0.5)
				# A leaf: widest a little behind the middle, pointed at the tip.
				var half: float = sqrt(maxf(1.0 - u * u, 0.0)) * (1.0 - 0.35 * maxf(u, 0.0))
				if absf(v) <= half:
					# A midrib, a little darker.
					var rib: float = 1.0 - 0.15 * (1.0 - smoothstep(0.0, 0.12, absf(v)))
					var tone: float = shade * rib * (0.85 + 0.15 * u)
					image.set_pixel(x, y, Color(tone, tone, tone, 1.0))
	image.generate_mipmaps()
	_picture = ImageTexture.create_from_image(image)
	return _picture


## Finds the canopy in the model: its points painted green, grouped into
## clumps by k-means.
static func _find_canopy(mesh: Mesh) -> void:
	for surface: int in mesh.get_surface_count():
		var material: BaseMaterial3D = mesh.surface_get_material(surface) as BaseMaterial3D
		var texture: Texture2D = null
		if material != null:
			texture = material.albedo_texture
		var source: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial
		if texture == null and source != null:
			var param: Object = source.get_shader_parameter(&"albedo_texture")
			texture = param as Texture2D
		if texture == null:
			continue
		var image: Image = texture.get_image()
		if image == null:
			continue
		if image.is_compressed():
			image.decompress()
		var arrays: Array = mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var size: Vector2 = Vector2(image.get_size())
		for i: int in vertices.size():
			var uv: Vector2 = uvs[i]
			var c: Color = image.get_pixelv(Vector2i(clampi(int(uv.x * size.x), 0, int(size.x) - 1),
					clampi(int(uv.y * size.y), 0, int(size.y) - 1)))
			if c.g > c.r * 1.05 and c.g > c.b * 1.15 and c.g > 0.12:
				_points.append(vertices[i])
	# The crown only: the top of the model, not the mound at its foot.
	var low: float = INF
	var high: float = -INF
	for point: Vector3 in _points:
		low = minf(low, point.y)
		high = maxf(high, point.y)
	var crown: PackedVector3Array = PackedVector3Array()
	for point: Vector3 in _points:
		if point.y >= lerpf(low, high, CROWN_FROM):
			crown.append(point)
	_points = crown
	if _points.size() < CLUMPS:
		_points.clear()
		return
	# k-means: start from points spread far apart, then settle.
	_centres.append(_points[0])
	while _centres.size() < CLUMPS:
		var far: int = 0
		var far_distance: float = -1.0
		for i: int in range(0, _points.size(), 3):
			var nearest: float = INF
			for centre: Vector3 in _centres:
				nearest = minf(nearest, centre.distance_squared_to(_points[i]))
			if nearest > far_distance:
				far_distance = nearest
				far = i
		_centres.append(_points[far])
	_owners.resize(_points.size())
	for round_index: int in 10:
		var sums: PackedVector3Array = PackedVector3Array()
		sums.resize(CLUMPS)
		var counts: PackedInt32Array = PackedInt32Array()
		counts.resize(CLUMPS)
		for i: int in _points.size():
			var best: int = 0
			var best_distance: float = INF
			for k: int in CLUMPS:
				var d: float = _centres[k].distance_squared_to(_points[i])
				if d < best_distance:
					best_distance = d
					best = k
			_owners[i] = best
			sums[best] += _points[i]
			counts[best] += 1
		for k: int in CLUMPS:
			if counts[k] > 0:
				_centres[k] = sums[k] / counts[k]
