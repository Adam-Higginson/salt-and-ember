extends ArrayMesh
## The drink in Nell's blue pot as the pot tips (#834): a level surface cut to the
## pot's own wall, and the thin sheet of it that rolls over the rim. All in the
## pot's space, where the lip is towards -Z.

## The rolled rim: a ring this far out and up, and this thick.
const RIM_OUT: float = 0.1265
const RIM_UP: float = 0.155
const RIM_THICK: float = 0.0085
## Inside the wall at the bottom and top (as scripts/intro/stew_pot.gd lines it),
## and inside the rim above that.
const WALL_FOOT: float = 0.1165
const WALL_HEAD: float = 0.1265
const NECK: float = 0.1172
const FILM: float = 0.0024
const ROUND: int = 56
const SPREAD: int = 10
const OVER: int = 12


## How high the drink stands in the middle of the pot when it is just level with
## the top of the rolled rim, at this [param tilt].
static func brim(tilt: float) -> float:
	return RIM_UP - RIM_OUT * tan(tilt) + RIM_THICK / cos(tilt)


## How far the pot has to tip to bring a drink [param level] high to the lip.
## The emptier it is, the further.
static func tilt_for(level: float) -> float:
	var tilt: float = 0.0
	for again: int in 4:
		tilt = atan((RIM_UP + RIM_THICK / cos(tilt) - level) / RIM_OUT)
	return tilt


## Where the sheet lets go of the rim and falls.
static func edge(tilt: float) -> Vector3:
	return _on_rim(0.0, tilt, RIM_THICK + FILM)


## Draws it [param level] high in the middle. [param half_width] is how wide the
## sheet over the lip is, and nothing at all when none is running.
func draw(tilt: float, level: float, half_width: float) -> void:
	clear_surfaces()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up: Vector3 = Vector3(0, cos(tilt), sin(tilt))
	var middle: Vector3 = Vector3(0, level, 0)
	for i: int in ROUND:
		for a: Vector3 in [middle, _shore(i, tilt, level), _shore(i + 1, tilt, level)]:
			_put(st, a, up)
	if half_width > 0.001:
		_sheet(st, tilt, half_width)
	st.generate_tangents()
	st.commit(self)


# Out from the middle along the level until there is pot in the way.
func _shore(i: int, tilt: float, level: float) -> Vector3:
	var out: Vector2 = Vector2.from_angle(TAU * i / ROUND)
	var reach: float = NECK
	for again: int in 3:
		var y: float = level - out.y * reach * tan(tilt)
		var wall: float = lerpf(WALL_FOOT, WALL_HEAD, clampf((y - 0.015) / 0.14, 0.0, 1.0))
		reach = lerpf(wall, NECK, smoothstep(0.14, 0.149, y))
	return Vector3(out.x * reach, level - out.y * reach * tan(tilt), out.y * reach)


# Over the rim, from the drink's side round to where it hangs clear.
func _sheet(st: SurfaceTool, tilt: float, half_width: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var ways: Array[PackedVector3Array] = []
	for j: int in OVER + 1:
		var turn: float = lerpf(PI * 0.94, tilt, float(j) / OVER)
		var row: PackedVector3Array = []
		var way: PackedVector3Array = []
		for k: int in SPREAD + 1:
			var s: float = 2.0 * k / SPREAD - 1.0
			# Fuller in the middle, and gone into the rim at its edges.
			var thick: float = RIM_THICK + lerpf(-0.0008, FILM, 1.0 - s * s)
			row.append(_on_rim(s * half_width / RIM_OUT, turn, thick))
			way.append((row[k] - _on_rim(s * half_width / RIM_OUT, turn, 0.0)).normalized())
		rows.append(row)
		ways.append(way)
	for j: int in OVER:
		for k: int in SPREAD:
			for at: Vector2i in [Vector2i(j, k), Vector2i(j + 1, k), Vector2i(j + 1, k + 1),
					Vector2i(j, k), Vector2i(j + 1, k + 1), Vector2i(j, k + 1)]:
				_put(st, rows[at.x][at.y], ways[at.x][at.y])


static func _on_rim(along: float, turn: float, thick: float) -> Vector3:
	var out: Vector3 = Vector3(sin(along), 0, -cos(along))
	return out * (RIM_OUT + cos(turn) * thick) + Vector3.UP * (RIM_UP + sin(turn) * thick)


func _put(st: SurfaceTool, at: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(at.x, at.z) * 4.0 + Vector2(0.5, 0.5))
	st.add_vertex(at)
