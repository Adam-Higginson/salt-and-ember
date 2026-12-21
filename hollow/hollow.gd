extends Crab
## Isolated duel prototype. Borrow the existing lock, damage and parry contract.
## Stay idle through the reveal, then close distance before starting the tell.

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
	var spread: float = smoothstep(1.87, 2.5, t)
	var swing: float = sin(PI * spread)
	var shoulder: Vector3 = chest + Vector3(side * (0.115 + 0.105 * spread), 0.0, 0.04)
	var folded: Vector3 = chest + Vector3(side * 0.11, -0.04, 0.46)
	var planted: Vector3 = Vector3(side * (1.09 + side * 0.088), 0.166,
			-0.83 - side * 0.21 - thrust * 0.46)
	planted += Vector3(0, maxf(0, wave) * 0.29, -side * cos(_gait) * _walk * 0.32)
	planted.y += _pull * (0.65 if side > 0 else 0.0)
	var wrist: Vector3 = folded.lerp(planted, spread) + Vector3(side * swing * 0.6, swing * 0.42, 0)
	# Two equal bones. Swing the elbow around the shoulder/wrist axis as the hand opens.
	var axis: Vector3 = (wrist - shoulder).normalized()
	var pole: Vector3 = Vector3(side * (0.04 + swing * 1.8 + spread * 0.37),
			-1 + 2.65 * spread, 0.25 - spread * 0.85)
	var reach: float = lerpf(0.82, 1.32, spread)
	var height: float = sqrt(maxf(0, reach ** 2 - shoulder.distance_squared_to(wrist) * 0.25))
	var elbow: Vector3 = shoulder.lerp(wrist, 0.5) + pole.slide(axis).normalized() * height
	_mist.coil(side, 2, shoulder, elbow)
	_mist.coil(side, 3, elbow, wrist)
	_link(shoulder, elbow, 0.117)
	_link(elbow, wrist, 0.085)
	var tendon: Vector3 = elbow.lerp(wrist, 0.58) + Vector3(side * 0.047, 0, -0.036)
	_link(elbow, tendon, 0.069)
	_link(tendon, wrist, 0.043)
	_piece("Limb", elbow, Vector3.ONE * 0.099)
	var direction: Vector3 = Vector3(0, cos(spread * 1.88), -sin(spread * 1.88))
	var palm: Vector3 = wrist + direction * 0.19
	_link(wrist, palm, 0.119)
	_piece("Phalanx", palm, Vector3(0.134, 0.069, 0.105))
	for i: int in 5:
		var fan: float = (i - 2) * side
		var tip: Vector3 = palm + Vector3.RIGHT * fan * 0.044
		var mid: Vector3 = tip + direction * (0.24 - absf(fan) * 0.037)
		mid.y += 0.049 * spread
		mid.x += fan * (0.02 + spread * 0.062)
		var end: Vector3 = mid + Vector3(fan * 0.04, 0.08 - spread * 0.17, -0.128)
		end.y = maxf(0.021, end.y)
		_piece("Phalanx", mid, Vector3.ONE * 0.037)
		_link(tip, mid, 0.036, "Phalanx")
		_link(mid, end, 0.029, "Phalanx")
		var nail: Vector3 = end + Vector3(fan * 0.015, -0.012, -0.069)
		_link(end, nail, 0.016, "Phalanx")
