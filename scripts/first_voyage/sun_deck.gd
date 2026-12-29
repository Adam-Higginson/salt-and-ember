extends "res://scripts/first_voyage/bay_joinery.gd"
## A porch outside the original rail, with a stair down to the twins’ repair bench.
const CANVAS: StandardMaterial3D = preload("res://assets/placeholder/materials/canvas.tres")
const NET := "res://assets/third_party/meshy/hammock/model/model.glb"
const TABLE := "res://assets/third_party/tripo/twins_table/twins_table_light.fbx"
const COIL := "res://assets/third_party/meshy/deck_rope_coil/model/model.glb"
const BARREL := "res://assets/third_party/meshy/barrel/model/model.glb"
const BED := Vector3(5.42, 0.34, -0.74)
const DROP := 2.5
var _observer: Node3D
var _sling: ThirdPartyModel


func build(observer: Node3D = null) -> void:
	_observer = observer
	name = "SunDeck"
	oak = _washed("c6a082")
	bark = _washed("97775e")
	faded = _washed("d9bb95")
	_floor(Vector3(5.45, 0, 0.1), 4.34, 4.24)
	# Leave the original stair and den doorway open. A second short stair rises
	# from the grass to meet the outside of the front rail, level with the boards.
	_floor(Vector3(2.13, 0, 3.03), 3.84, 1.62)
	_stair(Vector3(0.21, 0, 3.03), -1.94, 1.29, 6)
	_stair(Vector3(4.05, 0, 3.03), 3.03, DROP, 11)
	_floor(Vector3(6.12, -DROP, 0.91), 4.54, 5.86)
	for x: float in [3.41, 7.27]:
		for z: float in [-1.72, 1.98]:
			var top := Vector3(x, 0, z)
			rod(top + Vector3.DOWN * (DROP + 0.32), top, 0.16, bark)
			rod(top + Vector3.DOWN * 0.95, top + Vector3(1.05 if x < 5 else -1.05,
					-0.2, 0), 0.104, oak)
			if x < 5:
				rod(top + Vector3.DOWN * DROP, top + Vector3(-0.9, -0.81, 0), 0.19, bark)
			else:
				rod(top + Vector3.DOWN * DROP, top + Vector3(-2.74, -5.6, 0), 0.21, bark)
	_rail([Vector3(0.32, 0, 3.73), Vector3(2.12, 0, 3.73), Vector3(4.05, 0, 3.73),
			Vector3(5.56, -1.25, 3.73), Vector3(7.08, -DROP, 3.73),
			Vector3(8.28, -DROP, 3.73), Vector3(8.28, -DROP, 1.75),
			Vector3(8.28, -DROP, -0.08), Vector3(8.28, -DROP, -1.92),
			Vector3(6.14, -DROP, -1.92), Vector3(3.98, -DROP, -1.92)])
	_rail([Vector3(3.6, 0, -1.86), Vector3(5.41, 0, -1.86), Vector3(7.42, 0, -1.86),
			Vector3(7.42, 0, 0.1), Vector3(7.42, 0, 2.1), Vector3(5.71, 0, 2.1),
			Vector3(4.54, 0, 2.1)])
	_awning()
	_sling = art(NET, BED, Vector3(3.44, 0.78, 0.98), 0)
	art(TABLE, Vector3(5.7, -DROP, -1.21), Vector3(2.1, 0.84, 1.02), 0)
	art(COIL, Vector3(5.13, 0.84 - DROP, -1.17), Vector3(0.7, 0.14, 0.64), 0)
	art(BARREL, Vector3(4.45, -DROP, 0.07), Vector3(0.74, 0.94, 0.74), -0.3)
	rod(Vector3(5.7, -0.15, 0), Vector3(5.7, -0.55, 0), 0.012, ROPE)
	lamp(Vector3(5.7, -0.7, 0), glow)
	light_at(Vector3(5.7, -0.94, 0), 1.1, 3.6)


func present(built: bool, net: bool) -> void:
	visible = built
	_sling.visible = net
	_body.collision_layer = IslandPiece.SOLID_LAYER if built else 0


func at_hammock(feet: Vector3) -> bool:
	return _sling.is_visible_in_tree() and to_local(feet).distance_to(BED) < 1.54


func _washed(hex: String) -> StandardMaterial3D:
	var mat := stain(hex)
	mat.roughness = 0.95
	mat.metallic_specular = 0.12
	mat.uv1_scale = Vector3(0.62, 1.83, 1.83)
	return mat


func _floor(at: Vector3, width: float, length: float) -> void:
	var size := Vector3(width, 0.2, length)
	var rows: int = ceili(length / 0.26)
	var pitch: float = length / rows
	var timber: Array[Material] = [_washed("b7967d"), _washed("ceb197"), oak]
	for index: int in rows:
		var centre := at + Vector3(0, -0.09, -0.5 * length + pitch * (index + 0.5))
		var plank: Material = timber[index % 3]
		box(centre, Vector3(width, 0.18, pitch - 0.009), plank)
	box(at - Vector3.UP * 0.145, Vector3(width, 0.055, length), bark)
	solid(at - Vector3.UP * 0.1, size)
	for side: float in [-1.0, 1.0]:
		box(at + Vector3(0, -0.24, side * (length * 0.5 - 0.12)),
				Vector3(width, 0.22, 0.2), bark)


func _stair(top: Vector3, run: float, fall: float, count: int) -> void:
	var line := Vector3(run, -fall, 0)
	for i: int in count:
		box(top + line * ((i + 0.5) / count) - Vector3.UP * 0.054,
				Vector3(absf(run) / count + 0.036, 0.1, 1.59), oak if i % 2 else faded)
	var tilt: float = -atan(fall / run)
	solid(top + line * 0.5 - Vector3.UP * 0.066, Vector3(line.length(), 0.12, 1.58),
			Vector3(0, 0, tilt))
	for side: float in [-0.61, 0.61]:
		box(top + line * 0.5 + Vector3(0, -0.2, side),
				Vector3(line.length(), 0.21, 0.12), bark).rotation.z = tilt


func _rail(points: Array[Vector3]) -> void:
	for i: int in points.size():
		var base: Vector3 = points[i]
		rod(base - Vector3.UP * 0.23, base + Vector3.UP * 0.88, 0.076, oak)
		Rail.bind(self, base + Vector3.UP * 0.73, Vector3.UP, 0.081, 0.016, 4)
		if not i:
			continue
		var prev: Vector3 = points[i - 1]
		var gap: Vector3 = base - prev
		var rope := Rail.new()
		add_child(rope)
		rope.hang(prev + Vector3.UP * 0.73, base + Vector3.UP * 0.73, _observer)
		solid(prev.lerp(base, 0.5) + Vector3.UP * 0.34, Vector3(0.13, 0.74, gap.length()),
				Vector3(-asin(gap.normalized().y), atan2(gap.x, gap.z), 0))


func _awning() -> void:
	var a := Vector3(3.7, 2.32, -0.74)
	var b := Vector3(7.14, 3.46, -0.74)
	var c := Vector3(6.82, 2.42, 2.02)
	for tip: Vector3 in [a, b, c]:
		rod(Vector3(tip.x, 0, tip.z), tip + Vector3.UP * 0.13, 0.09, oak)
		Rail.bind(self, tip, Vector3.UP, 0.096, 0.023, 4)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in 12:
		for col: int in 20:
			for i: int in [0, 1, 2, 1, 3, 2]:
				var u: float = (col + i % 2) / 20.0
				var v: float = (row + (i >> 1)) / 12.0
				var pos: Vector3 = a.lerp(b.lerp(c, v), u)
				pos.y -= 0.27 * sin(PI * u) + 0.14 * u * sin(PI * v)
				var patch: bool = row >= 7 and row <= 10 and col >= 13 and col <= 16
				var edge: bool = row == 0 or row == 11 or col == 19
				var dye := Color("ffe4b5") if patch else Color("ffba6a")
				cloth.set_color(Color("a56233") if edge else dye)
				cloth.set_uv(Vector2(u, v * u))
				cloth.add_vertex(pos)
	cloth.generate_normals()
	var canvas: StandardMaterial3D = CANVAS.duplicate() as StandardMaterial3D
	canvas.albedo_color = Color("fff2db")
	canvas.emission_enabled = true
	canvas.emission = Color("ff9f39")
	canvas.emission_energy_multiplier = 0.13
	canvas.vertex_color_use_as_albedo = true
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	canvas.backlight_enabled = true
	canvas.backlight = Color("ffd699")
	piece(Vector3.ZERO, cloth.commit(), canvas)
	var start: Vector3 = a + Vector3.UP * 0.1
	var end: Vector3 = c + Vector3.UP * 0.1
	for index: int in 8:
		var left: Vector3 = start.lerp(end, float(index) / 8)
		var right: Vector3 = start.lerp(end, float(index + 1) / 8)
		rod(left, right, 0.018, ROPE)
		var flag := SurfaceTool.new()
		flag.begin(Mesh.PRIMITIVE_TRIANGLES)
		flag.add_vertex(left.lerp(right, 0.07))
		flag.add_vertex(left.lerp(right, 0.93))
		flag.add_vertex(left.lerp(right, 0.51) + Vector3(0, -0.29, 0.07))
		flag.generate_normals()
		piece(Vector3.ZERO, flag.commit(), stain("bd4432") if index % 2 == 0 else faded)
	light_at(Vector3(5.4, 1.85, 1.68), 1.65, 4.1)
	light_at(Vector3(3.03, 1.43, 3.48), 0.58, 3.14)
	var hook := Vector3(7.6, 2.74, -0.74)
	rod(hook, hook + Vector3.LEFT * 0.51, 0.031, oak)
	rod(hook, hook + Vector3.DOWN * 0.32, 0.014, ROPE)
	lamp(hook + Vector3.DOWN * 0.48, colour("53dcde", 1.2))
