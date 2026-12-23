extends SceneTree
## Lays the fishing cove (#905) under the lower fall: a crescent of sand between the
## stack and the headland, a shallow shelf the herring come in over, a sharp drop, and a
## way down the bank on its west side that you can walk back up. Always works from the
## ground as it was, so it can be run again after changing a number.
##
## Usage (Git Bash, from the project folder):
##   git checkout <commit before the cove> -- data/terrain/home_island/*.res
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/lay_fishing_cove.gd

const FOLDER: String = "res://data/terrain/home_island"
const BAND: Rect2 = Rect2(-27.0, -5.0, 19.5, 20.0)
const SAND: int = 8
const EARTH: int = 5
## Its two sides, and how far they take to meet the rock either way.
const WEST: float = -19.6
const EAST: float = -10.4
const SIDE: float = 1.1
## How high the sand is, by how far north of the bank's foot: dry, then the shelf, then the drop.
const RUN: Array[Vector2] = [Vector2(-2.0, 1.15), Vector2(0.0, 0.62), Vector2(1.6, 0.18),
		Vector2(2.4, 0.0), Vector2(4.0, -0.26), Vector2(6.6, -0.40), Vector2(8.6, -0.47),
		Vector2(9.4, -0.9), Vector2(10.6, -4.5), Vector2(13.0, -12.0)]
## The foot of the bank: z at the middle, and how much further south it is at the ends,
## which is what makes it a crescent.
const FOOT: float = 9.2
const HORNS: float = 1.3
## How much sooner the shelf drops away at the ends than in the middle, in metres.
const ROUND: float = 4.2
const DROP: float = 8.6
## The stream keeps the bed it has.
const STREAM: Rect2 = Rect2(-15.0, 8.0, 4.2, 6.0)
## The way down: the middle of the tread, with its height.
const WAY: PackedVector3Array = [Vector3(-24.6, 4.42, 12.9), Vector3(-23.3, 3.75, 11.7),
		Vector3(-21.8, 2.75, 10.8), Vector3(-20.2, 1.75, 10.0), Vector3(-18.6, 0.85, 9.2)]
const TREAD: float = 0.75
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
		var laid: float = lerpf(here, maxf(sand, minf(here, sand + 3.0)) if out > 0.6 else sand,
				share * bank)
		var tread: Vector2 = _way(at)
		laid = lerpf(laid, tread.y, 1.0 - smoothstep(TREAD, TREAD + SHOULDER, tread.x))
		if absf(laid - here) > 0.01:
			ground.data.set_height(spot, laid)
			changed += 1
		if share * bank > 0.45 and laid - sand < 0.25 and laid > -6.0:
			IslandCurve.paint(ground.data, at.x, at.y, SAND)
		elif tread.x < 0.6:
			IslandCurve.paint(ground.data, at.x, at.y, SAND if tread.y < 1.5 else EARTH)
	ground.data.update_maps()
	ground.data.save_directory(FOLDER)
	print("COVE laid: %d points" % changed)
	quit()


func _foot(x: float) -> float:
	var across: float = (x - (WEST + EAST) * 0.5) / ((EAST - WEST) * 0.5)
	return FOOT - HORNS * across * across


# The drop's edge bows out in the middle and wanders, as sand does.
func _along(x: float, out: float) -> float:
	var across: float = (x - (WEST + EAST) * 0.5) / ((EAST - WEST) * 0.5)
	var edge: float = DROP - ROUND * pow(absf(across), 3.0) + 0.45 * sin(x * 1.3 + 0.7) + 0.25 * sin(x * 2.9)
	return out if out <= 2.4 else 2.4 + (out - 2.4) * (DROP - 2.4) / (edge - 2.4)


func _height(out: float) -> float:
	for i: int in range(1, RUN.size()):
		if out <= RUN[i].x:
			return remap(maxf(out, RUN[0].x), RUN[i - 1].x, RUN[i].x, RUN[i - 1].y, RUN[i].y)
	return RUN[RUN.size() - 1].y


# How far [param at] is from the middle of the way down, and its height there.
func _way(at: Vector2) -> Vector2:
	var best: Vector2 = Vector2(INF, 0.0)
	for i: int in WAY.size() - 1:
		var a: Vector2 = Vector2(WAY[i].x, WAY[i].z)
		var b: Vector2 = Vector2(WAY[i + 1].x, WAY[i + 1].z)
		var part: float = clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var away: float = at.distance_to(a.lerp(b, part))
		if away < best.x:
			best = Vector2(away, lerpf(WAY[i].y, WAY[i + 1].y, part))
	return best
