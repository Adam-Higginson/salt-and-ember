@tool
extends RefCounted
## Broken rock faces below the stream lips. One coloured mesh per watercourse.

const CRAG: String = "res://assets/third_party/meshy/cliff/model/model.glb"
const BUTTRESS: String = "res://assets/third_party/meshy/cliff_corner/model/model.glb"
const LEDGE: String = "res://assets/third_party/meshy/waterfall_ledge/waterfall_ledge.glb"
const SPLITTER: String = "res://assets/third_party/meshy/waterfall_splitter/waterfall_splitter.glb"
const SHALE: Shader = preload("res://shaders/wet_shale.gdshader")
const ROCK: Texture2D = preload("res://assets/placeholder/textures/terrain/wet_rock_albedo.webp")
const OUTLINE: Array[Vector2] = [
	Vector2(-0.71, -1.0), Vector2(-1, 0.23), Vector2(-0.66, 0.85),
	Vector2(-0.12, 1.0), Vector2(0.6, 0.9), Vector2(1.0, 0.32), Vector2(0.79, -1.0)
]

var _mesh: SurfaceTool = SurfaceTool.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _details: Array[Node3D] = []
var _splitters: Array[Node3D] = []
var _mills: Array[Transform3D] = []
var _empty: bool = true


func _init(seed_value: int) -> void:
	_rng.seed = seed_value
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mesh.set_smooth_group(-1)


## The mill has a narrow cut on its stream side, from the pit to the sluice.
func reserve_race(mill: Transform3D) -> void:
	_mills.append(mill)


func _cut(point: Vector3, margin: float = 0.0) -> Vector3:
	for mill: Transform3D in _mills:
		var local: Vector3 = mill.affine_inverse() * point
		if local.z > -1.8 and local.z < 4.65 and absf(local.x) < 0.64 + margin:
			local.x = 0.64 + margin
			return mill * local
	return point


## [param clean] leaves out the plain slabs behind, where you can walk up to the foot of it.
func bank(lip: Vector3, downstream: Vector3, side: float, drop: float, clean: bool = false) -> void:
	_empty = false
	var outward: Vector3 = Vector3.UP.cross(downstream) * side
	# Cap the high falls, alternating banks between the spring and the mill.
	var high: bool = drop > 4.5
	var capped: bool = false
	var faced: bool = false
	if drop > 2.8:
		# Bury the foot below the pool. The ridged face leans into the spray.
		var foot: Vector3 = lip + outward * (0.66 if high else 0.52)
		foot.y -= drop + 0.38
		var height: float = drop + (0.21 if side > 0.0 else -0.29)
		var centre_face: Vector3 = foot + Vector3.UP * height * 0.5
		var facing: Vector3 = downstream.rotated(Vector3.UP, -side * 0.28)
		if high:
			centre_face -= outward * 0.19
			centre_face += downstream * 0.21
			faced = _detail(CRAG, centre_face, facing, height / 0.952)
		elif _cut(centre_face, 1.4) != centre_face:
			faced = _detail(CRAG, _cut(centre_face, 0.52), facing, height / 0.952, 0.42)
		else:
			faced = _detail(BUTTRESS, centre_face, facing, height / 0.747, 0.61)
		if (side > 0.0) == high:
			var edge: Vector3 = lip + outward * 0.24 - Vector3.UP * 0.43
			capped = _detail(LEDGE, _cut(edge, 1.02), downstream, 2.94 if high else 2.39)
		else:
			var toe: Vector3 = lip + downstream * 1.31 - outward * 0.28
			toe.y -= drop - 0.75
			var angle: Vector3 = downstream.rotated(Vector3.UP, side * 0.51)
			if _detail(SPLITTER, _cut(toe, 1.03), angle, 2.67 if high else 2.24):
				_splitters.append(_details[-1])
		if high:
			var shelf: Vector3 = lip + downstream * 0.61 + outward * 0.43
			shelf.y -= drop * (0.57 if capped else 0.34)
			_detail(LEDGE, shelf, downstream.rotated(Vector3.UP, side * 1.14), 2.81)
	if clean and faced:
		return
	# Toe, shoulder and a tilted slab backing onto the cliff. Each extends into the bed.
	for j: int in 4:
		var h: float = drop * _rng.randf_range(0.82, 1.01)
		var centre: Vector3 = lip + outward * (j * 0.49 - 0.10)
		if j == 0 and capped:
			h -= 0.35
		elif j == 1:
			h *= _rng.randf_range(0.31, 0.68)
			centre += downstream * 0.39
		elif j == 2:
			h *= 0.71
			centre -= downstream * 0.52
		elif j == 3:
			centre += downstream * 0.12 - outward * 0.89
			h *= _rng.randf_range(0.13, 0.31)
		centre.y -= drop + 0.44
		if faced:
			# Retain a recessed dark seam behind the painted cliff and its ledges.
			centre -= downstream * 0.42
			h *= 0.83
		_slab(centre, downstream, outward, h + 0.44, j == 1)


func _detail(path: String, centre: Vector3, face: Vector3, size: float,
		breadth: float = 1.0) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var scene: PackedScene = load(path) as PackedScene
	if not scene:
		return false
	var detail: Node3D = scene.instantiate() as Node3D
	var scale: Vector3 = Vector3(breadth, 1.0, breadth) * size
	detail.transform = Transform3D(Basis.looking_at(-face) * Basis.from_scale(scale), centre)
	_details.append(detail)
	return true


func finish(parent: Node3D) -> void:
	if _empty:
		return
	# Close the downhill edge of the head pond without blocking the sluice.
	for mill: Transform3D in _mills:
		var bank_face: Vector3 = mill * Vector3(-2.28, 2.44, 4.85)
		var front: Vector3 = -mill.basis.z.normalized()
		if not _detail(BUTTRESS, bank_face, front, 8.09, 0.42):
			for offset: float in [3.95, 4.92, 5.83]:
				var foot: Vector3 = mill * Vector3(-2.08, -0.38, offset)
				_slab(foot, -mill.basis.x, front, 5.82, false)
	_mesh.generate_normals()
	var rock: MeshInstance3D = MeshInstance3D.new()
	rock.name = "WetShale"
	rock.mesh = _mesh.commit()
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHALE
	material.set_shader_parameter(&"stone", ROCK)
	rock.material_override = material
	parent.add_child(rock)
	for detail: Node3D in _details:
		parent.add_child(detail)


## The slabs stood in the way of the falls, for the water to break on. The
## ledges beside a fall only brush it.
func in_the_way() -> Array[Node3D]:
	return _splitters


func _slab(base: Vector3, flow: Vector3, out: Vector3, height: float, low: bool) -> void:
	var width: float = _rng.randf_range(0.49, 0.85)
	var lean: float = _rng.randf_range(-0.27, 0.36)
	var brow: Vector3 = base + Vector3.UP * height + out * lean - flow * 0.18
	var rim: Array[Vector3] = []
	var foot: Array[Vector3] = []
	var shade: Color = Color("685967").lerp(Color("93806d"), _rng.randf())
	var moss: Color = Color("667440").lerp(Color("939346"), _rng.randf())
	for edge: Vector2 in OUTLINE:
		var offset: Vector3 = out * edge.x * width + flow * edge.y * _rng.randf_range(0.70, 1.12)
		rim.append(brow + offset * 0.74 + Vector3.UP * (edge.x * lean + _rng.randf_range(-0.13, 0.02)))
		foot.append(base + offset * 1.21 + flow * 0.43)
	for i: int in rim.size():
		var a: Vector3 = rim[i - 1]
		var b: Vector3 = rim[i]
		var c: Vector3 = foot[i]
		var d: Vector3 = foot[i - 1]
		var col: Color = shade * _rng.randf_range(0.77, 1.11)
		col.a = 1.0
		var edge_a: Vector3 = a.lerp(d, 0.13) + flow * 0.11
		var edge_b: Vector3 = b.lerp(c, 0.13) + flow * 0.11
		# Fracture the long face along an oblique shelf rather than a sheer extrusion.
		var shoulder_a: Vector3 = _shoulder(edge_a, d, flow, height)
		var shoulder_b: Vector3 = _shoulder(edge_b, c, flow, height)
		var wet: Color = col.darkened(0.29)
		_tri(d, c, shoulder_a, col.darkened(0.46), wet, wet)
		_tri(shoulder_a, c, shoulder_b, wet, wet, col)
		_tri(shoulder_a, shoulder_b, edge_a, col, wet, col)
		_tri(edge_a, shoulder_b, edge_b, col, wet, col)
		var cap: Color = moss if low or i % 3 != 0 else shade
		_tri(edge_a, edge_b, b, col, col, cap)
		_tri(edge_a, b, a, col, cap, cap)
		_tri(a, b, brow, cap, cap, moss.lightened(0.1))
		if i in [2, 3, 4]:
			_fronds(a.lerp(b, 0.5), flow, out, moss)


func _shoulder(top: Vector3, base: Vector3, flow: Vector3, height: float) -> Vector3:
	var slope: float = sin(top.x * 2.3 + top.z * 1.7)
	var offset: float = minf(height * 0.11, 0.42) * (0.63 + slope * 0.37)
	return top.lerp(base, 0.46 + slope * 0.16) + flow * offset


func _fronds(at: Vector3, flow: Vector3, out: Vector3, green: Color) -> void:
	for i: int in 9:
		var angle: float = _rng.randf_range(-1.9, 1.9)
		var dir: Vector3 = flow * cos(angle) + out * sin(angle)
		var width: Vector3 = dir.cross(Vector3.UP) * 0.036
		var tip: Vector3 = at + dir * _rng.randf_range(0.16, 0.44)
		var mid: Vector3 = at.lerp(tip, 0.48) + Vector3.UP * _rng.randf_range(0.08, 0.23)
		tip.y += _rng.randf_range(-0.27, 0.1)
		var sun: Color = green.lightened(0.17)
		_tri(at, mid - width, mid + width, green.darkened(0.32), green, sun)
		_tri(mid - width, tip, mid + width, green, sun, sun)


func _tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_mesh.set_color(ca)
	_mesh.add_vertex(_cut(a))
	_mesh.set_color(cb)
	_mesh.add_vertex(_cut(b))
	_mesh.set_color(cc)
	_mesh.add_vertex(_cut(c))
