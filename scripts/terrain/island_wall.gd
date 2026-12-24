@tool
class_name IslandWall
extends IslandCurve
## A drystone wall on the home island (#330), a line you drag in the editor.
## The curve is the wall's face (x, z) and each point's height is the wall's
## top. The stones are laid by [DrystoneWalls] in courses from the ground up,
## only where the top stands well above the ground at the foot, so a wall
## round a plot on a slope is built on its downhill sides only.
##
## Fit ground levels the side the wall holds up to a little under its top: for
## a closed ring round a plot, the whole inside, which gives a flat plot.

## The group every wall is in.
const GROUP: StringName = &"island_wall"
## How far a wall's top stands above the ground it holds up.
const PROUD: float = DrystoneWalls.PROUD
## No stone stands nearer a path's middle than this.
const PATH_CLEAR: float = DrystoneWalls.PATH_CLEAR

enum Holds { LEFT, RIGHT }

## Which side of the line (looking along it) the wall holds up: the bank is
## on that side and the wall's face looks the other way. Ignored for a
## [member closed] ring, which holds up its inside.
@export var faces: Holds = Holds.LEFT:
	set(value):
		faces = value
		_settings_changed()
## Whether the line closes into a ring (a wall round a plot).
@export var closed: bool = false:
	set(value):
		closed = value
		_settings_changed()
## How far behind the wall Fit ground levels, in metres (an open wall).
@export_range(0.5, 12.0, 0.5) var level_reach: float = 4.0

## How many stones were laid, for the tests.
var stones: int = 0
## Where every stone went.
var spots: Array[Transform3D] = []


func _group() -> StringName:
	return GROUP


func _build() -> void:
	var terrain: Terrain3D = ground()
	var layout: Dictionary = _layout()
	var walls: DrystoneWalls = DrystoneWalls.new()
	walls.name = "Stones"
	walls.seed_value = seed_value
	walls.ground = func(x: float, z: float) -> float:
		return GroundSnap.height_or_sea(terrain, x, z)
	var tree: SceneTree = get_tree()
	walls.path_distance = func(x: float, z: float) -> float:
		return IslandPaths.nearest(tree, x, z).x
	Unsaved.keep_in_world(self, walls)
	var face: PackedVector2Array = layout["face"]
	var outs: PackedVector2Array = layout["outs"]
	var tops: PackedFloat32Array = layout["tops"]
	walls.lay(DrystoneWalls.STONE, face, outs, tops, PATH_CLEAR)
	stones = walls.stones
	spots = walls.spots


func _take(other: IslandCurve) -> void:
	stones = (other as IslandWall).stones
	spots = (other as IslandWall).spots


## The wall's face (x, z), which way each point looks and its top there.
func _layout() -> Dictionary:
	var points: PackedVector3Array = world_points()
	if closed and points.size() > 2:
		points.append(points[0])
	var face: PackedVector2Array = PackedVector2Array()
	var outs: PackedVector2Array = PackedVector2Array()
	var tops: PackedFloat32Array = PackedFloat32Array()
	var centre: Vector2 = Vector2.ZERO
	for at: Vector3 in points:
		centre += Vector2(at.x, at.z)
	centre /= maxf(points.size(), 1.0)
	for i: int in points.size():
		var here: Vector3 = points[i]
		var before: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var along: Vector2 = Vector2(next.x - before.x, next.z - before.z)
		if along.length() < 0.0001:
			along = Vector2.RIGHT
		var out: Vector2 = along.normalized().orthogonal()
		# orthogonal() turns to the left of the direction of travel on the
		# ground plane (x right, z towards the viewer).
		if closed:
			if out.dot(Vector2(here.x, here.z) - centre) < 0.0:
				out = -out
		elif faces == Holds.LEFT:
			out = -out
		face.append(Vector2(here.x, here.z))
		outs.append(out)
		tops.append(here.y)
	return {"face": face, "outs": outs, "tops": tops}


func _fit_band() -> Rect2:
	var box: Rect2 = Rect2()
	var first: bool = true
	for at: Vector3 in world_points():
		var here: Rect2 = Rect2(at.x, at.z, 0.0, 0.0)
		box = here if first else box.merge(here)
		first = false
	return box.grow(level_reach + 1.0)


func _fit(data: Terrain3DData) -> void:
	var terrain: Terrain3D = ground()
	if terrain == null:
		return
	var layout: Dictionary = _layout()
	var face: PackedVector2Array = layout["face"]
	var outs: PackedVector2Array = layout["outs"]
	var tops: PackedFloat32Array = layout["tops"]
	if face.size() < 2:
		return
	var level: float = 0.0
	for top: float in tops:
		level += top
	level = level / tops.size() - PROUD
	for at: Vector2 in vertices_in(terrain, _fit_band()):
		if closed:
			if Geometry2D.is_point_in_polygon(at, face):
				data.set_height(Vector3(at.x, 0.0, at.y), level)
			continue
		var near: Dictionary = _nearest_on_face(face, outs, tops, at)
		# Only behind the wall: the side the face does not look to.
		var foot: Vector2 = near["at"]
		var looks: Vector2 = near["out"]
		var behind: float = -(at - foot).dot(looks)
		var distance: float = foot.distance_to(at)
		if behind < 0.0 or distance > level_reach:
			continue
		var here: float = data.get_height(Vector3(at.x, 0.0, at.y))
		if is_nan(here):
			continue
		var top: float = near["top"]
		var laid: float = top - PROUD
		var weight: float = 1.0 - smoothstep(level_reach - 1.5, level_reach, distance)
		data.set_height(Vector3(at.x, 0.0, at.y), lerpf(here, laid, weight))


func _off_ground_report() -> PackedStringArray:
	var report: PackedStringArray = PackedStringArray()
	var terrain: Terrain3D = ground()
	if terrain == null:
		return report
	var under: int = 0
	for at: Vector3 in world_points():
		var height: float = GroundSnap.height_at(terrain, at.x, at.z)
		if not is_nan(height) and at.y < height - OFF_GROUND:
			under += 1
	if under > 0:
		report.append("%d points are under the ground: raise them, or press Snap points to ground."
				% under)
	return report


func _snapped_height(world: Vector3, ground_height: float) -> float:
	# The top keeps its height above the ground; one under it goes to 0.6 m over.
	return world.y if world.y > ground_height + DrystoneWalls.LEAST else ground_height + 0.6


## The nearest point of the face to [param at]: where, which way it looks and
## its top there.
func _nearest_on_face(face: PackedVector2Array, outs: PackedVector2Array,
		tops: PackedFloat32Array, at: Vector2) -> Dictionary:
	var best: Dictionary = {"at": face[0], "out": outs[0], "top": tops[0]}
	var best_distance: float = INF
	for i: int in range(1, face.size()):
		var a: Vector2 = face[i - 1]
		var ab: Vector2 = face[i] - a
		var t: float = clampf((at - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
		var on: Vector2 = a + ab * t
		var d: float = at.distance_to(on)
		if d < best_distance:
			best_distance = d
			best = {"at": on, "out": outs[i - 1].lerp(outs[i], t).normalized(),
					"top": lerpf(tops[i - 1], tops[i], t)}
	return best
