@tool
class_name PostFoot
extends Node
## Stands its parent on the ground right under its middle when the scene starts
## (#904): for a post at a cliff's edge, where [GroundSnap] would take it down to
## the lowest ground around it. Its model needs a foot that goes well into the
## ground, to hide the slope.


## Off for a post on something that isn't the island's ground: the jetty, or a rock at sea.
@export var on_the_ground: bool = true


func _ready() -> void:
	# Deferred, so the terrain has loaded wherever it is in the tree.
	stand.call_deferred()


func stand() -> void:
	if not is_inside_tree() or not on_the_ground:
		return
	var post: Node3D = get_parent() as Node3D
	var terrain: Terrain3D = GroundSnap.terrain_in(get_tree())
	if post == null or terrain == null:
		return
	var ground: float = GroundSnap.height_at(terrain, post.global_position.x, post.global_position.z)
	if not is_nan(ground):
		post.global_position.y = ground
