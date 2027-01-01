extends HungryCrab
## Test-beach guard. The shared senses decide what it knows. Only a visible
## target can start a swing. Once committed, even a miss must play out.

const RockclawSounds = preload("res://scripts/combat/rockclaw_sounds.gd")
const ART: String = "res://assets/third_party/rockclaw/rockclaw.glb"
## The threat and the fall onto its back, made again with its weight in them (#1180).
const FALLS: String = "res://assets/third_party/rockclaw/falls.glb"
const CIRCLE_SECONDS: float = 0.68
const CIRCLE_SPEED: float = 0.92
const MODEL_SIZE: float = 0.34

## Extra warning on the first slam of each encounter, including time to sidestep.
@export_range(0.0, 1.5) var first_slam_delay: float = 0.6

var _circle: float = 0.0
var _side: float = 1.0
var _misses: int = 0
var _body: Node3D
var _player: AnimationPlayer
var _clip: StringName
var _patrol: float = 0.0
var _swing: float = 0.0


func _ready() -> void:
	super()
	cycle.state_changed.connect(_changed)
	if not ResourceLoader.exists(ART):
		return
	var scene: PackedScene = load(ART) as PackedScene
	_body = scene.instantiate() as Node3D
	add_child(_body)
	_body.scale = Vector3.ONE * MODEL_SIZE
	_body.rotation.y = PI
	_model.hide()
	_player = _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ClipUpdate.over(_player, FALLS)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip: StringName in [&"Idle", &"Scuttle", &"Left", &"Right", &"Investigate", &"Eat"]:
		_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


func playing() -> StringName:
	return _clip if _player != null else super()


func take_strike(push: Vector3 = Vector3.ZERO, damage_done: int = 1,
		flips_lunging: bool = false) -> bool:
	# While the crusher is embedded, a basic cut shouldn't push the next one out of reach.
	return super(Vector3.ZERO if _claw_stuck() else push, damage_done, flips_lunging)


func _claw_stuck() -> bool:
	return cycle.state in [CrabCycle.State.OPENING, CrabCycle.State.STAGGERED] \
			and not is_eating() and cycle.progress < RockclawSounds.RELEASE


func _start_fight() -> void:
	super()
	cycle.windup_seconds = windup_seconds + first_slam_delay
	cycle.commit_seconds = commit_seconds + first_slam_delay * 0.5
	_misses = 0
	_circle = CIRCLE_SECONDS


func _changed(next: CrabCycle.State) -> void:
	if next == CrabCycle.State.ATTACK:
		# Losing sight before commitment shouldn't spend the extra warning.
		cycle.windup_seconds = windup_seconds
		cycle.commit_seconds = commit_seconds
		_misses = 0 if _can_hit() else _misses + 1
	if next == CrabCycle.State.IDLE:
		_circle = CIRCLE_SECONDS + (0.5 if _misses >= 2 else 0.0)
		_side = -_side


func _can_hit() -> bool:
	var foe: Duellist = _find_duellist()
	if foe == null or not lunge_reaches(foe.position()):
		return false
	return _clear_path(foe.get_parent() as Player3D, sneaker != null and sneaker.is_sneaking())


func _on_attacked() -> void:
	if _can_hit():
		super()


func _watch_post(delta: float) -> void:
	if _homing or alarm > 0.0:
		_patrol = 0.0
		super(delta)
		return
	# Short excursions across the front of the crate, with a pause at either end.
	_patrol = fmod(_patrol + delta, 14.0)
	var beat: float = fmod(_patrol, 7.0)
	if beat <= 3.5:
		super(delta)
		return
	var offset: float = 1.6 if _patrol < 7.0 else -1.6
	if not _walk_to(_post + Vector3.RIGHT * offset, 0.12, 1.0):
		rotation.y = rotate_toward(rotation.y, _post_yaw, 2.5 * delta)


func _finish_blow(delta: float) -> void:
	cycle.tick(delta)
	# A new attack needs a fresh decision and a new tell.
	if cycle.state == CrabCycle.State.WINDUP and not cycle.is_committed():
		cycle.disengage()


func _approach(delta: float, distance: float, seen: bool) -> void:
	if not seen:
		cycle.disengage()
		if not _walk_to(_heed, 0.55, search_speed):
			rotation.y += 2.2 * delta
		return
	if cycle.state == CrabCycle.State.IDLE:
		if distance > attack_reach * 0.88:
			_walk_to(_heed, 0.1, chase_speed)
			return
		if _circle > 0.0:
			_circle -= delta
			_turn_to(_heed, delta)
			var step: Vector3 = global_basis.x * _side * CIRCLE_SPEED
			velocity.x = step.x
			velocity.z = step.z
			return
		cycle.engage()
	_turn_to(_heed, delta)
	cycle.tick(delta)


func _show_dial() -> void:
	# A successful sidehop can break sight. Leave the strike cue clear until he recovers.
	if mood == Mood.FIGHTING and _is_mid_blow() and not is_eating():
		_dial.hide()
	else:
		super()


func _act_out(delta: float) -> void:
	if _player == null:
		super(delta)
		return
	_show_dial()
	_body.position.y = -0.016 - sunk_amount() * 2.0
	# The crusher lands to the side in the authored clip. Turn the body so
	# the striking claw lands down the committed line.
	var braced: bool = cycle.state == CrabCycle.State.ATTACK \
			or (cycle.state == CrabCycle.State.WINDUP and cycle.progress > 0.5) \
			or _claw_stuck()
	_swing = move_toward(_swing, 1.0 if braced else 0.0, delta * 2.5)
	_body.rotation.y = PI + smoothstep(0.0, 1.0, _swing) * 1.16


func _animate(delta: float) -> void:
	if _player == null:
		super(delta)
		return
	var fraction: float = cycle.progress
	if is_eating():
		_play(&"Eat", delta)
		return
	match cycle.state:
		CrabCycle.State.WINDUP:
			if fraction < 0.5:
				_pose(&"Threat", fraction * 2.0, delta)
			else:
				_pose(&"Slam", (fraction - 0.5) * 1.5, delta)
		CrabCycle.State.ATTACK:
			_pose(&"Slam", 0.75 + fraction * 0.25, delta)
		CrabCycle.State.OPENING, CrabCycle.State.STAGGERED:
			_pose(&"Recovery", fraction, delta)
		CrabCycle.State.FLIPPED:
			if fraction < 0.25:
				_pose(&"Turnover", fraction * 4.0, delta)
			elif fraction < 0.75:
				_pose(&"Flipped", (fraction - 0.25) * 2.0, delta)
			else:
				_pose(&"Righting", (fraction - 0.75) * 4.0, delta)
		CrabCycle.State.DEAD:
			_pose(&"Turnover", minf(1.0, _dead_for * 1.5), delta)
		_:
			_roam(delta)


func _roam(delta: float) -> void:
	if mood == Mood.FIGHTING and _shout > 0.85:
		_pose(&"Alert", (1.2 - _shout) / 0.35, delta)
	elif velocity.slide(Vector3.UP).length() > 0.08:
		var across: float = velocity.dot(global_basis.x)
		if absf(across) > 0.5:
			_play(&"Right" if across > 0.0 else &"Left", delta)
		else:
			_play(&"Scuttle", delta * clampf(velocity.length() / 0.8, 0.8, 2.5))
	elif mood != Mood.CALM or _refusing > 0.0:
		_play(&"Investigate", delta)
	else:
		_play(&"Idle", delta)


func _play(name_of_clip: StringName, delta: float) -> void:
	if name_of_clip != _clip:
		_clip = name_of_clip
		_player.play(_clip, 0.12)
	_player.advance(delta)


func _pose(name_of_clip: StringName, fraction: float, delta: float) -> void:
	_play(name_of_clip, delta)
	_player.seek(_player.current_animation_length * fraction, true)
