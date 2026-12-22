extends RefCounted
## The Hollow on the night in Nell's house (#834): the same creature you fight
## at her door an hour later. Here nobody sees it whole. It only stands, walks
## and listens, moved by whoever is staging it.

const Hollow = preload("res://hollow/hollow.gd")
const FOE: PackedScene = preload("res://hollow/foe.tscn")


## One that cannot fight, be locked on to or be bumped into.
static func make(under: Node) -> Hollow:
	var it: Hollow = FOE.instantiate() as Hollow
	under.add_child(it)
	it.set_physics_process(false)
	it.remove_from_group(LockOn.GROUP)
	it.collision_layer = 0
	it.collision_mask = 0
	it.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tap: AudioStreamPlayer3D = it.get_node(^"Tap") as AudioStreamPlayer3D
	tap.unit_size = 6.0
	return it


## Turns it to face [param at], a global place, and sets its legs going (or not).
static func walk(it: Hollow, at: Vector3, walking: bool) -> void:
	var gap: Vector3 = at - it.global_position
	if Vector2(gap.x, gap.z).length() > 0.02:
		it.rotation.y = lerp_angle(it.rotation.y, atan2(-gap.x, -gap.z), 0.08)
	it.velocity = Vector3.FORWARD * 1.2 if walking else Vector3.ZERO
