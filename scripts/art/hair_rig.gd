@tool
class_name HairRig
extends RefCounted
## Gives a whole character's hair bones to swing on (#710). Our Meshy bodies
## come as one mesh, hair and all, with no hair bones: everything above the
## collar follows the head, so the hair looks glued on.
##
## For each [HairChain] this adds a short chain of bones under the head, made
## so that at rest they sit exactly where the head puts the hair, then hands
## the hair in each chain's region over to those bones, more the further it
## hangs from the scalp. The approved model file is untouched: it's all done as the
## character loads. [HairSprings] then swings the chains.

## The start of every added bone's name, so tests and tools can find them.
const BONE_PREFIX: String = "Hair_"
## Bones a hair point can be weighted to (the mesh's own format).
const WEIGHTS_PER_POINT: int = 4
## How much of a point must follow the head before it can swing at all, and
## from how much it can swing fully (see [method reweight]).
const HEAD_FROM: float = 0.75
const HEAD_FULL: float = 0.98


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


## The bones the model was made with for each of [param chains] (see
## [member HairChain.bones_called]), root first. None for a chain it has no bones for.
static func own_bones(skeleton: Skeleton3D, chains: Array[HairChain]) -> Array[PackedInt32Array]:
	var found: Array[PackedInt32Array] = []
	for chain: HairChain in chains:
		var bones: PackedInt32Array = PackedInt32Array()
		while not chain.bones_called.is_empty():
			var bone: int = skeleton.find_bone(chain.bones_called + str(bones.size()))
			if bone < 0:
				break
			bones.append(bone)
		found.append(bones)
	return found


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


## How much of point [param point] [param chain] moves (0 to 1), and where
## along the chain it is, from the root (0) to the tip (1), as x and y. The
## share fades smoothly: across the edge of the lock's region
## ([member HairChain.reach] from its line), and towards the scalp, so hair
## close to the head stays with it ([member HairChain.hang] past the skull's
## ball of [param skull_radius] round [param skull_centre] before it swings
## fully; no skull, a zero radius, leaves that out). Smooth everywhere, so a
## strand bends rather than tears.
static func share_of(chain: HairChain, point: Vector3, skull_centre: Vector3,
		skull_radius: float) -> Vector2:
	var line: Vector3 = chain.to - chain.from
	var length_squared: float = line.length_squared()
	if length_squared <= 0.0:
		return Vector2.ZERO
	var along: float = clampf((point - chain.from).dot(line) / length_squared, 0.0, 1.0)
	var off: float = point.distance_to(chain.from + line * along)
	var within: float = 1.0 - smoothstep(chain.reach * 0.5, chain.reach, off)
	var free: float = 1.0
	if skull_radius > 0.0:
		var outside: float = point.distance_to(skull_centre) - skull_radius
		free = smoothstep(0.0, maxf(chain.hang, 0.001), outside)
	if chain.grip > 0.0:
		free *= smoothstep(0.0, chain.grip, along)
	return Vector2(within * free, along)


## A copy of [param body] whose hair is weighted to [param chains]' binds,
## which start at bind [param first_bind] (see [method extend_skin]), as much
## as [method share_of] says. A point's own weights are scaled down by what
## the chains take, so every point's weights still add up to 1, and a point
## two chains reach is shared between them. The vertex colour's green (the
## shader's own small flutter) is eased off where a chain moves the hair
## instead. Blend shapes survive.
##
## Only what follows the head's bind [param head_bind] is hair (a scarf or a
## collar follows the neck and chest): a point shares in the chains as much
## as it's on the head, fading out from [constant HEAD_FROM] to
## [constant HEAD_FULL].
static func reweight(body: ArrayMesh, first_bind: int, chains: Array[HairChain],
		head_bind: int, skull_centre: Vector3, skull_radius: float) -> ArrayMesh:
	var made: ArrayMesh = ArrayMesh.new()
	for shape: int in body.get_blend_shape_count():
		made.add_blend_shape(body.get_blend_shape_name(shape))
	made.blend_shape_mode = body.blend_shape_mode
	var firsts: PackedInt32Array = PackedInt32Array()
	var next: int = first_bind
	for chain: HairChain in chains:
		firsts.append(next)
		next += chain.joints
	for surface: int in body.get_surface_count():
		var arrays: Array = body.surface_get_arrays(surface)
		var flags: int = body.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		if arrays[Mesh.ARRAY_BONES] != null and flags == 0:
			_reweight_surface(arrays, firsts, chains, head_bind, skull_centre, skull_radius)
		made.add_surface_from_arrays(body.surface_get_primitive_type(surface), arrays,
				body.surface_get_blend_shape_arrays(surface), {}, flags)
		made.surface_set_material(surface, body.surface_get_material(surface))
		made.surface_set_name(surface, body.surface_get_name(surface))
	return made


static func _reweight_surface(arrays: Array, firsts: PackedInt32Array, chains: Array[HairChain],
		head_bind: int, skull_centre: Vector3, skull_radius: float) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null \
			else PackedColorArray()
	for index: int in points.size():
		if index % 200 == 0:
			BuildWatch.breathe()
		var hair: float = smoothstep(HEAD_FROM, HEAD_FULL, _on_bind(bones, weights, index, head_bind))
		if hair <= 0.0:
			continue
		var shares: PackedVector2Array = PackedVector2Array()
		var total: float = 0.0
		for chain: HairChain in chains:
			var found: Vector2 = share_of(chain, points[index], skull_centre, skull_radius)
			found.x *= hair
			shares.append(found)
			total += found.x
		if total <= 0.0:
			continue
		# Two chains reaching one point never take more than all of it.
		var scale: float = 1.0 / total if total > 1.0 else 1.0
		_hand_over(bones, weights, index, firsts, chains, shares, scale)
		if not colours.is_empty():
			colours[index].g *= 1.0 - 0.7 * minf(total, 1.0)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	if not colours.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colours


# How much of point [param index] follows the bind [param bind].
static func _on_bind(bones: PackedInt32Array, weights: PackedFloat32Array, index: int,
		bind: int) -> float:
	var on: float = 0.0
	for k: int in WEIGHTS_PER_POINT:
		if bones[index * WEIGHTS_PER_POINT + k] == bind:
			on += weights[index * WEIGHTS_PER_POINT + k]
	return on


# Gives point [param index] its share of each chain ([param shares]: share
# and place along it, times [param scale]), split between the two joints
# either side of that place, takes it from the point's own weights, and keeps
# the biggest [constant WEIGHTS_PER_POINT] of what that leaves.
static func _hand_over(bones: PackedInt32Array, weights: PackedFloat32Array, index: int,
		firsts: PackedInt32Array, chains: Array[HairChain], shares: PackedVector2Array,
		scale: float) -> void:
	var taken: float = 0.0
	for share: Vector2 in shares:
		taken += share.x * scale
	var held: Dictionary[int, float] = {}
	var start: int = index * WEIGHTS_PER_POINT
	for k: int in WEIGHTS_PER_POINT:
		var w: float = weights[start + k] * (1.0 - taken)
		if w > 0.0:
			held[bones[start + k]] = held.get(bones[start + k], 0.0) + w
	for c: int in chains.size():
		var share: float = shares[c].x * scale
		if share <= 0.0:
			continue
		# Joint j turns the hair between it and joint j + 1; a point between
		# two joints is shared by them, so the lock bends smoothly.
		var joints: int = chains[c].joints
		var span: float = shares[c].y * float(maxi(joints - 1, 1))
		var lower: int = mini(floori(span), joints - 1)
		var upper: int = mini(lower + 1, joints - 1)
		var blend: float = span - float(lower) if upper != lower else 0.0
		var at: int = firsts[c] + lower
		held[at] = held.get(at, 0.0) + share * (1.0 - blend)
		if blend > 0.0:
			held[firsts[c] + upper] = held.get(firsts[c] + upper, 0.0) + share * blend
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
