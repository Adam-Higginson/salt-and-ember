class_name HookAim
extends RefCounted
## Finds what the hook would catch on (#873), right where you're looking. It
## bites into anything tagged as wood, rope or iron (the same [code]step_surface[/code]
## tag that footsteps use), so there are no special targets to place.

## Tag wood with this to keep the hook off it, like the island's bridges.
const NOT_FOR_HOOKS: StringName = &"not_for_hooks"
const BITES: Array[StringName] = [&"wood", &"rope", &"iron"]
const NEAREST: float = 2.0
const SOLID: int = 1 | IslandPiece.SOLID_LAYER
## How far off the middle of the view it will still help you, in degrees: only
## enough to forgive a shaky hand on something thin.
const HELP: float = 3.0
const HELP_STEP: float = 1.0
## Lines and dropped food are thin or small, so they get a little more.
const SMALL_HELP: float = 3.5
## Looking within this of one takes it before something solid straight ahead.
const SMALL_FIRST: float = 1.2
## The thickest thing you can swing round, in metres.
const SLIM: float = 1.4
const HEAD: float = 1.3
## How far below the hook your feet hang, and how far out from the wall.
const HANG: float = 1.65
const OUT: float = 0.42
## How far above the hook an edge can be and still be climbed, in metres.
const CLIMB: float = 1.8
## How wide a top must be to stand on, from its middle, in metres.
const FOOTING: float = 0.35
const STANDING: float = 0.7

## How far the hook goes with the longer chain on, in metres.
const LONGEST_REACH: float = 20.0
## How far it goes without.
const REACH: float = 15.0

var reach: float = REACH
## Extra help for rings and lines, in degrees, while you're moving on a chain yourself.
var moving_help: float = 0.0

var _player: Player3D = null
var _space: PhysicsDirectSpaceState3D = null


func _init(player: Player3D) -> void:
	_player = player


## Whether the hook holds in [param body].
static func bites(body: Object) -> bool:
	var node: Node = body as Node
	while node != null:
		if node.has_meta(NOT_FOR_HOOKS):
			return false
		if node.has_meta(&"step_surface"):
			return StringName(str(node.get_meta(&"step_surface"))) in BITES
		node = node.get_parent()
	return false


## What it would catch, fired from [param eye]'s view: never null, but a
## [constant HookCatch.Kind.MISS] if there's nothing there to hold.
func find(eye: Transform3D) -> HookCatch:
	_space = _player.get_world_3d().direct_space_state
	var best: HookCatch = null
	var least: float = SMALL_HELP
	var small: Array[HookCatch] = _foods()
	small.append_array(_line_spots())
	small.append_array(_fish())
	small.append_array(_grips())
	small.append_array(_loose_ends())
	small.append_array(_heavy_rings())
	for spot: HookCatch in small:
		var off: float = maxf(0.0, _off(eye, spot.point) - spot.help - moving_help)
		if off < least and _is_clear(spot.point):
			least = off
			best = spot
	if best != null and least < SMALL_FIRST:
		return best
	var straight: Dictionary = _sight(eye, 0.0, 0.0)
	# A pot is small, and the help would slide you off it to what's behind.
	var is_at_pot: bool = not straight.is_empty() and straight["collider"] is Breakable
	if not is_at_pot and _holds(straight):
		return _plan(straight)
	if best != null:
		return best
	if is_at_pot:
		return _miss(eye, straight)
	var off_by: float = HELP_STEP
	while off_by <= HELP:
		for i: int in 8:
			var hit: Dictionary = _sight(eye, off_by, i * TAU / 8.0)
			if _holds(hit):
				return _plan(hit)
		off_by += HELP_STEP
	var missed: HookCatch = _miss(eye, straight)
	missed.is_too_far = _is_grip_beyond(eye)
	return missed


# What's seen [param off] degrees off the middle, round to [param turn].
func _sight(eye: Transform3D, off: float, turn: float) -> Dictionary:
	var way: Vector3 = eye.basis.orthonormalized() * Vector3.FORWARD.rotated(Vector3.RIGHT,
			deg_to_rad(off)).rotated(Vector3.FORWARD, turn)
	# From level with the player, not from behind them.
	var past: float = maxf(0.0, (_hand() - eye.origin).dot(way) - 0.2)
	return _ray(eye.origin + way * past, eye.origin + way * (past + reach + 3.0))


# Whether there's a ring in the middle of the view that only a longer chain would reach.
func _is_grip_beyond(eye: Transform3D) -> bool:
	for node: Node in _player.get_tree().get_nodes_in_group(Grip.GROUP):
		var grip: Grip = node as Grip
		if grip != null and grip.is_visible_in_tree() and _off(eye, grip.ring()) < SMALL_HELP and _is_clear(grip.ring()):
			var far: float = _hand().distance_to(grip.ring())
			if far > reach and far < LONGEST_REACH + 3.0:
				return true
	return false


func _miss(eye: Transform3D, straight: Dictionary) -> HookCatch:
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.MISS
	var end: Vector3 = eye.origin - eye.basis.orthonormalized().z * (reach + 3.0)
	if not straight.is_empty():
		end = straight["position"]
	caught.point = _hand() + (end - _hand()).limit_length(reach)
	var hit: Dictionary = _ray(_hand(), caught.point)
	if not hit.is_empty():
		caught.point = hit["position"]
	for node: Node in _player.get_tree().get_nodes_in_group(HangingChain.GROUP):
		var struck: Vector3 = (node as HangingChain).struck_at(_hand(), caught.point)
		if struck != Vector3.INF:
			caught.point = struck
			caught.is_great_chain = true
	return caught


func _holds(hit: Dictionary) -> bool:
	if hit.is_empty():
		return false
	var point: Vector3 = hit["position"]
	var body: Object = hit["collider"]
	return bites(body) and _is_in_reach(point) and _is_clear(point)


func _is_in_reach(point: Vector3) -> bool:
	var far: float = _hand().distance_to(point)
	return far >= NEAREST and far <= reach


# What catching there does to you: it takes you to where it bit and no further.
func _plan(hit: Dictionary) -> HookCatch:
	if hit["collider"] is Grip:
		var grip: Grip = hit["collider"]
		return grip.caught(_player)
	var caught: HookCatch = HookCatch.new()
	caught.point = hit["position"]
	var body: Object = hit["collider"]
	caught.heavy = body as HeavyBlock
	var face: Vector3 = hit["normal"]
	if face.y > STANDING and _has_room(caught.point):
		caught.kind = HookCatch.Kind.LAND
		caught.goal = caught.point
		return caught
	caught.out = face.slide(Vector3.UP).normalized()
	if caught.out.is_zero_approx():
		caught.out = (_player.global_position - caught.point).slide(Vector3.UP).normalized()
	if caught.out.is_zero_approx():
		caught.out = Vector3.BACK
	caught.goal = caught.point + caught.out * OUT + Vector3.DOWN * HANG
	# Never through the floor: low down, you end on your feet.
	var over: Vector3 = Vector3(caught.goal.x, caught.point.y, caught.goal.z)
	var floor_hit: Dictionary = _ray(over, caught.goal)
	if not floor_hit.is_empty():
		var ground: Vector3 = floor_hit["position"]
		caught.goal.y = ground.y
	var above: Vector3 = caught.point - caught.out * 0.45
	var edge: Dictionary = _ray(above + Vector3.UP * CLIMB, above + Vector3.DOWN * 0.1)
	if not edge.is_empty():
		var level: Vector3 = edge["normal"]
		caught.top = edge["position"]
		caught.has_top = level.y > STANDING and _has_room(caught.top)
	_measure(caught)
	return caught


# Whether you could swing round it: nothing either side, and a back not far behind.
func _measure(caught: HookCatch) -> void:
	var side: Vector3 = caught.out.cross(Vector3.UP) * SLIM * 0.5
	var back: Vector3 = caught.point - caught.out * SLIM
	for past: Vector3 in [side, -side]:
		if not _ray(caught.point + past + caught.out * OUT, back + past).is_empty():
			return
	var behind: Dictionary = _ray(back, caught.point)
	if behind.is_empty():
		return
	var far: Vector3 = behind["position"]
	caught.is_slim = true
	caught.middle = (caught.point + far) * 0.5


func _foods() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	for node: Node in _player.get_tree().get_nodes_in_group(Smell.GROUP):
		var smell: Smell = node as Smell
		if smell == null or not smell.lying or not _player.toolbar.has_room_for(smell.item):
			continue
		var caught: HookCatch = HookCatch.new()
		caught.kind = HookCatch.Kind.FETCH
		caught.food = smell
		caught.point = smell.global_position + Vector3.UP * 0.15
		if _is_in_reach(caught.point):
			found.append(caught)
	return found


func _has_room_for_fish(fish: TugCatch) -> bool:
	if fish.item == null:
		return not _player.toolbar.is_full()
	return _player.toolbar.has_room_for(ItemInstance.new(fish.item))


func _fish() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	for node: Node in _player.get_tree().get_nodes_in_group(TugCatch.GROUP):
		var fish: TugCatch = node as TugCatch
		if fish == null or not fish.can_be_hooked() \
				or (fish.needs_room() and not _has_room_for_fish(fish)):
			continue
		var caught: HookCatch = HookCatch.new()
		caught.kind = HookCatch.Kind.FISH
		caught.fish = fish
		caught.point = fish.sighted()
		caught.help = fish.aim_help()
		if _is_in_reach(caught.point):
			found.append(caught)
	return found


func _grips() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	for node: Node in _player.get_tree().get_nodes_in_group(Grip.GROUP):
		var grip: Grip = node as Grip
		if grip != null and grip.is_visible_in_tree() and _is_in_reach(grip.ring()):
			found.append(grip.caught(_player))
	return found


func _loose_ends() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	for node: Node in _player.get_tree().get_nodes_in_group(LooseEnd.GROUP):
		var loose: LooseEnd = node as LooseEnd
		if loose == null or not loose.is_loose() or not _is_in_reach(loose.global_position):
			continue
		var caught: HookCatch = HookCatch.new()
		caught.kind = HookCatch.Kind.TUG
		caught.loose = loose
		caught.point = loose.global_position
		caught.help = loose.help
		found.append(caught)
	return found


func _heavy_rings() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	for node: Node in _player.get_tree().get_nodes_in_group(HeavyBlock.GROUP):
		var heavy: HeavyBlock = node as HeavyBlock
		if heavy == null or heavy.help < 0.0 or not heavy.can_be_hooked():
			continue
		for ring: Transform3D in heavy.rings:
			var caught: HookCatch = HookCatch.new()
			caught.kind = HookCatch.Kind.HEAVE
			caught.heavy = heavy
			caught.point = heavy.to_global(ring.origin)
			caught.out = (heavy.global_basis * ring.basis.z).slide(Vector3.UP).normalized()
			caught.help = heavy.help
			if _is_in_reach(caught.point):
				found.append(caught)
	return found


func _line_spots() -> Array[HookCatch]:
	var found: Array[HookCatch] = []
	for node: Node in _player.get_tree().get_nodes_in_group(HookLine.GROUP):
		var line: HookLine = node as HookLine
		if line == null or not line.can_join():
			continue
		for i: int in 61:
			var along: float = i / 60.0 * HookLine.LAST_JOIN
			var caught: HookCatch = HookCatch.new()
			caught.kind = HookCatch.Kind.LINE
			caught.line = line
			caught.along = along
			caught.point = line.point(along)
			caught.goal = caught.point + Vector3.DOWN * HookLine.HANG
			if _is_in_reach(caught.point):
				found.append(caught)
	return found


# How far off the middle of the view, in degrees.
func _off(eye: Transform3D, point: Vector3) -> float:
	return rad_to_deg((-eye.basis.z).angle_to(point - eye.origin))


func _is_clear(point: Vector3) -> bool:
	var from: Vector3 = _hand()
	return _ray(from, point.move_toward(from, 0.2)).is_empty()


# Whether somebody could stand there: a treetop or a post is no place to land.
func _has_room(at: Vector3) -> bool:
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var foot: Vector3 = at + way * FOOTING
		if _ray(foot + Vector3.UP * 0.5, foot + Vector3.DOWN * 0.5).is_empty():
			return false
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.6
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	query.collision_mask = SOLID
	query.exclude = [_player.get_rid()]
	return _space.intersect_shape(query, 1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, SOLID,
			[_player.get_rid()]))


func _hand() -> Vector3:
	return _player.global_position + Vector3.UP * HEAD
