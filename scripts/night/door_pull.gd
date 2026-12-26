extends RefCounted
## Nell taking the ring on the front door (#995): the door, its ring and their steps back,
## moved in time with their hand-made Door_Open clip. The numbers are the ones
## tools/anim/story_clips.py solves the hand against: change both together.

## Where Nell stands to take the ring.
const STAND: Vector3 = Vector3(-0.10, 0.02, -3.53)
const CLIP: StringName = &"story/Door_Open"
const PULL_FROM: float = 1.45
const PULL_TO: float = 2.45
const PULL_ANGLE: float = deg_to_rad(28.0)
const STEP_BACK: Vector3 = Vector3(0.10, 0.0, 0.40)
const LIFT: float = deg_to_rad(34.0)
const TWIST: float = deg_to_rad(24.0)
## The ring hangs from this far above its middle.
const HANG: Vector3 = Vector3(0, 0.055, 0)
## Their hand has the ring and turns it: the latch.
const LATCH_AT: float = 1.2
## Their hand leaves it, and the wind has the rest of the door.
const LET_GO: float = 2.5
## Their hand is closing on it, and by this long after letting go it hangs again.
const TAKE_FROM: float = 0.95
const FALLEN: float = 2.8
## The furthest round the ring's side they're taken to be holding it.
const MOST_ROUND: float = deg_to_rad(60.0)
const HOOK_BONES: PackedStringArray = ["RightIndexProximal", "RightIndexIntermediate",
		"RightIndexDistal", "RightMiddleProximal", "RightMiddleIntermediate",
		"RightMiddleDistal"]


## How far the door has been pulled, 0 to 1, [param t] seconds into the clip.
static func pulled(t: float) -> float:
	return smoothstep(PULL_FROM, PULL_TO, t)


## Turns [param ring], which hung at [param rest], so that it sits in the hook of their
## fingers at [param hook] (in the space of the ring's parent), about its staple. It eases
## in as their hand closes and out as they let go. It is never moved or stretched: out of
## its reach, it points at them.
##
## The clip itself was solved against [constant LIFT] and [constant TWIST], which the ring
## used to follow. The fingers as built don't quite go there, so the ring follows them.
static func turn_ring(ring: Node3D, rest: Transform3D, t: float, hook: Vector3) -> void:
	var held: float = smoothstep(TAKE_FROM, LATCH_AT, t) - smoothstep(LET_GO, FALLEN, t)
	var hang: Vector3 = rest.origin + HANG
	var turned: Basis = Basis(Quaternion.IDENTITY.slerp(swing_to(hook - hang), held))
	ring.transform = Transform3D(turned * rest.basis, hang + turned * (rest.origin - hang))


## The turn about the staple that puts the ring through [param reach], a point from the
## staple. Its bottom is a ring's width down; anything nearer is further round its side.
static func swing_to(reach: Vector3) -> Quaternion:
	# The plate is behind it: -Z is out into the room.
	var way: Vector3 = Vector3(reach.x, reach.y, minf(reach.z, 0.0))
	var far: float = way.length()
	if far < 0.001:
		return Quaternion.IDENTITY
	var round_side: float = minf(acos(clampf(far / (HANG.y * 2.0), 0.0, 1.0)), MOST_ROUND)
	return Quaternion(Vector3.DOWN, way / far) * Quaternion(Vector3.BACK, round_side)


## Where the hook of their right hand is, in the world: inside the curl of the first
## two fingers of [param skeleton].
static func hook_of(skeleton: Skeleton3D) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	for bone: String in HOOK_BONES:
		var at: int = skeleton.find_bone(bone)
		if at >= 0:
			sum += skeleton.get_bone_global_pose(at).origin
			count += 1
	return skeleton.global_transform * (sum / maxi(count, 1))
