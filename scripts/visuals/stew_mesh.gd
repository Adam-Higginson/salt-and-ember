extends RefCounted
## Batch the small pieces of a serving into one surface. Dimensions in mm.
var _surface: SurfaceTool = SurfaceTool.new()
var _start: int = 0
var contacts: Image


func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func finish(parent: Node3D, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	_surface.generate_normals()
	_surface.set_material(material)
	part.mesh = _surface.commit()
	parent.add_child(part)
	return part


func pottery() -> void:
	# Follow the clay from foot to lip and back down the inside.
	var profile: PackedVector2Array = PackedVector2Array([
		Vector2(0, 0), Vector2(47, 0), Vector2(49, 1), Vector2(49, 6),
		Vector2(58, 9), Vector2(72, 15), Vector2(83, 23), Vector2(95, 36),
		Vector2(104, 51), Vector2(111, 68), Vector2(114, 81), Vector2(117, 86),
		Vector2(117, 89), Vector2(115, 91), Vector2(112, 91), Vector2(110, 89),
		Vector2(109, 84), Vector2(106, 70), Vector2(99, 53), Vector2(90, 39),
		Vector2(78, 27), Vector2(65, 20), Vector2(48, 15), Vector2(0, 14)])
	for row: int in profile.size():
		for j: int in 97:
			var a: float = TAU * j / 96.0
			var p: Vector2 = profile[row]
			var warp: float = p.y * 0.006 * (sin(5*a) + 0.45*cos(9*a))
			var v: Vector3 = Vector3(cos(a)*p.x, p.y + warp, sin(a)*p.x)
			_surface.set_uv(Vector2(a, p.y))
			_surface.set_color(Color.WHITE)
			_surface.add_vertex(v * 0.001)
	_join(profile.size(), 96)


func _join(rows: int, sides: int) -> void:
	var stride: int = sides + 1
	for row: int in range(rows - 1):
		for col: int in sides:
			var i: int = _start + row * stride + col
			for index: int in [i, i+1, i+stride, i+1, i+stride+1, i+stride]:
				_surface.add_index(index)
	_start += rows * stride


func spoon() -> void:
	# Hollow the scoop so the edge stays visible around the broth.
	var profile: PackedVector2Array = PackedVector2Array([
		Vector2(0, -12), Vector2(0.52, -10), Vector2(0.8, -7), Vector2(1, -1),
		Vector2(1, 1), Vector2(0.91, 2), Vector2(0.78, -1), Vector2(0.55, -4), Vector2(0, -6)])
	for point: Vector2 in profile:
		for i: int in 33:
			var a: float = i * TAU / 32.0
			var v: Vector3 = Vector3(26*cos(a)*point.x, point.y, 18*sin(a)*point.x)
			_surface.set_color(Color("a95a2a").srgb_to_linear())
			_surface.set_uv(Vector2(v.x, v.z))
			_surface.add_vertex(v * 0.001)
	_join(profile.size(), 32)


func piece(at: Vector3, size: Vector3, tint: Color, yaw: float, tilt: float = 0.0,
		power: float = 0.65, bend: float = 0.0) -> void:
	if contacts != null and at.y < 6.0:
		_shadow(at, size, yaw)
	var basis: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	for row: int in 7:
		var lat: float = PI * (row / 6.0 - 0.5)
		var shade: float = 0.54 + 0.46 * smoothstep(-0.8, 0.9, sin(lat))
		for j: int in 13:
			var a: float = TAU * j / 12.0
			var p: Vector3 = Vector3(cos(a)*cos(lat), sin(lat), sin(a)*cos(lat))
			p = p.sign() * Vector3(pow(absf(p.x), power),
					pow(absf(p.y), power), pow(absf(p.z), power))
			p.x += p.z * p.z * bend
			p.y *= 1.0 + 0.13 * sin(at.x + 5.0*p.z + p.x)
			p.z *= 1.0 + 0.12 * sin(at.z + 4.0*p.x)
			var pos: Vector3 = at + basis * (p * size)
			_surface.set_uv(Vector2(pos.x, pos.z))
			_surface.set_color(tint.srgb_to_linear() * Color(shade, shade, shade))
			_surface.add_vertex(pos * 0.001)
	_join(7, 12)


func _shadow(at: Vector3, size: Vector3, yaw: float) -> void:
	# A soft footprint just under each ingredient, painted once in broth space.
	var centre: Vector2 = Vector2(at.x, at.z) + Vector2(128, 128)
	var radii: Vector2 = Vector2(size.x, size.z) + Vector2(3, 3)
	var span: int = ceili(radii.length())
	for x: int in range(int(centre.x)-span, int(centre.x)+span):
		for y: int in range(int(centre.y)-span, int(centre.y)+span):
			var uv: Vector2 = (Vector2(x, y)-centre).rotated(yaw) / radii
			var shade: float = 1.0 - smoothstep(0.4, 1.06, uv.length())
			if shade > contacts.get_pixel(x, y).r:
				contacts.set_pixel(x, y, Color(shade, 0, 0))


func fish(at: Vector3, yaw: float, weight: float) -> void:
	var turn: Basis = Basis(Vector3.UP, yaw)
	for i: int in 7:
		var x: float = i - 3.0
		var offset: Vector3 = Vector3(x*4.2, 1.2*cos(x*2.7)-x*0.6, 2.0*sin(x*2.0))
		var size: Vector3 = Vector3(4.7, 9.0 - absf(x), 14.5 - x*x*0.89)
		piece(at + turn * offset * weight, size * weight,
				Color("fff3d4") if i % 2 else Color("ffdfad"), yaw + x*0.10,
				0.32 + sin(x)*0.15, 0.42, 0.81)


func thyme(at: Vector3, yaw: float, weight: float) -> void:
	var turn: Basis = Basis(Vector3.UP, yaw)
	piece(at, Vector3(0.52, 0.52, 17)*weight, Color("788437"), yaw)
	for i: int in 5:
		for side: int in [-1, 1]:
			var p: Vector3 = Vector3(3.4*side, 0.5, i*6.0-12)
			piece(at + turn * p * weight, Vector3(2, 0.92, 5)*weight,
					Color("85ad38") if i%2 else Color("5b9029"), yaw+side*0.92, 0.12, 1.1)


func garnish() -> void:
	contacts = Image.create(256, 256, false, Image.FORMAT_R8)
	fish(Vector3(-41, 2, 20), -0.42, 1.19)
	fish(Vector3(40, 1, 42), 1.24, 0.95)
	fish(Vector3(-13, 1, -52), 0.32, 0.98)
	fish(Vector3(62, 0, -18), -0.45, 0.77)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 248
	for i: int in 12:
		var a: float = TAU * i / 12.0 + rng.randf_range(-0.28, 0.28)
		var centre: Vector3 = Vector3(cos(a), 0, sin(a)) * rng.randf_range(48, 86)
		centre.y = -rng.randf_range(0, 4)
		if i in [1, 5, 7, 10, 11]:
			piece(centre, Vector3(10, 8, 7), Color("ff7721"), -a, 0.44, 0.48)
		else:
			for k: int in 2:
				var p: Vector3 = centre + Vector3(cos(a), 0, sin(a)) * (k-1)*4.0
				piece(p, Vector3(1.8, 5, 12), Color("bee061").lerp(Color("fcf6bd"), k*0.4),
						-a, 0.3, 0.58, 1.7)
	piece(Vector3(-13, -1, 45), Vector3(11, 7, 9), Color("ff8120"), 0.6, 0.2, 0.43)
	piece(Vector3(-46, 0, -24), Vector3(14, 6, 8), Color("ff8120"), 1.1, 0.2, 0.47)
	for i: int in 64:
		var a: float = rng.randf_range(0, TAU)
		var p: Vector3 = Vector3(cos(a), 0, sin(a)) * rng.randf_range(30, 96)
		piece(p, Vector3(1.6, 1.1, 3.8), Color("639424") if i%3 else Color("a4bf35"), a*8)
	thyme(Vector3(-39, 13, 22), 0.62, 1.04)
	thyme(Vector3(-24, 10, -51), -0.92, 0.83)
	thyme(Vector3(42, 10, 41), -0.72, 0.8)
