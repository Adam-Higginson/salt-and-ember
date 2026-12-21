class_name MapGround
extends Node3D
## Add under a built floor, such as a quay over the sea, so the local map
## draws it as land at its own height. The terrain under it doesn't count.
## Reads a CSGPolygon3D extruded by depth, through its own transform.

const GROUP: StringName = &"map_grounds"
## How far beyond an edge to look for open water.
const SEA_REACH: float = 1.2

## The floor's shape. Empty uses the parent.
@export var deck: CSGPolygon3D
## Fill the floor with paving on the map.
@export var paved: bool = true
## Draw a wall along the edges that face open water.
@export var walled: bool = true


func _enter_tree() -> void:
	add_to_group(GROUP)


## Every ground under [param root] that the map should draw now.
static func under(root: Node) -> Array[MapGround]:
	var found: Array[MapGround] = []
	if root == null or not root.is_inside_tree():
		return found
	for node: Node in root.get_tree().get_nodes_in_group(GROUP):
		var ground: MapGround = node as MapGround
		if ground != null and (ground == root or root.is_ancestor_of(ground)) and ground.shows():
			found.append(ground)
	return found


func shape() -> CSGPolygon3D:
	return deck if deck != null else get_parent() as CSGPolygon3D


func shows() -> bool:
	var floor_shape: CSGPolygon3D = shape()
	return floor_shape != null and floor_shape.is_inside_tree() and is_visible_in_tree() \
			and floor_shape.is_visible_in_tree() and not is_queued_for_deletion() \
			and floor_shape.mode == CSGPolygon3D.MODE_DEPTH and floor_shape.polygon.size() >= 3


## The floor's outline as world X/Z points.
func outline() -> PackedVector2Array:
	var floor_shape: CSGPolygon3D = shape()
	var points: PackedVector2Array = PackedVector2Array()
	for at: Vector2 in floor_shape.polygon:
		var world: Vector3 = floor_shape.global_transform * Vector3(at.x, at.y, 0.0)
		points.append(Vector2(world.x, world.z))
	return points


## The height of the top face, whichever way the shape is turned. Depth
## extrudes along the shape's -Z.
func height() -> float:
	var floor_shape: CSGPolygon3D = shape()
	var top: float = -INF
	for at: Vector2 in floor_shape.polygon:
		for z: float in [0.0, -floor_shape.depth]:
			top = maxf(top, (floor_shape.global_transform * Vector3(at.x, at.y, z)).y)
	return top


## One flag per edge, from point i to point i + 1: whether the ground just
## outside it is below the sea. No terrain counts as open water.
func seaward(terrain: Terrain3D) -> Array[bool]:
	var points: PackedVector2Array = outline()
	var sea: Array[bool] = []
	for i: int in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var middle: Vector2 = (a + b) * 0.5
		var across: Vector2 = (b - a).orthogonal().normalized() * SEA_REACH
		var outside: Vector2 = middle + across
		if Geometry2D.is_point_in_polygon(outside, points):
			outside = middle - across
		var ground: float = -4.0
		if is_instance_valid(terrain) and terrain.data != null:
			ground = GroundSnap.height_at(terrain, outside.x, outside.y)
		sea.append(not is_finite(ground) or ground < 0.0)
	return sea


## Changes whenever the map would draw this ground differently.
func signature() -> int:
	return hash([get_instance_id(), outline(), height(), paved, walled])
