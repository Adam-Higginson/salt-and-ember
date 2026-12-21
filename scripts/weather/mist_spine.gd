extends RefCounted
## A tapered, jointless limb shared by the storm silhouettes.


# Tapered cross sections along a curved spine. UV carries bend weight and phase.
static func tube(tool: SurfaceTool, points: Array[Vector3], widths: Array[float]) -> void:
	var curve: Curve3D = Curve3D.new()
	for i: int in points.size():
		var a: Vector3 = points[maxi(0, i - 1)]
		var b: Vector3 = points[mini(points.size() - 1, i + 1)]
		curve.add_point(points[i], (a - b) / 6.0, (b - a) / 6.0)
	var previous: PackedVector3Array = PackedVector3Array()
	var steps: int = (points.size() - 1) * 6
	for j: int in steps + 1:
		var u: float = j / 6.0
		var index: int = mini(int(u), points.size() - 2)
		var radius: float = lerpf(widths[index], widths[index + 1], u - index)
		var centre: Vector3 = curve.samplef(u)
		var axis: Vector3 = curve.samplef(maxf(0, u - 0.01)).direction_to(
				curve.samplef(minf(u + 0.01, points.size() - 1)))
		var side: Vector3 = axis.cross(Vector3.BACK).normalized()
		var ring: PackedVector3Array = PackedVector3Array()
		for k: int in 10:
			ring.append(centre + side.rotated(axis, TAU * k / 10.0) * radius)
		if j > 0:
			for k: int in 10:
				var n: int = (k + 1) % 10
				for id: int in [k, n, k + 10, n, n + 10, k + 10]:
					var row: int = j if id >= 10 else j - 1
					tool.set_uv(Vector2(float(row) / steps, points[0].x))
					tool.add_vertex(ring[id - 10] if id >= 10 else previous[id])
		previous = ring
