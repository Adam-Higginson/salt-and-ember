@tool
class_name WorldPlacement
extends RefCounted
## Where something new goes in a location, and which node it goes into: the
## pure part of the workspace's placing, tested without an editor.

## How far ahead of the camera something goes when its view meets nothing.
const FALLBACK_DISTANCE: float = 6.0
## The farthest the view looks for ground.
const MAX_DISTANCE: float = 300.0
const STEP: float = 0.5
const REFINE_STEPS: int = 8


## Where the middle of the view lands: [param hit] if the view met something
## solid, else the ground below it ([param height_at] answers a point with the
## ground's height there, or NAN; invalid means no sculpted ground), else the
## floor at height 0, else a few metres ahead.
static func view_spot(from: Vector3, forward: Vector3, hit: Variant,
		height_at: Callable = Callable()) -> Vector3:
	var direction: Vector3 = forward.normalized()
	if hit is Vector3:
		var found: Vector3 = hit
		return found
	if height_at.is_valid():
		var ground: Variant = ground_hit(from, direction, height_at)
		if ground is Vector3:
			var landed: Vector3 = ground
			return landed
	if direction.y < -0.01 and from.y > 0.0:
		var along: float = from.y / -direction.y
		if along <= MAX_DISTANCE:
			return from + direction * along
	return from + direction * FALLBACK_DISTANCE


## Where the ray meets the ground [param height_at] describes, or null.
static func ground_hit(from: Vector3, forward: Vector3, height_at: Callable) -> Variant:
	var direction: Vector3 = forward.normalized()
	var travelled: float = 0.0
	var last: Vector3 = from
	while travelled < MAX_DISTANCE:
		travelled += STEP
		var point: Vector3 = from + direction * travelled
		var height: float = height_at.call(point)
		if is_finite(height) and point.y <= height:
			return _refine(last, point, height_at)
		last = point
	return null


## The turn about the up axis that makes something at [param spot] face
## [param eye]. Something unturned faces its own -Z.
static func yaw_towards(spot: Vector3, eye: Vector3) -> float:
	var away: Vector2 = Vector2(eye.x - spot.x, eye.z - spot.z)
	if away.length() < 0.01:
		return 0.0
	return atan2(-away.x, -away.y)


## The turn about the up axis [param basis] holds: a mark's facing.
static func yaw_of(basis: Basis) -> float:
	var forward: Vector3 = -basis.z
	var flat: Vector2 = Vector2(forward.x, forward.z)
	if flat.length() < 0.01:
		return 0.0
	return atan2(-flat.x, -flat.y)


## A level, unscaled placement at [param spot], turned by [param yaw].
static func standing(spot: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), spot)


## How far up something has to go to rest on what it's placed on. [param box]
## is what is seen of it, measured from its origin. Only what is mostly below
## its origin moves (a lantern on its cord); a sunk foot or root stays as made.
static func lift_for(box: AABB) -> float:
	var below: float = -box.position.y
	return below if box.size.y > 0.0 and below >= box.size.y * 0.5 - 0.001 else 0.0


## Whether [param node] is a plain group of things: a bare Node3D of this
## location's own, which is what the user would drop more things into.
static func is_folder(node: Node, root: Node) -> bool:
	return (node != null and node != root and node.get_class() == "Node3D"
			and node.get_script() == null and node.scene_file_path.is_empty()
			and node.owner == root)


## Where something new goes: the one group selected, else the group the
## selected thing is in (so the next one lands beside the last), else the root.
static func parent_for(root: Node, selected: Array[Node]) -> Node:
	if selected.size() == 1:
		var node: Node = selected[0]
		if is_folder(node, root):
			return node
		if node != root and is_folder(node.get_parent(), root):
			return node.get_parent()
	return root


## The local transform under [param parent] that puts something at
## [param global] in the world. Works whether or not the nodes are in the tree.
static func local_to(parent: Node, global: Transform3D) -> Transform3D:
	return global_of(parent).affine_inverse() * global


## [param node]'s transform in the world, from the transforms above it.
static func global_of(node: Node) -> Transform3D:
	var found: Transform3D = Transform3D.IDENTITY
	var each: Node = node
	while each != null:
		var spatial: Node3D = each as Node3D
		if spatial != null:
			found = spatial.transform * found
			if spatial.top_level:
				break
		each = each.get_parent()
	return found


static func _refine(above: Vector3, below: Vector3, height_at: Callable) -> Vector3:
	var high: Vector3 = above
	var low: Vector3 = below
	for step: int in REFINE_STEPS:
		var middle: Vector3 = high.lerp(low, 0.5)
		var height: float = height_at.call(middle)
		if is_finite(height) and middle.y <= height:
			low = middle
		else:
			high = middle
	return low
