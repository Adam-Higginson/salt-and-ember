extends Node3D
## The Needle & Net, set back into the foot of the hill where Tom's boards to the cove were.
## The hill belongs to the campaign too, so its ground is only opened here, while First Voyage
## runs, and nothing is saved.

## The outside of the house on the ground, in its own space: x is along the quay, z into the hill.
const HOUSE: Rect2 = Rect2(-4.15, 0.0, 8.3, 6.5)
const EAVE: float = 3.3
const RIDGE: float = 6.0
const REAR: float = 5.3
const RIDGE_AT: float = 3.25
## The gully the footbridge crosses, in the world, and how deep it is cut.
const GULLY: Rect2 = Rect2(3.3, 8.4, 2.4, 3.9)
const GULLY_BED: float = -0.55
## What stood here before.
const IN_THE_WAY: Array[NodePath] = [^"CoveShore/Boards", ^"Promenade/Wall7", ^"Promenade/Wall8"]
const OLD_CLIFF: NodePath = ^"Island/Objects/Cliffs/Formation02"
## The rocks behind the nets reached into the bar. They stand this much nearer the bakehouse.
const NET_ROCKS: NodePath = ^"Island/Objects/Cliffs/Formation04"
const NUDGE: Vector3 = Vector3(2.3, 0.0, 0.0)

## Grass rooted this near the tiles hangs through them.
const DROOP: float = 0.5

var _terrain: Terrain3D


func setup(world: Node3D) -> void:
	_terrain = world.get_node(^"Island/Terrain") as Terrain3D
	for path: NodePath in IN_THE_WAY + [OLD_CLIFF]:
		var old: Node = world.get_node_or_null(path)
		if old != null:
			old.get_parent().remove_child(old)
			old.queue_free()
	(world.get_node(NET_ROCKS) as Node3D).position += NUDGE
	_open_the_ground()
	_clear_the_plants(world)


## How high the roof is over [param z], from the front wall back.
static func roof_over(z: float) -> float:
	if z <= RIDGE_AT:
		return lerpf(EAVE, RIDGE, z / RIDGE_AT)
	return lerpf(RIDGE, REAR, (z - RIDGE_AT) / (HOUSE.size.y - RIDGE_AT))


# Only where the hill would stand in the rooms. Where it is already over the roof it stays, so
# the grass runs on across the back of the house.
func _open_the_ground() -> void:
	var data: Terrain3DData = _terrain.data
	var step: float = _terrain.vertex_spacing
	var plan: Rect2 = Rect2(HOUSE.position + Vector2(global_position.x, global_position.z),
			HOUSE.size)
	for at: Vector2 in IslandCurve.vertices_in(_terrain, plan.grow(-step * 0.5)):
		var ground: float = GroundSnap.height_at(_terrain, at.x, at.y)
		if ground < global_position.y + roof_over(at.y - global_position.z) + 0.1:
			data.set_control_hole(Vector3(at.x, 0.0, at.y), true)
	for at: Vector2 in IslandCurve.vertices_in(_terrain, GULLY):
		data.set_height(Vector3(at.x, 0.0, at.y), GULLY_BED)
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	data.update_maps(Terrain3DRegion.TYPE_CONTROL, true, false)
	_terrain.collision.build()


# The hill's wild plants grew where the rooms are now. Any over the roof stay.
func _clear_the_plants(world: Node3D) -> void:
	for part: Node in world.find_children("*", "MultiMeshInstance3D", true, false):
		var drawn: MultiMeshInstance3D = part as MultiMeshInstance3D
		if is_ancestor_of(drawn) or drawn.multimesh == null \
				or drawn.multimesh.transform_format != MultiMesh.TRANSFORM_3D \
				or not (drawn.global_transform * drawn.get_aabb()).intersects(_rooms()):
			continue
		for i: int in drawn.multimesh.instance_count:
			var stands: Transform3D = drawn.multimesh.get_instance_transform(i)
			if _is_indoors(drawn.global_transform * stands.origin):
				drawn.multimesh.set_instance_transform(i,
						stands.scaled_local(Vector3.ONE * 0.001))


func _rooms() -> AABB:
	return global_transform * AABB(Vector3(HOUSE.position.x, -1.0, 0.0),
			Vector3(HOUSE.size.x, RIDGE + 1.0, HOUSE.size.y))


func _is_indoors(at: Vector3) -> bool:
	var here: Vector3 = to_local(at)
	return HOUSE.has_point(Vector2(here.x, here.z)) and here.y < roof_over(here.z) + DROOP
