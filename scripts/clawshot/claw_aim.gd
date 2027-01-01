class_name ClawAim
extends HookAim
## Aims a claw by what things are made of ([ClawMaterial]), with no targets placed by
## hand: any trunk, beam, eave or cracked rock face will do.

## Why nothing would catch.
enum Why {
	## Nothing there at all, or something would catch.
	NONE,
	## It would catch if it were nearer.
	TOO_FAR,
	## Too near to be worth firing at.
	TOO_NEAR,
	## You can see it, but something is between it and your hand.
	BLOCKED,
	## The claw would skid off: smooth stone, plaster, bare earth.
	SKIDS,
}

## How steep rock must be for a claw to find a crack in it: the most its face may point up.
const STEEP: float = 0.55
## Looking up at least this steeply, in degrees, you mean to climb.
const LOOKING_UP: float = 25.0
## How far apart the holds it tries up a face are, and how far a face may lean in or out
## between them, in metres.
const RUNG: float = 0.75
const LEAN: float = 2.0
## How far in from the face it looks for a top to stand on, and how far above the claw an
## edge can be and still be got over, in metres.
const TOPS_IN: Array[float] = [0.45, 0.8, 1.2, 1.7]
const TOP_ABOVE: float = 2.7
## How far under the claw a top can be. A claw often bites a crest above where you'd stand.
const TOP_BELOW: float = 1.5
## How far off it still says that something is too far, in metres.
const SEES: float = 45.0

## How far up a face it will look past the rock beside your head, in metres. 0 is off.
var climb_reach: float = 0.0
## Whether it looks for things to pull ([ClawPull]). Not while you hang from a chain.
var pulls: bool = false
## Why the last [method find] found nothing.
var why: Why = Why.NONE


func find(eye: Transform3D) -> HookCatch:
	var caught: HookCatch = _best(eye)
	# A pot is small, and the help would slide you off it to the rock behind.
	if caught.kind in [HookCatch.Kind.MISS, HookCatch.Kind.HANG, HookCatch.Kind.LAND]:
		var ahead: Dictionary = _sight(eye, 0.0, 0.0)
		if not ahead.is_empty() and ahead["collider"] is Breakable:
			why = Why.NONE
			return _miss(eye, ahead)
	why = _why_not(eye, caught) if caught.kind == HookCatch.Kind.MISS else Why.NONE
	return caught


func _why_not(eye: Transform3D, missed: HookCatch) -> Why:
	if missed.is_too_far:
		return Why.TOO_FAR
	var way: Vector3 = -eye.basis.orthonormalized().z
	var past: float = maxf(0.0, (_hand() - eye.origin).dot(way) - 0.2)
	var hit: Dictionary = _ray(eye.origin + way * past, eye.origin + way * (past + SEES))
	if hit.is_empty():
		return Why.NONE
	if not _is_a_hold(hit):
		# Ground a long way off says nothing worth knowing.
		var ground: Vector3 = hit["position"]
		return Why.SKIDS if _hand().distance_to(ground) <= reach else Why.NONE
	var point: Vector3 = hit["position"]
	var far: float = _hand().distance_to(point)
	if far > reach:
		return Why.TOO_FAR
	return Why.TOO_NEAR if far < NEAREST else Why.BLOCKED


func _best(eye: Transform3D) -> HookCatch:
	var caught: HookCatch = super.find(eye)
	if pulls:
		var loose: HookCatch = _pullable(eye, caught.kind == HookCatch.Kind.MISS)
		if loose != null:
			return loose
	if climb_reach <= 0.0 or caught.shows != null:
		return caught
	if rad_to_deg(asin(clampf(-eye.basis.orthonormalized().z.y, -1.0, 1.0))) < LOOKING_UP:
		return caught
	if caught.kind == HookCatch.Kind.HANG:
		return _further_up(caught, caught)
	if caught.kind != HookCatch.Kind.MISS:
		return caught
	# Right up against a face, the rock you're looking at is too near to fire at. There may
	# still be a hold further up it.
	var beside: Dictionary = _sight(eye, 0.0, 0.0)
	if not _is_a_hold(beside):
		return caught
	var rock: Vector3 = beside["position"]
	if _hand().distance_to(rock) >= NEAREST:
		return caught
	var near: HookCatch = _plan(beside)
	return _further_up(near, caught) if near.kind == HookCatch.Kind.HANG else caught


# The thing to pull you're looking at, if any. With [param nothing_else] to hook it needn't
# be so exact.
func _pullable(eye: Transform3D, nothing_else: bool) -> HookCatch:
	var best: ClawPull = null
	var least: float = SMALL_HELP if nothing_else else SMALL_FIRST
	for node: Node in _player.get_tree().get_nodes_in_group(ClawPull.GROUP):
		var pull: ClawPull = node as ClawPull
		if pull == null or not pull.is_visible_in_tree():
			continue
		var middle: Vector3 = pull.global_position
		var looks: float = rad_to_deg(atan(pull.size / maxf(eye.origin.distance_to(middle), 0.1)))
		var off: float = _off(eye, middle) - looks - pull.help
		if off < least and _is_in_reach(pull.spot(_hand())) and _is_open_to(pull):
			least = off
			best = pull
	return null if best == null else best.caught(_hand())


# Nothing in the way but the thing itself, or what it's set in.
func _is_open_to(pull: ClawPull) -> bool:
	var hit: Dictionary = _ray(_hand(), pull.spot(_hand()))
	if hit.is_empty():
		return true
	var at: Vector3 = hit["position"]
	return at.distance_to(pull.global_position) < pull.size + 0.6


# Against a wall the middle of the view meets the rock just over your head. What you mean is
# the highest hold up the same face that the claw can fly straight to, or [param otherwise].
func _further_up(caught: HookCatch, otherwise: HookCatch) -> HookCatch:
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
	return otherwise if best.is_empty() else _plan(best)


# Rock is rounded at the lip, so the first place with room to stand is often further in.
func _plan(hit: Dictionary) -> HookCatch:
	var caught: HookCatch = super._plan(hit)
	if climb_reach <= 0.0 or caught.kind != HookCatch.Kind.HANG or caught.has_top:
		return caught
	var before: Vector3 = caught.point + caught.out * OUT
	for inset: float in TOPS_IN:
		var over: Vector3 = caught.point - caught.out * inset
		var edge: Dictionary = _ray(over + Vector3.UP * TOP_ABOVE,
				over + Vector3.DOWN * TOP_BELOW)
		if edge.is_empty():
			continue
		var level: Vector3 = edge["normal"]
		var top: Vector3 = edge["position"]
		if level.y <= STANDING or not _has_room(top):
			continue
		# Nothing in the way going up to it, or in over it.
		var high: float = maxf(top.y, caught.point.y) + HEAD
		var lip: Vector3 = Vector3(before.x, high, before.z)
		if _ray(before, lip).is_empty() and _ray(lip, Vector3(top.x, high, top.z)).is_empty():
			caught.top = top
			caught.has_top = true
			return caught
	return caught


func _holds(hit: Dictionary) -> bool:
	if not _is_a_hold(hit):
		return false
	var point: Vector3 = hit["position"]
	return _is_in_reach(point) and _is_clear(point)


# Whether it's something a claw stays in, wherever it is.
func _is_a_hold(hit: Dictionary) -> bool:
	if hit.is_empty():
		return false
	var point: Vector3 = hit["position"]
	var body: Object = hit["collider"]
	var face: Vector3 = hit["normal"]
	var hold: ClawMaterial.Hold = ClawMaterial.hold(body, point)
	return hold == ClawMaterial.Hold.FIRM or hold == ClawMaterial.Hold.CRACK and face.y <= STEEP
