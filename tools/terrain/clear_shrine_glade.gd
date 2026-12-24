extends SceneTree
## Smooths the ground of the shrine wood's clearing (#902): the terrace falls
## three metres across it, which is too steep to fight on. It keeps a third of
## that fall, cuts a low bank behind the shrine stone and fades back into the
## wood. Always works from the ground as it was, so it can be run again after
## changing a number.
##
## Usage (Git Bash, from the project folder):
##   git checkout <commit before the clearing> -- data/terrain/home_island
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/clear_shrine_glade.gd

const FOLDER: String = "res://data/terrain/home_island"
const EARTH: int = 5
const MIDDLE: Vector2 = Vector2(-20.5, 94.5)
const LEVEL: float = 24.0
## How much it still falls: up towards the cliff, and down to the south.
const FALL: Vector2 = Vector2(0.035, -0.045)
## Smooth as far as x from the middle, untouched ground from y.
const REACH: Vector2 = Vector2(10.0, 14.5)
## Bare earth: where the way comes in, and the worn patch before the stone.
const WAY: PackedVector2Array = [Vector2(-27.0, 84.0), Vector2(-28.0, 87.0),
		Vector2(-26.3, 89.6), Vector2(-23.5, 91.5)]
const TREAD: float = 0.75
const WORN: Vector2 = Vector2(-15.6, 94.4)
const WORN_REACH: Vector2 = Vector2(1.5, 2.1)


func _initialize() -> void:
	_lay()


func _lay() -> void:
	var ground: Terrain3D = Terrain3D.new()
	ground.vertex_spacing = 0.5
	root.add_child(ground)
	ground.data_directory = FOLDER
	await process_frame
	var changed: int = 0
	var band: Rect2 = Rect2(MIDDLE, Vector2.ZERO).grow(REACH.y + 1.0)
	for at: Vector2 in IslandCurve.vertices_in(ground, band):
		var out: float = at.distance_to(MIDDLE)
		var here: float = ground.data.get_height(Vector3(at.x, 0.0, at.y))
		# The cliff and the drop to the sea stay as they are.
		if is_nan(here) or absf(here - LEVEL) > 2.6:
			continue
		if out < REACH.x + 1.0:
			IslandCurve.paint(ground.data, at.x, at.y, IslandGrass.GRASS)
		var ragged: float = 0.16 * sin(at.x * 3.1 + at.y * 2.3) + 0.1 * sin(at.y * 5.3)
		if _way(at) < TREAD + ragged or ((at - WORN) / WORN_REACH).length() < 1.0 + ragged:
			IslandCurve.paint(ground.data, at.x, at.y, EARTH)
		var level: float = LEVEL + (at - MIDDLE).dot(FALL) \
				+ 0.05 * sin(at.x * 0.9) * cos(at.y * 0.8)
		var laid: float = lerpf(level, here, smoothstep(REACH.x, REACH.y, out))
		if absf(laid - here) < 0.01:
			continue
		ground.data.set_height(Vector3(at.x, 0.0, at.y), laid)
		changed += 1
	ground.data.update_maps()
	ground.data.save_directory(FOLDER)
	print("GLADE laid: %d points" % changed)
	quit()


func _way(at: Vector2) -> float:
	var best: float = INF
	for i: int in WAY.size() - 1:
		best = minf(best, at.distance_to(
				Geometry2D.get_closest_point_to_segment(at, WAY[i], WAY[i + 1])))
	return best
