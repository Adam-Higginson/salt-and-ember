class_name NightStalk
extends Node3D
## What the knocker does once it knows you're there (#876), with you in control all the way. It
## stops. Its head comes right round while the rest of it still faces the door. It looks. Then it
## screams and comes for you. Run and it runs you down, the way you went, faster and faster.
## Nothing you do gets you away, and nothing here can hurt you: it only ever ends one way.

## It has you: the picture should go black now.
signal took
## It has seen all it wants to, and is coming.
signal set_off

enum Beat { OFF, STILL, TURNING, LOOKING, SNAP, CHASE, THROWN, LEAP }

const Hollow = preload("res://hollow/hollow.gd")
const SCREAM: AudioStream = preload("res://assets/audio/briar/scream_strike.wav")
const CRACK: AudioStream = preload("res://assets/audio/combat/impactWood_light_001.ogg")
const FOOTFALL: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
const GASP: AudioStream = preload("res://assets/audio/briar/draw.wav")
## How long it stands stopped before anything moves.
const STILL: float = 1.5
## How long it goes on being looked away from before it gives that up and comes for you.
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
const CAUGHT_BY: float = 7.0
## You run faster than it does at first. After this long it gains on anybody, and goes on gaining.
const TOYS: float = 1.6
const GAINS: float = 3.2
## With your back to it, it stays at your heels for at least this long before it has you. You hear
## it all the way.
const AT_YOUR_HEELS: float = 2.9
## How far apart the places it remembers you having been are, and how near is near enough to one.
const CRUMB: float = 0.7
const THROWN: float = 0.85
const LEAP: float = 0.5
## How much of the leap is seen before the black.
const SEEN_OF_LEAP: float = 0.52
## And how long after that before the lens is yours again: the black must be shut by then, or
## the last thing seen is you, standing there safe.
const SHUT_BY: float = 0.24
## If it takes you from behind, how long the lens is in swinging round to it.
const WHIPS_ROUND: float = 0.26
## And how far behind the lens it starts from, to be a face by the time you see it.
const BEHIND: float = 3.2
## Its shadow falls past you as it gains: the cold light behind it, and how high up.
const AT_ITS_BACK: float = 5.2
const LOW: float = 2.5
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
## Where you have been since it set off: round corners and over the bridge, not through them.
var _crumbs: PackedVector3Array = PackedVector3Array()
## Where the lens was, and where it is turning to, as it takes you.
var _looked: Basis
var _turned: Basis
var _whips: float = 0.0
var _refuge: Node3D
## How high you last stood on something: a jump is not somewhere to climb to.
var _level: float = 0.0
var _gasp: float = 0.0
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
	# moon stays where it was, until it has left it behind.
	if beat < Beat.SNAP or it.distance_to(_moon.global_position) > 4.5 or _whips > 0.0:
		_moon.global_position = it + Vector3.UP * 1.3 + to_you * 1.7
	_moon.omni_range = 4.0 if beat < Beat.SNAP else 6.0
	_moon.light_energy = MOONLIGHT * _storm.parting.w
	# And a little from behind, down its shoulders, to lift it off the fog.
	_rim.global_position = it + Vector3.UP * 1.1 - to_you * 1.3
	_rim.light_energy = 2.2 * _storm.parting.w if beat != Beat.OFF else 0.0
	if beat == Beat.CHASE and not _is_seen():
		var gaining: float = _gaining()
		_moon.global_position = it - to_you * AT_ITS_BACK + Vector3.UP * LOW
		_moon.omni_range = 22.0
		_moon.light_energy = MOONLIGHT * lerpf(0.5, 9.0, gaining)
		_moon.shadow_enabled = true
	else:
		_moon.shadow_enabled = false


func begin(hollow: Hollow) -> void:
	_hollow = hollow
	_was_thrown = false
	_crumbs.clear()
	_loose = 0.0
	_unseen = 0.0
	_gasp = 0.0
	_level = _player.global_position.y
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
	show_through(_hollow, PARTED, delta)
	_hide_him()
	var before: float = _time
	_time += delta
	if beat >= Beat.CHASE:
		_loose += delta
	if beat > Beat.LOOKING and beat < Beat.LEAP:
		_remember()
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
		Beat.THROWN:
			_hollow.staged_at = minf(_time * 1.2, 1.5)
			var back: Vector3 = _from + _away() * 2.4 * ease(minf(1.0, _time / 0.4), 0.3)
			if _is_clear(_from + Vector3.UP, back + Vector3.UP):
				_move_to(back)
			if _time > THROWN:
				_go(Beat.CHASE)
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
	if _unseen > PATIENCE:
		# A crack of its neck, somewhere behind you, and then the scream.
		_sound(CRACK, 3.0, 0.6)
	if _unseen > PATIENCE or _apart() > RAN or (beat != Beat.LOOKING and _apart() < UPON_IT):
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
	_unseen = 0.0
	set_off.emit()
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
		_sound(FOOTFALL, lerpf(2.0, 11.0, _gaining()), randf_range(0.42, 0.56))
		_player.camera_rig.shake(lerpf(0.02, 0.085, _gaining()))
	_gasp -= delta
	if _gasp <= 0.0:
		_gasp = lerpf(1.0, 0.5, _gaining())
		_sound(GASP, lerpf(0.0, 9.0, _gaining()), lerpf(0.5, 0.72, _gaining()))
	_hollow.staged = &"Charge"
	_hollow.staged_at = stride
	_dim(FRIGHTENED)
	var pace: float = lerpf(SETS_OFF, PACE, minf(1.0, _loose / GATHERS)) \
			+ GAINS * maxf(0.0, _loose - TOYS)
	var behind: bool = not _is_seen()
	if behind and _loose < AT_YOUR_HEELS:
		# Up to your heels, and no nearer yet.
		pace = minf(pace, maxf(0.0, _from_the_lens() - BEHIND - 0.4) / delta)
	_follow(pace * delta)
	if _apart() < SPRINGS_FROM + 0.6 and _fighter.parry.is_active() and _fighter.has_pan() \
			and not _was_thrown:
		_throw_off()
	elif _loose > CAUGHT_BY or (_is_near_in_height() and _is_within_reach()):
		_spring()


# How nearly it has you, from 0 to 1. Everything you hear and see of it goes by this.
func _gaining() -> float:
	return smoothstep(0.0, AT_YOUR_HEELS, _loose)


# Where you go, from the moment it turns on you: it may have to go that way too.
func _remember() -> void:
	var you: Vector3 = _player.global_position
	if _player.is_on_floor():
		_level = you.y
	you.y = _level
	if _crumbs.is_empty() or _crumbs[-1].distance_to(you) > CRUMB:
		_crumbs.append(you)


# Straight at you if there is nothing between, and otherwise the way you went.
func _follow(how_far: float) -> void:
	var you: Vector3 = _player.global_position
	you.y = _level
	var here: Vector3 = _hollow.global_position
	var to: Vector3 = you
	if absf(you.y - here.y) > 0.6 or not _is_clear(here + Vector3.UP, you + Vector3.UP):
		while _crumbs.size() > 1 and LockOn.flat_distance(here, _crumbs[0]) < CRUMB:
			_crumbs.remove_at(0)
		if not _crumbs.is_empty():
			to = _crumbs[0]
	else:
		_crumbs.clear()
	var way: Vector3 = Duellist.flat_direction(here, to)
	if not way.is_zero_approx():
		_hollow.rotation.y = lerp_angle(_hollow.rotation.y, atan2(-way.x, -way.z), 0.3)
	_move_to(here + way * minf(how_far, maxf(0.05, LockOn.flat_distance(here, to))), to.y)


# Of you, or of the lens when that has its back to it.
func _is_within_reach() -> bool:
	if _is_seen():
		return _apart() < SPRINGS_FROM
	return _loose > AT_YOUR_HEELS and minf(_apart(), _from_the_lens()) < BEHIND


func _from_the_lens() -> float:
	return LockOn.flat_distance(_player.camera_rig.camera.global_position,
			_hollow.global_position)


func _is_near_in_height() -> bool:
	return absf(_player.global_position.y - _hollow.global_position.y) < 2.0


# The pan buys a moment, and no more.
func _throw_off() -> void:
	_was_thrown = true
	_fighter.receive_hit(0, _hollow.global_position)
	_player.camera_rig.shake(0.08)
	_hollow.staged = &"Stagger"
	_hollow.staged_at = 0.0
	_from = _hollow.global_position
	_go(Beat.THROWN)


func _spring() -> void:
	var lens: Camera3D = _player.camera_rig.camera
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
	_eye.global_transform = lens.global_transform.orthonormalized() \
			.translated_local(Vector3.RIGHT * lens.h_offset)
	_eye.make_current()
	_looked = _eye.global_basis
	_turned = _looked
	_whips = 0.0
	if not _is_seen():
		# From behind: you see it as you are pulled round.
		_whips = WHIPS_ROUND
		var back: Vector3 = _eye.global_basis.z.slide(Vector3.UP).normalized()
		var spot: Vector3 = _eye.global_position + back * BEHIND
		# It was out of your sight, so nobody sees it make room.
		if LockOn.flat_distance(_eye.global_position, _hollow.global_position) < BEHIND * 0.8 \
				and _is_clear(_eye.global_position, spot, WALLS):
			_hollow.global_position = Vector3(spot.x, _hollow.global_position.y, spot.z)
			_hollow.reset_physics_interpolation()
			_from = _hollow.global_position
		var mask: Vector3 = _hollow.global_position + Vector3.UP * 1.1
		if mask.distance_to(_eye.global_position) > 0.5:
			_turned = _eye.global_transform.looking_at(mask).basis.orthonormalized()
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
	if _whips > 0.0:
		_eye.global_basis = Basis(_looked.get_rotation_quaternion().slerp(
				_turned.get_rotation_quaternion(), smoothstep(0.0, _whips, _time)))
	var leaping: float = clampf((_time - _whips * 0.6) / LEAP, 0.0, 1.0)
	_hollow.staged_at = leaping * 0.53
	var eye: Transform3D = Transform3D(_turned, _eye.global_position)
	var face: Vector3 = eye.origin - eye.basis.z * IN_YOUR_FACE
	_hollow.rotation.y = atan2(eye.basis.z.x, eye.basis.z.z) + PI
	var end: Vector3 = face - Vector3.UP * 1.5 + _hollow.global_basis.z * 0.95
	_hollow.global_position = _from.lerp(end, ease(leaping, 1.9))
	var seen_until: float = SEEN_OF_LEAP + _whips * 0.6
	if before < seen_until and _time >= seen_until:
		took.emit()
	if _time >= seen_until + SHUT_BY:
		# The scream is cut off with the light.
		if is_instance_valid(_voice):
			_voice.stop()
		_close_up()
		_let_go_of_the_lens()
		_relight()
		beat = Beat.OFF


func _move_to(spot: Vector3, level: float = INF) -> void:
	# Over whatever is underneath: the bridge as well as the ground.
	var at: float = maxf(GroundSnap.height_or_sea(_ground, spot.x, spot.z), -0.4)
	var hit: Dictionary = _ray(spot + Vector3.UP * 1.3, spot + Vector3.DOWN * 1.5)
	if not hit.is_empty():
		var top: Vector3 = hit["position"]
		at = maxf(at, top.y)
	# You are on something it can't feel: a step, or a wall top.
	if is_finite(level) and level > at and level - at < 1.6:
		at = level
	_hollow.global_position = Vector3(spot.x, move_toward(_hollow.global_position.y, at, 0.2), spot.z)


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
	voice.max_db = 6.0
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
