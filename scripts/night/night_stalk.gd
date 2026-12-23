class_name NightStalk
extends Node3D
## What the knocker does once it knows you're there (#876), with you in control all the way. It
## stops. Its head comes right round while the rest of it still faces the door. It looks. Then it
## screams and comes for you. Run and it is gone, for a moment, and then it is in front of you.
## Nothing you do gets you away, and nothing here can hurt you: it only ever ends one way.

## It has you: the picture should go black now.
signal took

enum Beat { OFF, STILL, TURNING, LOOKING, SNAP, CHASE, GONE, AHEAD, THROWN, LEAP }

const Hollow = preload("res://hollow/hollow.gd")
const SCREAM: AudioStream = preload("res://assets/audio/briar/scream_strike.wav")
const CRACK: AudioStream = preload("res://assets/audio/combat/impactWood_light_001.ogg")
const FOOTFALL: AudioStream = preload("res://assets/audio/combat/impactWood_light_000.ogg")
## How long it stands stopped before anything moves.
const STILL: float = 1.5
## How long it goes on being looked away from before it gives that up and comes to find you.
const PATIENCE: float = 1.5
## Walk right up to it, or run this far, before it has even looked, and it doesn't wait to.
const UPON_IT: float = 3.4
const RAN: float = 10.5
## The head comes round in three goes, with a stop between: when each starts and ends.
const CLICKS: Array[Vector2] = [Vector2(0.0, 0.34), Vector2(0.75, 1.0), Vector2(1.6, 2.15)]
const LOOK: float = 2.7
## Nearer than this, or this much further off than when it looked, and it comes at once.
const TOO_NEAR: float = 4.0
const FLED: float = 1.6
## When in the snap it screams, and how long that whole clip is.
const SCREAMS_AT: float = 0.47
const SNAP: float = 1.35
## The scream is held here, arms up, for this long.
const HELD_AT: float = 0.7
const HELD: float = 0.15
## It comes slowly for a step or two, and then it doesn't.
const SETS_OFF: float = 1.6
const PACE: float = 9.4
const GATHERS: float = 1.1
const STRIDES: float = 1.25
## How near it springs from.
const SPRINGS_FROM: float = 2.6
## The longest you can keep ahead of it, from the scream.
const CAUGHT_BY: float = 6.0
## How long it is nowhere, and how long it stands in front of you.
const NOWHERE: float = 1.15
const THERE: float = 0.75
## And how long if this is the first you have seen of its face: long enough to scream.
const THERE_FIRST: float = 1.15
const THROWN: float = 0.85
const LEAP: float = 0.5
## How much of the leap is seen before the black.
const SEEN_OF_LEAP: float = 0.45
## How far from the lens its face ends up.
const IN_YOUR_FACE: float = 0.62
## How far his flame goes down: not so far that he has something to say about it.
const FRIGHTENED: float = 0.52

## What hides it: walls and the lie of the land. Not the flower pots, whose solid parts stand as
## tall as their flowers and would blind it from its own doorstep.
const WALLS: int = 1
const EVERYTHING: int = WALLS | IslandPiece.SOLID_LAYER

## How far aside the fog draws while it only knocks, and once it has stopped.
const GLIMPSE: float = 0.55
const PARTED: float = 0.95
## The moon through the gap, on its mask.
const MOON: Color = Color(0.62, 0.8, 1.0)
const MOONLIGHT: float = 3.4
## How much taller it stands once it has stopped: it had been stooping.
const RISES: float = 0.55
## How far the lens moves over, so that you aren't standing in front of it.
const SIDESTEP: float = 0.55
## Faster than this is running flat out.
const SPRINTING: float = 4.6

var beat: Beat = Beat.OFF

var _hollow: Hollow
var _player: Player3D
var _fighter: Duellist
var _spirit: LanternSpirit
var _ground: Terrain3D
var _storm: IslandStorm
var _time: float = 0.0
var _loose: float = 0.0
var _unseen: float = 0.0
var _looked_from: float = 0.0
var _from: Vector3
var _was_thrown: bool = false
var _warmth: float = 1.0
var _voice: AudioStreamPlayer3D
var _moon: OmniLight3D
var _stood: float = 0.0
var _rim: OmniLight3D
## You have seen it look at you, or scream.
var _met: bool = false
var _refuge: Node3D
var _eye: Camera3D


func setup(player: Player3D, ground: Terrain3D, storm: IslandStorm) -> void:
	_storm = storm
	_player = player
	_ground = ground
	_fighter = player.get_node(^"Duellist") as Duellist
	_spirit = player.get_node_or_null(^"LanternSpirit") as LanternSpirit


## Whether there is nothing but air between its head and [param spot].
func can_see(hollow: Hollow, spot: Vector3) -> bool:
	_hollow = hollow
	return _is_clear(hollow.global_position + Vector3.UP * 1.5, spot + Vector3.UP * 1.1, WALLS)


## Draws the fog aside from it, or lets it close, a step at a time.
func show_through(hollow: Hollow, how_far: float, delta: float) -> void:
	if _storm == null:
		return
	var it: Vector3 = hollow.global_position + Vector3.UP * 1.3
	_storm.parting = Vector4(it.x, it.y, it.z, move_toward(_storm.parting.w, how_far, delta * 0.9))
	if _moon == null:
		_moon = OmniLight3D.new()
		_moon.light_color = MOON
		add_child(_moon)
		_rim = OmniLight3D.new()
		_rim.light_color = MOON
		_rim.omni_range = 3.4
		add_child(_rim)
	var to_you: Vector3 = Duellist.flat_direction(it, _player.global_position)
	# High and to your side of it, so it falls on whatever is turned your way. Once it moves, the
	# moon stays where it was.
	if beat < Beat.SNAP or beat == Beat.AHEAD:
		_moon.global_position = it + Vector3.UP * 1.3 + to_you * 1.7
	_moon.omni_range = 4.0 if beat < Beat.SNAP else 6.0
	_moon.light_energy = MOONLIGHT * _storm.parting.w
	# And a little from behind, down its shoulders, to lift it off the fog.
	_rim.global_position = it + Vector3.UP * 1.1 - to_you * 1.3
	_rim.light_energy = 2.2 * _storm.parting.w if beat != Beat.OFF else 0.0


func begin(hollow: Hollow) -> void:
	_hollow = hollow
	_was_thrown = false
	_met = false
	_loose = 0.0
	_unseen = 0.0
	_stood = hollow.global_position.y
	if _spirit != null:
		_warmth = _spirit.warmth
		# He gets down behind you, out of its sight and yours.
		_refuge = Node3D.new()
		add_child(_refuge)
		_hide_him()
		_spirit.hold_at(_refuge)
	_go(Beat.STILL)


## Leaves off wherever it is, and gives back what it took.
func stop() -> void:
	_close_up()
	if beat == Beat.OFF:
		return
	if beat == Beat.LEAP:
		_player.controls_enabled = true
	_let_go_of_the_lens()
	_relight()
	beat = Beat.OFF
	if is_instance_valid(_voice):
		_voice.queue_free()


func _physics_process(delta: float) -> void:
	# A menu or a line holds everything where it is, until it has you.
	if beat == Beat.OFF or (beat != Beat.LEAP and not _player.controls_enabled):
		return
	show_through(_hollow, 0.0 if beat == Beat.GONE else PARTED, delta)
	_hide_him()
	var before: float = _time
	_time += delta
	if beat >= Beat.CHASE:
		_loose += delta
	match beat:
		Beat.STILL:
			_hollow.global_position.y = _stood + RISES * smoothstep(0.5, STILL, _time)
			if not _is_missed(delta) and _time >= STILL and _is_seen():
				_go(Beat.TURNING)
		Beat.TURNING:
			if not _is_missed(delta):
				_turn(before)
		Beat.LOOKING:
			if not _is_missed(delta):
				_look()
		Beat.SNAP:
			_snap(before)
		Beat.CHASE:
			_chase(delta)
		Beat.GONE:
			if _time > NOWHERE:
				_stand_in_the_way()
		Beat.AHEAD:
			_stand_there(before)
		Beat.THROWN:
			_hollow.staged_at = minf(_time * 1.2, 1.5)
			_move_to(_from + _away() * 2.4 * ease(minf(1.0, _time / 0.4), 0.3))
			if _time > THROWN:
				_spring()
		Beat.LEAP:
			_leap(before)


func _process(delta: float) -> void:
	if beat >= Beat.LOOKING and beat < Beat.LEAP:
		var lens: Camera3D = _player.camera_rig.camera
		lens.h_offset = lerpf(lens.h_offset, SIDESTEP, 1.0 - exp(-delta * 3.0))


# Whether you have walked up to it, run, or looked away for too long, so that all this is being
# done for nobody. It does something about that.
func _is_missed(delta: float) -> bool:
	var seen: bool = _is_seen()
	_unseen = 0.0 if seen else _unseen + delta
	if _unseen > PATIENCE or (not seen and _apart() > RAN):
		# A crack of its neck, somewhere behind you, and then it isn't there either.
		_sound(CRACK, 3.0, 0.6)
		_vanish()
		return true
	if seen and beat != Beat.LOOKING and (_apart() < UPON_IT or _apart() > RAN):
		_hollow.mask_yaw = _yaw_to_you()
		_round_on_you()
		return true
	return false


# Low in front of you, where you stand between him and the lens.
func _hide_him() -> void:
	if _refuge != null:
		var lens: Vector3 = _player.camera_rig.camera.global_position
		_refuge.global_position = _player.global_position + Vector3.UP * 0.85 \
				+ Duellist.flat_direction(lens, _player.global_position) * 0.5


func _let_go_of_the_lens() -> void:
	_player.camera_rig.camera.h_offset = 0.0
	if _eye != null:
		if _eye.current:
			_player.camera_rig.camera.make_current()
		_eye.queue_free()
		_eye = null


func _close_up() -> void:
	if _storm != null:
		_storm.parting = Vector4.ZERO
	if _moon != null:
		_moon.light_energy = 0.0
		_rim.light_energy = 0.0


func _go(next: Beat) -> void:
	beat = next
	_time = 0.0


# Three jerks of the neck, and nothing else moves.
func _turn(before: float) -> void:
	var round_to: float = 0.0
	for click: Vector2 in CLICKS:
		round_to += smoothstep(click.x, click.y, _time) / CLICKS.size()
		if before <= click.x and _time > click.x:
			_sound(CRACK, -1.0, randf_range(0.7, 0.95))
	_hollow.mask_yaw = _yaw_to_you() * round_to
	if _time > CLICKS[-1].y + 0.05:
		_looked_from = _apart()
		_go(Beat.LOOKING)


func _look() -> void:
	_hollow.mask_yaw = _yaw_to_you()
	# Tipping over, as if to see you better.
	_hollow.thrown_head.z = 0.42 * smoothstep(0.7, LOOK, _time)
	_dim(lerpf(1.0, 0.7, smoothstep(0.0, LOOK, _time)))
	var bolted: bool = _apart() > _looked_from + FLED or _apart() < TOO_NEAR
	if _time > LOOK or (bolted and _time > 0.35):
		_round_on_you()


func _round_on_you() -> void:
	_met = true
	_unseen = 0.0
	_hollow.face_with_its_head(_player.global_position)
	_hollow.staged = &"Snap"
	_hollow.staged_at = 0.0
	_go(Beat.SNAP)


func _snap(before: float) -> void:
	_hollow.global_position.y = _stood + RISES * (1.0 - smoothstep(0.9, SNAP, _time))
	_hollow.staged_at = minf(_time, HELD_AT) + maxf(0.0, _time - HELD_AT - HELD)
	if before < SCREAMS_AT and _time >= SCREAMS_AT:
		_voice = _sound(SCREAM, 7.0, 0.92)
		_player.camera_rig.shake(0.14)
		_spirit_starts()
	if _time > SNAP:
		_go(Beat.CHASE)


func _chase(delta: float) -> void:
	var stride: float = fmod(_time * STRIDES, 0.6)
	if stride < _hollow.staged_at or fmod(stride, 0.3) < fmod(_hollow.staged_at, 0.3):
		_sound(FOOTFALL, 1.0, randf_range(0.42, 0.56))
		_player.camera_rig.shake(0.03)
	_hollow.staged = &"Charge"
	_hollow.staged_at = stride
	_face_you()
	_dim(FRIGHTENED)
	_move_to(_hollow.global_position - _away() * delta
			* lerpf(SETS_OFF, PACE, minf(1.0, _time / GATHERS)))
	_unseen = 0.0 if _is_seen() else _unseen + delta
	if _apart() < SPRINGS_FROM + 0.6 and _fighter.parry.is_active() and _fighter.has_pan() \
			and not _was_thrown:
		_throw_off()
	elif _loose > CAUGHT_BY:
		_spring()
	elif _unseen > 0.7 or _time > 3.0:
		_vanish()
	elif _apart() < SPRINGS_FROM:
		if _is_seen():
			_spring()
		else:
			_vanish()


# The pan buys a moment, and no more.
func _throw_off() -> void:
	_was_thrown = true
	_fighter.receive_hit(0, _hollow.global_position)
	_player.camera_rig.shake(0.08)
	_hollow.staged = &"Stagger"
	_hollow.staged_at = 0.0
	_from = _hollow.global_position
	_go(Beat.THROWN)


# Its footsteps stop. There is nobody there.
func _vanish() -> void:
	_hollow.vanish()
	_go(Beat.GONE)


func _stand_in_the_way() -> void:
	var spot: Vector3 = _ahead()
	if not spot.is_finite():
		# Nowhere to stand: it doesn't need to.
		_spring()
		return
	_arrive(spot)
	_hollow.staged = &"Charge" if _met else &"Snap"
	_hollow.staged_at = 0.0
	_face_you()
	# The moon is on it from the first.
	if _storm != null:
		_storm.parting.w = PARTED
	_sound(CRACK, 2.0, 0.6)
	_go(Beat.AHEAD)


func _stand_there(before: float) -> void:
	_face_you()
	if not _met:
		# The first you have seen of it.
		_hollow.staged_at = minf(HELD_AT, 0.3 + _time)
		if before < 0.17 and _time >= 0.17:
			_voice = _sound(SCREAM, 7.0, 0.92)
			_player.camera_rig.shake(0.14)
			_spirit_starts()
	if _time > (THERE if _met else THERE_FIRST):
		_spring()


func _arrive(spot: Vector3) -> void:
	_hollow.come_from(spot, true)
	_hollow.remove_from_group(LockOn.GROUP)
	_hollow.mask_yaw = 0.0
	_hollow.thrown_head = Vector3.ZERO


func _spring() -> void:
	var lens: Camera3D = _player.camera_rig.camera
	if not _hollow.present or not _is_seen():
		var spot: Vector3 = _ahead()
		if not spot.is_finite():
			spot = lens.global_position - lens.global_basis.z * 1.9 - Vector3.UP * 1.4
		_arrive(spot)
	# The lens stays where it is from here, whatever comes near it.
	_eye = Camera3D.new()
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye.fov = lens.fov
	_eye.near = lens.near
	_eye.far = lens.far
	_eye.keep_aspect = lens.keep_aspect
	_eye.cull_mask = lens.cull_mask
	_eye.environment = lens.environment
	_eye.attributes = lens.attributes
	add_child(_eye)
	_eye.global_transform = lens.global_transform.translated_local(Vector3.RIGHT * lens.h_offset)
	_eye.make_current()
	_from = _hollow.global_position
	_player.reset_motion()
	_player.controls_enabled = false
	_hollow.staged = &"Take"
	_hollow.staged_at = 0.0
	if not is_instance_valid(_voice) or _loose > 1.2:
		_voice = _sound(SCREAM, 9.0, 1.12)
	_player.camera_rig.shake(0.1)
	_go(Beat.LEAP)


# Not at you: at whoever is watching.
func _leap(before: float) -> void:
	_hollow.staged_at = minf(_time / LEAP, 1.0) * 0.53
	var eye: Transform3D = _eye.global_transform
	var face: Vector3 = eye.origin - eye.basis.z * IN_YOUR_FACE
	_hollow.rotation.y = atan2(eye.basis.z.x, eye.basis.z.z) + PI
	var end: Vector3 = face - Vector3.UP * 1.5 + _hollow.global_basis.z * 0.95
	_hollow.global_position = _from.lerp(end, ease(minf(1.0, _time / LEAP), 1.9))
	if before < SEEN_OF_LEAP and _time >= SEEN_OF_LEAP:
		took.emit()
	if _time >= LEAP:
		# The scream is cut off with the light.
		if is_instance_valid(_voice):
			_voice.stop()
		_close_up()
		_let_go_of_the_lens()
		_relight()
		beat = Beat.OFF


# Somewhere on open ground in front of the lens. Not finite if there is nowhere.
func _ahead() -> Vector3:
	var eye: Camera3D = _player.camera_rig.camera
	var way: Vector3 = Duellist.flat_direction(Vector3.ZERO, -eye.global_basis.z)
	var you: Vector3 = _player.global_position
	var running: bool = Vector2(_player.velocity.x, _player.velocity.z).length() > SPRINTING
	for off: float in [6.8 if running else 5.2, 4.6, 3.8, 3.0, 2.4]:
		for turned: float in [0.0, 0.2, -0.2, 0.4, -0.4]:
			var spot: Vector3 = you + way.rotated(Vector3.UP, turned) * off
			spot.y = GroundSnap.height_or_sea(_ground, spot.x, spot.z)
			if absf(spot.y - you.y) < 1.4 and _is_clear(you + Vector3.UP, spot + Vector3.UP * 1.2) \
					and _has_room(spot) \
					and _is_clear(eye.global_position, spot + Vector3.UP * 1.4, WALLS):
				return spot
	return Vector3.INF


# Clear all round it, and not only on the way there.
func _has_room(spot: Vector3) -> bool:
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var chest: Vector3 = spot + Vector3.UP * 1.2
		if not _is_clear(chest, chest + side * 0.7):
			return false
	return true


func _move_to(spot: Vector3) -> void:
	# Over whatever is underneath: the bridge as well as the ground.
	var at: float = maxf(GroundSnap.height_or_sea(_ground, spot.x, spot.z), -0.4)
	var hit: Dictionary = _ray(spot + Vector3.UP * 1.3, spot + Vector3.DOWN * 1.5)
	if not hit.is_empty():
		var top: Vector3 = hit["position"]
		at = maxf(at, top.y)
	_hollow.global_position = Vector3(spot.x, move_toward(_hollow.global_position.y, at, 0.2), spot.z)


func _face_you() -> void:
	var to: Vector3 = -_away()
	_hollow.rotation.y = atan2(-to.x, -to.z)


## Which way it lies from you, along the ground.
func _away() -> Vector3:
	return Duellist.flat_direction(_player.global_position, _hollow.global_position)


func _apart() -> float:
	return LockOn.flat_distance(_player.global_position, _hollow.global_position)


# How far round its head must go to look into the lens, always the same way about.
func _yaw_to_you() -> float:
	var to: Vector3 = _hollow.to_local(_player.camera_rig.camera.global_position)
	return wrapf(atan2(-to.x, -to.z), 0.0, TAU)


func _is_seen() -> bool:
	var eye: Camera3D = _player.camera_rig.camera
	var mask: Vector3 = _hollow.global_position + Vector3.UP * 1.4
	return eye.is_position_in_frustum(mask) and _is_clear(eye.global_position, mask, WALLS)


func _is_clear(from: Vector3, to: Vector3, of: int = EVERYTHING) -> bool:
	return _ray(from, to, of).is_empty()


func _ray(from: Vector3, to: Vector3, of: int = EVERYTHING) -> Dictionary:
	var asked: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, of)
	asked.exclude = [_player.get_rid(), _hollow.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(asked)


func _sound(stream: AudioStream, volume: float, pitch: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.volume_db = volume
	voice.pitch_scale = pitch
	voice.unit_size = 14.0
	_hollow.add_child(voice)
	voice.position = Vector3.UP * 1.3
	voice.finished.connect(voice.queue_free)
	voice.play()
	return voice


func _spirit_starts() -> void:
	if _spirit != null:
		_spirit.excite()


# His flame goes down as it comes, and the fog closes in by as much.
func _dim(share: float) -> void:
	if _spirit != null:
		_spirit.warmth = _warmth * share


func _relight() -> void:
	if _refuge != null:
		_spirit.let_go()
		_refuge.queue_free()
		_refuge = null
	if _spirit != null:
		_spirit.warmth = _warmth
