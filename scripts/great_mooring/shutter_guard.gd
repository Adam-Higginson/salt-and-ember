extends "res://scripts/combat/rockclaw.gd"
## One of the two Rockclaws in front of the first shutter. They fight as he does on the
## beach, but take turns: while one swings or is stuck, the other keeps its distance.

const ShutterGuard = preload("res://scripts/great_mooring/shutter_guard.gd")
## How far off it waits for its turn, and how near the two may stand, in metres.
const WAITS_AT: float = 3.9
const ELBOW_ROOM: float = 2.3
## How far round from the other it waits, in radians.
const WAITS_ASIDE: float = 0.85
## It never leaves the open floor for the narrow foot of the stair, west of this.
const EDGE: float = -7.6
## Steps on the stair above are nothing to do with it.
const HEARS_UP: float = 2.0
const GuardSounds = preload("res://scripts/great_mooring/guard_sounds.gd")
const Finish = preload("res://scripts/great_mooring/finish.gd")
## The most one opening can cost it: a whole combo. Then it wrenches free.
const ONE_COMBO: int = 40
## Where the crusher comes down, ahead of it.
const LANDS_AT: float = 1.8
## How long it takes to haul its claw out after a combo, in seconds, and how much of that is strain.
const WRENCHES: float = 0.78
const STRAINS: float = 0.2
## The big claw leaves the sand and reaches its height between these two points of the clip.
## Here that takes this long, so it looks as heavy as it is.
const LEAVES: float = 0.64
const UP: float = 0.7
const HAULS: float = 0.34
const BREATHES: float = 0.35
const Silt = preload("res://scripts/great_mooring/shutter_silt.gd")

## The ones still standing, this one among them. [code]falls.gd[/code] keeps it.
var fellows: Array[ShutterGuard] = []
var _sand: CPUParticles3D
var _grit: CPUParticles3D
var _cloud: CPUParticles3D
var _crumbling: bool = false
var _wrenching: float = 0.0


func _ready() -> void:
	super()
	cycle.opening_limit = ONE_COMBO
	_sand = _spray(34, 0.03, Color("b59f78"), 2.4)
	_grit = _spray(14, 0.035, Color("7a5535"), 3.0)
	_cloud = _spray(30, 0.03, Color.WHITE, 1.9)
	var puff: QuadMesh = Silt._haze()
	var veil: StandardMaterial3D = puff.material as StandardMaterial3D
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil.albedo_color = Color(0.72, 0.56, 0.38, 0.8)
	_cloud.mesh = puff
	_cloud.lifetime = 0.95
	_cloud.gravity = Vector3.UP * 0.25
	_cloud.damping_min = 1.6
	_cloud.damping_max = 2.4
	_cloud.scale_amount_min = 1.6
	_cloud.scale_amount_max = 4.0
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.45, 1.0])
	fade.colors = PackedColorArray([Color("e9d2a4b0"), Color("e9d2a4c0"), Color("d3b98870"),
			Color("d3b98800")])
	_cloud.color_ramp = fade
	cycle.state_changed.connect(_on_turn)


## The two are never in step. [param by] is in seconds.
func offset(by: float) -> void:
	_patrol = by


## Get out of its way, once it has made up its mind.
func lock_sign() -> LockOn.Sign:
	return LockOn.Sign.DODGE if cycle.is_committed() else super()


func _start_fight() -> void:
	# Whichever sees them first says so for both.
	var is_first: bool = not fellows.any(func(one: ShutterGuard) -> bool:
		return one.mood == Mood.FIGHTING)
	super()
	var sounds: GuardSounds = get_node_or_null(^"Sounds") as GuardSounds
	if sounds != null and is_first:
		sounds.challenge()


func take_strike(push: Vector3 = Vector3.ZERO, damage_done: int = 1,
		flips_lunging: bool = false) -> bool:
	# A slow run of cuts can end after the claw has already come free. It can't come free twice.
	var was_stuck: bool = _claw_stuck()
	var counted: bool = super(push, damage_done, flips_lunging)
	var sounds: GuardSounds = get_node_or_null(^"Sounds") as GuardSounds
	if counted and was_stuck and cycle.state == CrabCycle.State.IDLE and not is_dead():
		_wrenching = WRENCHES
		if sounds != null:
			sounds.wrench()
		_burst(_sand, LANDS_AT)
	return counted


## Whether it is still hauling its claw out. It neither walks nor swings until it has.
func is_wrenching() -> bool:
	return _wrenching > 0.0 and not is_dead()


# How far through the authored recovery it is: it strains where it is stuck, then it comes.
func _hauled() -> float:
	var spent: float = WRENCHES - _wrenching
	if spent < STRAINS:
		return lerpf(0.49, LEAVES, spent / STRAINS)
	if spent < STRAINS + HAULS:
		return lerpf(LEAVES, UP, (spent - STRAINS) / HAULS)
	return lerpf(UP, 1.0, (spent - STRAINS - HAULS) / (WRENCHES - STRAINS - HAULS))


func _claw_stuck() -> bool:
	# It turns back only once the claw is up, or it would sweep through whoever cut it.
	return super() or is_wrenching()


func _animate(delta: float) -> void:
	if is_wrenching() and _player != null:
		_pose(&"Recovery", _hauled(), delta)
	else:
		super(delta)


func _on_turn(next: CrabCycle.State) -> void:
	if next != CrabCycle.State.ATTACK:
		return
	_burst(_sand, LANDS_AT)
	_burst(_cloud, LANDS_AT)
	_burst(_grit, LANDS_AT)
	var foe: Duellist = _find_duellist()
	if foe != null and foe.position().distance_to(global_position) < 5.0:
		(foe.get_parent() as Player3D).camera_rig.shake(0.05, Vector3.DOWN)


func _burst(what: CPUParticles3D, ahead: float) -> void:
	what.global_position = global_position - global_basis.z * ahead + Vector3.UP * 0.05
	what.restart()


func _spray(amount: int, size: float, tint: Color, pace: float) -> CPUParticles3D:
	var spray: CPUParticles3D = CPUParticles3D.new()
	spray.emitting = false
	spray.one_shot = true
	spray.explosiveness = 0.95
	spray.amount = amount
	spray.lifetime = 0.55
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	spray.emission_sphere_radius = 0.28
	spray.direction = Vector3.UP
	spray.spread = 66.0
	spray.initial_velocity_min = pace * 0.35
	spray.initial_velocity_max = pace
	spray.gravity = Vector3.DOWN * 8.0
	spray.scale_amount_min = 0.4
	spray.scale_amount_max = 1.3
	var fleck: SphereMesh = SphereMesh.new()
	fleck.radius = size
	fleck.height = size * 1.6
	fleck.radial_segments = 6
	fleck.rings = 3
	fleck.material = Finish.surface(tint, false)
	spray.mesh = fleck
	add_child(spray)
	spray.top_level = true
	return spray


# Over the clip: it leans back and shakes as it gathers itself, gives under each cut, and
# once beaten goes to sand instead of lying in the way of the other.
func _act_out(delta: float) -> void:
	if _wrenching > 0.0:
		_wrenching = maxf(_wrenching - delta, 0.0)
		# The haul was its breather. A little longer than the other waits, so they take turns.
		if _wrenching == 0.0:
			_circle = BREATHES
	super(delta)
	if _body == null:
		return
	var back: float = 0.0
	var roll: float = 0.0
	if cycle.state == CrabCycle.State.WINDUP:
		var through: float = cycle.progress
		back = 0.12 * smoothstep(0.15, 0.7, through)
		roll = sin(cycle.time_in_state * 52.0) * 0.022 * smoothstep(0.45, 0.8, through)
		if cycle.is_committed():
			back *= 1.0 - smoothstep(0.75, 1.0, through)
	var hurt: float = clampf(_flinch_left / FLINCH_SECONDS, 0.0, 1.0)
	if is_dead():
		hurt = 0.0
	# At its most two frames after the cut.
	var gives: float = smoothstep(0.0, 0.16, 1.0 - hurt) * smoothstep(0.0, 0.84, hurt)
	# The claw is in the sand, and must not come up with the rest of it.
	var rolls: float = 0.07 if _claw_stuck() else 0.16
	_body.rotation.x = -back
	_body.rotation.z = roll + rolls * gives
	_body.position.y = -0.016
	var left: float = 1.0 - sunk_amount()
	_body.scale = Vector3(1.0 + 0.05 * gives, 1.0 - 0.12 * gives, 1.0 + 0.05 * gives) \
			* MODEL_SIZE
	if is_dead():
		# It falls in on itself behind the sand it throws up.
		_body.scale.y *= maxf(left, 0.02)
		_body.visible = left > 0.35
	if is_dead() and sunk_amount() > 0.0 and not _crumbling:
		_crumbling = true
		_burst(_sand, 0.0)
		_burst(_grit, 0.0)
		_burst(_cloud, 0.0)


func can_hear(at: Vector3, metres: float) -> bool:
	return at.y - global_position.y < HEARS_UP and super(at, metres)


## It has been told: whoever is there, it goes for them.
func rouse() -> void:
	if is_dead() or mood == Mood.FIGHTING:
		return
	var foe: Duellist = _find_duellist()
	if foe != null:
		_heed = foe.position()
	_start_fight()


## Once it is after them it doesn't lose them by turning its back. The stair is out of its reach.
func sees(who: Player3D) -> bool:
	if mood != Mood.FIGHTING:
		return super(who)
	return absf(who.global_position.y - global_position.y) < LOOKS_UP and _clear_path(who, false)


func _fight(delta: float) -> void:
	super(delta)
	if global_position.x < EDGE:
		velocity.x = maxf(velocity.x, 0.0)


# Nobody sneaks past these two, so there is nothing to tell.
func _show_dial() -> void:
	_dial.hide()


# No meat: the dungeon's save doesn't hold the bag, so quitting would lose it.
func _on_died() -> void:
	remove_from_group(GROUP)
	_shape.set_deferred(&"disabled", true)
	_skid = Vector3.ZERO
	died.emit()


func _on_duellist_defeated() -> void:
	if not is_dead():
		super()


func _approach(delta: float, distance: float, seen: bool) -> void:
	if is_wrenching():
		return
	if seen and cycle.state == CrabCycle.State.IDLE and _is_anothers_turn():
		_bide(delta, distance)
	else:
		super(delta, distance, seen)
	if cycle.state != CrabCycle.State.IDLE:
		return
	for other: ShutterGuard in fellows:
		if other == self:
			continue
		var apart: Vector3 = -_flat(other.global_position)
		if apart.length() < ELBOW_ROOM and apart.length() > 0.01:
			velocity += apart.normalized() * 1.4


func _is_anothers_turn() -> bool:
	for other: ShutterGuard in fellows:
		if other != self and (other.cycle.state != CrabCycle.State.IDLE or other.is_wrenching()):
			return true
	return false


# Beside the one whose turn it is, seen from where they stand, so that both stay in the
# picture and neither comes up behind the camera.
func _bide(delta: float, _distance: float) -> void:
	_circle = 0.3
	_turn_to(_heed, delta)
	var lead: Vector3 = Vector3.ZERO
	for other: ShutterGuard in fellows:
		if other != self and (other.cycle.state != CrabCycle.State.IDLE or other.is_wrenching()):
			lead = (other.global_position - _heed).slide(Vector3.UP).normalized()
	var mine: Vector3 = (global_position - _heed).slide(Vector3.UP)
	var aside: float = signf(lead.cross(mine).y) * WAITS_ASIDE
	var way: Vector3 = _flat(_heed + lead.rotated(Vector3.UP, aside) * WAITS_AT)
	if way.length() < 0.35:
		return
	var step: Vector3 = way.normalized() * 1.7
	velocity.x = step.x
	velocity.z = step.z
