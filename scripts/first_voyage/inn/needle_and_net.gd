extends Node3D
## The Needle & Net, set back into the foot of the hill where Tom's boards to the cove were.
## The hill belongs to the campaign too, so its ground is only opened here, while First Voyage
## runs, and nothing is saved.

const Look = preload("res://scripts/first_voyage/inn/inn_look.gd")
const Sound = preload("res://scripts/first_voyage/inn/inn_sound.gd")
## The outside of the house on the ground, in its own space: x is along the quay, z into the hill.
const HOUSE: Rect2 = Rect2(-4.15, 0.0, 8.3, 6.5)
const EAVE: float = 3.3
const RIDGE: float = 6.0
const REAR: float = 5.3
const RIDGE_AT: float = 3.25
## The gully the footbridge crosses, in the world, and how deep it is cut.
const GULLY: Rect2 = Rect2(3.3, 8.4, 2.4, 3.9)
const GULLY_BED: float = -0.55
## The rock off the quay, in the world, and how much of its height is left, so that the house
## can be seen over it from a boat.
const ROCK: Rect2 = Rect2(3.5, -6.0, 13.0, 14.4)
const ROCK_LEFT: float = 0.62
## How deep what grows and lies on it is set in, as its sides are now less steep.
const BEDDED: float = 0.12
## What stood here before.
const IN_THE_WAY: Array[NodePath] = [^"CoveShore/Boards", ^"Promenade/Wall7", ^"Promenade/Wall8"]
const OLD_CLIFFS: Array[NodePath] = [^"Island/Objects/Cliffs/Formation02",
		^"Island/Objects/Cliffs/Formation25"]
## The quay's last lamp hid the sign from the water.
const LAMP: Array[NodePath] = [^"Promenade/Lamp3", ^"Promenade/Post3"]
const LAMP_NUDGE: Vector3 = Vector3(1.0, 0.0, 0.0)
## The rocks behind the nets reached into the bar. They stand this much nearer the bakehouse.
const NET_ROCKS: NodePath = ^"Island/Objects/Cliffs/Formation04"
const NUDGE: Vector3 = Vector3(2.3, 0.0, 0.0)
## From the water a sapling up the hill seemed to grow out of the roof. It stands this much
## nearer the wood.
const SAPLING: NodePath = ^"Island/Objects/Trees/CommonTree5_04"
const SAPLING_NUDGE: Vector3 = Vector3(-7.5, 0.0, 0.0)

## Grass rooted this near the tiles hangs through them.
const DROOP: float = 0.5

var _terrain: Terrain3D

@onready var _look: Look = $Look
@onready var public_floor: RoomFloor = $PublicHouseFloor
@onready var guest_floor: RoomFloor = $GuestRoomFloor
@onready var sound: Sound = $Sound


func setup(world: Node3D) -> void:
	_terrain = world.get_node(^"Island/Terrain") as Terrain3D
	for path: NodePath in IN_THE_WAY + OLD_CLIFFS:
		var old: Node = world.get_node_or_null(path)
		if old != null:
			old.get_parent().remove_child(old)
			old.queue_free()
	(world.get_node(NET_ROCKS) as Node3D).position += NUDGE
	for path: NodePath in LAMP:
		(world.get_node(path) as Node3D).position += LAMP_NUDGE
	var sapling: Node3D = world.get_node(SAPLING) as Node3D
	sapling.position += SAPLING_NUDGE
	GroundSnap.drop(sapling, _terrain, BEDDED)
	_lower_the_rock(world)
	_open_the_ground()
	_clear_the_plants(world)


## Keeps its fire and lamps with the hour, and its sounds with who is in.
func follow(sky: VoyageSky, village: VillageDay) -> void:
	_look.follow(sky)
	sound.follow(village, public_floor, guest_floor)


## How high the roof is over [param z], from the front wall back.
static func roof_over(z: float) -> float:
	if z <= RIDGE_AT:
		return lerpf(EAVE, RIDGE, z / RIDGE_AT)
	return lerpf(RIDGE, REAR, (z - RIDGE_AT) / (HOUSE.size.y - RIDGE_AT))


# What stands on the rock comes down by as much as the ground under it, so nothing is left in
# the air. It is measured before the ground moves.
func _lower_the_rock(world: Node3D) -> void:
	var on_it: Array[Node3D] = []
	for piece: Node in world.get_node(^"Island/Objects/Rocks").get_children():
		var stone: Node3D = piece as Node3D
		if stone != null:
			if ROCK.has_point(Vector2(stone.global_position.x, stone.global_position.z)):
				on_it.append(stone)
	for part: Node in world.get_node(^"Island/Meadow").find_children(
			"*", "MultiMeshInstance3D", true, false):
		var drawn: MultiMeshInstance3D = part as MultiMeshInstance3D
		if drawn.multimesh == null \
				or drawn.multimesh.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		for i: int in drawn.multimesh.instance_count:
			var stands: Transform3D = drawn.global_transform \
					* drawn.multimesh.get_instance_transform(i)
			var drop: float = _drop_at(stands.origin)
			if drop > 0.0:
				stands.origin.y -= drop + BEDDED * 2.0
				drawn.multimesh.set_instance_transform(i,
						drawn.global_transform.affine_inverse() * stands)
	for at: Vector2 in IslandCurve.vertices_in(_terrain, ROCK):
		var tall: float = GroundSnap.height_at(_terrain, at.x, at.y)
		if tall > 0.0:
			_terrain.data.set_height(Vector3(at.x, 0.0, at.y), tall * ROCK_LEFT)
	for stone: Node3D in on_it:
		GroundSnap.drop(stone, _terrain, BEDDED)


# How far the ground at [param at] goes down with the rock.
func _drop_at(at: Vector3) -> float:
	if not ROCK.has_point(Vector2(at.x, at.z)):
		return 0.0
	return maxf(GroundSnap.height_at(_terrain, at.x, at.z), 0.0) * (1.0 - ROCK_LEFT)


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
	# Any grass already up grew on the ground as it was.
	get_tree().call_group(IslandGrass.GROUP, &"regrow")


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
