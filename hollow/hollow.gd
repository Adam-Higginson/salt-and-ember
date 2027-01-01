extends Crab
## Isolated duel prototype. Borrow the existing lock, damage and parry contract.
## Stay idle through the reveal, then close distance before starting the tell.

## Emitted as a blow comes down on the water at [param at], whoever it hit or missed. A blow
## a pan turned aside, or that was cut short, never gets there.
signal came_down(blow: HollowMove, at: Vector3)

## Seconds its breaks flare for when it is cut.
const SMOULDER: float = 1.1
const Sinew = preload("res://hollow/sinew.gd")
const Mantle = preload("res://hollow/mantle.gd")
const PARTS: PackedScene = preload("res://hollow/hollow.glb")
## Its attacks, animated in Blender: tools/anim/hollow/hollow_moves.blend.
const MOVES: PackedScene = preload("res://hollow/hollow_moves.glb")
const REACH: HollowMove = preload("res://hollow/moves/reach.tres")
const REVEAL: float = 3.9
const IMPACT: float = 1.04
## How long a cut throws it back, in seconds.
const FLINCH: float = 0.2
const REST: Vector3 = Vector3(0.69, 0.145, -0.72)
## How long one way of standing takes to become another, in seconds.
const EASE: float = 0.16
## A turned blow throws it at once.
const EASE_HIT: float = 0.05
## How long before it's up again the mask goes cold: the last moment to cut it.
const CLOSING: float = 0.3
## How fast it springs back to make room for a leap, and how long it tries for, in seconds.
const WITHDRAW: float = 8.0
const WITHDRAW_SECONDS: float = 0.9
## How far past its reach a blow can go by you and still be a near thing, in metres.
const NEAR_THING: float = 2.0
## How near the edge of its ground you are cornered, with nowhere to back away to.
const CORNER: float = 3.0
## What its body hangs from, by name: the bones of the Blender file. Each side has its limbs and
## then five fingers of four, and [constant TIP] is how far the last goes past its joint.
const TRUNK: Array[String] = ["hip", "chest", "head"]
const LIMBS: Array[String] = ["upper", "fore", "hand", "thigh", "shin", "foot"]
const PER_SIDE: int = 26
const HIP: int = 0
const CHEST: int = 1
const HEAD: int = 2
const UPPER: int = 0
const FORE: int = 1
const HAND: int = 2
const THIGH: int = 3
const SHIN: int = 4
const FOOT: int = 5
const TIP: float = 0.063

var unfolding: float = 0.0
## The mask turns before the shoulders follow. The arm stays raised at the door.
var mask_yaw: float = 0.0
var hand_raised: float = 0.0
## Its arms aren't drawn: for a close look at the mask, where a hand on the floor beside it,
## its arm lost in the smoke, reads as something else.
var arms_hidden: bool = false
## How far its arms have come out from behind its body, 0 to 1.
var arms_out: float = 1.0
## Where in the world its mask is turned to while it stands, and how much, 0 to 1.
var stare_at: Vector3 = Vector3.ZERO
var stare: float = 0.0
var knock: float = 0.0
## Joints thrown out of place, for one that walks as if it had borrowed the body:
## the head turned, nodded and tipped, the rest shifted. The left side is first.
## All of it is nothing in a fight.
var thrown_head: Vector3 = Vector3.ZERO
var thrown_chest: Vector3 = Vector3.ZERO
var thrown_hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var thrown_knees: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var thrown_feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How far its colour is drained, from 0 to 1: its own place has no moon.
@export_range(0.0, 1.0) var drained: float = 0.0
## The most damage one opening can do (see [member CrabCycle.opening_limit]).
@export var opening_limit: int = 0
## Whether it's here to be fought, and not somewhere out in the fog.
var present: bool = true
## Whether the blow it is on, or the last it struck, has hurt you.
var drew_blood: bool = false
## What it does next, one after another: each a run of blows with nothing between them, the
## tired moment coming after the last.
var runs: Array[Array] = [[REACH]]
## The attack it's on.
var move: HollowMove = REACH
## The middle of the ground it fights on and how far that goes, or 0 for no end to it.
var ground: Vector3 = Vector3.ZERO
var ground_radius: float = 0.0
var _run: Array[HollowMove] = [REACH]
var _next_run: int = 0
# The run after this one, once this one has struck.
var _following_run: int = 0
# Seconds it has been making room.
var _backing: float = 0.0
## Whether this leap has landed on anyone yet.
var _landed: bool = false
## Whether this blow has met the water, and whether it has gone by you.
var _came_down: bool = false
var _went_by: bool = false
var _clips: AnimationPlayer
var _bones: Skeleton3D
var _bone_ids: PackedInt32Array = []
## Where every joint is now, where it was when the way it stands last changed, and how far it
## has come since.
var _joints: Array[Transform3D] = []
var _before: Array[Transform3D] = []
var _eased: float = 1.0
var _ease_seconds: float = EASE
var _showing: StringName = &""
var _exposed: float = 0.0
## Whether it has struck since it last chose what to do.
var _done: bool = false
## Seconds it has been coming apart without a fight, or less than nothing.
var _parting: float = -1.0
## How fast it comes apart. Below nothing, it draws together again.
var _parting_rate: float = 1.0
var _parts: Dictionary[String, Mesh] = {}
var _pieces: Array[MeshInstance3D] = []
var _mist: Mantle = Mantle.new()
# How much had been cut from it when last looked at, and how lately that was, from 1 to 0.
var _hurt: int = 0
var _flinch: float = 0.0
var _index: int = 0
var _gait: float = 0.0
var _walk: float = 0.0
## A clip it is being taken through by whoever is staging it, and the time into it, in seconds.
## Empty for none: then it moves itself.
var staged: StringName = &""
var staged_at: float = 0.0
## Where its face is, in its model's space: what a cut lands on.
var _face: Vector3 = Vector3.UP


@onready var _wake: CPUParticles3D = $Wake
@onready var _tap: AudioStreamPlayer3D = $Tap
@onready var _breath: AudioStreamPlayer3D = $Breath
@onready var _break: AudioStreamPlayer3D = $Break
@onready var _rush: AudioStreamPlayer3D = $Rush
@onready var _porcelain: AudioStreamPlayer3D = $Porcelain


func _ready() -> void:
	var source: Node = PARTS.instantiate()
	for part: Node in source.find_children("*", "MeshInstance3D", true, false):
		_parts[str(part.name)] = (part as MeshInstance3D).mesh
	source.free()
	_parts["Upper"] = Sinew.sculpt([0.2, 1.1, 1.18, 0.98, 0.82, 0.88, 0.7, 0.64, 0.26], 1.22, 0.58)
	_parts["Forearm"] = Sinew.sculpt([0.37, 0.84, 1.05, 0.91, 0.69, 0.53, 0.55, 0.62, 0.42], -1.3, 0.78)
	_parts["Palm"] = Sinew.sculpt([0.01, 0.46, 0.52, 0.76, 0.97, 1.02, 0.88, 0.01], 0.3, 0.07)
	_parts["Digit"] = Sinew.sculpt([0.72, 1.0, 0.85, 0.75, 0.82, 0.96, 0.64], 0.62, 0.19)
	_parts["Claw"] = Sinew.sculpt([0.85, 0.92, 0.67, 0.45, 0.02], 0.17, 0.32)
	add_child(_mist)
	_mist.prepare(_wake, _chips)
	_find_bones()
	_pose(0.0)
	super()
	# It hangs over you, so its strokes are kept small and back, off the player.
	stroke_pull = 0.1
	stroke_limit = 1.05
	stroke_fleck = Color("8f8b84")
	stroke_limit = lerpf(1.05, 0.78, drained)
	stroke_tone = Color.WHITE.lerp(Color(0.6, 0.64, 0.7), drained)
	_mist.drain(drained)
	cycle.opening_limit = opening_limit
	_use(_run[0])
	cycle.state_changed.connect(_cue)


## Where the middle of its mask hangs now, in the world.
func mask_at() -> Vector3:
	return _model.to_global(_face)


## A cut meets the mask, wherever it hangs, not the middle of the smoke. To
## one side of it, or up close the stroke would cover the player.
func strike_point(from: Vector3) -> Vector3:
	var mask: Vector3 = _model.to_global(_face)
	var away: Vector3 = Duellist.flat_direction(from, mask)
	return mask + away * 0.1 + away.cross(Vector3.UP) * 0.2 + Vector3.UP * 0.08


func take_strike(push: Vector3 = Vector3.ZERO, damage_done: int = 1,
		flips_lunging: bool = false) -> bool:
	# The smoke tears out behind the face that was cut, away from whoever cut it.
	# Only for a cut that counts: setting the amount clears the smoke already out.
	if cycle.is_open() or (flips_lunging and cycle.state == CrabCycle.State.ATTACK):
		var away: Vector3 = global_basis.inverse() * push.normalized()
		_chips.position = _face + away * 0.6 + Vector3.UP * 0.15
		_chips.direction = away + Vector3.UP * 0.6
		_chips.spread = 40.0
		_chips.amount = 9
		_chips.scale_amount_max = 0.7
		_chips.scale_amount_min = 0.45
	return super(push, damage_done, flips_lunging)


## Where the lock-on arrow hangs: over the face, wherever that goes.
func lock_point() -> Vector3:
	return _model.to_global(_face) + Vector3.UP * 0.6


func lock_sign() -> LockOn.Sign:
	if cycle.is_open():
		# A cut takes a moment to land, so the arrow goes before the chance does.
		return LockOn.Sign.STRIKE if exposed() > 0.5 else LockOn.Sign.WATCH
	if cycle.state in [CrabCycle.State.WINDUP, CrabCycle.State.ATTACK] \
			and move.must_be_dodged(_target_has_pan()):
		return LockOn.Sign.CLEAR if move.catches_a_sidestep() else LockOn.Sign.DODGE
	return LockOn.Sign.WATCH


## How plainly it can be cut, from 0 to 1. It goes just before it can't, never after.
func exposed() -> float:
	if not cycle.is_open():
		return 0.0
	if cycle.progress <= 0.0:
		return 1.0
	var left: float = cycle.time_in_state / cycle.progress - cycle.time_in_state
	return smoothstep(0.0, CLOSING, left)


## Starts its attacks again from the first of [param these].
func take_up(these: Array[Array]) -> void:
	runs = these
	_next_run = 0
	_choose_run()


# The next run of blows, but for any that would be no use or no fair: a leap with no
# [param room] for it, or a blow to back away from when you can't.
func _choose_run(room: bool = true) -> void:
	for tried: int in runs.size():
		var at: int = (_next_run + tried) % runs.size()
		var candidate: Array[HollowMove] = []
		candidate.assign(runs[at])
		if (candidate[0].least_distance <= 0.0 or room) and not (_is_cornered()
				and candidate.any(func(blow: HollowMove) -> bool:
					return blow.catches_a_sidestep() and blow.must_be_dodged(_target_has_pan()))):
			_following_run = (at + 1) % runs.size()
			_run = candidate
			break
	_backing = 0.0
	_done = false
	_use(_run[0])


func _use(next: HollowMove) -> void:
	move = next
	attack_reach = move.reach
	lunge_arc_degrees = move.arc_degrees
	cycle.blows = _run.size()
	cycle.windup_seconds = move.tell_seconds
	cycle.follow_seconds = move.follow_seconds
	cycle.commit_seconds = move.commit_seconds
	cycle.attack_seconds = move.attack_seconds
	cycle.opening_seconds = move.opening_seconds


# At home you have only your knife, and the arrow must never ask for what you don't have.
func _target_has_pan() -> bool:
	var target: Duellist = _find_duellist()
	return target != null and target.has_pan()


func _is_cornered() -> bool:
	var target: Duellist = _find_duellist()
	return ground_radius > 0.0 and target != null \
			and LockOn.flat_distance(target.position(), ground) > ground_radius - CORNER


# A leap lands on whatever it passes over, and what no pan can stop goes through one.
func _on_attacked() -> void:
	_landed = false
	_came_down = false
	_went_by = false
	drew_blood = false
	if move.leap <= 0.0:
		_land_blow()
		_go_by()


func _land_blow() -> void:
	var target: Duellist = _find_duellist()
	if target == null or not lunge_reaches(target.position()):
		return
	_landed = true
	match target.receive_hit(damage, global_position, not move.can_parry):
		Duellist.Hit.LANDED:
			_went_by = true
			drew_blood = true
			# Nothing more may come of the fight once you're down, so the water has it now.
			if target.is_down:
				_come_down(true)
		Duellist.Hit.PARRIED:
			_turn_aside()
			cycle.parry()
		Duellist.Hit.PARRIED_PERFECTLY:
			_turn_aside()
			cycle.parry(true)


# The pan has it: it neither goes by you nor meets the water.
func _turn_aside() -> void:
	_went_by = true
	_came_down = true


# A blow that came to nothing, as it passes you. Got out of the way of just in time, it is worth
# the same breath as the briarthorn's. A leap has gone by once it can no longer get you: you're
# within its reach but too far aside, or behind it, or it is [param spent] short of you.
func _go_by(spent: bool = false) -> void:
	var target: Duellist = _find_duellist()
	if _went_by or target == null or not (spent or cycle.state == CrabCycle.State.ATTACK):
		return
	var off: Vector3 = target.position() - global_position
	if move.leap > 0.0 and not _landed and not spent:
		var ahead: float = off.dot(-global_basis.z)
		var widest: float = move.reach * sin(deg_to_rad(minf(move.arc_degrees, 180.0)) * 0.5)
		var aside: bool = absf(off.dot(global_basis.x)) > widest
		if ahead > (move.reach if aside else 0.0):
			return
	_went_by = true
	if Vector2(off.x, off.z).length() < move.reach + NEAR_THING:
		target.slip_past()


# As it meets the water, or [param at_once].
func _come_down(at_once: bool = false) -> void:
	if _came_down or cycle.state != CrabCycle.State.ATTACK \
			or not (at_once or move.has_met_the_water(cycle.progress)):
		return
	_came_down = true
	came_down.emit(move, to_global(Vector3(move.impact_at.x, 0.0, -move.impact_at.y)))


func _cue(state: CrabCycle.State) -> void:
	if state == CrabCycle.State.WINDUP:
		if cycle.is_following_up():
			_use(_run[mini(_run.find(move) + 1, _run.size() - 1)])
		else:
			if _done:
				_choose_run()
		_breath.pitch_scale = 0.38 if move.can_parry else 0.27
		_breath.play()
	elif state == CrabCycle.State.ATTACK:
		_done = true
		_next_run = _following_run
		_rush.play()
	elif cycle.is_open():
		# The mask rings, once, as it comes within reach of a knife.
		_porcelain.position = _face
		_porcelain.volume_db = -14.0
		_porcelain.play()
	elif state == CrabCycle.State.DEAD:
		_break.play()


func _on_died() -> void:
	remove_from_group(GROUP)
	_wake.emitting = false
	_chips.amount = 32
	_chips.scale_amount_max = 1.0
	_chips.scale_amount_min = 1.0
	_chips.restart()
	_shape.set_deferred("disabled", true)
	died.emit()


func _lie_dead(delta: float) -> void:
	var before: float = _dead_for
	super(delta)
	if before < IMPACT and _dead_for >= IMPACT:
		_porcelain.position = REST
		_porcelain.volume_db = 0.0
		_porcelain.play()
	elif before < IMPACT + 0.26 and _dead_for >= IMPACT + 0.26:
		_porcelain.volume_db = -8.0
		_porcelain.play()
	if before < 2.36 and _dead_for >= 2.36:
		_chips.position = REST
		_chips.direction = Vector3.UP
		_chips.spread = 90.0
		_chips.amount = 18
		_chips.initial_velocity_min = 0.24
		_chips.initial_velocity_max = 0.78
		_chips.restart()


func _on_duellist_defeated() -> void:
	super()
	if not is_dead():
		unfolding = 0.0
		position = Vector3.ZERO


## Goes out like smoke, leaving nothing to strike or lock on to.
func vanish() -> void:
	present = false
	remove_from_group(GROUP)
	_shape.set_deferred("disabled", true)
	_wake.emitting = false
	_parting = maxf(_parting, 0.0)
	_parting_rate = 2.4
	_breath.play()
	cycle.disengage()


## Turns to [param spot] without moving any of itself: what was its back is now its front, which
## is where its head was already looking.
func face_with_its_head(spot: Vector3) -> void:
	var was: Transform3D = global_transform
	rotation.y = atan2(global_position.x - spot.x, global_position.z - spot.z)
	reset_physics_interpolation()
	var carried: Transform3D = global_transform.affine_inverse() * was
	for i: int in _joints.size():
		_joints[i] = carried * _joints[i]


## Draws together out of the dark at [param spot], unfolded and on its way.
func come_from(spot: Vector3) -> void:
	present = true
	global_position = spot
	velocity = Vector3.ZERO
	_skid = Vector3.ZERO
	reset_physics_interpolation()
	add_to_group(GROUP)
	_shape.set_deferred("disabled", false)
	_wake.emitting = true
	unfolding = REVEAL
	_choose_run()
	_parting = 2.2
	_parting_rate = -2.6
	show()


func _fight(delta: float) -> void:
	if not present:
		velocity = Vector3.ZERO
		return
	var target: Duellist = _find_duellist()
	if target == null:
		return
	var offset: Vector3 = target.position() - global_position
	offset.y = 0
	var distance: float = offset.length()
	if distance > notice_range:
		cycle.disengage()
		unfolding = move_toward(unfolding, 0.0, delta)
		return
	if cycle.state != CrabCycle.State.ATTACK and not cycle.is_committed() \
			and not cycle.is_open() and distance > 0.01:
		rotation.y = atan2(-offset.x, -offset.z)
	if unfolding < REVEAL:
		var before: float = unfolding
		unfolding = minf(REVEAL, unfolding + delta)
		for stamp: float in [2.5, 3.1]:
			if before < stamp and unfolding >= stamp:
				_tap.play()
		return
	if cycle.state == CrabCycle.State.IDLE and _done:
		_choose_run()
	if cycle.state == CrabCycle.State.IDLE and distance < move.least_distance:
		_backing += delta
		if _backing > WITHDRAW_SECONDS:
			_choose_run(false)
			return
		var away: Vector3 = -offset.normalized() if distance > 0.01 else global_basis.z
		velocity.x = away.x * WITHDRAW
		velocity.z = away.z * WITHDRAW
		return
	if cycle.state == CrabCycle.State.IDLE and distance > move.from_distance:
		var step: Vector3 = offset.normalized() * scuttle_speed
		velocity.x = step.x
		velocity.z = step.z
		return
	cycle.engage()
	if cycle.is_following_up() and not cycle.is_committed() and distance > move.from_distance:
		var follow: Vector3 = offset.normalized() * scuttle_speed
		velocity.x = follow.x
		velocity.z = follow.z
	if cycle.state == CrabCycle.State.ATTACK and move.leap > 0.0:
		# Whoever it lands on stops it.
		var spring: Vector3 = -global_basis.z * move.leap / move.attack_seconds \
				* (0.15 if _landed else 1.0)
		velocity.x = spring.x
		velocity.z = spring.z
		if not _landed:
			_land_blow()
		_go_by()
	var striking: bool = cycle.state == CrabCycle.State.ATTACK
	cycle.tick(delta)
	if striking and cycle.state in [CrabCycle.State.OPENING, CrabCycle.State.WINDUP]:
		_go_by(true)
	_come_down()
	if cycle.state == CrabCycle.State.WINDUP and not cycle.is_following_up() \
			and cycle.time_in_state < delta * 1.1 \
			and (distance > move.from_distance or distance < move.least_distance):
		cycle.disengage()


func _process(delta: float) -> void:
	_walk = move_toward(_walk, 1.0 if velocity.length() > 1.0 else 0.0, delta * 10)
	_gait += delta * 18.0 * _walk
	_pose(delta)
	_exposed = move_toward(_exposed, exposed(), delta * 9.0)
	_mist.expose(_exposed)
	_mist.gather(smoothstep(0.05, 0.5, cycle.progress) if cycle.state == CrabCycle.State.WINDUP else 0.0)
	_mist.crack(float(cycle.damage_taken) / maxf(1.0, cycle.health))
	if cycle.damage_taken > _hurt:
		_flinch = 1.0
	_hurt = cycle.damage_taken
	_mist.flinch(_flinch * _flinch)
	_flinch = move_toward(_flinch, 0.0, delta / SMOULDER)
	if is_dead():
		_mist.disperse(_dead_for, global_position.y)
	elif _parting >= 0.0:
		_parting += delta * _parting_rate
		_mist.disperse(maxf(_parting, 0.0), global_position.y)
		if not present and _parting > 3.3:
			hide()


## Comes apart into fog where it stands, without being beaten: something has
## called it off.
func come_apart(seconds: float = 3.3) -> void:
	_parting = 0.0
	_wake.emitting = false
	_breath.play()
	await get_tree().create_timer(seconds, false).timeout
	hide()


func _piece(kind: String, at: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY) -> void:
	if _index == _pieces.size():
		var part: MeshInstance3D = MeshInstance3D.new()
		part.mesh = _parts[kind]
		part.material_override = _mist.finish(kind)
		_model.add_child(part)
		_pieces.append(part)
	_pieces[_index].transform = Transform3D(axes.scaled_local(size), at)
	_index += 1


func _link(a: Vector3, b: Vector3, radius: float, kind: String = "Limb") -> void:
	var axis: Vector3 = b - a
	var orientation: Basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	_piece(kind, a.lerp(b, 0.5), Vector3(radius, axis.length() * 0.58, radius), orientation)


# Opens the Blender file's bones beside it: they're read, never drawn.
func _find_bones() -> void:
	var source: Node = MOVES.instantiate()
	add_child(source)
	_bones = source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_clips = source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_clips.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var names: Array[String] = TRUNK.duplicate()
	for side: String in ["L", "R"]:
		for limb: String in LIMBS:
			names.append("%s.%s" % [limb, side])
		for finger: int in 5:
			for joint: String in ["a", "b", "c", "d"]:
				names.append("f%d%s.%s" % [finger, joint, side])
	for bone: String in names:
		_bone_ids.append(_bones.find_bone(bone))
	_joints.resize(names.size())
	_joints.fill(Transform3D.IDENTITY)
	_before = _joints.duplicate()


static func _limb(side: float, which: int) -> int:
	return TRUNK.size() + (PER_SIDE if side > 0.0 else 0) + which


static func _finger(side: float, finger: int, joint: int) -> int:
	return _limb(side, LIMBS.size() + finger * 4 + joint)


# The clip for what it's doing, or none while it only stands, walks or dies.
func _clip_now() -> StringName:
	if staged != &"":
		return staged
	if unfolding < REVEAL or not present:
		return &""
	match cycle.state:
		CrabCycle.State.WINDUP, CrabCycle.State.ATTACK, CrabCycle.State.OPENING:
			return move.clip
		CrabCycle.State.STAGGERED:
			return &"Stagger"
		CrabCycle.State.FLIPPED:
			return &"Felled"
	return &""


func _pose(delta: float) -> void:
	var clip: StringName = _clip_now()
	if clip != _showing or (cycle.state == CrabCycle.State.WINDUP and cycle.time_in_state <= delta):
		_showing = clip
		_before = _joints.duplicate()
		_eased = 0.0
		_ease_seconds = EASE_HIT if clip in [&"Stagger", &"Felled"] else EASE
	_eased = move_toward(_eased, 1.0, delta / _ease_seconds) if delta > 0.0 else 1.0
	if clip == &"":
		_stand()
	else:
		var at: float = move.clip_time(cycle.state, cycle.progress)
		if staged != &"":
			at = staged_at
		elif clip != move.clip:
			at = cycle.progress * _clips.get_animation(clip).length
		_clips.play(clip)
		_clips.seek(at, true)
		for i: int in _joints.size():
			_joints[i] = _bones.get_bone_global_pose(_bone_ids[i])
	if _eased < 1.0:
		var share: float = smoothstep(0.0, 1.0, _eased)
		for i: int in _joints.size():
			_joints[i] = _before[i].interpolate_with(_joints[i], share)
	_draw_body()


# Where its joints are when no clip has them: folded, unfolding, stalking and falling.
func _stand() -> void:
	var bend: float = smoothstep(1.45, 3.25, unfolding)
	var tilt: float = smoothstep(0.72, 1.43, unfolding)
	var chest: Vector3 = Vector3(0, 1.42 - bend * 0.57, -0.35 * bend)
	chest.y += 0.026 * sin(_time * 3.0) + _walk * 0.065 * sin(_gait * 2.0)
	chest += thrown_chest
	var hip: Vector3 = Vector3(0, 0.8 - 0.35 * bend, bend * 0.19)
	if is_dead():
		var slump: float = smoothstep(0.28, 0.89, _dead_for)
		chest += Vector3(0.13, 0.18, 0.14) * smoothstep(0.0, 0.22, _dead_for)
		chest += Vector3(-0.28, -0.79, -0.1) * slump
		hip.y -= 0.28 * slump
	var head: Vector3 = chest + Vector3(0, 0.22 - 0.14 * bend, -0.17 - 0.19 * bend)
	var roll: float = tilt * 0.68 - bend * 0.30
	roll += 0.14 * (smoothstep(1.91, 1.99, unfolding) - smoothstep(2.45, 2.85, unfolding))
	var face: Basis = Basis(Vector3.UP, mask_yaw + thrown_head.x) * Basis(Vector3.BACK, thrown_head.z) \
			* Basis(Vector3.RIGHT, thrown_head.y) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, 0.08)
	if stare > 0.0:
		var line: Vector3 = _model.to_local(stare_at) - head
		if line.length() > 0.01:
			var look: Basis = Basis.looking_at(line.normalized()) \
					* Basis(Vector3.BACK, thrown_head.z * 0.3)
			face = face.orthonormalized().slerp(look.orthonormalized(), stare)
	_joints[HIP] = Transform3D(Basis.IDENTITY, hip)
	_joints[CHEST] = Transform3D(Basis.IDENTITY, chest)
	_joints[HEAD] = Transform3D(face, head)
	for side: float in [-1.0, 1.0]:
		var wave: float = sin(_gait) * side * _walk
		var ankle: Vector3 = Vector3(side * (0.075 + bend * 0.19), 0.075, 0.13 * bend)
		ankle += Vector3(0, maxf(0, -wave) * 0.15, wave * 0.23) + thrown_feet[int(side > 0.0)]
		var knee: Vector3 = ankle.lerp(hip, 0.51) \
				+ Vector3(side * (0.065 + bend * 0.11), 0, -0.13 - bend * 0.2)
		knee += thrown_knees[int(side > 0.0)]
		_joints[_limb(side, THIGH)] = Transform3D(Basis.IDENTITY, hip)
		_joints[_limb(side, SHIN)] = Transform3D(Basis.IDENTITY, knee)
		_joints[_limb(side, FOOT)] = Transform3D(
				Basis(Quaternion(Vector3.UP, Vector3(0, -0.03, -0.21).normalized())), ankle)
		_stand_arm(side, chest, wave)


func _falling_mask(attached: Transform3D) -> Transform3D:
	# Hold the gaze for a beat after the shoulders give way, then fall face up.
	var release: float = smoothstep(0.16, 0.55, _dead_for)
	var fall: float = clampf((_dead_for - 0.58) / (IMPACT - 0.58), 0.0, 1.0)
	var bounce: float = clampf((_dead_for - IMPACT) / 0.26, 0.0, 1.0)
	var lift: float = 4.0 * bounce * (1.0 - bounce)
	var pos: Vector3 = Vector3(0.16, 1.14, -0.91).lerp(REST, fall)
	pos.y = lerpf(1.14, REST.y, fall * fall) + 0.083 * lift
	pos.x -= 0.06 * (1.0 - bounce)
	var pitch: float = PI * 0.5 * smoothstep(0.1, 1.0, fall) - 0.23 * lift
	var rot: Basis = Basis(Vector3.UP, -0.52 * fall) * Basis(Vector3.RIGHT, pitch)
	rot = rot * Basis(Vector3.BACK, 0.28 + 0.65 * fall)
	return attached.interpolate_with(Transform3D(rot, pos), release)


func _stand_arm(side: float, chest: Vector3, wave: float) -> void:
	var t: float = unfolding - (0.6 if side < 0 else 0.0)
	var spread: float = 0.21 * smoothstep(1.59, 1.94, t) + 0.79 * smoothstep(2.13, 2.5, t)
	var swing: float = sin(PI * spread)
	var shoulder: Vector3 = chest + Vector3(side * (0.115 + 0.105 * spread), 0.0, 0.04)
	var folded: Vector3 = chest + Vector3(side * 0.11, -0.04, 0.46)
	if side > 0.0:
		folded = folded.lerp(chest + Vector3(0.42, -0.45, -0.73 - 0.18 * knock), hand_raised)
	var planted: Vector3 = Vector3(side * (1.09 + side * 0.088), 0.18,
			-0.83 - side * 0.21)
	planted += Vector3(0, maxf(0, wave) * 0.29, -side * cos(_gait) * _walk * 0.32)
	var wrist: Vector3 = folded.lerp(planted, spread) + Vector3(side * swing * 0.6, swing * 0.60, 0)
	var give: float = smoothstep(0.12, 0.65, _dead_for - (0.12 if side < 0 else 0.0))
	wrist += Vector3(side * 0.39, -0.025, 0.31) * give + thrown_hands[int(side > 0.0)] * (1.0 - spread)
	wrist.y += 0.075 * sin(PI * give)
	# Two equal bones. Swing the elbow around the shoulder/wrist axis as the hand opens.
	var axis: Vector3 = (wrist - shoulder).normalized()
	var pole: Vector3 = Vector3(side * (0.04 + swing * 1.8 + spread * 0.37),
			-1 + 2.65 * spread, 0.25 - spread * 0.85)
	var reach: float = lerpf(0.82, 1.32, spread)
	var height: float = sqrt(maxf(0, reach ** 2 - shoulder.distance_squared_to(wrist) * 0.25))
	var elbow: Vector3 = shoulder.lerp(wrist, 0.5) + pole.slide(axis).normalized() * height
	# Unwind the elbow first. The wrist hangs for a beat before snapping down.
	var hitch: float = smoothstep(1.62, 1.91, t) - smoothstep(1.95, 2.33, t)
	elbow.y += hitch * 0.38
	elbow.x += side * 0.26 * hitch
	elbow = elbow.lerp(Vector3(side * 0.92, 0.15, 0.19), give)
	var uncurl: float = smoothstep(2.15, 2.49, t)
	var flex: float = 0.68 * sin(PI * give)
	var angle: float = 1.89 * uncurl + 0.59 * flex + 2.65 * swing * (1.0 - uncurl)
	angle += 1.2 * hitch
	var forward: Vector3 = Vector3(0, cos(angle), -sin(angle))
	var up: Vector3 = Vector3(0, sin(angle), cos(angle))
	var palm: Vector3 = wrist + forward * 0.208
	_joints[_limb(side, UPPER)] = Transform3D(Basis.IDENTITY, shoulder)
	_joints[_limb(side, FORE)] = Transform3D(Basis.IDENTITY, elbow)
	_joints[_limb(side, HAND)] = Transform3D(Basis(Vector3.RIGHT, -angle), wrist)
	for i: int in 5:
		var fan: float = float(i - 2)
		var across: Vector3 = Vector3.RIGHT * side
		var root: Vector3 = palm + across * fan * 0.065 - forward * fan * fan * 0.019
		var length_factor: float = 1.0 - 0.069 * fan * fan
		var ray: Vector3 = forward.rotated(up, -side * fan * (0.16 + 0.29 * uncurl))
		# Offset the contact times from little finger to thumb, keeping the tips planted.
		var lag: float = 0.041 * (4 - i)
		var land: float = smoothstep(2.31 + lag, 2.50 + lag, t)
		var curl: float = 1.0 - land + flex * 0.48
		var hook: float = (1.0 - uncurl) * 1.45 + flex * 0.86
		var twitch: float = maxf(0.0, sin(6.2 * _time + 1.4 * i + side))
		var arch: float = 0.076 + 0.036 * pow(twitch, 9.0) + 0.108 * curl
		var knuckle: Vector3 = root + ray * 0.165 * length_factor + up * arch
		var crooked: Vector3 = ray.rotated(across, -side * hook)
		var joint: Vector3 = knuckle + crooked * 0.158 * length_factor - up * 0.044
		var pad: Vector3 = joint + crooked.rotated(across, -side * hook) * 0.126 * length_factor - up * 0.072
		joint.y = maxf(0.046, joint.y)
		pad.y = maxf(0.029, pad.y)
		var grounded: float = land * (1.0 - smoothstep(0.185, 0.30, wrist.y))
		joint.y = lerpf(joint.y, 0.088 + 0.013 * length_factor, grounded)
		pad.y = lerpf(pad.y, 0.026, grounded)
		var claw: Vector3 = Vector3(ray.x, maxf(ray.y, -0.24), ray.z).normalized()
		var places: Array[Vector3] = [root, knuckle, joint, pad]
		for j: int in 4:
			_joints[_finger(side, i, j)] = Transform3D(
					Basis(Quaternion(Vector3.UP, claw)) if j == 3 else Basis.IDENTITY, places[j])


# Draws it from its joints, whoever put them there.
func _draw_body() -> void:
	_index = 0
	var hip: Vector3 = _joints[HIP].origin
	var chest: Vector3 = _joints[CHEST].origin
	var head: Vector3 = _joints[HEAD].origin
	var face: Basis = _joints[HEAD].basis.orthonormalized()
	# Thrown back at the instant of contact, so the freeze holds it there.
	var jolt: float = smoothstep(0.0, FLINCH, _flinch_left)
	var shove: Vector3 = Vector3(0.09, 0.05, 0.27) * jolt
	chest += shove
	head += shove
	face = Basis(Vector3.UP, 0.38 * jolt) * face * Basis(Vector3.BACK, 0.46 * jolt)
	var bend: float = smoothstep(1.45, 3.25, unfolding)
	_link(hip, chest, 0.31, "Mantle")
	_wake.position = chest
	_mist.wrap(head, chest, hip, bend, _time)
	_mist.transform = _model.transform
	_piece("Mantle", head, Vector3(0.37, 0.425, 0.36), face)
	for i: int in 11:
		var angle: float = TAU * i / 11.0
		var fan: Vector3 = Vector3(cos(angle), sin(angle), 0)
		var curl: Vector3 = fan.rotated(Vector3.BACK, 0.48 + sin(_time * 2 + i) * 0.16)
		_link(head + fan * 0.29, head + curl * 0.41 + Vector3.BACK * 0.32, 0.074, "Ridge")
	var mask: Transform3D = Transform3D(face, head - face.z * 0.39)
	_face = mask.origin
	if is_dead():
		mask = _falling_mask(mask)
	for kind: String in ["Mask", "Depth"]:
		_piece(kind, mask.origin, Vector3.ONE * 1.08, mask.basis)
	for side: float in [-1.0, 1.0]:
		var knee: Vector3 = _joints[_limb(side, SHIN)].origin
		var foot: Transform3D = _joints[_limb(side, FOOT)]
		_mist.coil(side, 0, hip, knee)
		_mist.coil(side, 1, knee, foot.origin)
		_link(hip, knee, 0.098)
		_link(knee, foot.origin, 0.058)
		_link(foot.origin, foot.origin + foot.basis.y.normalized() * 0.212, 0.063)
		if not arms_hidden:
			_draw_arm(side, shove)


func _draw_arm(side: float, shove: Vector3) -> void:
	var shoulder: Vector3 = _joints[_limb(side, UPPER)].origin + shove
	var elbow: Vector3 = _joints[_limb(side, FORE)].origin + shove * 0.4
	var hand: Transform3D = _joints[_limb(side, HAND)]
	var axes: Basis = hand.basis.orthonormalized()
	var out: float = smoothstep(0.0, 1.0, arms_out)
	var drawn: Callable = func(at: Vector3) -> Vector3: return shoulder.lerp(at, out)
	var wrist: Vector3 = drawn.call(hand.origin)
	elbow = drawn.call(elbow)
	var palm: Vector3 = drawn.call(hand.origin + axes.y * 0.208)
	_mist.coil(side, 2, shoulder, elbow)
	_mist.coil(side, 3, elbow, wrist)
	_mist.coil(side, 4, wrist.lerp(elbow, 0.14), palm + axes.y * 0.17)
	_span("Upper", shoulder, elbow, 0.136)
	_span("Forearm", elbow, wrist, 0.127)
	_piece("Limb", elbow, Vector3(0.102, 0.114, 0.094))
	_piece("Palm", wrist.lerp(palm, 0.58), Vector3(0.156, 0.154, 0.078), axes)
	# Fingers press on the water, and go under it only with the whole weight behind them.
	var under: float = -0.3 if _showing == &"Slam" else 0.026
	for i: int in 5:
		var root: Vector3 = _joints[_finger(side, i, 0)].origin
		var knuckle: Vector3 = _joints[_finger(side, i, 1)].origin
		var joint: Vector3 = _joints[_finger(side, i, 2)].origin
		var last: Transform3D = _joints[_finger(side, i, 3)]
		var pad: Vector3 = last.origin
		var claw: Vector3 = pad + last.basis.y.normalized() * TIP
		var tendon: Vector3 = hand.origin + axes.x * side * float(i - 2) * 0.023 + axes.z * 0.053
		root = drawn.call(root)
		knuckle = drawn.call(knuckle)
		joint = drawn.call(joint)
		pad = drawn.call(pad)
		claw = drawn.call(claw)
		tendon = drawn.call(tendon)
		knuckle.y = maxf(knuckle.y, under + 0.04)
		joint.y = maxf(joint.y, under + 0.02)
		pad.y = maxf(pad.y, under)
		claw.y = maxf(claw.y, under - 0.012)
		_span("Digit", tendon, root + axes.z * 0.028, 0.028)
		_span("Digit", root, knuckle, 0.047)
		_span("Digit", knuckle, joint, 0.037)
		_span("Digit", joint, pad, 0.029)
		_piece("Phalanx", knuckle, Vector3.ONE * 0.043)
		_piece("Phalanx", joint, Vector3.ONE * 0.032)
		_span("Claw", pad, claw, 0.023)


func _span(kind: String, a: Vector3, b: Vector3, radius: float) -> void:
	var axis: Vector3 = b - a
	var basis_along: Basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	_piece(kind, a.lerp(b, 0.5), Vector3(radius, axis.length() * 0.5, radius), basis_along)


## Where a blow that no pan can stop is about to land, for the water to shiver there: its middle
## and the way it lies, half its width and length (a lane), and how far it has gathered. A ring
## has no length. Nothing gathered, nothing to show.
func mark() -> Dictionary[StringName, Variant]:
	var showing: bool = present and not move.can_parry and cycle.state == CrabCycle.State.WINDUP
	var way: Vector3 = -global_basis.z
	var half: Vector2 = Vector2(move.reach, 0.0)
	var middle: Vector3 = global_position
	if move.leap > 0.0:
		half = Vector2(1.1, (move.leap + move.reach) * 0.5)
		middle += way * half.y
	return {&"mark": Vector4(middle.x, middle.z, way.x, way.z), &"mark_half": half,
			&"gathered": cycle.progress if showing else 0.0}


# It goes on two long bare feet, not a crab's points.
func _give_traces() -> void:
	Traces.give(self, GroundPrints.Shape.SOLE, 0.75, 2.1, 1.1)
