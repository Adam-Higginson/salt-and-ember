class_name FootSize
extends RefCounted
## How big somebody's feet really are, read off their model (#1210), so that the prints they
## leave fit the feet that made them. Nobody types a size in: a new outfit, or a new animal,
## is measured the first time it treads on anything.

## Above the lowest point, this much of its height is still a creature's foot.
const BAND: float = 0.03
## Shapes that are every foot at once. The others are one foot each.
const ALL_AT_ONCE: Array[GroundPrints.Shape] = [
	GroundPrints.Shape.BOUNDS, GroundPrints.Shape.PRICKS,
]

# How much of each picture the print itself fills, across and along.
static var _fills: Dictionary[Texture2D, Vector2] = {}
static var _soles: Dictionary[String, Rect2] = {}
static var _feet: Dictionary[String, Rect2] = {}


## The size to lay [param picture] at for the print in it to come out [param foot] big.
static func picture_for(foot: Vector2, picture: Texture2D) -> Vector2:
	if not _fills.has(picture):
		var image: Image = picture.get_image()
		if image.is_compressed():
			image.decompress()
		var low: Vector2i = image.get_size()
		var high: Vector2i = Vector2i(-1, -1)
		for y: int in image.get_height():
			for x: int in image.get_width():
				# The hollow, not the rim round it.
				if image.get_pixel(x, y).a > 0.8:
					low = low.min(Vector2i(x, y))
					high = high.max(Vector2i(x, y))
		var fills: Vector2 = Vector2(high - low + Vector2i.ONE) / Vector2(image.get_size())
		_fills[picture] = fills if high.x >= low.x else Vector2.ONE
	return foot / _fills[picture]


## A person's sole: how wide and how long it is, and how far its middle is across and along
## from the ankle, all for 1 metre from their ankle to the ball of their foot. Nothing if
## their model has no such foot. [param frame] is what stands upright: some skeletons are
## made lying down and turned by the nodes above them.
static func sole_of(frame: Node3D, skeleton: Skeleton3D, ankle: int, ball: int) -> Rect2:
	var key: String = str(ankle)
	var parts: Array[MeshInstance3D] = []
	for node: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.mesh != null and part.skin != null:
			parts.append(part)
			key += " %d" % part.mesh.get_instance_id()
	if not _soles.has(key):
		var upright: Basis = frame.global_basis.orthonormalized().inverse() * skeleton.global_basis
		_soles[key] = _sole(skeleton, ankle, ball, parts, upright)
	return _soles[key]


static func _sole(skeleton: Skeleton3D, ankle: int, ball: int,
		parts: Array[MeshInstance3D], upright: Basis) -> Rect2:
	var from: Vector3 = upright * skeleton.get_bone_global_rest(ankle).origin
	var reach: Vector3 = upright * skeleton.get_bone_global_rest(ball).origin - from
	if reach.slide(Vector3.UP).is_zero_approx():
		return Rect2()
	var along: Vector3 = reach.slide(Vector3.UP).normalized()
	var across: Vector3 = along.cross(Vector3.UP)
	# Seen from the side: how far along, and how high.
	var side: PackedVector2Array = PackedVector2Array()
	var wide: PackedFloat32Array = PackedFloat32Array()
	for part: MeshInstance3D in parts:
		for corner: Vector3 in _corners_on(part, skeleton, ankle):
			var at: Vector3 = (upright * corner - from) / reach.length()
			side.append(Vector2(at.dot(along), at.y))
			wide.append(at.dot(across))
	# Models are made with their toes hanging anyhow. The sole is flat on the ground when as
	# much of it as can be is touching.
	var sole: Rect2 = Rect2()
	for tip: int in range(-60, 61, 6):
		var turned: Rect2 = _touching(Transform2D(deg_to_rad(tip), Vector2.ZERO) * side, wide)
		if turned.size.y > sole.size.y:
			sole = turned
	return sole


# What touches the ground of a foot seen from the side: the sole and its welt, not the boot
# above it.
static func _touching(side: PackedVector2Array, wide: PackedFloat32Array) -> Rect2:
	var low: float = INF
	for at: Vector2 in side:
		low = minf(low, at.y)
	var sole: Rect2 = Rect2()
	var found: bool = false
	for i: int in side.size():
		if side[i].y < low + 0.2:
			var spot: Vector2 = Vector2(wide[i], side[i].x)
			sole = sole.expand(spot) if found else Rect2(spot, Vector2.ZERO)
			found = true
	return sole


# The corners of [param part] that go mostly with [param ankle] or anything below it, at rest.
static func _corners_on(part: MeshInstance3D, skeleton: Skeleton3D, ankle: int) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	var rests: Array[Transform3D] = []
	var of_foot: Array[bool] = []
	for bind: int in part.skin.get_bind_count():
		var bone: int = _bone_of(part.skin, bind, skeleton)
		rests.append((skeleton.get_bone_global_rest(bone) if bone >= 0 else Transform3D.IDENTITY)
				* part.skin.get_bind_pose(bind))
		while bone >= 0 and bone != ankle:
			bone = skeleton.get_bone_parent(bone)
		of_foot.append(bone == ankle)
	if not of_foot.has(true):
		return found
	for surface: int in part.mesh.get_surface_count():
		var arrays: Array = part.mesh.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_BONES] == null:
			continue
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each: int = bones.size() / maxi(corners.size(), 1)
		for i: int in corners.size():
			var on_foot: float = 0.0
			var at: Vector3 = Vector3.ZERO
			for k: int in each:
				var bind: int = bones[i * each + k]
				var much: float = weights[i * each + k]
				if much > 0.0 and bind < of_foot.size():
					at += (rests[bind] * corners[i]) * much
					on_foot += much if of_foot[bind] else 0.0
			if on_foot > 0.5:
				found.append(at)
	return found


static func _bone_of(skin: Skin, bind: int, skeleton: Skeleton3D) -> int:
	var bone: int = skin.get_bind_bone(bind)
	return bone if bone >= 0 else skeleton.find_bone(skin.get_bind_name(bind))


## What [param shape] should cover for the creature [param body], in its own metres: one of
## its feet, or all of them for a shape that is the whole set. Its position is how far that
## is from the middle of it. Nothing if it has no model. Measured once for each model at each
## size it is worn at.
static func foot_of(body: Node3D, shape: GroundPrints.Shape) -> Rect2:
	var key: String = str(shape)
	var to_body: Transform3D = body.global_transform.affine_inverse()
	for node: Node in body.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.mesh != null:
			var big: Vector3 = (to_body * part.global_transform).basis.get_scale()
			key += " %d %.2v" % [part.mesh.get_instance_id(), big]
	if not _feet.has(key):
		var found: Rect2 = _foot(body, shape)
		if not found.has_area():
			return found  # Hidden, or not built yet: look again next time.
		_feet[key] = found
	return _feet[key]


static func _foot(body: Node3D, shape: GroundPrints.Shape) -> Rect2:
	var feet: Array[Rect2] = under(body, body, BAND)
	var found: Rect2 = Rect2()
	for foot: Rect2 in feet:
		if not found.has_area():
			found = foot
		elif shape in ALL_AT_ONCE:
			found = found.merge(foot)
		elif foot.get_area() > found.get_area():
			found = foot
	# Two feet side by side and touching.
	if not shape in ALL_AT_ONCE and found.position.x < 0.0 and found.end.x > 0.0 \
			and absf(found.get_center().x) < found.size.x * 0.2:
		found = Rect2(0.0, found.position.y, found.end.x, found.size.y)
	return found


## Whether [param part] is some of the creature itself. What only hangs about it (ripples
## round its legs, mist, a glow) casts no shadow, and has no feet and can't get wet.
static func is_flesh(part: MeshInstance3D) -> bool:
	return part.mesh != null \
			and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The feet under [param root], standing at rest: where each touches the ground, in
## [param frame]'s own metres (x across it, y along it). [param band] is how much of its
## height, up from the lowest point, still counts as foot.
static func under(root: Node3D, frame: Node3D, band: float) -> Array[Rect2]:
	# Three corners to a triangle.
	var corners: PackedVector3Array = PackedVector3Array()
	var to_frame: Transform3D = frame.global_transform.affine_inverse()
	var floor_at: float = INF
	var top: float = -INF
	# Parts no bone moves. Most are nowhere near the ground, and needn't be gone through.
	var stiff: Dictionary[MeshInstance3D, AABB] = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if not is_flesh(part) or not part.is_visible_in_tree():
			continue
		if part.skin != null:
			corners.append_array(_triangles_of(part, to_frame))
			continue
		var box: AABB = (to_frame * part.global_transform) * part.mesh.get_aabb()
		stiff[part] = box
		top = maxf(top, box.end.y)
	var nearest: Array[MeshInstance3D] = stiff.keys()
	nearest.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool:
		return stiff[a].position.y < stiff[b].position.y)
	for corner: Vector3 in corners:
		floor_at = minf(floor_at, corner.y)
	for part: MeshInstance3D in nearest:
		# Lowest first, so once one starts above the band, so do all the rest.
		if stiff[part].position.y > floor_at + maxf((top - floor_at) * band, 0.004):
			break
		var found: PackedVector3Array = _triangles_of(part, to_frame)
		for corner: Vector3 in found:
			floor_at = minf(floor_at, corner.y)
		corners.append_array(found)
	for corner: Vector3 in corners:
		floor_at = minf(floor_at, corner.y)
		top = maxf(top, corner.y)
	var high: float = maxf((top - floor_at) * band, 0.004)
	# What each triangle has on the ground. Its corners belong together however far apart they
	# are: a plain block's whole underside is two triangles.
	var touching: Array[Rect2] = []
	for i: int in range(0, corners.size() - 2, 3):
		var found: bool = false
		var patch: Rect2 = Rect2()
		for k: int in 3:
			var corner: Vector3 = corners[i + k]
			if corner.y < floor_at + high:
				var spot: Vector2 = Vector2(corner.x, corner.z)
				patch = patch.expand(spot) if found else Rect2(spot, Vector2.ZERO)
				found = true
		if found:
			touching.append(patch)
	return _gathered(touching, high)


# Every triangle of a part, corner by corner, with its bones at rest.
static func _triangles_of(part: MeshInstance3D, to_frame: Transform3D) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	var skeleton: Skeleton3D = part.get_node_or_null(part.skeleton) as Skeleton3D
	var moved: Array[Transform3D] = []
	if skeleton != null and part.skin != null:
		for bind: int in part.skin.get_bind_count():
			var bone: int = _bone_of(part.skin, bind, skeleton)
			var pose: Transform3D = skeleton.get_bone_global_rest(bone) if bone >= 0 \
					else Transform3D.IDENTITY
			moved.append(to_frame * skeleton.global_transform * pose * part.skin.get_bind_pose(bind))
	var still: Transform3D = to_frame * part.global_transform
	for surface: int in part.mesh.get_surface_count():
		var arrays: Array = part.mesh.surface_get_arrays(surface)
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if moved.is_empty() or arrays[Mesh.ARRAY_BONES] == null:
			corners = still * corners
		else:
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			corners = _put(corners, bones, weights, moved)
		if arrays[Mesh.ARRAY_INDEX] == null:
			found.append_array(corners)
			continue
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in order:
			found.append(corners[i])
	return found


# [param corners] where their bones have them.
static func _put(corners: PackedVector3Array, bones: PackedInt32Array,
		weights: PackedFloat32Array, moved: Array[Transform3D]) -> PackedVector3Array:
	var each: int = bones.size() / maxi(corners.size(), 1)
	for i: int in corners.size():
		# The bone that has most of it is near enough at rest, and much quicker.
		var most: int = i * each
		for k: int in range(i * each + 1, (i + 1) * each):
			if weights[k] > weights[most]:
				most = k
		if bones[most] < moved.size():
			corners[i] = moved[bones[most]] * corners[i]
	return corners


# Patches that overlap, or are nearer each other than [param reach], are one foot.
static func _gathered(patches: Array[Rect2], reach: float) -> Array[Rect2]:
	var feet: Array[Rect2] = []
	for patch: Rect2 in patches:
		var whole: Rect2 = patch
		var joined: bool = true
		while joined:
			joined = false
			for i: int in range(feet.size() - 1, -1, -1):
				if feet[i].grow(reach).intersects(whole, true):
					whole = whole.merge(feet[i])
					feet.remove_at(i)
					joined = true
		feet.append(whole)
	return feet
