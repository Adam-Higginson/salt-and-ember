extends "res://scripts/great_mooring/cistern/chamber.gd"
## Flooded masonry below the mill. Water is a datum for the shore, not a walking surface.

const SEA: Color = Color("0d394c")
const VEIN: Color = Color("46d3d8")
const ROOT: Color = Color("4c3733")
const SLATE: Color = Color("425362")
const PATINA: Color = Color("88704b")
const LICHEN: Color = Color("939686")


func grotto(x: float, z: float, water_y: float) -> void:
	lamp(Vector3(0, 7, 4), Color("78a6cc"), 27, 2.4)
	block(Vector3.UP * water_y, Vector3(x * 2, 0.12, z * 2), SEA)
	block(Vector3.UP * 19, Vector3(x * 2, 1, z * 2), DARK)
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * x, 5, 0), Vector3(1, 30, z * 2), DARK, Basis.IDENTITY, true)
		block(Vector3(0, 5, s * z), Vector3(x * 2, 30, 1), DARK, Basis.IDENTITY, true)
		for i: int in 10:
			var foot: Vector3 = Vector3(s * (x - 1.3), 0, lerpf(-z, z, (i + 0.5) / 10.0))
			drum(foot, 1.3, 40, SLATE)
			drum(foot + Vector3.UP * 4, 1.36, 0.33, PATINA if room_id == 11 else DARK)
			var tide: Vector3 = foot + Vector3.UP * water_y
			if not fit(MODEL_PILLAR, tide + Vector3.UP * 0.7, Vector3(2.92, 2.4, 2.92)):
				_tide_mark(tide, 1.3)
			var root: Vector3 = foot + Vector3.UP * 17
			# The thick end of the root lies along local +X. Seat it in the pillar.
			var sweep: Basis = Basis(Vector3.BACK, s * 1.07)
			if s < 0:
				sweep *= Basis(Vector3.UP, PI)
			var tip: Vector3 = root + Vector3(-2.5 * s, -5, sin(i) * 0.8)
			if not fit(MODEL_ROOT, tip, Vector3(11.2, 2.2, 2.1), sweep):
				for j: int in 5:
					var next: Vector3 = root + Vector3(-s, -2.0, sin(i + j) * 2)
					span(root, next, 1.4 - j * 0.25, 1.4 - j * 0.25, ROOT)
					root = next
			if i % 2 == 0:
				lamp(foot + Vector3(-s * 2, 3, 0), VEIN, 10, 0.84)


func _tide_mark(at: Vector3, radius: float) -> void:
	# Clinging salt crust fractures into individual white flecks above the waterline.
	var count: int = ceili(radius * 44)
	for i: int in count:
		var turn: Basis = Basis(Vector3.UP, i * TAU / count)
		var height: float = 0.1 + 0.42 * pow(absf(sin(i * 17.7 + at.x)), 6)
		var point: Vector3 = at + turn.z * radius + Vector3.UP * (height * 0.51 + 0.045)
		var hue: Color = LICHEN if i % 3 != 1 else Color("647380")
		block(point, Vector3(0.15, height, 0.048), hue, turn * Basis(Vector3.BACK, 0.08))
		if i % 17 == 0:
			moss(point + turn.z * 0.05 + Vector3.UP * 0.34, 0.49, 0.34, turn)


func taper(at: Vector3, top: float, bottom: float, height: float, tint: Color,
		holder: Node3D = self) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.radial_segments = 24
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.material = Finish.surface(tint, false)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.position = at
	holder.add_child(view)
	return view


func hoop(at: Vector3, radius: float, thickness: float, tint: Color,
		axis: Vector3 = Vector3.UP, holder: Node3D = self) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius - thickness
	mesh.rings = 36
	mesh.ring_segments = 9
	mesh.material = Finish.surface(tint, false)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)), at)
	holder.add_child(view)
	return view


func arch(at: Vector3) -> void:
	if fit(MODEL_ARCH, at + Vector3.UP * 2.74, Vector3(5.9, 5.52, 1.32)):
		for side: float in [-1, 1]:
			var jamb: Vector3 = at + Vector3.RIGHT * side * 2.1
			barrier(jamb + Vector3.UP * 2, Vector3(1, 4, 1))
			if room_id != 12:
				_lamp(jamb + Vector3(0, 2.5, 0.82), 8)
	else:
		for s: float in [-1.0, 1.0]:
			var foot: Vector3 = at + Vector3.RIGHT * s * 2.1
			block(foot + Vector3.UP * 2, Vector3(1, 4, 1), STONE, Basis.IDENTITY, true)
			block(foot + Vector3.UP * 3.7, Vector3(1.3, 0.4, 1.3), OAK)
			block(foot + Vector3(0, 3.72, 0.67), Vector3(0.4, 0.46, 0.11), IRON)
			block(foot + Vector3(0, 3.72, 0.76), Vector3.ONE * 0.14, PATINA)
			block(foot + Vector3(0, 2.5, 0.55), Vector3(0.35, 1.31, 0.17), END)
			if room_id != 12:
				_lamp(foot + Vector3(0, 2.5, 0.78), 8)
			block(at + Vector3(1.36 * s, 1.74, 0.46), Vector3(0.44, 3.46, 0.42), END)
			for y: float in [0.26, 3.11]:
				block(at + Vector3(1.36 * s, y, 0.46), Vector3(0.5, 0.21, 0.47), IRON)
				drum(at + Vector3(1.36 * s, y, 0.71), 0.063, 0.078, PATINA, Vector3.BACK)
			moss(foot + Vector3(0.25, 0.33, 0.54), 0.67, 0.31)
		block(at + Vector3.UP * 4.35, Vector3(5.7, 0.85, 1.64), SLATE)
		block(at + Vector3.UP * 3.7, Vector3(5.46, 0.46, 1.26), END)
		block(at + Vector3.UP * 3.42, Vector3(3.04, 0.17, 1.13), OAK)
	block(at + Vector3.UP * 2, Vector3(3.2, 4, 0.45), DARK, Basis.IDENTITY, true)
	if not fit(MODEL_GATE, at + Vector3(0, 1.7, 0.33), Vector3(3.25, 3.4, 0.24)):
		for i: int in 9:
			var board: Color = END if i % 3 == 0 else OAK
			block(at + Vector3((i - 4) * 0.264, 1.67, 0.34), Vector3(0.249, 3.31, 0.2), board)
	block(at + Vector3(0, 0.12, 0.48), Vector3(2.24, 0.17, 0.11), PATINA)


## Each shore keeps one flat collision plane, even where a stone has chipped away.
func landing(at: Vector3, size: Vector3, tint: Color, wooden: bool = false) -> void:
	var asset: String = MODEL_DECK if wooden else MODEL_SLAB
	if not ResourceLoader.exists(asset):
		block(at, size, tint, Basis.IDENTITY, true)
		return
	barrier(at, size)
	block(at + Vector3.DOWN * 0.045, size - Vector3.UP * 0.09, DARK)
	var cols: int = ceili(size.x / 3.6)
	var rows: int = ceili(size.z / (3.0 if wooden else 2.1))
	var tile: Vector3 = Vector3(size.x / cols, 0.19, size.z / rows)
	for row: int in rows:
		for col: int in cols:
			var offset: Vector3 = Vector3(col + 0.5, 0, row + 0.5) * tile
			var centre: Vector3 = at - size * 0.5 + offset
			centre.y = at.y + size.y * 0.5 - tile.y * 0.5 + 0.01
			var turn: Basis = Basis(Vector3.UP, PI * ((col + row) % 2))
			fit(asset, centre, tile, turn)


func pile(at: Vector3, size: Vector3) -> void:
	if not fit(MODEL_SPOKE, at, size):
		block(at, size, END)


func chunk(parent: Node3D, at: Vector3, size: Vector3, colour: Color) -> MeshInstance3D:
	return piece(size, colour, at, parent)


## A carved outline in the XY plane, with a chipped front lip and a deep return.
func relief(at: Vector3, outline: Array[Vector2], depth: float, tint: Color,
		holder: Node3D = self) -> MeshInstance3D:
	var points: PackedVector2Array = PackedVector2Array(outline)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()
	var centre: Vector2 = Vector2.ZERO
	for p: Vector2 in points:
		centre += p
	centre /= points.size()
	var front: PackedVector3Array = []
	var lip: PackedVector3Array = []
	var back: PackedVector3Array = []
	for p: Vector2 in points:
		var inset: Vector2 = p.lerp(centre, 0.082)
		front.append(Vector3(inset.x, inset.y, 0))
		lip.append(Vector3(p.x, p.y, -minf(depth * 0.25, 0.13)))
		back.append(Vector3(p.x, p.y, -depth))
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(points)
	for i: int in range(0, tris.size(), 3):
		for j: int in 3:
			tool.add_vertex(front[tris[i + 2 - j]])
		for j: int in 3:
			tool.add_vertex(back[tris[i + j]])
	for i: int in points.size():
		var j: int = (i + 1) % points.size()
		for corner: Vector3 in [front[i], front[j], lip[j], lip[j], lip[i], front[i],
				lip[i], lip[j], back[j], back[j], back[i], lip[i]]:
			tool.add_vertex(corner)
	tool.generate_normals()
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = tool.commit()
	view.material_override = Finish.surface(tint, false)
	view.position = at
	holder.add_child(view)
	return view
