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


## How far the door has been pulled, 0 to 1, [param t] seconds into the clip.
static func pulled(t: float) -> float:
	return smoothstep(PULL_FROM, PULL_TO, t)


## Turns [param ring], which hung at [param rest], to where their fingers have it.
static func turn_ring(ring: Node3D, rest: Transform3D, t: float) -> void:
	var lift: float = LIFT * (smoothstep(0.95, 1.2, t) - smoothstep(2.5, 2.8, t))
	var twist: float = TWIST * (smoothstep(1.18, 1.42, t) - smoothstep(2.5, 2.8, t))
	var turned: Basis = Basis(Vector3.BACK, twist) * Basis(Vector3.RIGHT, -lift)
	var hang: Vector3 = rest.origin + HANG
	ring.transform = Transform3D(turned * rest.basis, hang + turned * (rest.origin - hang))
