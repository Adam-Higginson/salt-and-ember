extends Crab
## Isolated duel prototype. Borrow the existing lock, damage and parry contract.
## Stay idle through the reveal, then close distance before starting the tell.

const Sinew = preload("res://hollow/sinew.gd")
const Mantle = preload("res://hollow/mantle.gd")
const PARTS: PackedScene = preload("res://hollow/hollow.glb")
const REVEAL: float = 3.9
const IMPACT: float = 1.04
## How long a cut throws it back, in seconds.
const FLINCH: float = 0.2
const REST: Vector3 = Vector3(0.69, 0.145, -0.72)

var unfolding: float = 0.0
## The mask turns before the shoulders follow. The arm stays raised at the door.
var mask_yaw: float = 0.0
var hand_raised: float = 0.0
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
## Seconds it has been coming apart without a fight, or less than nothing.
var _parting: float = -1.0
## How fast it comes apart. Below nothing, it draws together again.
var _parting_rate: float = 1.0
var _parts: Dictionary[String, Mesh] = {}
var _pieces: Array[MeshInstance3D] = []
var _mist: Mantle = Mantle.new()
var _index: int = 0
var _gait: float = 0.0
var _walk: float = 0.0
var _sag: float = 0.0
var _pull: float = 0.0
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
	_pose()
	super()
	# It hangs over you, so its strokes are kept small and back, off the player.
	stroke_pull = 0.1
	stroke_limit = 1.05
	stroke_fleck = Color("8f8b84")
	stroke_limit = lerpf(1.05, 0.78, drained)
	stroke_tone = Color.WHITE.lerp(Color(0.6, 0.64, 0.7), drained)
	_mist.drain(drained)
	cycle.opening_limit = opening_limit
	cycle.state_changed.connect(_cue)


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


func _cue(state: CrabCycle.State) -> void:
	if state == CrabCycle.State.WINDUP:
		_breath.play()
	elif state == CrabCycle.State.ATTACK:
		_rush.play()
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


func _on_duellist_defeated(lost: Array[ItemInstance]) -> void:
	super(lost)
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
	if cycle.state == CrabCycle.State.IDLE and distance > attack_reach * 0.8:
		var step: Vector3 = offset.normalized() * scuttle_speed
		velocity.x = step.x
		velocity.z = step.z
		return
	cycle.engage()
	if cycle.is_following_up() and not cycle.is_committed() and distance > attack_reach * 0.8:
		var follow: Vector3 = offset.normalized() * scuttle_speed
		velocity.x = follow.x
		velocity.z = follow.z
	cycle.tick(delta)
	if cycle.state == CrabCycle.State.WINDUP and not cycle.is_following_up() \
			and cycle.time_in_state < delta * 1.1 \
			and distance > attack_reach * 0.8:
		cycle.disengage()


func _process(delta: float) -> void:
	_walk = move_toward(_walk, 1.0 if velocity.length() > 1.0 else 0.0, delta * 10)
	_gait += delta * 18.0 * _walk
	_sag = move_toward(_sag, 1.0 if cycle.is_open() else 0.0, delta * 6)
	_pull = move_toward(_pull, cycle.progress if cycle.state == CrabCycle.State.WINDUP else 0.0,
			delta * 8)
	_pose()
	_mist.crack(float(cycle.damage_taken) / maxf(1.0, cycle.health))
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


func _pose() -> void:
	_index = 0
	var bend: float = smoothstep(1.45, 3.25, unfolding)
	var tilt: float = smoothstep(0.72, 1.43, unfolding)
	var thrust: float = extension(cycle.state, cycle.progress, cycle.tell_seconds(),
			commit_seconds)
	var lift: float = _pull * 0.31 - _sag * 0.32 - thrust * 0.21
	var chest: Vector3 = Vector3(0, 1.42 - bend * 0.57 + lift, -0.35 * bend - thrust * 0.45)
	chest.y += 0.026 * sin(_time * 3.0) + _walk * 0.065 * sin(_gait * 2.0)
	# Thrown back at the instant of contact, so the freeze holds it there.
	var jolt: float = smoothstep(0.0, FLINCH, _flinch_left)
	chest += Vector3(0.09, 0.05, 0.27) * jolt
	chest.z += _pull * 0.21
	chest += thrown_chest
	var hip: Vector3 = Vector3(0, 0.8 - 0.35 * bend, bend * 0.19)
	if is_dead():
		var slump: float = smoothstep(0.28, 0.89, _dead_for)
		chest += Vector3(0.13, 0.18, 0.14) * smoothstep(0.0, 0.22, _dead_for)
		chest += Vector3(-0.28, -0.79, -0.1) * slump
		hip.y -= 0.28 * slump
	_link(hip, chest, 0.31, "Mantle")
	_wake.position = chest
	var head: Vector3 = chest + Vector3(0, 0.22 - 0.14 * bend, -0.17 - 0.19 * bend)
	_mist.wrap(head, chest, hip, bend, _time)
	_mist.transform = _model.transform
	var roll: float = tilt * 0.68 - bend * 0.30 + 0.65 * _sag + 0.42 * flipped_amount()
	roll += 0.14 * (smoothstep(1.91, 1.99, unfolding) - smoothstep(2.45, 2.85, unfolding))
	roll += 0.46 * jolt
	var face: Basis = Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, 0.08 + _pull * 0.23)
	face = Basis(Vector3.UP, mask_yaw + thrown_head.x + 0.38 * jolt) * Basis(Vector3.BACK, thrown_head.z) \
			* Basis(Vector3.RIGHT, thrown_head.y) * face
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
		var wave: float = sin(_gait) * side * _walk
		var ankle: Vector3 = Vector3(side * (0.075 + bend * 0.19), 0.075, 0.13 * bend)
		ankle += Vector3(0, maxf(0, -wave) * 0.15, wave * 0.23) + thrown_feet[int(side > 0.0)]
		var knee: Vector3 = ankle.lerp(hip, 0.51) + Vector3(side * (0.065 + bend * 0.11), 0, -0.13 - bend * 0.2)
		knee += thrown_knees[int(side > 0.0)]
		_mist.coil(side, 0, hip, knee)
		_mist.coil(side, 1, knee, ankle)
		_link(hip, knee, 0.098)
		_link(knee, ankle, 0.058)
		_link(ankle, ankle + Vector3(0, -0.03, -0.21), 0.063)
		_arm(side, chest, wave, thrust)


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


func _arm(side: float, chest: Vector3, wave: float, thrust: float) -> void:
	var t: float = unfolding - (0.6 if side < 0 else 0.0)
	var spread: float = 0.21 * smoothstep(1.59, 1.94, t) + 0.79 * smoothstep(2.13, 2.5, t)
	var swing: float = sin(PI * spread)
	var shoulder: Vector3 = chest + Vector3(side * (0.115 + 0.105 * spread), 0.0, 0.04)
	var folded: Vector3 = chest + Vector3(side * 0.11, -0.04, 0.46)
	if side > 0.0:
		folded = folded.lerp(chest + Vector3(0.42, -0.45, -0.73 - 0.18 * knock), hand_raised)
	var planted: Vector3 = Vector3(side * (1.09 + side * 0.088), 0.18,
			-0.83 - side * 0.21 - thrust * 0.46)
	planted += Vector3(0, maxf(0, wave) * 0.29, -side * cos(_gait) * _walk * 0.32)
	planted.y += _pull * (0.65 if side > 0 else 0.0)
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
	var quake: float = sin(_time * 37.0 + side) * pow(_pull, 3.0)
	elbow.y += hitch * 0.38 + 0.046 * quake
	elbow.x += side * (0.26 * hitch + 0.034 * quake)
	elbow = elbow.lerp(Vector3(side * 0.92, 0.15, 0.19), give)
	_mist.coil(side, 2, shoulder, elbow)
	_mist.coil(side, 3, elbow, wrist)
	_span("Upper", shoulder, elbow, 0.136)
	_span("Forearm", elbow, wrist, 0.127)
	_piece("Limb", elbow, Vector3(0.102, 0.114, 0.094))

	var uncurl: float = smoothstep(2.15, 2.49, t)
	var flex: float = smoothstep(0.15, 0.88, _pull) if side > 0.0 else 0.0
	flex += 0.68 * sin(PI * give)
	var angle: float = 1.89 * uncurl + 0.59 * flex + 2.65 * swing * (1.0 - uncurl)
	angle += 1.2 * hitch
	var forward: Vector3 = Vector3(0, cos(angle), -sin(angle))
	var up: Vector3 = Vector3(0, sin(angle), cos(angle))
	var palm: Vector3 = wrist + forward * 0.208
	_mist.coil(side, 4, wrist.lerp(elbow, 0.14), palm + forward * 0.17)
	_piece("Palm", wrist.lerp(palm, 0.58), Vector3(0.156, 0.154, 0.078),
			Basis(Vector3.RIGHT, -angle))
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
		var tendon: Vector3 = wrist + across * fan * 0.023 + up * 0.053
		_span("Digit", tendon, root + up * 0.028, 0.028)
		_span("Digit", root, knuckle, 0.047)
		_span("Digit", knuckle, joint, 0.037)
		_span("Digit", joint, pad, 0.029)
		_piece("Phalanx", knuckle, Vector3.ONE * 0.043)
		_piece("Phalanx", joint, Vector3.ONE * 0.032)
		_span("Claw", pad, pad + Vector3(ray.x, maxf(ray.y, -0.24), ray.z) * 0.063, 0.023)


func _span(kind: String, a: Vector3, b: Vector3, radius: float) -> void:
	var axis: Vector3 = b - a
	var basis_along: Basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	_piece(kind, a.lerp(b, 0.5), Vector3(radius, axis.length() * 0.5, radius), basis_along)
