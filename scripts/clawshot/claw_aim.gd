class_name ClawAim
extends HookAim
## Aims a claw by what things are made of ([ClawMaterial]), with no targets placed by
## hand: any trunk, beam, eave or cracked rock face will do.

## How steep rock must be for a claw to find a crack in it: the most its face may point up.
const STEEP: float = 0.55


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
