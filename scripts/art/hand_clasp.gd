class_name HandClasp
extends HandHold
## One hand closed on a handle, whatever its thickness and whoever's hand it is
## (#885). Where [HandHold] is told how far to bend each finger, this bends every
## joint until that part of the finger touches the handle, so nothing hovers
## off it or sinks into it.
##
## The handle is a [Marker3D] in the thing held: its Y runs along the handle
## towards the thumb, its Z points out of the palm. The hand can lead, the thing
## going wherever the animation takes the hand ([member leads]), or be led: the
## arm bends to keep the hand on the handle ([member amount]), as the second hand
## on a basket does, or a hand reaching to pick something up.

## The furthest each joint bends, near, middle and end, in degrees.
const LIMITS: Vector3 = Vector3(96, 108, 78)
const THUMB_LIMITS: Vector3 = Vector3(52, 60, 75)
## The thumb's root bends this far when it has to reach further down a handle.
const THUMB_REACH: float = 70.0
## How close in the thumb's path runs when it is told where to press (see
## [member thumb_on]), as a share of the fingers'.
const THUMB_HUG: float = 0.75
## Degrees between tries at closing a joint.
const TRY: float = 1.5
## The furthest a handle lies off square across the palm, in degrees.
const OBLIQUE: float = 20.0
## How much of the gap from one knuckle to the next a finger fills.
const FULLNESS: float = 0.9
## A finger's last bone has nothing after it to say how long it is: its share of
## the one before (tools/meshy/add_fingers.py puts the joints at 45, 30 and 25).
const TIP_SHARE: float = 0.83
## How late a thing being put down leaves a hand that is behind it: higher is later.
const HOLDS_ON: float = 12.0
const THUMB: String = "thumb"

## The handle, a mark in [member thing], and its radius in metres.
var handle: Node3D
var radius: float = 0.015
## What is held, moved to stay in the hand while this hand leads.
var thing: Node3D
var leads: bool = false
## How far the leading hand has brought the thing from where it lies ([member
## lifted_from]) to where the animation carries it: 0 to 1, or back again to put it
## down. In between, the hand goes along that way with the thing in it.
var gathered: float = 1.0
## Something the closed hand takes along while its arm goes on reaching for
## [member handle], and where its handle is on it, in its own space.
var carries: Node3D
var carries_at: Transform3D = Transform3D.IDENTITY
## Whether the thing's weight swings it upright under its handle (a pail, a can),
## rather than staying as the hand turns it (a mallet).
var hangs: bool = false
## A mark on the thing that lies on the shoulder on this hand's side, for something
## carried there, and how far up it has come: 0 where it was, 1 on the shoulder.
var shoulder: Node3D
var shouldered: float = 0.0
var lifted_from: Transform3D
## How far its front end dips when it's carried, in degrees, and how far above the
## joint of the shoulder it lies, in metres.
var dips: float = 9.0
var padding: float = 0.075
## Whether the hand holds the thing upright beside them as they walk, rather than
## going where the walk swings it. [member amount] says how far.
var walks: bool = false
## Where the hand is then, from the shoulder: out to the side, up and ahead.
var walk_hold: Vector3 = Vector3(0.05, -0.24, 0.27)
## How far the fingers have closed: 0 as the animation has them, 1 on the handle.
var closed: float = 1.0
## How far along the handle from the middle of the fist the thumb presses, as a
## share of the knuckles' width. Below 0, it lies past the index finger.
var thumb_on: float = -1.0

## Where the handle lies in the hand bone's own space.
var _lies: Transform3D = Transform3D.IDENTITY
## Where the handle should be on that way.
var _on_the_way: Transform3D = Transform3D.IDENTITY
## Halfway between the closed thumb and first fingertips, in the hand bone's space.
var _pinch: Vector3 = Vector3.ZERO
## How each finger bone turns from its rest, by its index.
var _bends: Dictionary[int, Quaternion] = {}


## Gives [param model]'s hand [param round_handle] to close on, [param thick]
## metres in radius. Null if the hand has no fingers to close. Free the answer
## to let go.
static func close_on(model: CharacterModel, left: bool, round_handle: Node3D,
		thick: float, thumb: float = -1.0) -> HandClasp:
	if model == null or model.skeleton == null or model.finger_bones().is_empty():
		return null
	var clasp: HandClasp = HandClasp.new()
	clasp.handle = round_handle
	clasp.radius = thick
	clasp.thumb_on = thumb
	clasp.at = round_handle
	clasp._join(model, left)
	clasp.amount = 0.0
	clasp._fit(model.skeleton)
	return clasp


## A handle's basis, its Y [param handle], turned about that line until
## [param fingers] (the way the fingers leave the wrist, as the handle sees it)
## is as near [param forearm] as it goes. Then up to [constant OBLIQUE] further
## towards it, the handle lying a little across the palm, as it does in a real
## grip, so the wrist isn't bent sideways to keep it square. [param palm_to] is
## the way the palm faces when there is no forearm to go by.
static func rolled(handle: Vector3, fingers: Vector3, forearm: Vector3,
		palm_to: Vector3 = Vector3.DOWN) -> Basis:
	var up: Vector3 = handle.normalized()
	var out: Vector3 = palm_to.slide(up)
	if out.length() < 0.01:
		out = Vector3.FORWARD.slide(up)
	out = out.normalized()
	var flat: Basis = Basis(up.cross(out), up, out)
	var now: Vector3 = (flat * fingers).slide(up)
	var wanted: Vector3 = forearm.slide(up)
	if now.length() < 0.01 or wanted.length() < 0.01:
		return flat
	var turned: Basis = flat.rotated(up,
			now.normalized().signed_angle_to(wanted.normalized(), up))
	var lies: Vector3 = (turned * fingers).normalized()
	var across: Vector3 = lies.cross(forearm.normalized())
	if across.length() < 0.001:
		return turned
	var much: float = minf(lies.angle_to(forearm.normalized()), deg_to_rad(OBLIQUE))
	return turned.rotated(across.normalized(), much)


## Where the handle is in the world, as the hand has it now.
func handle_in_hand() -> Transform3D:
	var rig: Skeleton3D = get_skeleton()
	var hand: int = rig.find_bone(hand_bone)
	var held: Transform3D = rig.global_transform * rig.get_bone_global_pose(hand) * _lies
	return held.orthonormalized()


## Where the handle lies in the hand bone's own space.
func handle_place() -> Transform3D:
	var shrunk: Transform3D = _lies
	shrunk.origin *= get_skeleton().global_basis.get_scale().x
	return shrunk


## The way the fingers leave the wrist, as the handle's own axes see it.
func finger_way() -> Vector3:
	return _lies.basis.orthonormalized().inverse() * Vector3.UP


## Where the tips of the thumb and the first finger are once closed, halfway
## between them, in the world: what a pinch holds, however the wrist is turned.
func pinch_point() -> Vector3:
	var rig: Skeleton3D = get_skeleton()
	var hand: int = rig.find_bone(hand_bone)
	return rig.global_transform * (rig.get_bone_global_pose(hand) * _pinch)


func _aim() -> bool:
	if not is_instance_valid(handle) or not handle.is_inside_tree():
		return false
	if shouldered > 0.0 and is_instance_valid(shoulder):
		_carry()
	# The wrist that puts the handle in the hand is the handle's place with
	# the way it lies in the hand taken back off.
	var grown: Transform3D = _lies
	grown.origin *= get_skeleton().global_basis.get_scale().x
	var goal: Transform3D = handle.global_transform.orthonormalized()
	if walks:
		goal = _upright()
	elif leads:
		goal = handle_in_hand()
		if hangs and is_instance_valid(thing):
			goal = _hung(goal, _from_handle().basis.orthonormalized().inverse() * Vector3.UP)
	if leads and gathered < 1.0 and is_instance_valid(thing):
		var lay: Transform3D = lifted_from * _from_handle()
		goal = lay.orthonormalized().interpolate_with(goal, gathered)
	_on_the_way = goal
	var wrist: Transform3D = goal * grown.affine_inverse()
	wrist_basis = wrist.basis
	target = wrist.origin
	return true


# A handle standing beside them, the palm turned in to it.
func _upright() -> Transform3D:
	var rig: Skeleton3D = get_skeleton()
	var joint: Vector3 = rig.global_transform \
			* rig.get_bone_global_pose(rig.find_bone(upper_bone)).origin
	var front: Vector3 = rig.global_basis.z.normalized()
	var inward: Vector3 = Vector3.UP.cross(front) * (-1.0 if side == "_l" else 1.0)
	var lie: Basis = Basis(Vector3.UP.cross(inward), Vector3.UP, inward)
	return Transform3D(lie.rotated(inward, deg_to_rad(-8.0 if side == "_l" else 8.0)),
			joint - inward * walk_hold.x + Vector3.UP * walk_hold.y + front * walk_hold.z)


# Lays the thing on the shoulder, pointing the way they face.
func _carry() -> void:
	var rig: Skeleton3D = get_skeleton()
	var joint: Vector3 = rig.global_transform \
			* rig.get_bone_global_pose(rig.find_bone(upper_bone)).origin
	var hips: Basis = rig.global_basis.orthonormalized()
	var ahead: Basis = Basis.looking_at(hips.z, Vector3.UP).rotated(hips.x, deg_to_rad(dips))
	var laid: Transform3D = Transform3D(ahead, joint + Vector3.UP * padding) \
			* shoulder.transform.affine_inverse()
	thing.global_transform = lifted_from.interpolate_with(laid, shouldered)


func _close(rig: Skeleton3D) -> void:
	for bone: int in _bends:
		var rest: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		var bent: Quaternion = rest * _bends[bone]
		rig.set_bone_pose_rotation(bone,
				rig.get_bone_pose_rotation(bone).slerp(bent, clampf(closed, 0.0, 1.0)))
	if is_instance_valid(carries):
		carries.global_transform = handle_in_hand() * carries_at.affine_inverse()
	if leads and is_instance_valid(thing) and is_instance_valid(handle):
		var from_handle: Transform3D = _from_handle()
		var held: Transform3D = handle_in_hand()
		if hangs:
			held = _hung(held, from_handle.basis.orthonormalized().inverse() * Vector3.UP)
		# It stays in a hand that falls behind, until it's all but where it lies: only
		# what the arm can't reach even then parts the two.
		if gathered < 1.0:
			held = held.interpolate_with(_on_the_way, pow(1.0 - gathered, HOLDS_ON))
		thing.global_transform = held * from_handle.orthonormalized().affine_inverse()


# Where the handle is on the thing, in the thing's own space.
func _from_handle() -> Transform3D:
	return thing.global_transform.affine_inverse() * handle.global_transform


# [param held] turned about the handle's own length until [param top], the thing's
# top as its handle sees it, is as near straight up as it goes.
func _hung(held: Transform3D, top: Vector3) -> Transform3D:
	var along: Vector3 = held.basis.y
	var now: Vector3 = held.basis * top
	now -= along * now.dot(along)
	var up: Vector3 = Vector3.UP - along * along.y
	if now.length() < 0.05 or up.length() < 0.05:
		return held
	var turn: float = now.normalized().signed_angle_to(up.normalized(), along)
	return Transform3D(held.basis.rotated(along, turn), held.origin)


# Works out where the handle lies and how far each joint bends, from the rest
# pose, where the hand is flat.
func _fit(rig: Skeleton3D) -> void:
	var hand: int = rig.find_bone(hand_bone)
	var from_hand: Transform3D = rig.get_bone_global_rest(hand).affine_inverse()
	var knuckles: PackedVector3Array = PackedVector3Array()
	for finger: String in FINGERS:
		knuckles.append(from_hand * rig.get_bone_global_rest(_joint(rig, finger, 1)).origin)
	var across: Vector3 = knuckles[0] - knuckles[3]
	var flesh: float = across.length() / 3.0 * 0.5 * FULLNESS
	var thick: float = radius / rig.global_basis.get_scale().x
	var y: Vector3 = across.normalized()
	# A turn about a finger's own X closes it, so its Z faces the palm's way.
	var middle: Basis = (from_hand * rig.get_bone_global_rest(_joint(rig, "middle", 1))).basis
	var out: Vector3 = middle.z.normalized()
	out = (out - y * out.dot(y)).normalized()
	var centre: Vector3 = (knuckles[0] + knuckles[1] + knuckles[2] + knuckles[3]) * 0.25
	_lies = Transform3D(Basis(y.cross(out), y, out), centre + out * (thick + flesh))
	_bends.clear()
	for finger: String in FINGERS:
		_wrap(rig, from_hand, finger, LIMITS, thick + flesh)
	var up: float = across.length() * (0.5 if thumb_on < 0.0 else thumb_on)
	_oppose(rig, from_hand, up + (flesh * 1.9 if thumb_on < 0.0 else 0.0), thick + flesh)
	_pinch = (_tip(rig, from_hand, THUMB) + _tip(rig, from_hand, "index")) / 2.0


# Where [param finger]'s tip comes to with its joints bent, in the hand's space.
# Worked out, not read: the bent pose can't be read back outside the modifier.
func _tip(rig: Skeleton3D, from_hand: Transform3D, finger: String) -> Vector3:
	var first: int = _joint(rig, finger, 1)
	var along: Transform3D = from_hand * rig.get_bone_global_rest(rig.get_bone_parent(first))
	for joint: int in [1, 2, 3]:
		var bone: int = _joint(rig, finger, joint)
		var bend: Quaternion = _bends.get(bone, Quaternion.IDENTITY)
		along = along * rig.get_bone_rest(bone) * Transform3D(Basis(bend), Vector3.ZERO)
	var last: int = _joint(rig, finger, 3)
	return along * (Vector3.UP * rig.get_bone_rest(last).origin.length() * TIP_SHARE)


# Closes one finger from its root: each joint turns until the stretch beyond it
# touches, then the next one starts from there.
func _wrap(rig: Skeleton3D, from_hand: Transform3D, finger: String, limits: Vector3,
		near: float) -> void:
	var first: int = _joint(rig, finger, 1)
	var above: Transform3D = from_hand * rig.get_bone_global_rest(rig.get_bone_parent(first))
	for joint: int in [1, 2, 3]:
		var bone: int = _joint(rig, finger, joint)
		var rest: Transform3D = above * rig.get_bone_rest(bone)
		var next: Vector3 = Vector3.ZERO
		if joint < 3:
			next = rig.get_bone_rest(_joint(rig, finger, joint + 1)).origin
		else:
			next = Vector3.UP * rig.get_bone_rest(bone).origin.length() * TIP_SHARE
		var bend_by: float = 0.0
		var most: float = deg_to_rad(limits[joint - 1])
		while bend_by < most and not _touches(rest, bend_by, next, near):
			bend_by += deg_to_rad(TRY)
		_bends[bone] = Quaternion(curl_axis, minf(bend_by, most))
		above = rest * Transform3D(Basis(_bends[bone]), Vector3.ZERO)


# Brings the thumb round the handle from the wrist's side, to lie across it
# [param up] metres along from the middle, beside the index finger: each stretch
# points at the next place on the way round, as far as a thumb's joints go.
func _oppose(rig: Skeleton3D, from_hand: Transform3D, up: float, near: float) -> void:
	var first: int = _joint(rig, THUMB, 1)
	var above: Transform3D = from_hand * rig.get_bone_global_rest(rig.get_bone_parent(first))
	# The way the fingers point, across the handle.
	var ahead: float = signf(_lies.basis.x.y)
	var round_it: PackedVector3Array = PackedVector3Array([
		Vector3(-ahead * near, up, near * 0.15),
		Vector3(-ahead * near * 0.45, up, near),
		Vector3(ahead * near * 0.75, up, near * 0.9),
	])
	# Told where to press, it presses there: its pad in against the handle, not
	# hanging under it.
	if thumb_on >= 0.0:
		for i: int in 3:
			round_it[i] = Vector3(round_it[i].x * THUMB_HUG, round_it[i].y, round_it[i].z * THUMB_HUG)
	for joint: int in [1, 2, 3]:
		var bone: int = _joint(rig, THUMB, joint)
		var rest: Transform3D = above * rig.get_bone_rest(bone)
		var there: Vector3 = (rest.affine_inverse() * (_lies * round_it[joint - 1])).normalized()
		var turn: Quaternion = Quaternion(Vector3.UP, there)
		var limit: float = THUMB_LIMITS[joint - 1]
		if joint == 1 and thumb_on >= 0.0:
			limit = THUMB_REACH
		var most: float = deg_to_rad(limit)
		if turn.get_angle() > most:
			turn = Quaternion(turn.get_axis(), most)
		_bends[bone] = turn
		above = rest * Transform3D(Basis(turn), Vector3.ZERO)


# Whether the stretch of finger from [param rest]'s joint to [param next], bent
# by [param by], comes within [param near] of the handle's middle line. Its own
# root is left out: that is where the joint before put it.
func _touches(rest: Transform3D, by: float, next: Vector3, near: float) -> bool:
	var bent: Transform3D = _lies.affine_inverse() * rest \
			* Transform3D(Basis(curl_axis, by), Vector3.ZERO)
	for step: int in range(2, 6):
		var point: Vector3 = bent * (next * (step / 5.0))
		if Vector2(point.x, point.z).length() <= near:
			return true
	return false


func _joint(rig: Skeleton3D, finger: String, joint: int) -> int:
	return rig.find_bone(finger_names["%s_0%d%s" % [finger, joint, side]])
