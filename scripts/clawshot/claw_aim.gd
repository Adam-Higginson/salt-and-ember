class_name ClawAim
extends HookAim
## Aims a claw by what things are made of ([ClawMaterial]), with no targets placed by
## hand: any trunk, beam, eave or cracked rock face will do.

## How steep rock must be for a claw to find a crack in it: the most its face may point up.
const STEEP: float = 0.55
## Looking up at least this steeply, in degrees, you mean to climb.
const LOOKING_UP: float = 25.0
## How far apart the holds it tries up a face are, and how far a face may lean in or out
## between them, in metres.
const RUNG: float = 0.75
const LEAN: float = 2.0

## How far up a face it will look past the rock beside your head, in metres. 0 is off.
var climb_reach: float = 0.0


func find(eye: Transform3D) -> HookCatch:
	var caught: HookCatch = super.find(eye)
	if climb_reach <= 0.0 or caught.kind != HookCatch.Kind.HANG or caught.shows != null:
		return caught
	if rad_to_deg(asin(clampf(-eye.basis.orthonormalized().z.y, -1.0, 1.0))) < LOOKING_UP:
		return caught
	return _further_up(caught)


# Against a wall the middle of the view meets the rock just over your head. What you mean is
# the highest hold up the same face that the claw can fly straight to.
func _further_up(caught: HookCatch) -> HookCatch:
	var rise: float = RUNG
	var best: Dictionary = {}
	var by: Vector3 = caught.point
	while caught.point.y + rise - _hand().y <= climb_reach:
		var level: Vector3 = Vector3(by.x, caught.point.y + rise, by.z)
		var hit: Dictionary = _ray(level + caught.out * LEAN, level - caught.out * LEAN)
		if hit.is_empty():
			break
		if _holds(hit):
			best = hit
		by = hit["position"]
		rise += RUNG
	return caught if best.is_empty() else _plan(best)


func _holds(hit: Dictionary) -> bool:
	if hit.is_empty():
		return false
	var point: Vector3 = hit["position"]
	var body: Object = hit["collider"]
	var face: Vector3 = hit["normal"]
	var hold: ClawMaterial.Hold = ClawMaterial.hold(body, point)
	if hold == ClawMaterial.Hold.NONE or hold == ClawMaterial.Hold.CRACK and face.y > STEEP:
		return false
	return _is_in_reach(point) and _is_clear(point)
