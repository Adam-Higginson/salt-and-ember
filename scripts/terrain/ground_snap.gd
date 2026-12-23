@tool
class_name GroundSnap
extends Node
## Drops its parent onto the ground when the scene starts, so a prop placed
## by hand (a crate, a rock, a pot of flowers) never hovers over a slope or
## sinks into it, even after the terrain is re-sculpted. Add one as a child of
## the prop; the ground is the first node in the [code]ground[/code] group (the
## island's Terrain3D). The prop's base goes to the lowest ground under its
## footprint, then [member sink] lower, so no edge shows a gap on a slope.
##
## The static functions do the same for code that places things itself
## (the island's curves) and let tests measure any prop against the ground.
## Everything dropped is put in the [code]grounded[/code] group, which the
## tests walk.

## The group the ground's Terrain3D is in.
const GROUND_GROUP: StringName = &"ground"
## The group every dropped prop is in.
const GROUNDED_GROUP: StringName = &"grounded"
## Meshes whose bottom is within this of the prop's lowest point make up its
## footprint (a lamp's post, not its arm; a tree's trunk, not its crown).
const FOOT_SLICE: float = 0.4

## How far below the lowest ground under its footprint the base goes, in
## metres.
## Below zero it stands that far above the ground instead, in or on something
## that is grounded itself (herbs in a planter), so it isn't counted as grounded.
@export var sink: float = 0.1
## Lean the prop to the slope (rocks, bushes), rather than standing it
## upright (posts, walls, buildings).
@export var tilt: bool = false


func _ready() -> void:
	# Deferred, so the terrain has loaded wherever it is in the tree.
	snap.call_deferred()


## Drops [param prop] onto [param terrain]: see the class description. With
## [param tilt] it first leans to the slope under its middle.
static func drop(prop: Node3D, terrain: Terrain3D, sink_by: float = 0.1,
		lean: bool = false) -> void:
	if lean:
		var normal: Vector3 = terrain.data.get_normal(prop.global_position)
		if not is_nan(normal.x) and normal.y > 0.2:
			var turned: Basis = Basis(Quaternion(Vector3.UP, normal.normalized()))
			prop.global_basis = turned * prop.global_basis
	var lowest: float = ground_under(terrain, footprint(prop)).x
	if is_nan(lowest) or is_inf(lowest):
		return
	# Move by how far the prop's lowest point is from where it should be.
	var gap: float = bottom(prop) - (lowest - sink_by)
	prop.global_position.y -= gap
	if sink_by >= 0.0:
		prop.add_to_group(GROUNDED_GROUP)


## The lowest point of [param prop]'s visible meshes, in world space (its
## origin's height if it has none).
static func bottom(prop: Node3D) -> float:
	var lowest: float = INF
	for box: AABB in _boxes(prop):
		lowest = minf(lowest, box.position.y)
	return prop.global_position.y if is_inf(lowest) else lowest


## The top of [param prop]'s visible meshes, in world space.
static func top(prop: Node3D) -> float:
	var highest: float = -INF
	for box: AABB in _boxes(prop):
		highest = maxf(highest, box.end.y)
	return prop.global_position.y if is_inf(highest) else highest


## Points spread over the prop's footprint (a 5 by 5 grid a little inside
## its edge), in world space, from the meshes near its bottom and turned with
## the prop, so a long wall at an angle is measured along its length.
static func footprint(prop: Node3D) -> PackedVector3Array:
	var low: float = bottom(prop)
	var to_local: Transform3D = prop.global_transform.affine_inverse()
	var foot: AABB = AABB()
	var first: bool = true
	for mesh: MeshInstance3D in _meshes(prop):
		if (mesh.global_transform * mesh.get_aabb()).position.y > low + FOOT_SLICE:
			continue
		var local: AABB = (to_local * mesh.global_transform) * mesh.get_aabb()
		foot = local if first else foot.merge(local)
		first = false
	var points: PackedVector3Array = PackedVector3Array()
	for i: int in 5:
		for j: int in 5:
			var at: Vector3 = foot.position + foot.size * Vector3(0.1 + 0.2 * i, 0.0, 0.1 + 0.2 * j)
			points.append(prop.global_transform * at)
	return points


## The ground's height at (x, z) on [param terrain], or NAN where there is
## none. Use this, never [code]terrain.data.get_height()[/code] (#316): that
## answers with the height of the terrain's own point just before the spot
## asked about (they are [member Terrain3D.vertex_spacing] apart, half a
## metre on the home island), so on a slope it is wrong by up to the slope
## times that, and a prop stood by it floats or sinks. This works the height
## out between the four points round the spot.
static func height_at(terrain: Terrain3D, x: float, z: float) -> float:
	var grid: float = terrain.vertex_spacing
	var cell_x: float = floorf(x / grid)
	var cell_z: float = floorf(z / grid)
	var tx: float = x / grid - cell_x
	var tz: float = z / grid - cell_z
	var x0: float = cell_x * grid
	var z0: float = cell_z * grid
	var a: float = terrain.data.get_height(Vector3(x0, 0.0, z0))
	var b: float = terrain.data.get_height(Vector3(x0 + grid, 0.0, z0))
	var c: float = terrain.data.get_height(Vector3(x0, 0.0, z0 + grid))
	var d: float = terrain.data.get_height(Vector3(x0 + grid, 0.0, z0 + grid))
	if is_nan(a) or is_nan(b) or is_nan(c) or is_nan(d):
		return a
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## The highest the ground can be at (x, z) on [param terrain]: for something
## that must never be under it, such as water. The terrain draws each square
## between four of its points as two triangles, and on steep, twisted ground
## those stand well clear of the smooth height [method height_at] works out
## (by half a metre, on a square with a two-metre drop across it). This is
## the higher of the two ways the square can be split, so it is never under
## the ground as drawn.
static func height_over(terrain: Terrain3D, x: float, z: float) -> float:
	var grid: float = terrain.vertex_spacing
	var cell_x: float = floorf(x / grid)
	var cell_z: float = floorf(z / grid)
	var tx: float = x / grid - cell_x
	var tz: float = z / grid - cell_z
	var x0: float = cell_x * grid
	var z0: float = cell_z * grid
	var a: float = terrain.data.get_height(Vector3(x0, 0.0, z0))
	var b: float = terrain.data.get_height(Vector3(x0 + grid, 0.0, z0))
	var c: float = terrain.data.get_height(Vector3(x0, 0.0, z0 + grid))
	var d: float = terrain.data.get_height(Vector3(x0 + grid, 0.0, z0 + grid))
	if is_nan(a) or is_nan(b) or is_nan(c) or is_nan(d):
		return a
	# Split along a to d, then along b to c.
	var first: float = a + (b - a) * tx + (d - b) * tz if tx >= tz \
			else a + (c - a) * tz + (d - c) * tx
	var second: float = a + (b - a) * tx + (c - a) * tz if tx + tz <= 1.0 \
			else d + (c - d) * (1.0 - tx) + (b - d) * (1.0 - tz)
	return maxf(first, second)


## The ground's height at (x, z) on [param terrain], or 0.0 (sea level) when
## there is no terrain, or none under that spot: for things that fly or float
## over the island and must not need it loaded (gulls, motes, #330).
static func height_or_sea(terrain: Terrain3D, x: float, z: float) -> float:
	if terrain == null:
		return 0.0
	var height: float = height_at(terrain, x, z)
	return 0.0 if is_nan(height) else height


## The island's Terrain3D: the first node in the [code]ground[/code] group of
## [param tree], or null (no tree, or no terrain).
static func terrain_in(tree: SceneTree) -> Terrain3D:
	if tree == null:
		return null
	return tree.get_first_node_in_group(GROUND_GROUP) as Terrain3D


## The lowest (x) and highest (y) ground under [param points]. NAN if there's
## no ground there.
static func ground_under(terrain: Terrain3D, points: PackedVector3Array) -> Vector2:
	var lowest: float = INF
	var highest: float = -INF
	for at: Vector3 in points:
		var ground: float = height_at(terrain, at.x, at.z)
		if is_nan(ground):
			continue
		lowest = minf(lowest, ground)
		highest = maxf(highest, ground)
	if is_inf(lowest):
		return Vector2(NAN, NAN)
	return Vector2(lowest, highest)


## How [param prop] meets the ground: x is how far its lowest point is above
## the lowest ground under its footprint (above 0 is a gap you can see under
## it, well below 0 is sunk deeper than it needs), y how far its top stands
## above the highest ground there (below 0 is swallowed).
static func measure(prop: Node3D, terrain: Terrain3D) -> Vector2:
	var ground: Vector2 = ground_under(terrain, footprint(prop))
	return Vector2(bottom(prop) - ground.x, top(prop) - ground.y)


## Drops the parent onto the terrain now, as it does when the scene opens.
func snap() -> void:
	# The scene may be gone again by now (a moment started straight away).
	if not is_inside_tree():
		return
	var prop: Node3D = get_parent() as Node3D
	var terrain: Terrain3D = get_tree().get_first_node_in_group(GROUND_GROUP) as Terrain3D
	if prop != null and terrain != null:
		drop(prop, terrain, sink, tilt)


static func _boxes(prop: Node3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for mesh: MeshInstance3D in _meshes(prop):
		boxes.append(mesh.global_transform * mesh.get_aabb())
	return boxes


## The prop's visible meshes, itself included.
static func _meshes(prop: Node3D) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	_collect(prop, meshes)
	return meshes


static func _collect(node: Node, meshes: Array[MeshInstance3D]) -> void:
	var mesh: MeshInstance3D = node as MeshInstance3D
	if mesh != null and mesh.mesh != null and mesh.is_visible_in_tree():
		meshes.append(mesh)
	for child: Node in node.get_children():
		_collect(child, meshes)
