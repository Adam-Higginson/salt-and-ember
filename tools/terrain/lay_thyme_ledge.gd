extends SceneTree
## Lays the ledge Gran's wild thyme grows on (#792), over the brow east of the
## headland steps: a level shelf a few steps across, a bank behind it for the
## thyme, and a way down its east side that you can walk. From the hives the
## bank's top hides all of it. Always works from the ground as it was, so it can
## be run again after changing a number.
##
## Usage (Git Bash, from the project folder):
##   git checkout <commit before the ledge> -- data/terrain/home_island
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/lay_thyme_ledge.gd

const FOLDER: String = "res://data/terrain/home_island"
const BAND: Rect2 = Rect2(25.0, 100.0, 10.5, 10.5)
const EARTH: int = 5
## The shelf: its middle, its reach either way, and its height.
const SHELF: Vector2 = Vector2(29.9, 106.1)
const REACH: Vector2 = Vector2(2.1, 1.35)
const LEVEL: float = 22.95
## The part of the bank the thyme has to itself, with no grass.
const THYME: Vector2 = Vector2(29.4, 104.4)
const THYME_REACH: Vector2 = Vector2(2.0, 1.15)
## How far the shelf takes to meet the ground: up the bank, and at the edge.
const BANK: float = 2.1
const EDGE: float = 0.8
## The way down: the middle of the tread, with its height.
const WAY: PackedVector3Array = [Vector3(30.0, 25.62, 101.9), Vector3(31.3, 24.8, 103.0),
		Vector3(31.65, 24.15, 104.1), Vector3(31.2, 23.4, 105.2), Vector3(30.4, 22.95, 105.9)]
const TREAD: float = 0.75
## How far either side of the way the tall meadow plants keep off, so they
## don't stand between you and the camera on the way down.
const LOW: float = 2.2
const SHOULDER: float = 1.0
## Where a little of the thyme has crept up over the brow, and cleared the grass.
const STRAYS: Vector2 = Vector2(28.6, 102.0)
const STRAYS_REACH: Vector2 = Vector2(1.15, 0.75)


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
		var here: float = ground.data.get_height(Vector3(at.x, 0.0, at.y))
		var laid: float = lerpf(here, LEVEL + 0.05 * sin(at.x * 2.1) * cos(at.y * 1.7), _shelf(at))
		var tread: Vector2 = _way(at)
		laid = lerpf(laid, tread.y, 1.0 - smoothstep(TREAD, TREAD + SHOULDER, tread.x))
		var bare: float = ((at - SHELF) / (REACH + Vector2(0.55, 0.35))).length()
		bare = minf(bare, ((at - THYME) / THYME_REACH).length())
		bare = minf(bare, ((at - STRAYS) / STRAYS_REACH).length())
		if bare < 1.0 + 0.12 * sin(at.x * 5.0 + at.y * 3.0):
			# Trodden bare, or the grass would stand over the stone and the thyme.
			IslandCurve.paint(ground.data, at.x, at.y, EARTH)
		elif tread.x < LOW and ground.data.get_control_base_id(
				Vector3(at.x, 0.0, at.y)) == IslandGrass.MEADOW:
			IslandCurve.paint(ground.data, at.x, at.y, IslandGrass.GRASS)
		if absf(laid - here) < 0.01:
			continue
		ground.data.set_height(Vector3(at.x, 0.0, at.y), laid)
		changed += 1
		# Worn earth on the tread, but only once it's over the brow: nothing
		# up by the hives says there's a way down.
		if tread.x < 0.45 and at.y > 103.4:
			IslandCurve.paint(ground.data, at.x, at.y, EARTH)
	ground.data.update_maps()
	ground.data.save_directory(FOLDER)
	print("LEDGE laid: %d points" % changed)
	quit()


# How much of the ground at [param at] is the shelf's, 0 to 1.
func _shelf(at: Vector2) -> float:
	var off: Vector2 = at - SHELF
	var out: float = (off / REACH).length()
	if out <= 1.0:
		return 1.0
	var past: float = off.length() * (1.0 - 1.0 / out)
	var uphill: float = clampf(-off.normalized().y, 0.0, 1.0)
	return 1.0 - smoothstep(0.0, lerpf(EDGE, BANK, uphill), past)


# How far [param at] is from the middle of the way down, and its height there.
func _way(at: Vector2) -> Vector2:
	var best: Vector2 = Vector2(INF, 0.0)
	for i: int in WAY.size() - 1:
		var a: Vector2 = Vector2(WAY[i].x, WAY[i].z)
		var b: Vector2 = Vector2(WAY[i + 1].x, WAY[i + 1].z)
		var share: float = clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var away: float = at.distance_to(a.lerp(b, share))
		if away < best.x:
			best = Vector2(away, lerpf(WAY[i].y, WAY[i + 1].y, share))
	return best
