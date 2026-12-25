extends SkeletonModifier3D
## Lays a sitting character's hands on their own thighs (#998). The sitting
## clips were made for another body, so on ours a hand floats over the leg or
## goes into it. While one plays, each hand that is over a thigh is turned
## palm down, its fingers curled a little and unevenly, and the arm bent so
## that the lowest part of the hand rests on the cloth. A hand that is
## somewhere else (in a gesture, clasped between the knees) is left alone.

## Which clips have the hands on the lap. Not the rest of the bench's: at
## supper the hands are round a bowl or a spoon.
const SITTING: PackedStringArray = ["Sitting_Idle", "Bench_Breath", "Bench_Nudge",
		"Bench_Nudged", "Bench_Rest_Left", "Bench_Rest_Right"]
## How fast it takes over and lets go, in shares a second.
const EASE: float = 5.0
## How far the wrist may be bent back from the line of the forearm, in radians.
const BENT_BACK: float = 0.55
## The furthest a wrist is moved up or down, in metres.
const MOST: float = 0.14
## Half the thickness of a finger and of the heel of the hand, in metres.
const FINGER: float = 0.011
const HEEL: float = 0.018
## How far a tip reaches past its last joint, as a share of the bone before.
const TIP: float = 0.95
## How far each joint of each finger curls, in radians: no two alike.
const CURL: Dictionary[String, Vector3] = {
	"Index": Vector3(0.10, 0.20, 0.12),
	"Middle": Vector3(0.16, 0.28, 0.16),
	"Ring": Vector3(0.22, 0.36, 0.20),
	"Little": Vector3(0.30, 0.42, 0.24),
}
const THUMB_BONES: PackedStringArray = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]
const THUMB_CURL: Vector3 = Vector3(0.05, 0.14, 0.12)
const JOINTS: PackedStringArray = ["Proximal", "Intermediate", "Distal"]
const SIDES: PackedStringArray = ["Left", "Right"]

## The character whose clip says whether they are sitting.
var model: CharacterModel
## How far the top of a thigh is from its bone, in metres, towards the hip and
## at the knee. Measured by [method thigh_of].
var thigh: Vector2 = Vector2(0.07, 0.05)
## The axis a finger bone turns about to close.
var curl_axis: Vector3 = Vector3.RIGHT
## How much of the hands it has: 0 is none.
var share: float = 0.0


## How thick the thighs of [param meshes] are on the side that is up when
## sitting (their front, standing at rest): towards the hip and at the knee.
static func thigh_of(rig: Skeleton3D, meshes: Array[MeshInstance3D]) -> Vector2:
	var found: Array[Vector2] = []
	for side: String in SIDES:
		var upper: int = rig.find_bone(side + "UpperLeg")
		var lower: int = rig.find_bone(side + "LowerLeg")
		if upper < 0 or lower < 0:
			continue
		var from: Vector3 = rig.get_bone_global_rest(upper).origin
		var along: Vector3 = rig.get_bone_global_rest(lower).origin - from
		var scale_of: float = rig.global_basis.get_scale().y
		for node: MeshInstance3D in meshes:
			var mesh: ArrayMesh = node.mesh as ArrayMesh
			var skin: Skin = node.skin
			if mesh == null or skin == null:
				continue
			var binds: Array[Transform3D] = []
			for bind: int in skin.get_bind_count():
				var bone: int = skin.get_bind_bone(bind)
				if bone < 0:
					bone = rig.find_bone(skin.get_bind_name(bind))
				binds.append(rig.get_bone_global_rest(maxi(bone, 0)) * skin.get_bind_pose(bind))
			for surface: int in mesh.get_surface_count():
				var arrays: Array = mesh.surface_get_arrays(surface)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				if points.is_empty() or bones.is_empty():
					continue
				var per: int = bones.size() / points.size()
				for i: int in points.size():
					var at: Vector3 = Vector3.ZERO
					for j: int in per:
						var weight: float = weights[i * per + j]
						if weight > 0.0:
							at += binds[bones[i * per + j]] * points[i] * weight
					var t: float = (at - from).dot(along) / along.length_squared()
					if t < 0.3 or t > 1.0:
						continue
					var off: Vector3 = at - (from + along * t)
					if absf(off.x) * scale_of < 0.025 and off.z > 0.0 and off.z * scale_of < 0.16:
						found.append(Vector2(t, off.z * scale_of))
	var near: float = 0.0
	var far: float = 0.0
	for point: Vector2 in found:
		if point.x < 0.65:
			near = maxf(near, point.y)
		elif point.x > 0.75:
			far = maxf(far, point.y)
	return Vector2(near if near > 0.0 else 0.07, far if far > 0.0 else 0.05)


func _process_modification_with_delta(delta: float) -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or model == null:
		return
	share = move_toward(share, 1.0 if _sitting() else 0.0, EASE * delta)
	if share <= 0.0:
		return
	for side: String in SIDES:
		_rest_hand(rig, side)


func _sitting() -> bool:
	if model.reach > 0.0 or model.hold_up > 0.0 or model.hand_grip > 0.0 \
			or is_instance_valid(model.grip_left) or is_instance_valid(model.grip_right):
		return false
	return SITTING.has(model.current_clip())


func _rest_hand(rig: Skeleton3D, side: String) -> void:
	var arm: Array[int] = [rig.find_bone(side + "UpperArm"), rig.find_bone(side + "LowerArm"),
			rig.find_bone(side + "Hand")]
	if arm.has(-1):
		return
	# Metres are said in the world, and worked in the skeleton's own units.
	var unit: float = 1.0 / rig.global_basis.get_scale().y
	var up: Vector3 = (rig.global_basis.inverse() * Vector3.UP).normalized()
	var wrist: Vector3 = rig.get_bone_global_pose(arm[2]).origin
	var leg: PackedVector3Array = _leg_under(rig, wrist, up)
	if leg.is_empty():
		return
	var off: Vector2 = _over(leg, wrist, up, unit)
	# Only a hand that is over the leg and near it is one that rests on it.
	var weight: float = share * (1.0 - smoothstep(0.02, 0.07, off.x / unit)) \
			* (1.0 - smoothstep(0.11, 0.19, off.y / unit))
	if weight <= 0.0:
		return
	var before: Array[Quaternion] = []
	var moved: Array[int] = arm.duplicate()
	for finger: String in CURL.keys():
		for joint: String in JOINTS:
			moved.append(rig.find_bone(side + finger + joint))
	for thumb: String in THUMB_BONES:
		moved.append(rig.find_bone(side + thumb))
	for bone: int in moved:
		before.append(rig.get_bone_pose_rotation(bone) if bone >= 0 else Quaternion.IDENTITY)
	_curl(rig, side)
	for turn: int in 3:
		_lay_flat(rig, side, arm, up)
		var lift: float = _needed(rig, side, leg, up, unit)
		if lift == INF:
			break
		lift = clampf(lift, -MOST * unit, MOST * unit)
		_reach(rig, arm, rig.get_bone_global_pose(arm[2]).origin + up * lift)
	_lay_flat(rig, side, arm, up)
	_settle_fingers(rig, side, leg, up, unit)
	if weight < 1.0:
		for i: int in moved.size():
			if moved[i] >= 0:
				rig.set_bone_pose_rotation(moved[i],
						before[i].slerp(rig.get_bone_pose_rotation(moved[i]), weight))


# The hip and knee of whichever thigh is nearer under [param at].
func _leg_under(rig: Skeleton3D, at: Vector3, up: Vector3) -> PackedVector3Array:
	var best: PackedVector3Array = PackedVector3Array()
	var least: float = INF
	for side: String in SIDES:
		var upper: int = rig.find_bone(side + "UpperLeg")
		var lower: int = rig.find_bone(side + "LowerLeg")
		if upper < 0 or lower < 0:
			continue
		var leg: PackedVector3Array = PackedVector3Array([
				rig.get_bone_global_pose(upper).origin, rig.get_bone_global_pose(lower).origin])
		var far: float = _over(leg, at, up, 1.0).x
		if far < least:
			least = far
			best = leg
	return best


# How far [param at] is to the side of the top of the thigh, flat along the
# ground, past its edge (x), and how far above its axis (y).
func _over(leg: PackedVector3Array, at: Vector3, up: Vector3, unit: float) -> Vector2:
	var along: Vector3 = leg[1] - leg[0]
	var flat: Vector3 = along - up * along.dot(up)
	var from: Vector3 = at - leg[0]
	var t: float = clampf(from.dot(flat) / maxf(flat.length_squared(), 0.0001), 0.0, 1.0)
	var off: Vector3 = from - along * t
	var high: float = off.dot(up)
	return Vector2(maxf(0.0, (off - up * high).length() - _radius(t) * unit), high)


func _radius(t: float) -> float:
	return lerpf(thigh.x, thigh.y, clampf((t - 0.45) / 0.45, 0.0, 1.0))


# The height of the cloth above the thigh's axis under [param at], or -INF off
# the side of the leg.
func _cloth(leg: PackedVector3Array, at: Vector3, up: Vector3, unit: float) -> float:
	var along: Vector3 = leg[1] - leg[0]
	var flat: Vector3 = along - up * along.dot(up)
	var from: Vector3 = at - leg[0]
	var t: float = clampf(from.dot(flat) / maxf(flat.length_squared(), 0.0001), 0.0, 1.0)
	var off: Vector3 = from - along * t
	var aside: float = (off - up * off.dot(up)).length()
	var radius: float = _radius(t) * unit
	if aside >= radius * 1.15:
		return -INF
	# Rounder than a tube on top, as cloth stretched over a leg is.
	var round_off: float = sqrt(maxf(1.0 - pow(aside / (radius * 1.2), 2.0), 0.0))
	return (leg[0] + along * t).dot(up) + radius * round_off


func _curl(rig: Skeleton3D, side: String) -> void:
	for finger: String in CURL.keys():
		for joint: int in 3:
			_bend(rig, side + finger + JOINTS[joint], CURL[finger][joint])
	for joint: int in 3:
		_bend(rig, side + THUMB_BONES[joint], THUMB_CURL[joint])


func _bend(rig: Skeleton3D, bone_name: String, angle: float) -> void:
	var bone: int = rig.find_bone(bone_name)
	if bone >= 0:
		rig.set_bone_pose_rotation(bone, rig.get_bone_rest(bone).basis.get_rotation_quaternion()
				* Quaternion(curl_axis, angle))


# Turns the hand palm down and near the line of the forearm: along the cloth,
# dipping only as far as keeps the wrist from being bent sharply back.
func _lay_flat(rig: Skeleton3D, side: String, arm: Array[int], up: Vector3) -> void:
	var index: int = rig.find_bone(side + "IndexProximal")
	var little: int = rig.find_bone(side + "LittleProximal")
	var middle: int = rig.find_bone(side + "MiddleProximal")
	if mini(index, mini(little, middle)) < 0:
		return
	var hand: Transform3D = rig.get_bone_global_pose(arm[2])
	var ahead: Vector3 = (rig.get_bone_global_pose(middle).origin - hand.origin).normalized()
	var across: Vector3 = rig.get_bone_global_pose(index).origin \
			- rig.get_bone_global_pose(little).origin
	var back: Vector3 = across.cross(ahead) if side == "Left" else ahead.cross(across)
	var forearm: Vector3 = (hand.origin - rig.get_bone_global_pose(arm[1]).origin).normalized()
	var line: Vector3 = (forearm - up * forearm.dot(up)).normalized()
	var heading: Vector3 = (ahead - up * ahead.dot(up)).normalized()
	# The clip's own turn of the hand, but never far off the forearm.
	var turned: float = clampf(line.signed_angle_to(heading, up), -0.45, 0.45)
	heading = line.rotated(up, turned)
	var dip: float = maxf(0.08, asin(clampf(-forearm.dot(up), -1.0, 1.0)) - BENT_BACK)
	var to_ahead: Vector3 = (heading * cos(dip) - up * sin(dip)).normalized()
	var from: Basis = _frame(ahead, back)
	var to: Basis = _frame(to_ahead, up)
	hand.basis = to * from.inverse() * hand.basis
	rig.set_bone_global_pose(arm[2], hand)


func _frame(ahead: Vector3, back: Vector3) -> Basis:
	var z: Vector3 = ahead.normalized()
	var x: Vector3 = back.cross(z).normalized()
	return Basis(x, z.cross(x), z)


# How far up the wrist must go (down, if negative) for the lowest part of the
# hand to rest on the cloth; INF if none of it is over the leg.
func _needed(rig: Skeleton3D, side: String, leg: PackedVector3Array, up: Vector3,
		unit: float) -> float:
	var most: float = -INF
	var points: Array[Vector4] = []
	var wrist: Vector3 = rig.get_bone_global_pose(rig.find_bone(side + "Hand")).origin
	for chain: PackedStringArray in _chains():
		var spots: Array[Vector3] = []
		for bone_name: String in chain:
			var bone: int = rig.find_bone(side + bone_name)
			if bone >= 0:
				spots.append(rig.get_bone_global_pose(bone).origin)
		if spots.size() < 3:
			continue
		# Nothing may be under the cloth; tips left above it are curled down after.
		for spot: Vector3 in [spots[0], spots[1], _tip(rig, side, chain)]:
			points.append(Vector4(spot.x, spot.y, spot.z, FINGER))
	points.append(Vector4(wrist.x, wrist.y, wrist.z, HEEL))
	for point: Vector4 in points:
		var at: Vector3 = Vector3(point.x, point.y, point.z)
		var cloth: float = _cloth(leg, at, up, unit)
		if cloth != -INF:
			most = maxf(most, cloth + point.w * unit - at.dot(up))
	return INF if most == -INF else most


# Where a finger ends: on from its last joint, the way that joint is turned.
func _tip(rig: Skeleton3D, side: String, chain: PackedStringArray) -> Vector3:
	var middle: Vector3 = rig.get_bone_global_pose(rig.find_bone(side + chain[1])).origin
	var pose: Transform3D = rig.get_bone_global_pose(rig.find_bone(side + chain[2]))
	return pose.origin + pose.basis.orthonormalized().y * middle.distance_to(pose.origin) * TIP


# Curls or opens each finger a little more so that its tip lies on the cloth.
func _settle_fingers(rig: Skeleton3D, side: String, leg: PackedVector3Array, up: Vector3,
		unit: float) -> void:
	for chain: PackedStringArray in _chains():
		if rig.find_bone(side + chain[2]) < 0:
			continue
		var first: int = rig.find_bone(side + chain[0])
		var given: float = 0.0
		for turn: int in 5:
			var tip: Vector3 = _tip(rig, side, chain)
			var cloth: float = _cloth(leg, tip, up, unit)
			if cloth == -INF:
				break
			var length: float = tip.distance_to(rig.get_bone_global_pose(first).origin)
			var more: float = (tip.dot(up) - cloth - FINGER * unit) / maxf(length, 0.001)
			var next: float = clampf(given + more, -0.35, 0.35)
			rig.set_bone_pose_rotation(first,
					rig.get_bone_pose_rotation(first) * Quaternion(curl_axis, next - given))
			given = next


func _chains() -> Array[PackedStringArray]:
	var chains: Array[PackedStringArray] = [THUMB_BONES]
	for finger: String in CURL.keys():
		chains.append(PackedStringArray([finger + JOINTS[0], finger + JOINTS[1], finger + JOINTS[2]]))
	return chains


# Bends the arm, elbow staying on the side it was, until the wrist is at
# [param goal]; the hand keeps the way it was turned.
func _reach(rig: Skeleton3D, arm: Array[int], goal: Vector3) -> void:
	var shoulder: Vector3 = rig.get_bone_global_pose(arm[0]).origin
	var elbow: Vector3 = rig.get_bone_global_pose(arm[1]).origin
	var hand: Transform3D = rig.get_bone_global_pose(arm[2])
	var upper: float = shoulder.distance_to(elbow)
	var lower: float = elbow.distance_to(hand.origin)
	var way: Vector3 = goal - shoulder
	var span: float = clampf(way.length(), absf(upper - lower) * 1.02, (upper + lower) * 0.995)
	way = way.normalized()
	var pole: Vector3 = elbow - shoulder
	pole = (pole - way * pole.dot(way)).normalized()
	var near: float = (upper * upper - lower * lower + span * span) / (2.0 * span)
	var bent: Vector3 = shoulder + way * near + pole * sqrt(maxf(upper * upper - near * near, 0.0))
	_swing(rig, arm[0], elbow - shoulder, bent - shoulder)
	var now: Vector3 = rig.get_bone_global_pose(arm[1]).origin
	_swing(rig, arm[1], rig.get_bone_global_pose(arm[2]).origin - now,
			shoulder + way * span - now)
	var placed: Transform3D = rig.get_bone_global_pose(arm[2])
	placed.basis = hand.basis
	rig.set_bone_global_pose(arm[2], placed)


func _swing(rig: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var pose: Transform3D = rig.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	rig.set_bone_global_pose(bone, pose)
