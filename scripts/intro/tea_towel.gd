@tool
extends MeshInstance3D
## A single length of striped linen. The origin is the tabletop edge, with
## the hanging end towards -Z and a flatter patch under the cup.
const WIDTH_STEPS: int = 64
const LENGTH_STEPS: int = 64


func _ready() -> void:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in LENGTH_STEPS + 1:
		var v: float = float(row) / LENGTH_STEPS
		for column: int in WIDTH_STEPS + 1:
			var u: float = float(column) / WIDTH_STEPS
			cloth.set_uv(Vector2(u, v))
			cloth.add_vertex(_drape(u, v))
			if column and row:
				var i: int = row * (WIDTH_STEPS + 1) + column
				for offset: int in [-WIDTH_STEPS - 2, 0, -WIDTH_STEPS - 1,
						-WIDTH_STEPS - 2, -1, 0]:
					cloth.add_index(i + offset)
	cloth.generate_normals()
	mesh = cloth.commit()


func _drape(u: float, v: float) -> Vector3:
	var x: float = (u - 0.5) * 0.34
	var along: float = 0.555 - v * 0.86 + x * 0.09
	var bend: float = clampf((0.025 - along) / 0.046, 0.0, PI / 2.0)
	var fall: float = maxf(-along - 0.0473, 0.0)
	var y: float = 0.006 - 0.046 * (1.0 - cos(bend)) - fall
	var z: float = maxf(along, 0.025) - 0.046 * sin(bend)
	var fold: float = sin(18.0 * u + v * 3.0) + 0.55 * sin(33.0 * u - v * 4.0)
	var ripple: float = 0.002 + 0.012 * smoothstep(0.54, 1.0, v)
	var hem: float = 1.0 - smoothstep(0.0, 0.025, minf(u, 1.0 - u))
	var lift: float = ripple * (1.2 + fold) + hem * 0.003
	x += 0.006 * sin(v * 9.0) + fall * (0.06 - x * 0.38)
	return Vector3(x, y + lift * cos(bend), z - lift * sin(bend))
