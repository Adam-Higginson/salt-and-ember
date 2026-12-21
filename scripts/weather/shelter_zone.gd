class_name ShelterZone
extends Area3D
## A space with a roof, like the galley below deck. While the player is inside
## one, the rain sounds muffled. (The roof itself keeps the rain off: drops
## land on whatever is above, see [RainEffect].) [Weather] finds
## every zone in the "shelters" group and listens to it. Anyone's hair under
## one is out of the wind ([HairSprings], #710), player or not.
##
## Give it a [CollisionShape3D] child covering the sheltered space: a box.

## Emitted when the player comes in under this roof.
signal player_entered
## Emitted when the player leaves.
signal player_exited


func _ready() -> void:
	add_to_group(&"shelters")
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## Whether [param point] (in the world) is under this roof: inside one of its
## box shapes.
func covers(point: Vector3) -> bool:
	for child: Node in get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null or shape.disabled or not (shape.shape is BoxShape3D):
			continue
		var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
		var local: Vector3 = shape.global_transform.affine_inverse() * point
		if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
			return true
	return false


## Whether any shelter in [param tree] covers [param point].
static func any_covers(tree: SceneTree, point: Vector3) -> bool:
	for node: Node in tree.get_nodes_in_group(&"shelters"):
		var zone: ShelterZone = node as ShelterZone
		if zone != null and zone.is_inside_tree() and zone.covers(point):
			return true
	return false


func _on_body_entered(body: Node3D) -> void:
	if body is Player3D:
		player_entered.emit()


func _on_body_exited(body: Node3D) -> void:
	if body is Player3D:
		player_exited.emit()
