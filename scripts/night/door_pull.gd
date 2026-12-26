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
## Where the ring sits in their right hand, in the hand bone's own frame (metres), and
## how far it is spun about the way to there. Both were fitted to the clip so that the ring
## passes down the middle of the curl of the first two fingers. Their fist leaves less room
## than the ring is thick, so it sinks into them a little: hooked looks right, and any way
## of keeping clear of them lies the ring across the outside of the hand.
const HAND: String = "RightHand"
const HOOK_IN_HAND: Vector3 = Vector3(0.0189, 0.1212, 0.0225)
const SPIN: float = 0.073


## How far the door has been pulled, 0 to 1, [param t] seconds into the clip.
static func pulled(t: float) -> float:
	return smoothstep(PULL_FROM, PULL_TO, t)


## The turn about the staple that puts the ring through [param reach], a point from the
## staple. Its bottom is a ring's width down; anything nearer is further round its side.
static func swing_to(reach: Vector3) -> Quaternion:
	# The plate is behind it: -Z is out into the room.
	var way: Vector3 = Vector3(reach.x, reach.y, minf(reach.z, 0.0))
	var far: float = way.length()
	if far < 0.001:
		return Quaternion.IDENTITY
	var round_side: float = minf(acos(clampf(far / (HANG.y * 2.0), 0.0, 1.0)), MOST_ROUND)
	way /= far
	var turn: Quaternion = Quaternion(way, SPIN) * Quaternion(Vector3.DOWN, way) \
			* Quaternion(Vector3.BACK, round_side)
	# A ring flipped over on itself is the same ring: take the shorter way round to it.
	var flipped: Quaternion = Quaternion(turn * Vector3.DOWN, PI) * turn
	return flipped if absf(flipped.w) > absf(turn.w) else turn


## Where their right hand holds the ring, in the world.
static func hook_of(skeleton: Skeleton3D) -> Vector3:
	var at: int = skeleton.find_bone(HAND)
	var hand: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(at)
	return hand.origin + hand.basis.orthonormalized() * HOOK_IN_HAND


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
