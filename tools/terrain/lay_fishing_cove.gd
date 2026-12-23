extends SceneTree
## Lays the fishing cove (#905) under the lower fall: a crescent of sand between the
## stack and the headland, a shallow shelf the herring come in over, a sharp drop, and a
## way down the bank on each side that you can walk back up. The fall lands in a pool and
## runs over the sand to the sea. Always works from the
## ground as it was, so it can be run again after changing a number.
##
## Usage (Git Bash, from the project folder):
##   git checkout <commit before the cove> -- data/terrain/home_island/*.res
##   (only the .res files: an older assets.tres has no sand)
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/lay_fishing_cove.gd

const FOLDER: String = "res://data/terrain/home_island"
const BAND: Rect2 = Rect2(-27.0, -5.0, 32.0, 20.0)
const SAND: int = 8
const EARTH: int = 5
const WET_ROCK: int = 2
## Its two sides, and how far they take to meet the rock either way.
const WEST: float = -19.6
const EAST: float = -10.4
const SIDE: float = 1.1
## How high the sand is, by how far north of the bank's foot: dry, then the shelf, then the drop.
const RUN: Array[Vector2] = [Vector2(-2.0, 1.15), Vector2(0.0, 0.62), Vector2(1.6, 0.18),
		Vector2(2.4, 0.0), Vector2(4.0, -0.26), Vector2(6.2, -0.40), Vector2(7.4, -0.58),
		Vector2(9.0, -1.15), Vector2(10.0, -2.2), Vector2(11.2, -5.5), Vector2(13.0, -12.0)]
## The outer edge of the shelf, where bare dark rock breaks through the sand.
const BROKEN: Vector2 = Vector2(6.9, 10.4)
## The foot of the bank: z at the middle, and how much further south it is at the ends,
## which is what makes it a crescent.
const FOOT: float = 9.2
const HORNS: float = 1.3
## How much sooner the shelf drops away at the ends than in the middle, in metres.
const ROUND: float = 4.2
const DROP: float = 8.6
## The stream keeps the bed it has behind the fall. In front it lands in a round pool and
## runs down the sand in a shallow groove.
const STREAM: Rect2 = Rect2(-15.0, 11.4, 4.2, 3.0)
const POOL: Vector3 = Vector3(-12.9, 0.32, 10.3)
const POOL_ROUND: float = 1.05
const RUNNEL: PackedVector2Array = [Vector2(-13.0, 9.6), Vector2(-13.45, 8.1), Vector2(-13.25, 6.2)]
const GROOVE: float = 0.13
## The ways down: the middle of the tread, with its height. The first is off the fall's west
## bank, the second along the shore from Tom's boards.
const WEST_WAY: PackedVector3Array = [Vector3(-24.6, 4.42, 12.9), Vector3(-23.3, 3.75, 11.7),
		Vector3(-21.8, 2.75, 10.8), Vector3(-20.2, 1.75, 10.0), Vector3(-18.6, 0.85, 9.2)]
const SHORE_WAY: PackedVector3Array = [Vector3(4.4, 1.55, 10.4), Vector3(3.0, 2.1, 10.9),
		Vector3(1.0, 2.8, 11.0), Vector3(-1.5, 3.2, 10.8), Vector3(-5.0, 3.3, 10.4),
		Vector3(-7.2, 2.95, 9.8), Vector3(-8.6, 2.4, 8.8), Vector3(-9.5, 1.85, 7.7),
		Vector3(-10.5, 1.25, 7.0), Vector3(-11.8, 0.62, 7.2)]
## The headland is worn down here, so the cove opens up as you come round to it.
const BROW: Vector3 = Vector3(-8.9, 2.35, 8.7)
const BROW_ROUND: Vector2 = Vector2(1.5, 3.4)
## How high the sand is banked against the stack, so no straight rock edge shows under water.
const BANKED: float = 0.42
const TREAD: float = 0.75
const SLIT: float = 0.8
const SHOULDER: float = 1.1


func _initialize() -> void:
	_lay()


func _lay() -> void:
	var ground: Terrain3D = Terrain3D.new()
	ground.vertex_spacing = 0.5
	root.add_child(ground)
	ground.data_directory = FOLDER
	await process_frame
	var changed: int = 0
	for at: Vector2 in IslandCurve.vertices_in(ground, BAND):
		var spot: Vector3 = Vector3(at.x, 0.0, at.y)
		var here: float = ground.data.get_height(spot)
		if STREAM.has_point(at):
			continue
		var share: float = smoothstep(WEST - SIDE, WEST, at.x) * (1.0 - smoothstep(EAST, EAST + SIDE, at.x))
		var out: float = _foot(at.x) - at.y
		# It gives way to the bank behind it, and never fills over the rock.
		var bank: float = smoothstep(-1.4, 0.2, out)
		var sand: float = _height(_along(at.x, out)) + 0.035 * sin(at.x * 1.7 + at.y * 0.6) * sin(at.y * 1.1)
		sand += BANKED * (1.0 - smoothstep(WEST - 0.4, WEST + 2.0, at.x)) \
				* smoothstep(1.4, 3.0, out) * (1.0 - smoothstep(5.6, 7.4, out))
		var laid: float = lerpf(here, maxf(sand, minf(here, sand + 3.0)) if out > 0.6 else sand,
				share * bank)
		laid -= GROOVE * _groove(at)
		var pool: float = 1.0 - smoothstep(POOL_ROUND, POOL_ROUND + 0.6,
				at.distance_to(Vector2(POOL.x, POOL.z)))
		if here < 2.5:
			laid = lerpf(laid, POOL.y, pool)
		var brow: float = 1.0 - smoothstep(BROW_ROUND.x, BROW_ROUND.y,
				at.distance_to(Vector2(BROW.x, BROW.z)))
		laid = lerpf(laid, minf(laid, BROW.y), brow)
		var tread: Vector2 = _way(at)
		laid = lerpf(laid, tread.y, 1.0 - smoothstep(TREAD, TREAD + SHOULDER, tread.x))
		if absf(laid - here) > 0.01:
			ground.data.set_height(spot, laid)
			changed += 1
		var rocky: bool = out > BROKEN.x and out < BROKEN.y \
				and sin(at.x * 2.3 + sin(at.y * 1.9) * 1.4) + 0.6 * sin(at.y * 2.7) > 0.25
		if share * bank > 0.3 and laid - sand < 0.4 and laid > -6.0:
			IslandCurve.paint(ground.data, at.x, at.y, WET_ROCK if rocky else SAND)
		elif tread.x < 1.9 and tread.y < 1.4:
			IslandCurve.paint(ground.data, at.x, at.y, SAND)
		elif tread.x < 0.6:
			IslandCurve.paint(ground.data, at.x, at.y, EARTH)
	changed += _close_slits(ground)
	ground.data.update_maps()
	ground.data.save_directory(FOLDER)
	print("COVE laid: %d points" % changed)
	quit()


# A single low point with rock standing over it on both sides shows as a dark gash with
# straight edges, so it's brought up to the lower side.
func _close_slits(ground: Terrain3D) -> int:
	var raise: Dictionary[Vector3, float] = {}
	for at: Vector2 in IslandCurve.vertices_in(ground, BAND):
		if STREAM.has_point(at) or at.distance_to(Vector2(POOL.x, POOL.z)) < POOL_ROUND + 0.6:
			continue
		var spot: Vector3 = Vector3(at.x, 0.0, at.y)
		var sides: float = minf(ground.data.get_height(spot + Vector3.LEFT * 0.5),
				ground.data.get_height(spot + Vector3.RIGHT * 0.5))
		if sides - ground.data.get_height(spot) > SLIT and sides > -1.0:
			raise[spot] = sides
	for spot: Vector3 in raise:
		ground.data.set_height(spot, raise[spot])
	return raise.size()


func _foot(x: float) -> float:
	var across: float = (x - (WEST + EAST) * 0.5) / ((EAST - WEST) * 0.5)
	return FOOT - HORNS * across * across


# The drop's edge bows out in the middle and wanders, as sand does.
func _along(x: float, out: float) -> float:
	var across: float = (x - (WEST + EAST) * 0.5) / ((EAST - WEST) * 0.5)
	var edge: float = DROP - ROUND * pow(absf(across), 3.0) + 0.6 * sin(x * 1.3 + 0.7) + 0.4 * sin(x * 2.9)
	return out if out <= 2.4 else 2.4 + (out - 2.4) * (DROP - 2.4) / (edge - 2.4)


func _height(out: float) -> float:
	for i: int in range(1, RUN.size()):
		if out <= RUN[i].x:
			return remap(maxf(out, RUN[0].x), RUN[i - 1].x, RUN[i].x, RUN[i - 1].y, RUN[i].y)
	return RUN[RUN.size() - 1].y


# How far [param at] is from the middle of the way down, and its height there.
func _way(at: Vector2) -> Vector2:
	var best: Vector2 = Vector2(INF, 0.0)
	for way: PackedVector3Array in [WEST_WAY, SHORE_WAY] as Array[PackedVector3Array]:
		for i: int in way.size() - 1:
			var a: Vector2 = Vector2(way[i].x, way[i].z)
			var b: Vector2 = Vector2(way[i + 1].x, way[i + 1].z)
			var part: float = clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			var away: float = at.distance_to(a.lerp(b, part))
			if away < best.x:
				best = Vector2(away, lerpf(way[i].y, way[i + 1].y, part))
	return best


# How far into the groove the water has cut [param at] is: 1 in the middle of it.
func _groove(at: Vector2) -> float:
	var away: float = INF
	for i: int in RUNNEL.size() - 1:
		away = minf(away, at.distance_to(Geometry2D.get_closest_point_to_segment(at,
				RUNNEL[i], RUNNEL[i + 1])))
	return 1.0 - smoothstep(0.25, 0.85, away)
