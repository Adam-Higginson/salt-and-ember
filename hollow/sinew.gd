extends RefCounted
## Build ridged, asymmetric cross-sections once. Local Y runs from joint to joint.

const RINGS: int = 36
const SIDES: int = 32


static func sculpt(profile: PackedFloat32Array, twist: float, bow: float) -> ArrayMesh:
	var skin: SurfaceTool = SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in RINGS + 1:
		var u: float = float(ring) / RINGS
		var station: float = u * (profile.size() - 1)
		var i: int = mini(floori(station), profile.size() - 2)
		var girth: float = cubic_interpolate(profile[i], profile[i + 1], profile[maxi(0, i - 1)],
				profile[mini(i + 2, profile.size() - 1)], station - i)
		var arc: float = sin(PI * u)
		for j: int in SIDES:
			var angle: float = TAU * j / SIDES
			var strand: float = angle + twist * (u + 0.18 * sin(u * TAU))
			var bulge: float = 0.13 * sin(3.0 * strand) + 0.065 * sin(7.0 * strand + u * 2.0)
			var r: float = girth * (1.0 + bulge + 0.035 * cos(11.0 * strand))
			skin.set_uv(Vector2(float(j) / SIDES, u))
			skin.add_vertex(Vector3(cos(angle) * r + bow * arc * cos(PI * u),
					2.12 * u - 1.06, sin(angle) * r + bow * arc * 0.45))
			if ring > 0:
				var a: int = (ring - 1) * SIDES + j
				var b: int = (ring - 1) * SIDES + (j + 1) % SIDES
				for index: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
					skin.add_index(index)
	skin.generate_normals()
	return skin.commit()
