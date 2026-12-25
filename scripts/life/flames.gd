class_name Flames
extends RefCounted
## Every real flame you can hold something to (#996): a lit lantern or a camp fire.
## Anything that can be set alight asks here, so no one lamp is special.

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
	for node: Node in tree.get_nodes_in_group(Lantern.GROUP):
		var lantern: Lantern = node as Lantern
		if lantern != null and lantern.lit and lantern.is_visible_in_tree():
			burning.append(lantern)
	for node: Node in tree.get_nodes_in_group(CookFire.GROUP):
		var fire: CookFire = node as CookFire
		if fire != null and fire.is_visible_in_tree():
			burning.append(fire)
	return burning
