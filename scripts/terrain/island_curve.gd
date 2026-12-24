@tool
class_name IslandCurve
extends Path3D
## A line you drag in the editor that the home island is built along (#330):
## a path, a wall or the stream. The points are the line (Bezier handles are
## ignored: corners are rounded for you, so one point is one bend).
##
## When a point moves ([signal Path3D.curve_changed]) it waits a quarter of a
## second for the dragging to stop, then [method rebuild] clears whatever it
## drew and draws it again, then emits [signal rebuilt] so whatever depends on
## it (grime, the stream's fords, the grass) can follow. What it draws is
## never saved with the scene ([Unsaved]); only the curve is.
##
## "Snap points to ground" drops the points onto the terrain. "Fit ground"
## (editor only, undoable) reshapes and repaints the terrain in a band round
## the curve so the ground matches what was drawn. Subclasses give the band
## ([method _fit_band]), the reshaping ([method _fit]) and the drawing
## ([method _build]).

## The group every curve is in, whatever its kind.
const ALL_GROUP: StringName = &"island_curve"

## Emitted after every rebuild.
signal rebuilt

## How long dragging must stop for before the curve rebuilds, in seconds.
const DEBOUNCE: float = 0.25
## Places more than this far off the ground are reported, in metres.
const OFF_GROUND: float = 0.3

## What this curve's randomness is seeded from: the same seed draws the same
## stones. Never a position in the tree, so renaming or reordering curves
## changes nothing.
@export var seed_value: int = 0:
	set(value):
		seed_value = value
		_settings_changed()
@export_tool_button("Rebuild", "Reload") var rebuild_button: Callable = rebuild
@export_tool_button("Snap points to ground", "Snap") var snap_button: Callable = \
		snap_points_to_ground
@export_tool_button("Fit ground", "Terrain3D") var fit_button: Callable = fit_ground

var _generation: int = 0
# Whether it was given what it draws (see take_over), so needn't build it.
var _given: bool = false


func _enter_tree() -> void:
	add_to_group(_group())
	add_to_group(ALL_GROUP)
	if curve == null:
		curve = Curve3D.new()
	if not curve_changed.is_connected(_on_curve_changed):
		curve_changed.connect(_on_curve_changed)


func _ready() -> void:
	if _given:
		_given = false
		_settle_in()
		rebuilt.emit()
	else:
		rebuild()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	if curve == null or curve.point_count < 2:
		warnings.append("A line needs at least two points.")
		return warnings
	for i: int in curve.point_count:
		if not curve.get_point_in(i).is_zero_approx() \
				or not curve.get_point_out(i).is_zero_approx():
			warnings.append("Handles are ignored: the corners are rounded for you.")
			break
	if ground() == null:
		warnings.append("No terrain (a node in the 'ground' group) to build on.")
	warnings.append_array(_off_ground_report())
	return warnings


## Clears what was drawn and draws it again.
func rebuild() -> void:
	if not is_inside_tree():
		return
	Unsaved.clear(self)
	if curve != null and curve.point_count >= 2:
		_build()
	rebuilt.emit()
	update_configuration_warnings()


## Takes what [param other] has drawn, instead of building the same again: for a second
## copy of the island that comes in as the first one goes (#982). Call it before this one
## is in the tree. Takes nothing, and builds as usual, unless the two are the same line in
## the same place. Returns whether it took it.
func take_over(other: IslandCurve) -> bool:
	if is_inside_tree() or not other.is_node_ready() or not is_same_line(other):
		return false
	var drawn: Array[Node] = []
	for child: Node in other.get_children(true):
		if child.has_meta(Unsaved.DRAWN):
			drawn.append(child)
	if drawn.is_empty():
		return false
	for child: Node in drawn:
		other.remove_child(child)
		Unsaved.keep(self, child)
	_take(other)
	_given = true
	return true


## The island's terrain, or null.
func ground() -> Terrain3D:
	return GroundSnap.terrain_in(get_tree()) if is_inside_tree() else null


## The curve's points in world space.
func world_points() -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	if curve == null:
		return points
	var placed: Transform3D = global_transform if is_inside_tree() else transform
	for i: int in curve.point_count:
		points.append(placed * curve.get_point_position(i))
	return points


## Drops each point onto the ground ([method _snapped_height] says how far
## above it). Undoable in the editor.
func snap_points_to_ground() -> void:
	var terrain: Terrain3D = ground()
	if terrain == null or curve == null:
		return
	var before: PackedVector3Array = PackedVector3Array()
	var after: PackedVector3Array = PackedVector3Array()
	var inverse: Transform3D = global_transform.affine_inverse()
	for i: int in curve.point_count:
		var local: Vector3 = curve.get_point_position(i)
		before.append(local)
		var world: Vector3 = global_transform * local
		var height: float = GroundSnap.height_at(terrain, world.x, world.z)
		if is_nan(height):
			after.append(local)
			continue
		after.append(inverse * Vector3(world.x, _snapped_height(world, height), world.z))
	_commit("Snap points to ground", &"_set_points", after, before)


## Fits the terrain to this curve (editor only, undoable): see
## [method fit_now].
func fit_ground() -> void:
	if not Engine.is_editor_hint():
		return
	var terrain: Terrain3D = ground()
	if terrain == null:
		return
	var done: Dictionary = fit_now(terrain)
	# Put it back, then let the undo history do it, so Ctrl+Z and Ctrl+Y work.
	var before: Dictionary = done["before"]
	restore(terrain.data, before)
	_commit("Fit ground", &"_restore_ground", done["after"], before)


## Fits the terrain with no editor and no undo, and returns what it changed
## as {"before": snapshot, "after": snapshot} (for [method restore]).
func fit_now(terrain: Terrain3D) -> Dictionary:
	var before: Dictionary = snapshot(terrain.data, _fit_band())
	_fit(terrain.data)
	_update(terrain.data)
	return {"before": before, "after": snapshot(terrain.data, _fit_band())}


## Copies the height and control maps of every region [param band] (x, z in
## metres) touches: {region location: [height Image, control Image]}.
static func snapshot(data: Terrain3DData, band: Rect2) -> Dictionary:
	var copy: Dictionary = {}
	for location: Vector2i in _locations(data, band):
		var region: Terrain3DRegion = data.get_region(location)
		if region != null:
			copy[location] = [region.get_height_map().duplicate(),
					region.get_control_map().duplicate()]
	return copy


## Puts a [method snapshot] back exactly.
static func restore(data: Terrain3DData, copy: Dictionary) -> void:
	for location: Vector2i in copy:
		var region: Terrain3DRegion = data.get_region(location)
		var maps: Array = copy[location]
		var heights: Image = maps[0]
		var controls: Image = maps[1]
		region.get_height_map().copy_from(heights)
		region.get_control_map().copy_from(controls)
		region.set_modified(true)
		region.set_edited(true)
	_update(data)


## Paints [param id] (a texture slot) as the whole ground at (x, z).
static func paint(data: Terrain3DData, x: float, z: float, id: int) -> void:
	var at: Vector3 = Vector3(x, 0.0, z)
	data.set_control_base_id(at, id)
	data.set_control_overlay_id(at, id)
	data.set_control_blend(at, 0.0)
	data.set_control_auto(at, false)


## Every vertex of [param terrain] inside [param band], as world x, z.
static func vertices_in(terrain: Terrain3D, band: Rect2) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	var step: float = terrain.vertex_spacing
	var x: float = ceilf(band.position.x / step) * step
	while x <= band.end.x:
		var z: float = ceilf(band.position.y / step) * step
		while z <= band.end.y:
			found.append(Vector2(x, z))
			z += step
		x += step
	return found


## The name of the group this kind of curve is in (the dependants find
## curves by it, never by node path).
func _group() -> StringName:
	return ALL_GROUP


## Draws it. The nodes go in through [method Unsaved.keep].
func _build() -> void:
	pass


## Takes what [param _other] remembers of what it drew, after [method take_over].
func _take(_other: IslandCurve) -> void:
	pass


## Does what [method _build] does to the island round it, when it was given what it draws.
func _settle_in() -> void:
	pass


## Whether [param other] is the same line: everything set on the two by hand is the same,
## and so is where they are.
func is_same_line(other: IslandCurve) -> bool:
	if other.get_script() != get_script() or curve == null or other.curve == null:
		return false
	if curve.point_count != other.curve.point_count or transform != other.transform:
		return false
	for i: int in curve.point_count:
		if curve.get_point_position(i) != other.curve.get_point_position(i):
			return false
	for property: Dictionary in get_property_list():
		var usage: int = property["usage"]
		var name: StringName = property["name"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE \
				and get(name) != other.get(name):
			return false
	return true


## The rectangle (x, z, metres) [method _fit] works in.
func _fit_band() -> Rect2:
	return Rect2()


## Reshapes and repaints the terrain inside [method _fit_band].
func _fit(_data: Terrain3DData) -> void:
	pass


## Reports places more than [constant OFF_GROUND] off the ground.
func _off_ground_report() -> PackedStringArray:
	return PackedStringArray()


## How high a point goes when snapped to [param ground_height] under it.
func _snapped_height(_world: Vector3, ground_height: float) -> float:
	return ground_height


func _settings_changed() -> void:
	if is_node_ready():
		rebuild()


func _on_curve_changed() -> void:
	# It draws itself as it gets ready. What changed before that is in it already: the
	# stream hears every path being laid, and used to be built twice over (#974).
	if not is_node_ready():
		return
	_generation += 1
	var mine: int = _generation
	await get_tree().create_timer(DEBOUNCE).timeout
	if mine == _generation and is_inside_tree():
		rebuild()


## Runs [param method] on this node with [param state] through the editor's
## undo history (so Ctrl+Z runs it with [param old]), or straight away where
## there is no editor. The editor is reached by name, never as a class, so the
## exported game still compiles.
func _commit(action: String, method: StringName, state: Variant, old: Variant) -> void:
	var undo: Object = null
	if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface"):
		var editor: Object = Engine.get_singleton(&"EditorInterface")
		undo = editor.call(&"get_editor_undo_redo")
	if undo == null:
		call(method, state)
		return
	undo.call(&"create_action", action)
	undo.call(&"add_do_method", self, method, state)
	undo.call(&"add_undo_method", self, method, old)
	undo.call(&"commit_action")


func _set_points(points: PackedVector3Array) -> void:
	for i: int in mini(points.size(), curve.point_count):
		curve.set_point_position(i, points[i])


func _restore_ground(copy: Dictionary) -> void:
	var terrain: Terrain3D = ground()
	if terrain != null:
		restore(terrain.data, copy)
		# Undo and redo too: what stands on the ground is drawn again.
		_rebuild_all()


## Draws every curve again: the ground changed under them.
func _rebuild_all() -> void:
	if is_inside_tree():
		get_tree().call_group(ALL_GROUP, &"rebuild")


static func _update(data: Terrain3DData) -> void:
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	data.update_maps(Terrain3DRegion.TYPE_CONTROL, true, false)


## The locations of the regions [param band] touches.
static func _locations(data: Terrain3DData, band: Rect2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var first: Vector2i = data.get_region_location(Vector3(band.position.x, 0.0, band.position.y))
	var last: Vector2i = data.get_region_location(Vector3(band.end.x, 0.0, band.end.y))
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			if data.has_region(Vector2i(x, z)):
				found.append(Vector2i(x, z))
	return found
