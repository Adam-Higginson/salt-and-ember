class_name Island
extends Node3D
## An island scene's root. It does two small things.
##
## It puts the ship's lanterns out: it's broad daylight here.
##
## It stands the player where the visit begins (on the ship's deck, looking
## at the island), and it puts them back there if they ever fall out of the
## world (over the ship's rail, say).

## The group of lights that fake a glow by night (lit windows, the galley
## skylight): put out along with the lanterns.
const NIGHT_GLOW_GROUP: StringName = &"night_glow"

## Whether the ship's lanterns burn here. Off by day.
@export var lanterns_lit: bool = false
## The player visiting.
@export var player: Player3D
## Where the visit begins: the player stands here, facing the way this node
## faces (its -Z).
@export var start: Node3D
## Fall below this height and you're put back at [member start].
@export var fall_below: float = -8.0


func _ready() -> void:
	light_lanterns(lanterns_lit)
	if player != null and start != null:
		stand_at(player, start)


func _physics_process(_delta: float) -> void:
	if player != null and start != null and player.global_position.y < fall_below:
		stand_at(player, start)


## Lights every lantern in the scene, and the lights that fake a glow by
## night, or puts them all out.
func light_lanterns(burning: bool) -> void:
	get_tree().call_group(Lantern.GROUP, &"set_lit", burning)
	for node: Node in get_tree().get_nodes_in_group(NIGHT_GLOW_GROUP):
		var glow: Node3D = node as Node3D
		if glow != null:
			glow.visible = burning


## Stands [param who] at [param spot] at once, still, facing the way the
## spot faces (its -Z), with the camera behind them and the lantern at their
## shoulder. A jump, not a walk: used for arriving somewhere.
static func stand_at(who: Player3D, spot: Node3D) -> void:
	who.global_position = spot.global_position
	who.velocity = Vector3.ZERO
	# Draw them there at once, rather than gliding over from where they were.
	who.reset_physics_interpolation()
	var ahead: Vector3 = -spot.global_basis.z
	ahead.y = 0.0
	if ahead.length() > 0.001:
		who.face_towards(who.global_position + ahead)
		who.camera_rig.look_along(ahead.normalized())
	var spirit: LanternSpirit = who.get_node_or_null("LanternSpirit") as LanternSpirit
	if spirit != null:
		spirit.snap_to_player()
