@tool
class_name SeaSkirt
extends MeshInstance3D
## The sea past the sea (#318): a ring of coarse water round its parent's
## plane (a [Sea]), out towards the horizon, so from high up (the home
## island's summit, 40 m up) the water never ends in a straight edge.
##
## Its mesh is built here in code from the plane's own size and divisions.
## Its inner edge is the plane's edge, point for point, so the waves join
## without a seam. Its rings of points get further apart outwards (far water
## is only ever seen small), and its waves die away across
## [member wave_fade]: big far triangles can't show waves, and tilting them
## would light them in blotches. Each point carries how much wave it has in
## its colour's alpha, which the water shader reads (the plane has no
## colours, so it reads 1 there: full waves).
##
## It's drawn with the plane's own material, so it takes the same waves,
## colours and haze, and moves with the plane as its child. Nothing here
## collides. It runs in the editor too ([code]@tool[/code]), so the scene
## shows the whole sea.

## How far past the plane's edge it reaches, in metres.
@export var reach: float = 1400.0:
	set(value):
		reach = value
		_rebuild()
## How many rings of points from the plane's edge out.
@export_range(2, 200) var rings: int = 32:
	set(value):
		rings = value
		_rebuild()
## How far apart the plane's edge and the first ring are, in metres: about
## the plane's own spacing, so the waves near the join keep their shape.
@export var first_step: float = 2.4:
	set(value):
		first_step = value
		_rebuild()
## How far out from the plane's edge the waves fade to nothing, in metres.
@export var wave_fade: float = 160.0:
	set(value):
		wave_fade = value
		_rebuild()


# Built from code: a save must not write it into the scene.
func _validate_property(property: Dictionary) -> void:
	Unsaved.not_stored(property, [&"mesh", &"material_override", &"extra_cull_margin"])


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


## The distance of each ring from the plane's edge, in metres, from 0 (the
## edge itself) to [member reach]: closest together at the edge.
func ring_distances() -> PackedFloat32Array:
	var distances: PackedFloat32Array = PackedFloat32Array()
	var count: int = maxi(rings, 2)
	# Distance grows as a power of the ring's share of the way out, the power
	# chosen so the first ring is [member first_step] out.
	var power: float = 1.0
	if first_step > 0.0 and first_step < reach:
		power = maxf(1.0, log(first_step / reach) / log(1.0 / count))
	for ring: int in count + 1:
		distances.append(reach * pow(float(ring) / count, power))
	return distances


## Builds the ring for a plane of [param size] (metres, x and z) with
## [param divisions] (the plane's subdivisions, width and depth): its points,
## each with its wave share in its colour's alpha, as a mesh.
func build(size: Vector2, divisions: Vector2i) -> ArrayMesh:
	var edge: PackedVector3Array = _edge_points(size, divisions)
	var distances: PackedFloat32Array = ring_distances()
	var half: Vector2 = size / 2.0
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	for distance: float in distances:
		var wave: float = 1.0 - smoothstep(0.0, wave_fade, distance)
		for point: Vector3 in edge:
			# Each ring is the edge's square, grown evenly by [param distance].
			var grown: Vector3 = Vector3(
					point.x * (half.x + distance) / half.x, 0.0,
					point.z * (half.y + distance) / half.y)
			points.append(grown)
			normals.append(Vector3.UP)
			colours.append(Color(1.0, 1.0, 1.0, wave))
	var around: int = edge.size()
	var indices: PackedInt32Array = PackedInt32Array()
	for ring: int in distances.size() - 1:
		var inner: int = ring * around
		var outer: int = inner + around
		for i: int in around:
			var next: int = (i + 1) % around
			# Clockwise seen from above, which Godot draws as the front.
			indices.append_array([inner + i, outer + i, inner + next])
			indices.append_array([inner + next, outer + i, outer + next])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var built: ArrayMesh = ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return built


# Builds the mesh again from the parent's plane, and takes its material.
func _rebuild() -> void:
	if not is_inside_tree():
		return
	var sea: MeshInstance3D = get_parent() as MeshInstance3D
	var plane: PlaneMesh = null if sea == null else sea.mesh as PlaneMesh
	if plane == null:
		mesh = null
		return
	mesh = build(plane.size,
			Vector2i(plane.subdivide_width, plane.subdivide_depth))
	material_override = sea.material_override
	# The plane's cull margin covers waves poking up past its box; the same here.
	extra_cull_margin = sea.extra_cull_margin


# The points round the edge of a plane of [param size] with [param divisions]
# (as a [PlaneMesh] places them), in order clockwise seen from above:
# along the far side (-Z) left to right, down the right, back along the near
# side and up the left, each corner once.
static func _edge_points(size: Vector2, divisions: Vector2i) -> PackedVector3Array:
	var half: Vector2 = size / 2.0
	var across: int = divisions.x + 1
	var along: int = divisions.y + 1
	var edge: PackedVector3Array = PackedVector3Array()
	for i: int in across:
		edge.append(Vector3(-half.x + size.x * i / across, 0.0, -half.y))
	for i: int in along:
		edge.append(Vector3(half.x, 0.0, -half.y + size.y * i / along))
	for i: int in across:
		edge.append(Vector3(half.x - size.x * i / across, 0.0, half.y))
	for i: int in along:
		edge.append(Vector3(-half.x, 0.0, half.y - size.y * i / along))
	return edge
