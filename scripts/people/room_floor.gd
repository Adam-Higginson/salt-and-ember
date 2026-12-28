class_name RoomFloor
extends Node3D
## A level floor built into a hill, where the island's ground is higher than the room. People
## walking inside it ([GroundWalker]) stand on this and not on the hill. Put it at the middle of
## the floor, at the height feet go.

const GROUP: StringName = &"room_floors"
## A little under the floor still counts, so nobody is lost by a hair.
const BELOW: float = 0.6

## How far it reaches along x and z, and how high the room is.
@export var size: Vector3 = Vector3(4.0, 2.5, 4.0)


func _enter_tree() -> void:
	add_to_group(GROUP)


## Whether [param point] (world) is in the room, or within [param margin] metres of it.
func covers(point: Vector3, margin: float = 0.0) -> bool:
	var here: Vector3 = to_local(point)
	return absf(here.x) <= size.x * 0.5 + margin and absf(here.z) <= size.z * 0.5 + margin \
			and here.y >= -BELOW - margin and here.y <= size.y + margin


## Whether a straight line in the world comes within [param margin] metres of any such room.
static func is_crossed(tree: SceneTree, from: Vector3, to: Vector3, margin: float) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var room: RoomFloor = node as RoomFloor
		if room == null:
			continue
		var steps: int = ceili(from.distance_to(to))
		for i: int in steps + 1:
			if room.covers(from.lerp(to, float(i) / maxf(steps, 1.0)), margin):
				return true
	return false


## The height of the room's floor at [param point] (world), or NAN if it is in no such room.
static func height_at(tree: SceneTree, point: Vector3) -> float:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var room: RoomFloor = node as RoomFloor
		if room != null and room.covers(point):
			return room.global_position.y
	return NAN
