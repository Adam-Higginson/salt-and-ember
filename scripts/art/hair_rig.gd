@tool
class_name HairRig
extends RefCounted
## Gives a whole character's hair bones to swing on (#710). Our Meshy bodies
## come as one mesh, hair and all, with no hair bones: everything above the
## collar follows the head, so the hair looks glued on.
##
## For each [HairChain] this adds a short chain of bones under the head, made
## so that at rest they sit exactly where the head puts the hair, then hands
## the hair points near the chain over to those bones, gradually from root
## to tip. The approved model file is untouched: it's all done as the
## character loads. [HairSprings] then swings the chains.

## The start of every added bone's name, so tests and tools can find them.
const BONE_PREFIX: String = "Hair_"
## Bones a hair point can be weighted to (the mesh's own format).
const WEIGHTS_PER_POINT: int = 4
## How far outside the skull ball a point must be to count as hair, in
## metres: the ears and scalp sit just on it.
const SKULL_MARGIN: float = 0.012


## The name of joint [param joint] of chain [param chain].
static func bone_name(chain: int, joint: int) -> String:
	return "%s%d_%d" % [BONE_PREFIX, chain, joint]


## The bones of [param chains] added under [param skeleton]'s bone
## [param head], placed where [param head_bind] (the body skin's bind for the
## head) puts each chain's points at rest. Answers each chain's bone indices,
## root first. A bone already there (the model dressed again) is reused.
static func add_bones(skeleton: Skeleton3D, head: int, head_bind: Transform3D,
		chains: Array[HairChain]) -> Array[PackedInt32Array]:
	var made: Array[PackedInt32Array] = []
	for c: int in chains.size():
		var chain: HairChain = chains[c]
		var bones: PackedInt32Array = PackedInt32Array()
		var parent: int = head
		var parent_at: Vector3 = Vector3.ZERO
		for j: int in chain.joints:
			var at: Vector3 = head_bind * chain.joint_point(j, chain.joints)
			var called: String = bone_name(c, j)
			var bone: int = skeleton.find_bone(called)
			if bone < 0:
				bone = skeleton.get_bone_count()
				skeleton.add_bone(called)
				skeleton.set_bone_parent(bone, parent)
			var rest: Transform3D = Transform3D(Basis.IDENTITY, at - parent_at)
			skeleton.set_bone_rest(bone, rest)
			skeleton.set_bone_pose(bone, rest)
			bones.append(bone)
			parent = bone
			parent_at = at
		made.append(bones)
	return made


## A copy of [param skin] with a bind for every joint of [param chains], so
## a point weighted to one sits where the head bind [param head_bind] put it.
## The new binds come after the skin's own, in chain then joint order.
static func extend_skin(skin: Skin, head_bind: Transform3D,
		chains: Array[HairChain]) -> Skin:
	var extended: Skin = skin.duplicate() as Skin
	for c: int in chains.size():
		var chain: HairChain = chains[c]
		for j: int in chain.joints:
			var at: Vector3 = head_bind * chain.joint_point(j, chain.joints)
			# The bone sits at [code]at[/code] in the head's frame with the
			# head's turn, so its bind is the head's, moved by that much.
			extended.add_named_bind(bone_name(c, j),
					Transform3D(Basis.IDENTITY, -at) * head_bind)
	return extended


## The bind index of [param skin]'s bind called [param called], or -1.
static func find_bind(skin: Skin, called: String) -> int:
	for i: int in skin.get_bind_count():
		if String(skin.get_bind_name(i)) == called:
			return i
	return -1


## How much of point [param point] belongs to [param chain] (0 to 1), and
## where along it, from the root (0) to the tip (1), as x and y.
static func share_of(chain: HairChain, point: Vector3) -> Vector2:
	var line: Vector3 = chain.to - chain.from
	var length_squared: float = line.length_squared()
	if length_squared <= 0.0:
		return Vector2.ZERO
	var along: float = clampf((point - chain.from).dot(line) / length_squared, 0.0, 1.0)
	var off: float = point.distance_to(chain.from + line * along)
	var near: float = 1.0 - smoothstep(chain.reach * 0.3, chain.reach, off)
	var freed: float = smoothstep(0.0, maxf(chain.grip, 0.001), along) if chain.grip > 0.0 else 1.0
	return Vector2(near * freed, along)


## A copy of [param body] whose hair points near [param chains] are weighted
## to the chains' binds, which start at bind [param first_bind] (see
## [method extend_skin]). A point's own weights are scaled down by what the
## chain takes, so every point's weights still add up to 1. The vertex
## colour's green (the shader's own small flutter) is eased off where a
## chain moves the hair instead. Blend shapes survive.
##
## Only hair is taken: a point that mostly follows the head's bind
## [param head_bind] (a scarf or a collar follows the neck and chest), and
## lies outside the skull, a ball of [param skull_radius] round
## [param skull_centre] (an ear, the scalp). A zero radius leaves the skull
## out of it.
static func reweight(body: ArrayMesh, first_bind: int, chains: Array[HairChain],
		head_bind: int, skull_centre: Vector3, skull_radius: float) -> ArrayMesh:
	var made: ArrayMesh = ArrayMesh.new()
	for shape: int in body.get_blend_shape_count():
		made.add_blend_shape(body.get_blend_shape_name(shape))
	made.blend_shape_mode = body.blend_shape_mode
	for surface: int in body.get_surface_count():
		var arrays: Array = body.surface_get_arrays(surface)
		var flags: int = body.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		if arrays[Mesh.ARRAY_BONES] != null and flags == 0:
			_reweight_surface(arrays, first_bind, chains, head_bind, skull_centre, skull_radius)
		made.add_surface_from_arrays(body.surface_get_primitive_type(surface), arrays,
				body.surface_get_blend_shape_arrays(surface), {}, flags)
		made.surface_set_material(surface, body.surface_get_material(surface))
		made.surface_set_name(surface, body.surface_get_name(surface))
	return made


static func _reweight_surface(arrays: Array, first_bind: int, chains: Array[HairChain],
		head_bind: int, skull_centre: Vector3, skull_radius: float) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null \
			else PackedColorArray()
	for index: int in points.size():
		if not _is_hair(bones, weights, index, head_bind) or (skull_radius > 0.0
				and points[index].distance_to(skull_centre) < skull_radius + SKULL_MARGIN):
			continue
		var best_share: float = 0.0
		var best_chain: int = -1
		var best_along: float = 0.0
		for c: int in chains.size():
			var found: Vector2 = share_of(chains[c], points[index])
			if found.x > best_share:
				best_share = found.x
				best_chain = c
				best_along = found.y
		if best_chain < 0:
			continue
		var chain_first: int = first_bind
		for c: int in best_chain:
			chain_first += chains[c].joints
		_hand_over(bones, weights, index, chain_first, chains[best_chain].joints,
				best_along, best_share)
		if not colours.is_empty():
			colours[index].g *= 1.0 - 0.7 * best_share
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	if not colours.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colours


# Whether point [param index] mostly follows the head's bind [param head_bind].
static func _is_hair(bones: PackedInt32Array, weights: PackedFloat32Array, index: int,
		head_bind: int) -> bool:
	var on_head: float = 0.0
	for k: int in WEIGHTS_PER_POINT:
		if bones[index * WEIGHTS_PER_POINT + k] == head_bind:
			on_head += weights[index * WEIGHTS_PER_POINT + k]
	return on_head > 0.95


# Gives [param share] of point [param index] to the chain whose binds start at
# [param chain_first], split between the two joints either side of
# [param along], and keeps the point's biggest remaining weights.
static func _hand_over(bones: PackedInt32Array, weights: PackedFloat32Array, index: int,
		chain_first: int, joints: int, along: float, share: float) -> void:
	var held: Dictionary[int, float] = {}
	var start: int = index * WEIGHTS_PER_POINT
	for k: int in WEIGHTS_PER_POINT:
		var w: float = weights[start + k] * (1.0 - share)
		if w > 0.0:
			held[bones[start + k]] = held.get(bones[start + k], 0.0) + w
	# Joint j turns the hair between it and joint j + 1, so a point is moved
	# by the joint at or before it.
	var span: float = along * float(maxi(joints - 1, 1))
	var lower: int = mini(floori(span), joints - 1)
	var upper: int = mini(lower + 1, joints - 1)
	var blend: float = span - float(lower) if upper != lower else 0.0
	held[chain_first + lower] = held.get(chain_first + lower, 0.0) + share * (1.0 - blend)
	if blend > 0.0:
		held[chain_first + upper] = held.get(chain_first + upper, 0.0) + share * blend
	var order: Array[int] = held.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return held[a] > held[b])
	var total: float = 0.0
	for k: int in mini(order.size(), WEIGHTS_PER_POINT):
		total += held[order[k]]
	for k: int in WEIGHTS_PER_POINT:
		if k < order.size() and total > 0.0:
			bones[start + k] = order[k]
			weights[start + k] = held[order[k]] / total
		else:
			bones[start + k] = 0
			weights[start + k] = 0.0
