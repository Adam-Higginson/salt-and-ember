class_name Flames
extends RefCounted
## Every real flame you can hold something to (#996): whatever is in [constant GROUP] and
## can be seen. Lanterns and camp fires put themselves in; a candle, a range or a paper lamp
## in a scene is given the group there. A [Lantern] that's out doesn't count.
## Anything that can be set alight asks here, so no one lamp is special.

const GROUP: StringName = &"flames"

## How far to one side of the flame you can stand, in metres.
const REACH: float = 1.8
## How far above your feet a lamp can hang and still be reached, in metres. They hang
## well over a child's head, so a lit taper is taken as given.
const ABOVE: float = 4.5
## How far below your feet a flame can be, in metres.
const BELOW: float = 0.5


## Where the flame nearest [param at] burns, or null with none in reach. [param at] is
## a pair of feet.
static func near(tree: SceneTree, at: Vector3) -> Variant:
	var best: Variant = null
	var least: float = REACH
	for node: Node3D in _burning(tree):
		var to: Vector3 = node.global_position - at
		var away: float = Vector2(to.x, to.z).length()
		if away <= least and to.y <= ABOVE and to.y >= -BELOW:
			least = away
			best = node.global_position
	return best


static func _burning(tree: SceneTree) -> Array[Node3D]:
	var burning: Array[Node3D] = []
	for node: Node in tree.get_nodes_in_group(GROUP):
		var flame: Node3D = node as Node3D
		if flame == null or not flame.is_visible_in_tree():
			continue
		if flame is Lantern and not (flame as Lantern).lit:
			continue
		burning.append(flame)
	return burning
