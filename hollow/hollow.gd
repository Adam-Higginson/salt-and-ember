extends Crab
## Isolated duel prototype. Borrow the existing lock, damage and parry contract.
## Stay idle through the reveal, then close distance before starting the tell.

const Sinew = preload("res://hollow/sinew.gd")
const Mantle = preload("res://hollow/mantle.gd")
const PARTS: PackedScene = preload("res://hollow/hollow.glb")
const REVEAL: float = 3.9

var unfolding: float = 0.0
var _parts: Dictionary[String, Mesh] = {}
var _pieces: Array[MeshInstance3D] = []
var _mist: Mantle = Mantle.new()
var _index: int = 0
var _gait: float = 0.0
var _walk: float = 0.0
var _sag: float = 0.0
var _pull: float = 0.0


@onready var _wake: CPUParticles3D = $Wake
@onready var _tap: AudioStreamPlayer3D = $Tap
@onready var _breath: AudioStreamPlayer3D = $Breath
@onready var _break: AudioStreamPlayer3D = $Break
@onready var _rush: AudioStreamPlayer3D = $Rush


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
	_level_label.hide()
	cycle.state_changed.connect(_cue)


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
	_chips.restart()
	_shape.set_deferred("disabled", true)
	died.emit()


func _on_duellist_defeated(lost: Array[ItemInstance]) -> void:
	super(lost)
	if not is_dead():
		unfolding = 0.0
		position = Vector3.ZERO


func _fight(delta: float) -> void:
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
	cycle.tick(delta)
	if cycle.state == CrabCycle.State.WINDUP and cycle.time_in_state < delta * 1.1 \
			and distance > attack_reach * 0.8:
		cycle.disengage()


func _process(delta: float) -> void:
	_walk = move_toward(_walk, 1.0 if velocity.length() > 1.0 else 0.0, delta * 10)
	_gait += delta * 18.0 * _walk
	_sag = move_toward(_sag, 1.0 if cycle.is_open() else 0.0, delta * 6)
	_pull = move_toward(_pull, cycle.progress if cycle.state == CrabCycle.State.WINDUP else 0.0,
			delta * 8)
	_pose()
	_show_flash(_flash_left > 0.0)
	if is_dead():
		_model.scale = Vector3.ONE * maxf(0.001, 1.0 - sunk_amount())
		_model.position.y = sunk_amount() * 0.58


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
	var thrust: float = extension(cycle.state, cycle.progress, windup_seconds, commit_seconds)
	var lift: float = _pull * 0.31 - _sag * 0.32 - thrust * 0.21
	var chest: Vector3 = Vector3(0, 1.42 - bend * 0.57 + lift, -0.35 * bend - thrust * 0.45)
	chest.y += 0.026 * sin(_time * 3.0) + _walk * 0.065 * sin(_gait * 2.0)
	chest.z += _pull * 0.21 + _flinch_left
	var hip: Vector3 = Vector3(0, 0.8 - 0.35 * bend, bend * 0.19)
	_link(hip, chest, 0.31, "Mantle")
	_wake.position = chest
	var head: Vector3 = chest + Vector3(0, 0.22 - 0.14 * bend, -0.17 - 0.19 * bend)
	_mist.wrap(head, chest, hip, bend, _time)
	_mist.transform = _model.transform
	var roll: float = tilt * 0.68 - bend * 0.30 + 0.65 * _sag + 0.42 * flipped_amount()
	roll += 0.14 * (smoothstep(1.91, 1.99, unfolding) - smoothstep(2.45, 2.85, unfolding))
	var face: Basis = Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, 0.08 + _pull * 0.23)
	_piece("Mantle", head, Vector3(0.37, 0.425, 0.36), face)
	for i: int in 11:
		var angle: float = TAU * i / 11.0
		var fan: Vector3 = Vector3(cos(angle), sin(angle), 0)
		var curl: Vector3 = fan.rotated(Vector3.BACK, 0.48 + sin(_time * 2 + i) * 0.16)
		_link(head + fan * 0.29, head + curl * 0.41 + Vector3.BACK * 0.32, 0.074, "Ridge")
	for kind: String in ["Mask", "Depth"]:
		_piece(kind, head - face.z * 0.39, Vector3.ONE * 1.08, face)
	for side: float in [-1.0, 1.0]:
		var wave: float = sin(_gait) * side * _walk
		var ankle: Vector3 = Vector3(side * (0.075 + bend * 0.19), 0.075, 0.13 * bend)
		ankle += Vector3(0, maxf(0, -wave) * 0.15, wave * 0.23)
		var knee: Vector3 = ankle.lerp(hip, 0.51) + Vector3(side * (0.065 + bend * 0.11), 0, -0.13 - bend * 0.2)
		_mist.coil(side, 0, hip, knee)
		_mist.coil(side, 1, knee, ankle)
		_link(hip, knee, 0.098)
		_link(knee, ankle, 0.058)
		_link(ankle, ankle + Vector3(0, -0.03, -0.21), 0.063)
		_arm(side, chest, wave, thrust)


func _arm(side: float, chest: Vector3, wave: float, thrust: float) -> void:
	var t: float = unfolding - (0.6 if side < 0 else 0.0)
	var spread: float = 0.21 * smoothstep(1.59, 1.94, t) + 0.79 * smoothstep(2.13, 2.5, t)
	var swing: float = sin(PI * spread)
	var shoulder: Vector3 = chest + Vector3(side * (0.115 + 0.105 * spread), 0.0, 0.04)
	var folded: Vector3 = chest + Vector3(side * 0.11, -0.04, 0.46)
	var planted: Vector3 = Vector3(side * (1.09 + side * 0.088), 0.18,
			-0.83 - side * 0.21 - thrust * 0.46)
	planted += Vector3(0, maxf(0, wave) * 0.29, -side * cos(_gait) * _walk * 0.32)
	planted.y += _pull * (0.65 if side > 0 else 0.0)
	var wrist: Vector3 = folded.lerp(planted, spread) + Vector3(side * swing * 0.6, swing * 0.60, 0)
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
	_mist.coil(side, 2, shoulder, elbow)
	_mist.coil(side, 3, elbow, wrist)
	_span("Upper", shoulder, elbow, 0.136)
	_span("Forearm", elbow, wrist, 0.127)
	_piece("Limb", elbow, Vector3(0.102, 0.114, 0.094))

	var uncurl: float = smoothstep(2.15, 2.49, t)
	var flex: float = smoothstep(0.15, 0.88, _pull) if side > 0.0 else 0.0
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
