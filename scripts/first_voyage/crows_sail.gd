extends "res://scripts/first_voyage/bay_joinery.gd"
## The twins tied a scrap of old sail over the bench and stitched their flag onto the hem.

const CLOTH: Shader = preload("res://shaders/crows_sail.gdshader")
const CANVAS: Texture2D = preload("res://assets/placeholder/ship/cloth_paint.png")
const CREST: Texture2D = preload("res://assets/placeholder/bay_flag.svg")
const FOOT: Vector3 = Vector3(2.52, 2.28, -1.79)
const PEAK: Vector3 = Vector3(0.83, 3.44, -0.43)
const TIP: Vector3 = Vector3(2.0, 2.31, 1.45)
const POLE: Vector3 = Vector3(-2.48, 3.13, 0.76)


func build() -> void:
	name = "CrowsSail"
	# The diagonal yard supports the high clew, leaving the sightline open.
	_spar(Vector3(2.48, -0.15, -1.66), FOOT)
	_spar(Vector3(2.05, -0.15, 1.17), TIP)
	_spar(Vector3(2.47, 1.52, -1.71), PEAK)
	rod(PEAK, TIP, 0.029, ROPE)
	rod(FOOT, PEAK, 0.029, ROPE)
	_spar(Vector3(-2.4, -0.12, 0.72), POLE)
	ring(POLE + Vector3.UP * 0.07, 0.073, 0.018, brass)
	for panel: int in 3:
		_cloth(panel)
	_lantern()
	_bench()


func _spar(base: Vector3, top: Vector3) -> void:
	var along: Vector3 = (top - base).normalized()
	rod(base, top + along * 0.16, 0.062, oak)
	for i: int in range(-2, 3):
		var at: Vector3 = top + along * (0.035 * i)
		var knot: MeshInstance3D = ring(at, 0.076, 0.022, ROPE)
		knot.quaternion = Quaternion(Vector3.UP, along)
	rod(top + along * 0.142, top + along * 0.16, 0.064, bark)


func _cloth(panel: int) -> void:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = CLOTH
	paint.set_shader_parameter(&"canvas", CANVAS)
	paint.set_shader_parameter(&"crest", CREST)
	paint.set_shader_parameter(&"panel", panel)
	var fabric: SurfaceTool = SurfaceTool.new()
	fabric.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 22 if panel == 0 else 10
	var cols: int = 32
	for j: int in rows + 1:
		for i: int in cols + 1:
			var u: float = float(i) / cols
			var v: float = float(j) / rows
			fabric.set_uv(Vector2(u, v))
			fabric.add_vertex(_cloth_point(panel, u, v))
			if i > 0 and j > 0:
				var k: int = j * (cols + 1) + i
				for index: int in [k - cols - 2, k - cols - 1, k, k, k - 1, k - cols - 2]:
					fabric.add_index(index)
	fabric.generate_normals()
	piece(Vector3.ZERO, fabric.commit(), paint)


func _cloth_point(panel: int, u: float, v: float) -> Vector3:
	if panel == 2:
		# Taper the cloth to two loose tails opposite the lashing.
		var length: float = 1.58 - (1.0 - absf(2.0 * v - 1.0)) * 0.53
		return POLE + Vector3(-u * length, -0.13 - v * (0.53 - 0.15 * u)
				+ 0.045 * sin(9.5 * u), 0.13 * sin(7.8 * u))
	var edge: Vector3 = FOOT.lerp(PEAK, u)
	edge.y -= 0.021 * sin(PI * u)
	if panel == 1:
		var depth: float = 0.16 + 0.70 * u + 0.035 * sin(u * 17.0)
		return edge + Vector3(-0.12 * v, -depth * v, -0.13 * v + 0.026 * sin(u * 32.0) * v)
	var back: Vector3 = Vector3(3.04, 2.34, 0.64).lerp(TIP, u)
	var at: Vector3 = edge.lerp(back, v)
	at.y -= sin(PI * v) * (0.17 + 0.046 * sin(17.0 * u))
	return at


func _lantern() -> void:
	var hook: Vector3 = FOOT.lerp(PEAK, 0.43)
	var at: Vector3 = hook - Vector3.UP * 0.94
	var lamp_paper: ShaderMaterial = ShaderMaterial.new()
	lamp_paper.shader = preload("res://shaders/den_paper.gdshader")
	var bronze: StandardMaterial3D = colour("663812")
	bronze.metallic = 0.52
	bronze.roughness = 0.46
	var eye: Vector3 = at + Vector3.UP * 0.36
	rod(hook, eye + Vector3.UP * 0.042, 0.017, ROPE)
	rod(eye + Vector3.UP * 0.039, eye + Vector3.UP * 0.069, 0.025, bronze)
	ring(eye, 0.052, 0.009, bronze).rotation.x = PI * 0.5
	var shade: ThirdPartyModel = ThirdPartyModel.new()
	shade.path = "res://assets/third_party/tripo/bay_lamp/model.glb"
	shade.surface = lamp_paper
	shade.tint = Color("ffac44")
	shade.fit_size = Vector3(0.49, 0.58, 0.49)
	shade.position = at - Vector3.UP * 0.24
	add_child(shade)
	if shade.model == null:
		lamp(at, glow)
	else:
		# The paper is slightly wider than it is tall. Fit four bent wires
		# to the measured shade, disappearing into the end caps.
		var middle: Vector3 = at + Vector3.UP * 0.014
		for i: int in 4:
			var rib: MeshInstance3D = ring(middle, 0.216, 0.006, bronze)
			rib.rotation = Vector3(PI * 0.5, PI * i * 0.25, 0.0)
			rib.scale.z = 0.92
		for j: int in range(-3, 4):
			var y: float = 0.052 * j
			var radius: float = 0.216 * sqrt(1.0 - pow(y / 0.199, 2.0))
			ring(middle + Vector3.UP * y, radius, 0.0045, bronze)
	light_at(at, 1.22, 2.75)


func _bench() -> void:
	var page: StandardMaterial3D = colour("f7e1ac")
	var leather: StandardMaterial3D = colour("773c2a")
	var crease: Vector3 = Vector3(1.73, 0.55, -0.82)
	for side: int in [-1, 1]:
		var middle: Vector3 = crease + Vector3.BACK * 0.103 * side
		box(middle - Vector3.UP * 0.021, Vector3(0.31, 0.012, 0.22), leather).rotation.x = -0.12 * side
		box(middle, Vector3(0.30, 0.032, 0.204), page).rotation.x = -0.12 * side
	# Pencil studies of the ships, in ink on the two facing pages.
	var ink: StandardMaterial3D = colour("67473c")
	for i: int in 2:
		var keel: Vector3 = crease + Vector3(-0.05, 0.019, -0.092 if i == 0 else 0.102)
		var size: float = 0.095 if i == 0 else 0.063
		var slope: Vector3 = Vector3(0, -0.12 if i == 0 else 0.12, 1.0)
		for seg: Vector2 in [Vector2(1.38, 0), Vector2(0.22, 0.6), Vector2(0.22, -0.62)]:
			var end: Vector3 = keel + (Vector3.RIGHT * seg.x + slope * seg.y) * size
			rod(keel, end, 0.0028, ink)
			if seg.y != 0:
				rod(end, keel + Vector3.RIGHT * size * 1.38, 0.0021, ink)
		rod(keel - slope * 0.074, keel + slope * 0.074, 0.004, ink)
	var nib: Vector3 = crease + Vector3(0.08, 0.036, 0.16)
	rod(nib, nib + Vector3(-0.17, -0.009, -0.078), 0.008, brass)
	rod(nib, nib + Vector3(0.018, 0.0, 0.008), 0.004, ink)
	var apple: Vector3 = Vector3(1.78, 0.591, -1.16)
	var fruit: SphereMesh = SphereMesh.new()
	fruit.height = 0.174
	fruit.radius = 0.091
	fruit.radial_segments = 18
	fruit.rings = 10
	piece(apple, fruit, colour("bd3422"))
	var stalk: Vector3 = apple + Vector3(0.026, 0.126, 0)
	rod(apple, stalk, 0.009, bark)
	var leaf: MeshInstance3D = piece(stalk - Vector3(0.03, 0.008, 0), fruit, colour("809445"))
	leaf.scale = Vector3(0.48, 0.053, 0.18)
	leaf.rotation.z = -0.26
