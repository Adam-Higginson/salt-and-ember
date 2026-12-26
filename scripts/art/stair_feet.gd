extends "res://scripts/art/grounded_feet.gd"
## Puts the player's boots on the treads of a [StairFlight], after the clip
## and everything else has had its say. [code]stair_gait.gd[/code] decides
## where each boot lands; the clip (tools/anim/stair_clips.py) says how the
## foot rolls and what the rest of the body does; this bends the legs to fit
## one to the other and carries the hips along the line of the treads.
## Its [member share] eases it in and out at the ends of a flight. That isn't
## [member influence], because Godot only fades the last change made to a bone and
## the hips are moved twice here.

const Gait = preload("res://scripts/player/stair_gait.gd")
## The body clips, by name.
const CLIPS: AnimationLibrary = preload("res://data/art/stair_moves.tres")
## How fast it takes over the legs, and lets go, in shares a second.
const EASE: float = 7.0
## How straight a leg may go, as a share of its length.
const STRAIGHT: float = 0.985
## How long the boots are kept flat as they turn round on a flight, in seconds.
const PIVOT: float = 0.4
## A knee nearly straight swings a long way for a hair more reach, and snaps. On
## gentle flights, where a step reaches far down and ahead, a leg past the first
## of these shares of its length only creeps towards the second.
const EASY: float = 0.9
const EASY_MOST: float = 0.97
## And how straight a leg may be on a boot that's down, on a gentle flight: the
## hips go down for the rest.
const LANDING: float = 0.95
## How far the hips may sink for a foot that can't reach.
const SINK: float = 0.14
## How many times longer a clip takes to blend in here: it's played as fast as
## the treads go by, and the blend goes with it.
const BLEND: float = 3.5
## Further than this in one tick, in metres, is being put somewhere, not walking.
const PUT: float = 0.6

var gait: Gait = Gait.new()
## How much of the legs it has: 0 is none of them.
var share: float = 0.0
## The model's own node, whose lean the soles don't share.
var figure: Node3D
## How each foot and toe bone stands turned from its rest (see [method fitted]).
var standing: Dictionary[StringName, Quaternion] = {}

var _running: bool = false
var _climb: int = 0
var _went: int = 0
var _pivot: float = 0.0
var _sink: float = 0.0
# Where they were on the last tick, on the flight, and how far the pose has gone
# along with them since they left the ground.
var _was: Vector3 = Vector3.ZERO
var _gone: Vector3 = Vector3.ZERO


func _ready() -> void:
	active = false
	set_physics_process(false)


## Whether a staircase has any say in the legs.
func is_on() -> bool:
	return share > 0.0


## The clip for how they're taking the stairs, or empty for their usual one:
## going along a tread rather than up or down.
func clip() -> StringName:
	if gait.flight == null or not gait.striding or _climb == 0:
		return &""
	return StringName("Stairs_%s_%s" % ["Up" if _climb > 0 else "Down",
			"Run" if _running else "Walk"])


## Moves the feet on. [param on] is whether they're free to walk just now, and
## [param cycle] how far round the clip playing is, or below 0.
func advance(delta: float, on: bool, cycle: float) -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or hips < 0 or legs.has(-1) or toes.has(-1):
		return
	if is_instance_valid(gait.flight):
		var now: Vector3 = gait.flight.to_local(player.global_position)
		if now.distance_to(_was) > PUT:
			_let_go()
		elif player.jumping or player.falling:
			_gone += now - _was
		_was = now
	else:
		_let_go()
	var wanted: StairFlight = player.stairs if on and is_instance_valid(player.stairs) else null
	if wanted != null and (wanted != gait.flight or _gone != Vector3.ZERO):
		_take(wanted, rig, cycle)
	share = move_toward(share, 1.0 if wanted != null else 0.0, EASE * delta)
	if gait.flight == null or not is_on():
		_let_go()
		return
	active = true
	# In the air the feet aren't walking anywhere.
	if _gone != Vector3.ZERO:
		return
	var here: Transform3D = gait.flight.global_transform.affine_inverse()
	var motion: Vector3 = here.basis * player.travel
	var facing: Vector3 = here.basis * -body.global_basis.z
	facing.y = 0.0
	# Only a sprint is taken at a run: arriving at a walk's full pace, before
	# the slow-down for the stairs has bitten, mustn't start them running.
	var sprinting: bool = player.is_sprinting()
	if not sprinting:
		motion = motion.limit_length(Gait.RUN_FROM - 0.3)
	gait.advance(delta, here * player.global_position, facing.normalized(), motion, sprinting)
	_pivot = maxf(0.0, _pivot - delta)
	var speed: float = Vector2(motion.x, motion.z).length()
	if speed > Gait.STILL:
		_running = sprinting
		var slant: float = -motion.z / speed
		if absf(slant) > (0.3 if _climb != 0 else 0.42):
			_climb = 1 if slant > 0.0 else -1
		else:
			_climb = 0
		if _climb != 0:
			if _went == -_climb:
				_pivot = PIVOT
			_went = _climb


func _let_go() -> void:
	gait.flight = null
	share = 0.0
	active = false
	_sink = 0.0
	_gone = Vector3.ZERO
	# The next flight knows nothing of which way they were going on this one.
	_climb = 0
	_went = 0
	_pivot = 0.0


func _take(flight: StairFlight, rig: Skeleton3D, cycle: float) -> void:
	var here: Transform3D = flight.global_transform.affine_inverse() * rig.global_transform
	var spots: Array[Vector3] = []
	var raised: Array[bool] = []
	for side: int in 2:
		var ball: Vector3 = here * rig.get_bone_global_pose(toes[side]).origin
		var top: float = flight.top_at(ball)
		raised.append(ball.y - sole_height - top > 0.07)
		spots.append(Vector3(ball.x, top, ball.z))
	gait.begin(flight, flight.to_local(player.global_position), spots[0], spots[1],
			cycle if player.travel.length() > Gait.RUN_FROM * 0.3 else -1.0)
	# Already mid-stride: the foot in the air carries on from where it is.
	for side: int in 2:
		if raised[side] and not raised[1 - side]:
			gait.feet[side].through = 0.4
	_sink = 0.0
	_gone = Vector3.ZERO
	_was = flight.to_local(player.global_position)


# The parent's own rays belong to open ground.
func _physics_process(_delta: float) -> void:
	pass


func _process_modification() -> void:
	if not is_instance_valid(gait.flight):
		return
	var rig: Skeleton3D = get_skeleton()
	var to_rig: Transform3D = rig.global_transform.affine_inverse() * gait.flight.global_transform
	var up: Vector3 = to_rig.basis.y.normalized()
	var here: Vector3 = gait.flight.to_local(player.global_position)
	var lift: float = gait.support + _gone.y - here.y
	var bones: Array[int] = [hips]
	bones.append_array(legs)
	var before: Array[Transform3D] = []
	for bone: int in bones:
		before.append(rig.get_bone_pose(bone))
	# The body leans with the clip, but a sole stays level with its tread.
	var level: Quaternion = Quaternion((rig.global_basis.inverse() * figure.global_basis.y).normalized(), up)
	var ankles: Array[Vector3] = []
	for side: int in 2:
		var foot: int = legs[side * 3 + 2]
		var pose: Transform3D = rig.get_bone_global_pose(foot)
		var toe: Vector3 = level * (rig.get_bone_global_pose(toes[side]).origin - pose.origin)
		pose.basis = Basis(level) * pose.basis
		if _pivot > 0.0:
			# Turning on the spot: flat soles, whatever the clip's roll is doing.
			var bare: Transform3D = rig.get_bone_global_rest(foot)
			var rest: Vector3 = _level_sole(rig, foot,
					rig.get_bone_global_rest(toes[side]).origin - bare.origin)
			var ahead: Vector3 = toe.slide(up).normalized()
			var flat: Vector3 = ahead * rest.slide(up).length() + up * rest.dot(up)
			var mend: Quaternion = Quaternion.IDENTITY.slerp(
					Quaternion(toe.normalized(), flat.normalized()), minf(1.0, _pivot * 4.0))
			pose.basis = Basis(mend) * pose.basis
			toe = mend * toe
		rig.set_bone_global_pose(foot, pose)
		ankles.append(to_rig * (gait.spot(side) + _gone) + up * sole_height - toe)
	var pelvis: Transform3D = rig.get_bone_global_pose(hips)
	pelvis.origin += up * lift
	rig.set_bone_global_pose(hips, pelvis)
	var short: float = 0.0
	for side: int in 2:
		if gait.feet[side].down or gait.feet[side].through > 0.9:
			short = maxf(short, _shortfall(rig, side, ankles[side], up))
	var rate: float = 30.0 if short > _sink else 9.0
	_sink = lerpf(_sink, minf(short, SINK), 1.0 - exp(-rate * get_process_delta_time()))
	pelvis.origin -= up * _sink
	rig.set_bone_global_pose(hips, pelvis)
	for side: int in 2:
		var now: Vector3 = rig.get_bone_global_pose(legs[side * 3 + 2]).origin
		var goal: Vector3 = ankles[side]
		# A boot that's down stays on its tread.
		if not gait.feet[side].down:
			goal = _within_easy_reach(rig, side, goal)
		_fit(rig, side, goal - now, 0.0)
	if share < 1.0:
		for i: int in bones.size():
			rig.set_bone_pose(bones[i], before[i].interpolate_with(rig.get_bone_pose(bones[i]), share))


# On a gentle flight the clip's leg may be a long way from where it's going: a
# heel kicked up behind, for a tread below. The knee turns with the leg, or it's
# left pointing out to the side.
func _knee_way(rig: Skeleton3D, knee: Vector3, ankle: Vector3, axis: Vector3) -> Vector3:
	if gait.flight.steepness() >= Gait.GENTLE or ankle.is_zero_approx():
		return super(rig, knee, ankle, axis)
	var was: Vector3 = ankle.normalized()
	var bend: Vector3 = (Quaternion(was, axis) * knee.slide(was)).slide(axis)
	# A straight leg's knee points nowhere much, so it leans towards the front.
	var forward: Vector3 = (rig.global_basis.inverse() * -body.global_basis.z).slide(axis)
	return bend + forward.normalized() * knee.length() * 0.12


# On a gentle flight, [param ankle] drawn in towards the hip as the leg comes near
# its full length.
func _within_easy_reach(rig: Skeleton3D, side: int, ankle: Vector3) -> Vector3:
	if gait.flight.steepness() >= Gait.GENTLE:
		return ankle
	var hip: Vector3 = rig.get_bone_global_pose(legs[side * 3]).origin
	var knee: Vector3 = rig.get_bone_global_pose(legs[side * 3 + 1]).origin
	var shin: Vector3 = rig.get_bone_global_pose(legs[side * 3 + 2]).origin
	var leg: float = hip.distance_to(knee) + knee.distance_to(shin)
	var far: float = hip.distance_to(ankle)
	var easy: float = leg * EASY
	if far <= easy:
		return ankle
	var room: float = leg * (EASY_MOST - EASY)
	return hip.move_toward(ankle, easy + room * (1.0 - exp(-(far - easy) / room)))


# The line from ankle to ball with the sole level, from that of the rest pose.
func _level_sole(rig: Skeleton3D, foot: int, bare: Vector3) -> Vector3:
	var named: StringName = rig.get_bone_name(foot)
	if not standing.has(named):
		return bare
	var rest: Basis = rig.get_bone_global_rest(foot).basis.orthonormalized()
	return rest * (Basis(standing[named]) * (rest.inverse() * bare))


# How far the hips must come down for a leg to reach [param ankle].
func _shortfall(rig: Skeleton3D, side: int, ankle: Vector3, up: Vector3) -> float:
	var hip: Vector3 = rig.get_bone_global_pose(legs[side * 3]).origin
	var knee: Vector3 = rig.get_bone_global_pose(legs[side * 3 + 1]).origin
	var shin: Vector3 = rig.get_bone_global_pose(legs[side * 3 + 2]).origin
	var most: float = LANDING if gait.flight.steepness() < Gait.GENTLE else STRAIGHT
	var reach: float = (hip.distance_to(knee) + knee.distance_to(shin)) * most
	var gap: Vector3 = hip - ankle
	var high: float = gap.dot(up)
	var across: float = (gap - up * high).length()
	if across >= reach:
		return SINK
	return maxf(0.0, high - sqrt(reach * reach - across * across))


## The clips, fitted to a skeleton whose hips rest at [param hips_at] and
## whose positions are scaled by [param motion]. A cycle at a run takes
## [param run_length] and at a walk [param walk_length], the same as on the flat:
## a clip fading out is played at the speed of the one coming in, so if their
## lengths differed it would race through its steps. The clips turn each foot
## from the skeleton's rest, so [param standing] puts that on the angle the boot
## is level at.
static func fitted(hips_at: Vector3, motion: float, walk_length: float,
		run_length: float,
		standing: Dictionary[StringName, Quaternion] = {}) -> Dictionary[StringName, Animation]:
	var found: Dictionary[StringName, Animation] = {}
	for named: StringName in CLIPS.get_animation_list():
		var clip_copy: Animation = CLIPS.get_animation(named).duplicate(true) as Animation
		var pace: float = (run_length if named.ends_with("_Run") else walk_length) / clip_copy.length
		for track: int in clip_copy.get_track_count():
			_retime(clip_copy, track, pace)
			_stand(clip_copy, track, standing)
			if clip_copy.track_get_type(track) != Animation.TYPE_POSITION_3D:
				continue
			for key: int in clip_copy.track_get_key_count(track):
				var place: Vector3 = clip_copy.track_get_key_value(track, key)
				var at: Vector3 = place * hips_at.y + Vector3(hips_at.x, 0.0, hips_at.z)
				clip_copy.track_set_key_value(track, key, at / motion)
		clip_copy.length *= pace
		found[named] = clip_copy
	return found


# Turns a foot's or toes' keys from the rest pose to the standing one. The toes
# hang from the foot, so the foot's own turn comes back out of theirs.
static func _stand(clip_copy: Animation, track: int,
		standing: Dictionary[StringName, Quaternion]) -> void:
	var bone: StringName = clip_copy.track_get_path(track).get_concatenated_subnames()
	if not standing.has(bone) or clip_copy.track_get_type(track) != Animation.TYPE_ROTATION_3D:
		return
	var from: Quaternion = Quaternion.IDENTITY
	if String(bone).ends_with("Toes"):
		var foot: StringName = StringName(String(bone).replace("Toes", "Foot"))
		from = standing.get(foot, Quaternion.IDENTITY)
	for key: int in clip_copy.track_get_key_count(track):
		var turn: Quaternion = clip_copy.track_get_key_value(track, key)
		clip_copy.track_set_key_value(track, key, from.inverse() * turn * standing[bone])


# Stretches a track's keys by [param pace], from whichever end keeps their order.
static func _retime(clip_copy: Animation, track: int, pace: float) -> void:
	var count: int = clip_copy.track_get_key_count(track)
	for i: int in count:
		var key: int = i if pace < 1.0 else count - 1 - i
		clip_copy.track_set_key_time(track, key, clip_copy.track_get_key_time(track, key) * pace)
