extends "res://scripts/first_voyage/bay_joinery.gd"
## The twins built the lookout like a little ship. Local +Z is the stem.
## An opening on the port side meets the top of the winding stair.

const PANEL := "res://assets/third_party/tripo/bay_panel/model_Color_01a2b991-9577-7148-8f40-d96bbc9e2e28.jpg"
const SIDE: Array[Vector2] = [
	Vector2(2.52, -2.0), Vector2(2.61, -0.28), Vector2(2.55, 0.48),
	Vector2(2.13, 1.49), Vector2(1.21, 2.22), Vector2(0, 2.65)]
const HONEY := Color(1.0, 0.89, 0.74)
const DARK := Color(0.64, 0.49, 0.4)
const GOLD := Color(1.0, 0.72, 0.37)
const PAINT := Color(0.11, 0.56, 1.0)
const HEMP := Color(0.71, 0.46, 0.225)
const TAR := Color(0.22, 0.16, 0.12)

var _boards := SurfaceTool.new()
var _cord := SurfaceTool.new()
var _cut: int = 0
var _lay: float = 0.0


func build() -> void:
	_boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cord.begin(Mesh.PRIMITIVE_TRIANGLES)
	_floorboards()
	var rim: Array[Vector3] = []
	for i: int in SIDE.size() * 2 - 1:
		var v: Vector2 = SIDE[mini(i, 2 * SIDE.size() - 2 - i)]
		rim.append(Vector3(-v.x if i < SIDE.size() else v.x, 0, v.y))
	rim.append(Vector3(1.12, 0, -2.0))
	rim.append(Vector3(-0.32, 0, -2.0))
	rim.append(Vector3(-1.46, 0, -2.0))
	for i: int in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		if i > 0:
			_strakes(a, b)
			_line(a, b)
			var tilt: float = atan2(b.x - a.x, b.z - a.z)
			solid((a + b) * 0.5 + Vector3.UP * 0.4, Vector3(0.17, 0.88,
					a.distance_to(b) + 0.04), Vector3.UP * tilt)
		_bollard(a, i)
	_braces()
	_deck_shape(rim)
	var timber := StandardMaterial3D.new()
	if ResourceLoader.exists(PANEL):
		timber.albedo_texture = load(PANEL) as Texture2D
	else:
		timber.albedo_texture = WOOD.albedo_texture
	timber.vertex_color_use_as_albedo = true
	timber.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	timber.roughness = 0.86
	piece(Vector3.ZERO, _boards.commit(), timber).name = "Strakes"
	var hemp := StandardMaterial3D.new()
	hemp.vertex_color_use_as_albedo = true
	hemp.roughness = 0.9
	# Sample one strand across the lay of the rope. Wrapped UVs keep
	# the twist continuous around knots as well as on the longer runs.
	var fibre := Gradient.new()
	fibre.offsets = PackedFloat32Array([0, 0.16, 0.35, 0.66, 0.88, 1])
	fibre.colors = PackedColorArray([Color("745544"), Color("debc90"),
			Color.WHITE, Color("f8e8cf"), Color("c6a276"), Color("745544")])
	var thread := GradientTexture1D.new()
	thread.gradient = fibre
	thread.width = 64
	hemp.albedo_texture = thread
	piece(Vector3.ZERO, _cord.commit(), hemp).name = "Rigging"
	_boards.clear()
	_cord.clear()


func _deck_shape(rim: Array[Vector3]) -> void:
	var corners := PackedVector3Array()
	for p: Vector3 in rim:
		corners.append(p)
		corners.append(p - Vector3.UP * 0.17)
	var block := ConvexPolygonShape3D.new()
	block.points = corners
	var foot := CollisionShape3D.new()
	foot.shape = block
	_body.add_child(foot)


func _edge(z: float) -> float:
	for i: int in range(1, SIDE.size()):
		var to: Vector2 = SIDE[i]
		if z <= to.y:
			var from: Vector2 = SIDE[i - 1]
			return lerpf(from.x, to.x, inverse_lerp(from.y, to.y, z))
	return 0.0


func _floorboards() -> void:
	const WIDTH: float = 4.65 / 21.0
	for i: int in 21:
		var z: float = -2.0 + WIDTH * (i + 0.5)
		var half: float = _edge(z - WIDTH * 0.5)
		var join: float = sin(i * 2.75) * half * 0.62
		for side: int in [-1, 1]:
			var a := Vector3(join + side * 0.005, -0.074, z)
			var b := Vector3(half * side, -0.074, z)
			var tint: Color = HONEY.lerp(DARK, 0.1 + 0.1 * sin(45 * i + side))
			_timber(a, b, WIDTH - 0.006, 0.148, tint)
			_tube(a + Vector3(0.064 * side, 0.073, 0),
					a + Vector3(0.064 * side, 0.077, 0), 0.013, TAR)


func _rise(at: Vector3) -> float:
	return 0.24 + 0.29 * pow(maxf(at.z / 2.65, 0.0), 3.0)


func _strakes(a: Vector3, b: Vector3) -> void:
	var run: Vector3 = a.direction_to(b)
	var outside: Vector3 = run.cross(Vector3.UP)
	var from: Vector3 = a + Vector3.UP * _rise(a) - run * 0.04
	var to: Vector3 = b + Vector3.UP * _rise(b) + run * 0.04
	_timber(from, to, 0.245, 0.105, HONEY)
	_timber(from - Vector3.UP * 0.075, to - Vector3.UP * 0.075, 0.19, 0.05, GOLD)
	for row: int in 4:
		var lift: Vector3 = Vector3.DOWN * (0.175 + row * 0.18)
		lift -= outside * (0.012 + 0.023 * row)
		var tint: Color = [PAINT, Color(1.0, 0.98, 0.9), HONEY, DARK][row]
		_timber(from + lift, to + lift, 0.139, 0.202, tint)
	# Rivet holes and worn edges on the hand-painted band.
	for i: int in [1, 5]:
		var bolt: Vector3 = from.lerp(to, i / 6.0) + Vector3.DOWN * 0.17
		_tube(bolt, bolt + outside * 0.065, 0.017, TAR)
	for i: int in 6:
		var chip: Vector3 = from.lerp(to, 0.08 + i * 0.158)
		chip += Vector3.DOWN * (0.117 + 0.1 * absf(sin(i * 4.39 + a.x)))
		chip += outside * 0.06
		_timber(chip, chip + run * (0.04 + 0.08 * absf(sin(i))), 0.008, 0.012, HONEY)


func _bollard(p: Vector3, index: int) -> void:
	var foot: Vector3 = p - Vector3.UP * 0.57
	var high: float = 0.99 + 0.055 * sin(index * 1.86)
	var lean: Vector3 = p.normalized() * 0.065
	if index == SIDE.size() - 1:
		high = 1.23
		lean *= 2.8
	var top: Vector3 = p + Vector3.UP * high + lean
	_timber(foot, top, 0.216, 0.225, HONEY if index % 2 else GOLD)
	_timber(top - Vector3.UP * 0.07, top, 0.224, 0.232, HONEY)
	var knot: Vector3 = p + Vector3.UP * 0.81 + lean * 0.85
	_lay = 0.0
	for i: int in 28:
		var start: float = TAU * i / 10
		var end: float = TAU * (i + 1) / 10
		var a: Vector3 = knot + Vector3(0.135 * cos(start), (i - 14) * 0.0062, 0.135 * sin(start))
		var b: Vector3 = knot + Vector3(0.135 * cos(end), (i - 13) * 0.0062, 0.135 * sin(end))
		_tube(a, b, 0.035, HEMP)
	# A last diagonal turn secures the stacked wraps. Leave the end tucked in.
	for i: int in 12:
		var a: float = TAU * i / 12
		var b: float = TAU * (i + 1) / 12
		var first := Vector3(0.175 * cos(a), sin(a - 1.0) * 0.11, 0.175 * sin(a))
		var last := Vector3(0.175 * cos(b), sin(b - 1.0) * 0.11, 0.175 * sin(b))
		_tube(knot + first, knot + last, 0.03, HEMP)
	if index == 2 or index == 8:
		var outer: Vector3 = Vector3.LEFT if index == 2 else Vector3.RIGHT
		var chain: StandardMaterial3D = colour("574437")
		chain.metallic = 0.68
		rod(p, p + outer * 0.19, 0.04, chain)
		ring(p + outer * 0.16 + Vector3.DOWN * 0.11, 0.135, 0.026, chain).rotation.z = PI / 2


func _line(a: Vector3, b: Vector3) -> void:
	a += a.normalized() * 0.05
	b += b.normalized() * 0.05
	_lay = 0.0
	var previous: Vector3 = a + Vector3.UP * 0.81
	for i: int in range(1, 13):
		var t: float = i / 12.0
		var next: Vector3 = a.lerp(b, t) + Vector3.UP * (0.81 - 0.45 * t * (1.0 - t))
		_tube(previous, next, 0.044, HEMP)
		previous = next


func _braces() -> void:
	for z: float in [-1.59, 0.33, 1.54]:
		var reach: float = _edge(z) + 0.035
		_timber(Vector3(-reach, -0.295, z), Vector3(reach, -0.295, z), 0.29, 0.3, DARK)
		for side: int in [-1, 1]:
			_timber(Vector3(0, -1.88, z), Vector3(side * (reach - 0.25), -0.36, z),
					0.225, 0.285, HONEY)
	_timber(Vector3(0, -1.81, -2.18), Vector3(0, -1.81, 1.7), 0.31, 0.32, DARK)
	_timber(Vector3(0, -1.9, 1.58), Vector3(0, -0.21, 2.61), 0.245, 0.295, HONEY)
	_timber(Vector3(-2.52, -0.2, -2.0), Vector3(-2.61, -0.2, -0.28), 0.2, 0.35, HONEY)


# All the fitted timber and cord batch into two surfaces. Lay the grain of
# the panel atlas along the cut rather than along world axes.
func _timber(a: Vector3, b: Vector3, width: float, height: float, stain_tint: Color) -> void:
	var along: Vector3 = a.direction_to(b)
	var cross: Vector3 = along.cross(Vector3.UP)
	if cross.length_squared() < 0.15:
		cross = along.cross(Vector3.BACK)
	cross = cross.normalized()
	var up: Vector3 = cross.cross(along)
	var w: float = width * 0.5
	var h: float = height * 0.5
	var bevel: float = minf(0.018, minf(w, h) * 0.24)
	var profile: Array[Vector2] = [Vector2(w, h - bevel), Vector2(w - bevel, h),
			Vector2(-w + bevel, h), Vector2(-w, h - bevel), Vector2(-w, -h + bevel),
			Vector2(-w + bevel, -h), Vector2(w - bevel, -h), Vector2(w, -h + bevel)]
	_cut += 1
	var grain: float = fposmod(_cut * 0.07561, 0.41) + 0.026
	var start: float = 0.335 + 0.046 * sin(_cut * 2.18)
	var span: float = minf(a.distance_to(b) * 0.135, 0.28)
	for i: int in profile.size():
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[(i + 1) % profile.size()]
		var v: Vector3 = cross * p.x + up * p.y
		var f: Vector3 = cross * q.x + up * q.y
		var normal: Vector3 = along.cross(f - v).normalized()
		var tint: Color = stain_tint if i % 2 == 1 else stain_tint.lightened(0.15)
		var uv := Vector2(start, grain)
		var du := Vector2(span, 0)
		var dv := Vector2(0, minf(v.distance_to(f) * 0.09, 0.02))
		_vertex(_boards, a + v, normal, tint, uv)
		_vertex(_boards, a + f, normal, tint, uv + dv)
		_vertex(_boards, b + f, normal, tint, uv + du + dv)
		_vertex(_boards, b + f, normal, tint, uv + du + dv)
		_vertex(_boards, b + v, normal, tint, uv + du)
		_vertex(_boards, a + v, normal, tint, uv)
		_vertex(_boards, a, -along, tint, uv)
		_vertex(_boards, a + f, -along, tint, uv + dv)
		_vertex(_boards, a + v, -along, tint, uv + dv)
		_vertex(_boards, b, along, tint, uv)
		_vertex(_boards, b + v, along, tint, uv + dv)
		_vertex(_boards, b + f, along, tint, uv + dv)


func _tube(a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var along: Vector3 = a.direction_to(b)
	var cross: Vector3 = along.cross(Vector3.UP)
	if cross.length_squared() < 0.15:
		cross = along.cross(Vector3.BACK)
	cross = cross.normalized()
	var up: Vector3 = cross.cross(along)
	var edge: Vector3 = cross
	var turns: float = a.distance_to(b) / (radius * 1.48)
	# Overlap the ends so a line stays closed around tight knots.
	a -= along * radius * 0.31
	b += along * radius * 0.31
	for i: int in range(1, 10):
		var angle: float = i * TAU / 9.0
		var next: Vector3 = cross * cos(angle) + up * sin(angle)
		var v: Vector3 = edge * radius
		var f: Vector3 = next * radius
		var t: float = _lay - i / 3.0
		var step: float = 1.0 / 3.0
		_vertex(_cord, a + v, edge, tint, Vector2(t + step, 0))
		_vertex(_cord, a + f, next, tint, Vector2(t, 0))
		_vertex(_cord, b + f, next, tint, Vector2(t + turns, 0))
		_vertex(_cord, b + f, next, tint, Vector2(t + turns, 0))
		_vertex(_cord, b + v, edge, tint, Vector2(t + turns + step, 0))
		_vertex(_cord, a + v, edge, tint, Vector2(t + step, 0))
		if tint == TAR:
			_vertex(_cord, b, along, tint)
			_vertex(_cord, b + v, along, tint)
			_vertex(_cord, b + f, along, tint)
		edge = next
	_lay = fposmod(_lay + turns, 1.0)


func _vertex(tool: SurfaceTool, at: Vector3, normal: Vector3, tint: Color,
		uv: Vector2 = Vector2.ZERO) -> void:
	tool.set_normal(normal)
	tool.set_color(tint)
	tool.set_uv(uv)
	tool.add_vertex(at)
