class_name MapInterior
extends Node3D
## A room built out of sight (Nell's kitchen hangs 300 m above the island) tells
## the map where it really is, so you're drawn at the house you walked into.
##
## Put it at the middle of the room and size Bounds to hold every floor of it.
## Inside and Outside are one spot twice: Inside in the room, Outside on the
## island, facing the same way. A portal window and its outside marker are
## already such a pair, so they can't drift apart from the map.

const GROUP: StringName = &"map_interiors"

## A spot in the room. Empty means this node.
@export var inside: Node3D
## The same spot on the island, facing the same way as Inside.
@export var outside: Node3D
## The room, around this node, in its own axes: standing in it counts as inside.
@export var bounds: AABB = AABB(Vector3(-5, -1, -5), Vector3(10, 10, 10))


func _enter_tree() -> void:
	add_to_group(GROUP)


## Island space for something at [param world]: identity outdoors, and the
## room's mapping onto its house indoors. Apply it to positions and facings alike.
static func island_transform(tree: SceneTree, world: Vector3) -> Transform3D:
	var room: MapInterior = room_at(tree, world)
	return room.mapping() if room != null else Transform3D.IDENTITY


## The room [param world] is in, or null outdoors.
static func room_at(tree: SceneTree, world: Vector3) -> MapInterior:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var room: MapInterior = node as MapInterior
		if room != null and room.holds(world):
			return room
	return null


func holds(world: Vector3) -> bool:
	return is_instance_valid(outside) and outside.is_inside_tree() and is_inside_tree() and not is_queued_for_deletion() \
			and bounds.has_point(to_local(world))


## Carries a point in the room to the same point on the island.
func mapping() -> Transform3D:
	var spot: Node3D = inside if inside != null else self
	return outside.global_transform.orthonormalized() \
			* spot.global_transform.orthonormalized().affine_inverse()
