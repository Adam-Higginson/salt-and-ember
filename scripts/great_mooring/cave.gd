extends RefCounted
## Turns a room's plain walls into a cave: corners rounded over, rock standing in
## ledges and hollows, a floor that rises into the foot of the wall. Only the look
## changes. What you bump into is still the plain room, and openings are left
## exactly as the map has them.

const PAINT: Shader = preload("res://shaders/great_mooring/cave_rock.gdshader")
const ROCK: Texture2D = preload("res://assets/placeholder/textures/terrain/rock_albedo.webp")
const RELIEF: Texture2D = preload("res://assets/placeholder/textures/terrain/rock_normal.webp")
const STAIN: Texture2D = preload("res://assets/placeholder/textures/terrain/wet_rock_albedo.webp")
## How finely the rock is cut, in metres.
const STEP: float = 0.42
## Below this nothing leans in far enough to stand in front of somebody.
const HEAD: float = 2.3
## How a square is cut in two, seen from either side.
const OUTER: PackedInt32Array = [0, 2, 1, 0, 3, 2]
const INNER: PackedInt32Array = [0, 1, 2, 0, 2, 3]

## Half the room, and its floor and roof.
var half: Vector2
var low: float
var top: float
## Where the room is in the space being built.
var into: Transform3D
## How wide the curve is where a wall meets the roof.
var bend: float = 2.0
## Sides with no wall: "e", "w", "s" or "n".
var open: String = ""
## Doorways, as [middle, across, half width, half height].
var doors: Array[Array] = []

var _cuts: SurfaceTool = SurfaceTool.new()

static var _paint: ShaderMaterial
static var _lumps: FastNoiseLite
static var _grit: FastNoiseLite


static func material() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = PAINT
		_paint.set_shader_parameter(&"rock", ROCK)
		_paint.set_shader_parameter(&"rock_normal", RELIEF)
		_paint.set_shader_parameter(&"stain", STAIN)
	return _paint


func _init() -> void:
	if _lumps == null:
		_lumps = FastNoiseLite.new()
		_lumps.seed = 1180
		_lumps.frequency = 0.19
		_lumps.fractal_octaves = 3
		_grit = FastNoiseLite.new()
		_grit.seed = 44
		_grit.noise_type = FastNoiseLite.TYPE_CELLULAR
		_grit.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		_grit.frequency = 0.42
	_cuts.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cuts.set_smooth_group(0)


## One plain slab of the room, given by its middle and size, as rock.
func slab(at: Vector3, size: Vector3) -> void:
	# Always a cut where the wall stands, so roof, wall and floor share their edges.
	_box(at - size * 0.5, at + size * 0.5, _shape, STEP,
			[Vector3(half.x, low, half.y), Vector3(-half.x, top, -half.y)])


## Breaks up the square edge of an opening: rock grown over its jambs and its
## lintel. [param at] is the middle of its sill, [param across] the way along it.
func arch(at: Vector3, across: Vector3, wide: float, tall: float, deep: float = 0.5) -> void:
	var turn: float = atan2(-across.z, across.x)
	var bits: int = ceili(tall / 0.8)
	for side: float in [-1.0, 1.0]:
		for i: int in bits + 1:
			var up: float = tall * i / bits
			var fat: float = 0.36 + 0.16 * sin(i * 2.7 + side)
			# Thicker towards the top, where nobody's head is.
			boulder(at + across * side * (wide + 0.2 - 0.34 * smoothstep(2.0, tall, up)) + Vector3.UP * up,
					Vector3(fat, 0.7, deep + fat * 0.4), turn + sin(i * 4.0) * 0.2)
	var over: int = ceili(wide * 2.0 / 0.9)
	for i: int in over + 1:
		var off: float = lerpf(-wide, wide, float(i) / over)
		var sag: float = 0.36 * pow(absf(off / wide), 3.0)
		boulder(at + across * off + Vector3.UP * (tall + 0.12 - sag),
				Vector3(0.72, 0.36 + 0.1 * sin(i * 3.1), deep + 0.1 * sin(i * 1.7)), turn)


## A loose boulder, sunk in whatever it lies on.
func boulder(at: Vector3, size: Vector3, turn: float = 0.0) -> void:
	var lie: Basis = Basis(Vector3.UP, turn)
	var step: float = maxf(size.x, maxf(size.y, size.z)) / 3.5
	_box(-size, size, func(p: Vector3) -> Array:
		var out: Vector3 = p / size
		# Between a ball and a block.
		var far: float = pow(pow(absf(out.x), 3.0) + pow(absf(out.y), 3.0) + pow(absf(out.z), 3.0),
				1.0 / 3.0)
		var made: Vector3 = at + lie * (p / maxf(far, 0.01))
		var lump: float = _lump((into * made) * 1.7)
		made = at + (made - at) * (0.72 + 0.42 * lump)
		return [made, clampf(0.35 + out.y * 0.35 + lump * 0.45, 0.0, 1.0), 0.0], step)


## A boulder or a ledge standing in the room, its top flat enough to walk on.
func ledge(a: Vector3, b: Vector3) -> void:
	var from: Vector3 = a.min(b)
	var to: Vector3 = a.max(b)
	_box(from, to, func(p: Vector3) -> Array:
		var middle: Vector3 = (from + to) * 0.5
		var out: Vector3 = (p - middle) / ((to - from) * 0.5).max(Vector3.ONE * 0.01)
		var under: float = to.y - p.y
		var lump: float = _lump(into * p)
		var way: Vector3 = Vector3(signf(out.x) if absf(out.x) > 0.99 else 0.0, 0,
				signf(out.z) if absf(out.z) > 0.99 else 0.0)
		# Worn round at the lip, thicker lower down.
		var push: float = -0.1 * smoothstep(0.35, 0.0, under) + 0.2 * lump * smoothstep(0.0, 0.8, under)
		var worn: float = 1.0 if under < 0.01 and way == Vector3.ZERO else 0.0
		return [p + way * push - Vector3.UP * 0.03 * lump * worn, 0.35 + 0.6 * lump, worn])


func finish(growth: float, damp: float) -> MeshInstance3D:
	_cuts.generate_normals()
	_cuts.index()
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = _cuts.commit()
	view.material_override = material()
	view.set_instance_shader_parameter(&"growth", growth)
	view.set_instance_shader_parameter(&"damp", damp)
	view.transform = into
	return view


# From 0 in a hollow to 1 where the rock stands out: broad swells, then beds of
# rock that break off square, each a different depth.
func _lump(at: Vector3) -> float:
	var swell: float = _lumps.get_noise_3dv(at) * 0.5 + 0.5
	var bed: float = _grit.get_noise_3d(at.x * 0.7, at.y * 1.9, at.z * 0.7) * 0.5 + 0.5
	return clampf(swell * 0.68 + bed * 0.32, 0.0, 1.0)


# Where a point of the plain room goes, how open it is there and whether it's floor.
func _shape(p: Vector3) -> Array:
	var out: bool = absf(p.x) > half.x + 0.01 or absf(p.z) > half.y + 0.01 or p.y > top + 0.01 \
			or p.y < low - 0.01
	if out:
		return [p, 0.75, 1.0]
	var lump: float = _lump(into * p)
	var clear: float = 1.0
	for door: Array in doors:
		var middle: Vector3 = door[0]
		var across: Vector3 = door[1]
		var wide: float = door[2]
		var tall: float = door[3]
		var off: Vector3 = p - middle
		var along: float = maxf(absf(off.dot(across)) - wide, 0.0)
		var up: float = maxf(absf(off.y) - tall, 0.0)
		var away: float = off.dot(across.cross(Vector3.UP))
		clear = minf(clear, smoothstep(0.04, 1.1, Vector3(along, up, away).length()))
	var wall: Vector2 = Vector2(half.x - absf(p.x), half.y - absf(p.z))
	if ("e" if p.x > 0 else "w") in open:
		wall.x = 99.0
	if ("s" if p.z > 0 else "n") in open:
		wall.y = 99.0
	var near: float = minf(wall.x, wall.y)
	if absf(p.y - low) < 0.01 and near > 0.01:
		# Swept clean in the middle, and heaped at the foot of the wall.
		var heap: float = smoothstep(0.75, 0.0, near) * lump * 0.42 * clear
		return [p + Vector3.UP * (heap - 0.05 * lump), lerpf(0.75, clampf(0.3 + near * 0.35 + lump * 0.2, 0, 1), clear),
				1.0 - smoothstep(0.02, 0.2, heap)]
	var curve: float = minf(bend, minf(minf(half.x, half.y) * 0.7, (top - low) * 0.5))
	var core: Vector3 = p
	if wall.x < 90.0:
		core.x = clampf(p.x, curve - half.x, half.x - curve)
	if wall.y < 90.0:
		core.z = clampf(p.z, curve - half.y, half.y - curve)
	core.y = minf(p.y, top - curve)
	var spoke: Vector3 = p - core
	if spoke.length() < 0.01:
		return [p, 0.5, 0.0]
	var high: float = smoothstep(HEAD - 0.8, HEAD + 1.0, p.y - low)
	var round_off: float = maxf(spoke.length() - curve, 0.0) * lerpf(0.4, 1.0, high)
	# Low down it is hollowed out behind the plain wall, never into the room.
	var lean: float = lerpf(0.5, 1.0, high) * lump - lerpf(0.4, 0.05, high)
	var moved: Vector3 = p - spoke.normalized() * (round_off + lean) * clear
	var foot: float = smoothstep(0.0, 0.7, p.y - low)
	return [moved, clampf(lump * 1.15 - 0.1, 0.0, 1.0) * lerpf(0.45, 1.0, foot)
			* lerpf(1.0, 0.7, high), 0.0]


# Six faces, cut on one lattice for the whole room so neighbouring slabs meet.
func _box(from: Vector3, to: Vector3, shape: Callable, step: float = STEP,
		at: Array[Vector3] = []) -> void:
	var cuts: Array[PackedFloat32Array] = []
	for axis: int in 3:
		var marks: PackedFloat32Array = [from[axis]]
		var mark: float = ceilf(from[axis] / step + 0.2) * step
		while mark < to[axis] - step * 0.2:
			marks.append(mark)
			mark += step
		marks.append(to[axis])
		for must: Vector3 in at:
			if must[axis] > from[axis] + 0.01 and must[axis] < to[axis] - 0.01:
				# Take the nearest cut's place, so no sliver is left.
				var spot: int = marks.bsearch(must[axis])
				var under: bool = spot > 1 and must[axis] - marks[spot - 1] < step * 0.3
				var over: bool = spot < marks.size() - 1 and marks[spot] - must[axis] < step * 0.3
				if under:
					marks[spot - 1] = must[axis]
				elif over:
					marks[spot] = must[axis]
				else:
					marks.insert(spot, must[axis])
		cuts.append(marks)
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side: int in 2:
			var grid: Array[Array] = []
			for a: float in cuts[u]:
				var line: Array[Array] = []
				for b: float in cuts[v]:
					var p: Vector3 = Vector3.ZERO
					p[axis] = to[axis] if side else from[axis]
					p[u] = a
					p[v] = b
					var made: Array = shape.call(p)
					line.append(made)
				grid.append(line)
			for i: int in cuts[u].size() - 1:
				var here: Array[Array] = grid[i]
				var next: Array[Array] = grid[i + 1]
				for j: int in cuts[v].size() - 1:
					var quad: Array[Array] = [here[j], next[j], next[j + 1], here[j + 1]]
					var turn: PackedInt32Array = OUTER if side else INNER
					for k: int in turn:
						_corner(quad[k])


func _corner(made: Array) -> void:
	var at: Vector3 = made[0]
	var openness: float = made[1]
	var worn: float = made[2]
	_cuts.set_color(Color(openness, worn, 0.0))
	_cuts.add_vertex(at)
