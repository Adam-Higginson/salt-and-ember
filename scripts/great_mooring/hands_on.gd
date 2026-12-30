extends Node
## Puts one person's two hands on a lever, a valve wheel or the capstan. They step up to it,
## the clip plays, and the iron moves on the clip's own clock, so bar and palms travel together.
## Both twins' clips are baked in Blender by tools/anim/lever_clips.py, which has the same
## measurements: change both. With no clip to play, [method pull] and the rest say so, and
## whoever asked moves the machine without hands.

enum Job { NONE, PULL, TUG, TURN, SLIP, WHEEL, STICK }

const Pose = preload("res://scripts/great_mooring/lift_pose.gd")
const Blend = preload("res://scripts/great_mooring/lift_blend.gd")
const CLIPS: String = "res://assets/placeholder/anims/lever/%s/%s.glb"
const CLIP_OF: Dictionary[Job, StringName] = {Job.PULL: &"Pull_Lever", Job.TUG: &"Tug_Lever",
	Job.TURN: &"Heave_Capstan", Job.SLIP: &"Slip_Capstan", Job.WHEEL: &"Turn_Wheel",
	Job.STICK: &"Tug_Wheel"}
const HOLD: StringName = &"Hold_Lever"
## A lever, on the floor it stands on: how high its pivot is, how far up from there the bar,
## how far it leans each way, and how thick the bar is for small hands to close round.
const PIVOT: float = 0.42
const ARM: float = 0.52
const SWING: float = 0.5
const GRIP: float = 0.017
## How far in front of the pivot they stand.
const STAND: float = 0.5
const BAR_GOES: float = 0.30
const BAR_LANDS: float = 0.767
const PULLED: float = 1.5
## Where in the pull the bar is still and can be held for as long as it takes.
const HOLD_AT: float = 26.0 / 30.0
## The capstan: how far out its posts are, how far behind one they push from, one turn.
const OUT: float = 0.92
const BEHIND: float = 0.87
const NOTCH: float = PI / 3.0
const CATCH: float = 1.0 / 3.0
const TURNED: float = 1.0
const LETS_GO: float = 34.0 / 30.0
const HEAVED: float = 1.6
## A wheel: how far ahead its rim is, how high its middle, how big round.
const RIM: float = 0.40
const HUB: float = 0.90
const WIDE: float = 0.30
const WHEEL_GOES: float = 0.30
const WHEEL_LANDS: float = 1.70
const WHEELED: float = 2.25
## How far round it has gone, in degrees, by the seconds: the two hands take turns.
const WHEEL: Array[Vector2] = [Vector2(0.30, 0), Vector2(0.66, 62), Vector2(0.90, 76),
	Vector2(1.14, 105), Vector2(1.60, 177), Vector2(1.70, 180)]
## How far each gives when it won't move, by the seconds. The lever's is in radians: it has
## slack in it, and then it jams.
const TUG_GIVES: Array[Vector2] = [Vector2(0.32, 0), Vector2(0.52, 0.22),
	Vector2(0.70, 0.07), Vector2(0.90, 0.40), Vector2(1.10, 0.37), Vector2(1.26, 0)]
const SLIP_GIVES: Array[Vector2] = [Vector2(CATCH, 0), Vector2(0.44, 2.6), Vector2(0.80, 2.2),
	Vector2(0.96, 0)]
const WHEEL_GIVES: Array[Vector2] = [Vector2(0.30, 0), Vector2(0.48, 7),
	Vector2(0.68, 0), Vector2(0.86, 10), Vector2(1.04, 8), Vector2(1.18, 0)]
## When each of those is over, and when the hands are off it and they may walk away.
const TUGGED: Vector2 = Vector2(1.9, 1.42)
const SLIPPED: Vector2 = Vector2(1.8, 1.38)
const STUCK: Vector2 = Vector2(1.75, 1.42)
## The quickest they walk up to a machine, in metres a second, and what getting going and
## stopping add to the time it takes.
const PACE: float = 2.4
const STARTS: float = 0.08
const STOPS: float = 0.16
## The hands are already on their way for the last of it.
const EARLY: float = 0.1
## Near enough to take hold while the feet are still settling.
const CLOSE: float = 0.18
## How far Clem may still have to turn, in radians, and reach for it meanwhile.
const TURNING: float = 0.75
const MISSED: float = 0.1

## Who this is, and the looks that may borrow the player's camera and controls meanwhile.
var person: Node3D
var look: Node

var _job: Job = Job.NONE
var _stepping: bool = false
var _bare: bool = false
var _time: float = 0.0
var _shown: float = 0.0
var _iron: Node3D
var _turned_from: float = 0.0
var _moves: Callable
var _lands: Callable
var _again: Callable
var _keeps: Callable
var _keeping: bool = false
var _told: int = 0
var _path: PackedVector3Array = []
var _legs: PackedFloat32Array = []
var _slide_from: Vector3
var _sliding: bool = false
var _body: CharacterModel
var _knife: Pose = Pose.new()
# The toolbar slot the launchers were in hand from, and the one chosen meanwhile.
var _launchers: int = -1
var _emptied: int = -1
var _blend: Blend
var _clock: AnimationPlayer
var _mode: AnimationMixer.AnimationCallbackModeProcess


func _init(whose: Node3D, looks: Node) -> void:
	person = whose
	look = looks


## The lever's lean this far into the clip, in radians: away, then towards whoever pulls it,
## with a knock as it lands.
static func lean(seconds: float) -> float:
	var gone: float = clampf(inverse_lerp(BAR_GOES, BAR_LANDS, seconds), 0.0, 1.0)
	var knock: float = clampf((seconds - BAR_LANDS) / 0.10, 0.0, 1.0)
	return SWING * (2.0 * smoothstep(0.0, 1.0, pow(gone, 1.25)) - 1.0) - 0.045 * sin(PI * knock)


## How much of its turn the capstan has made this far into the clip.
static func turned(seconds: float) -> float:
	return smoothstep(CATCH, TURNED, seconds)


## How far a wheel has gone round this far into the clip, in radians. The same curve through
## the keys as Blender draws: never past one, and never stopping at one on the way.
static func wheeled(seconds: float) -> float:
	var last: int = WHEEL.size() - 1
	if seconds <= WHEEL[0].x or seconds >= WHEEL[last].x:
		return deg_to_rad(WHEEL[0].y if seconds <= WHEEL[0].x else WHEEL[last].y)
	var i: int = 0
	while seconds >= WHEEL[i + 1].x:
		i += 1
	var wide: float = WHEEL[i + 1].x - WHEEL[i].x
	return deg_to_rad(_between(WHEEL[i].y, WHEEL[i + 1].y, _slope(i) * wide,
			_slope(i + 1) * wide, (seconds - WHEEL[i].x) / wide))


static func _between(a: float, b: float, leaves: float, arrives: float,
		share: float) -> float:
	return bezier_interpolate(a, a + leaves / 3.0, b - arrives / 3.0, b, share)


static func _slope(i: int) -> float:
	if i == 0 or i == WHEEL.size() - 1:
		return 0.0
	var before: Vector2 = WHEEL[i] - WHEEL[i - 1]
	var after: Vector2 = WHEEL[i + 1] - WHEEL[i]
	var m: float = before.y / before.x
	var n: float = after.y / after.x
	return 0.0 if m * n <= 0.0 else 2.0 * m * n / (m + n)


## Pulls [param handle] over towards them. [param moves] is called as it starts to go and
## [param lands] as it stops, once each whatever happens on the way. They hang on to it for as
## long as [param keeps] says so, if it's given. Returns whether there are hands to do it.
func pull(handle: Node3D, moves: Callable, lands: Callable = Callable(),
		keeps: Callable = Callable()) -> bool:
	_keeps = keeps
	return _begin(Job.PULL, handle, moves, lands)


## Pulls and gets nowhere. [param moves] is called as they find that out.
func tug(handle: Node3D, moves: Callable) -> bool:
	return _begin(Job.TUG, handle, moves, Callable())


## Heaves [param capstan] round one notch, and another for as long as [param again] says so.
## [param moves] is told each notch, 0 to 1, on every tick of it, and [param lands] its end.
func turn(capstan: Node3D, moves: Callable, lands: Callable, again: Callable) -> bool:
	_again = again
	return _begin(Job.TURN, capstan, moves, lands)


## Too heavy for one.
func slip(capstan: Node3D, moves: Callable) -> bool:
	return _begin(Job.SLIP, capstan, moves, Callable())


## Turns [param wheel] half round, clockwise as they see it. [param moves] is called as it
## starts to go and [param lands] as it stops, once each whatever happens on the way.
func wheel_round(wheel: Node3D, moves: Callable, lands: Callable = Callable()) -> bool:
	return _begin(Job.WHEEL, wheel, moves, lands)


## The same wheel, and something has hold of it.
func stick(wheel: Node3D, moves: Callable) -> bool:
	return _begin(Job.STICK, wheel, moves, Callable())


func is_busy() -> bool:
	return _job != Job.NONE


## Whether they're hanging on to a lever until somebody else is done.
func is_keeping() -> bool:
	return _keeping


## Whether the capstan is going round, and another press asks for more.
func is_turning() -> bool:
	return _job == Job.TURN and not _stepping and _time >= CATCH


func _begin(job: Job, iron: Node3D, moves: Callable, lands: Callable) -> bool:
	if is_busy() or not _can_play(CLIP_OF[job]):
		return false
	_job = job
	_iron = iron
	_moves = moves
	_lands = lands
	_told = 0
	_time = 0.0
	_shown = 0.0
	_bare = false
	_keeping = false
	_turned_from = iron.rotation.z if job in [Job.WHEEL, Job.STICK] else iron.rotation.y
	if not is_instance_valid(_blend):
		_blend = Blend.new()
		_blend.watch(person)
	_blend.begin()
	var player: Player3D = person as Player3D
	if player:
		_knife.prepare(player)
		_free_hands(player)
		player.controls_enabled = false
		player.reset_motion()
	# The clip's clock ticks with the physics. A lever drawn between ticks would trail the
	# hands. The capstan is drawn between them, as the person walking it round is.
	if job != Job.TURN:
		iron.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plan_steps()
	_stepping = _legs[-1] > CLOSE or player == null
	_face(0.19)
	if not _stepping:
		_take_hold()
	return true


func _can_play(clip: StringName) -> bool:
	var player: Player3D = person as Player3D
	if player and (not player.is_on_floor() or player.is_dodging() or player.is_stumbling()):
		return false
	_body = null
	for child: Node in person.find_children("*", "Node3D", true, false):
		var model: CharacterModel = child as CharacterModel
		if model and model.skeleton:
			_body = model
			break
	if not _body:
		return false
	# Clem is always the other one.
	var boy: bool = (Game.look == PlayerLook.Body.BOY) == (player != null)
	var path: String = CLIPS % ["boy" if boy else "girl", clip]
	if not ResourceLoader.exists(path) or not _body.learn(clip, path):
		return false
	if clip == CLIP_OF[Job.PULL] and _keeps.is_valid():
		path = path.replace(clip, HOLD)
		if ResourceLoader.exists(path) and _body.learn(HOLD, path):
			_line_up(_body.clip_of(HOLD), _body.clip_of(clip))
		else:
			_keeps = Callable()
	return true


# A learnt clip is moved so that it starts where they stand, and the hold starts with the hips
# well back. This puts it where the pull has them.
static func _line_up(holds: Animation, pulls: Animation) -> void:
	for track: int in holds.get_track_count():
		if holds.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var same: int = pulls.find_track(holds.track_get_path(track), Animation.TYPE_POSITION_3D)
		if same < 0:
			continue
		var off: Vector3 = pulls.position_track_interpolate(same, HOLD_AT) \
				- holds.position_track_interpolate(track, 0.0)
		for key: int in holds.track_get_key_count(track):
			var at: Vector3 = holds.track_get_key_value(track, key)
			holds.track_set_key_value(track, key, at + off)


func _physics_process(delta: float) -> void:
	if not is_busy() or not is_instance_valid(_iron) or not is_instance_valid(person):
		return
	_time += delta
	# A look that ends early gives the controls back. The hands are still on the bar.
	if person is Player3D and not _bare and not _looking():
		(person as Player3D).controls_enabled = false
	if _stepping:
		_step(delta)
		return
	match _job:
		Job.PULL:
			if _keeping:
				_keep(delta)
				return
			_show_at(_time, delta)
			_iron.rotation.x = lean(_time)
			_tell(BAR_GOES, 0, _moves)
			_tell(BAR_LANDS, 1, _lands)
			if _time >= HOLD_AT and _keeps.is_valid() and not _bare:
				_keeping = true
				_play(HOLD, &"loop", 0.0, 0.12)
			elif _is_over(PULLED, BAR_LANDS + 0.1, 1.08):
				_finish()
		Job.WHEEL:
			_show_at(_time, delta)
			_iron.rotation.z = _turned_from - wheeled(_time)
			_tell(WHEEL_GOES, 0, _moves)
			_tell(WHEEL_LANDS, 1, _lands)
			if _is_over(WHEELED, WHEEL_LANDS, 1.92):
				_finish()
		Job.TURN:
			_heave(delta)
		Job.TUG:
			_iron.rotation.x = _give(TUG_GIVES) - SWING
			_refuse(TUGGED, TUG_GIVES, delta)
		Job.SLIP:
			_iron.rotation.y = _turned_from + deg_to_rad(_give(SLIP_GIVES))
			_refuse(SLIPPED, SLIP_GIVES, delta)
		Job.STICK:
			_iron.rotation.z = _turned_from - deg_to_rad(_give(WHEEL_GIVES))
			_refuse(STUCK, WHEEL_GIVES, delta)


func _is_over(ends: float, ends_bare: float, may_leave: float) -> bool:
	return _time >= (ends_bare if _bare else ends) or _time > may_leave and _is_leaving()


# It won't move: what they do about that, and then home. [param ends] is when it's over and
# when they may leave.
func _refuse(ends: Vector2, gives: Array[Vector2], delta: float) -> void:
	_show_at(_time, delta)
	_tell(gives[1].x, 0, _moves)
	if _is_over(ends.x, gives[-1].x, ends.y):
		_finish()


# Hanging off the bar until whatever they're waiting for is done.
func _keep(delta: float) -> void:
	if _flat(_stand() - person.global_position).length() > MISSED:
		# Somebody has moved them on.
		_keeping = false
		_let_go()
		_finish()
		return
	_clock.advance(delta)
	if _keeps.is_valid() and _keeps.call():
		return
	_keeping = false
	_keeps = Callable()
	_time = HOLD_AT
	_shown = HOLD_AT
	_play(CLIP_OF[Job.PULL], &"hold", HOLD_AT, 0.12)


func _heave(delta: float) -> void:
	if _told == 0 and _time >= CATCH:
		_told = 1
	_show_at(_time, delta)
	if _told == 1:
		var share: float = turned(_time)
		_carry_round(share, delta)
		_moves.call(share)
		if _time >= TURNED:
			_told = 2
			_lands.call()
	if _told == 2 and not _bare and _time < LETS_GO and _again.call():
		# The same pose as at the start of the turn, so they never let go.
		_turned_from += NOTCH
		_time = CATCH + maxf(0.0, _time - TURNED)
		_told = 1
		_moves.call(0.0)
	elif _time >= (TURNED if _bare else HEAVED) or _time > LETS_GO + 0.18 and _is_leaving():
		_finish()


# Where they push from goes round with the post.
func _carry_round(share: float, delta: float) -> void:
	_iron.rotation.y = _turned_from + share * NOTCH
	if _bare:
		return
	var goal: Vector3 = _stand()
	_move_to(goal, delta)
	_face(0.0)
	if _flat(goal - person.global_position).length() > MISSED:
		_let_go()


func _tell(at: float, number: int, what: Callable) -> void:
	if _told > number or _time < at:
		return
	_told = number + 1
	if not what.is_valid():
		return
	var player: Player3D = person as Player3D
	if player:
		# A look only begins for a player who has their controls.
		player.controls_enabled = true
	what.call()
	if player and not _bare and not _looking():
		player.controls_enabled = false


func _looking() -> bool:
	return look != null and look.has_method(&"is_on") and look.call(&"is_on")


func _is_leaving() -> bool:
	return person is Player3D and not _looking() and Input.get_vector(&"move_left",
			&"move_right", &"move_up", &"move_down").length() > 0.4


# ---------------------------------------------------------------- up to the machine

# Which way the lever faces, or the way the nearest post goes round.
func _ahead() -> Vector3:
	var frame: Basis = (_iron.get_parent() as Node3D).global_basis
	if not _is_capstan():
		return -frame.z
	return Vector3.UP.cross(_post_way()).normalized()


func _is_capstan() -> bool:
	return _job in [Job.TURN, Job.SLIP]


# How far in front of its middle they stand.
func _off() -> float:
	return RIM if _job in [Job.WHEEL, Job.STICK] else STAND


# From where it stood before it gave, if it's only giving.
func _post_way() -> Vector3:
	var frame: Basis = _iron.global_basis
	if _job == Job.SLIP:
		frame = (_iron.get_parent() as Node3D).global_basis * Basis(Vector3.UP, _turned_from)
	return frame.z.rotated(Vector3.UP, NOTCH * _post).normalized()


# Which post they took, counted from the capstan's own first.
var _post: int = 0


func _stand() -> Vector3:
	var at: Vector3 = _iron.global_position - _ahead() * _off()
	if _is_capstan():
		at = _iron.global_position + _post_way() * OUT - _ahead() * BEHIND
	at.y = person.global_position.y
	return at


func _plan_steps() -> void:
	var from: Vector3 = person.global_position
	if _is_capstan():
		var nearest: float = INF
		var best: int = 0
		for i: int in 6:
			_post = i
			var apart: float = _stand().distance_to(from)
			if apart < nearest:
				nearest = apart
				best = i
		_post = best
	_path = [from]
	if not _is_capstan():
		# Round the corner of the block, and round its side from behind it.
		var frame: Basis = (_iron.get_parent() as Node3D).global_basis
		var local: Vector3 = frame.inverse() * (from - _iron.global_position)
		var side: float = 1.0 if local.x > 0.0 else -1.0
		if local.z < 0.0 and absf(local.x) < 0.76:
			_path.append(from + frame * Vector3(side * 0.76 - local.x, 0, 0))
		if local.z < 0.44:
			_path.append(from + frame * Vector3(side * 0.52 - local.x, 0, _off() - local.z))
	_path.append(_stand())
	_legs = [0.0]
	for i: int in range(1, _path.size()):
		_legs.append(_legs[-1] + _path[i - 1].distance_to(_path[i]))


# How far along the way they are: up to a walk, along at it, and slowing down.
func _walked(seconds: float, ends: float) -> float:
	var whole: float = _legs[-1]
	if whole < PACE * (STARTS + STOPS) * 0.5:
		return whole * smoothstep(0.0, ends, seconds)
	if seconds < STARTS:
		return PACE * seconds * seconds / STARTS * 0.5
	if seconds < ends - STOPS:
		return PACE * (seconds - STARTS * 0.5)
	var left: float = maxf(0.0, ends - seconds)
	return whole - PACE * left * left / STOPS * 0.5


func _step(delta: float) -> void:
	var ends: float = _legs[-1] / PACE + (STARTS + STOPS) * 0.5
	var gone: float = _walked(_time, ends)
	var goal: Vector3 = _path[-1]
	for i: int in range(1, _path.size()):
		if gone < _legs[i]:
			goal = _path[i - 1].lerp(_path[i], inverse_lerp(_legs[i - 1], _legs[i], gone))
			break
	_move_to(goal, delta)
	var crew: Crewmate = person as Crewmate
	if _time < ends - EARLY or crew and not crew.has_turned(TURNING) and _time < ends + 1.0:
		return
	_stepping = false
	if _flat(_stand() - person.global_position).length() > MISSED:
		_time = CATCH if _is_capstan() else BAR_GOES
		_let_go()
	else:
		_time = 0.0
		_take_hold()


func _play(clip: StringName, mode: StringName, from: float, over: float) -> bool:
	var crew: CrewAnimator = person.get_node_or_null(^"Animator") as CrewAnimator
	return crew.direct(clip, mode, from, over) if crew else _body.direct(clip, mode, from, over)


func _take_hold() -> void:
	if person is Player3D:
		(person as Player3D).reset_motion()
	_slide_from = person.global_position
	_sliding = true
	_face(0.12)
	if not _play(CLIP_OF[_job], &"hold", 0.0, 0.16):
		_let_go()
		return
	# Carry the last stride in while the boots settle.
	_body._start_carry()
	if person is Player3D:
		_knife._body = _body
	_clock = _body._animator
	_mode = _clock.callback_mode_process
	_clock.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _show_at(seconds: float, delta: float) -> void:
	if _bare:
		_shown = seconds
		return
	if _sliding:
		# The last few centimetres, under the step the clip takes, still slowing down.
		var there: Vector3 = _slide_from.lerp(_stand(), ease(minf(_time / 0.2, 1.0), 0.5))
		_move_to(there, delta)
		_sliding = _time < 0.2
	elif _job != Job.TURN \
			and _flat(_stand() - person.global_position).length() > MISSED:
		_let_go()
		return
	_clock.advance(seconds - _shown)
	_shown = seconds


func _give(keys: Array[Vector2]) -> float:
	for i: int in range(1, keys.size()):
		if _time < keys[i].x:
			return lerpf(keys[i - 1].y, keys[i].y, smoothstep(keys[i - 1].x, keys[i].x, _time))
	return keys[-1].y


func _move_to(goal: Vector3, delta: float) -> void:
	var step: Vector3 = _flat(goal - person.global_position)
	var player: Player3D = person as Player3D
	if not player:
		person.global_position += step
		return
	var hit: KinematicCollision3D = player.move_and_collide(step)
	if hit:
		player.move_and_collide(_flat(hit.get_remainder().slide(hit.get_normal())))
	if _stepping:
		player.travel = step / delta


func _face(seconds: float) -> void:
	var point: Vector3 = person.global_position + _ahead() * 4.0
	var player: Player3D = person as Player3D
	if player and seconds > 0.0:
		player.turn_towards(point, seconds)
	else:
		person.call(&"face_towards", point)


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0, way.z)


# ------------------------------------------------------------------- hands off

# Something is in the way: the machine finishes what it's doing without them.
func _let_go() -> void:
	_bare = true
	_release()


func _finish() -> void:
	if not _bare:
		_release()
	if is_instance_valid(_iron):
		_iron.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_job = Job.NONE
	_keeping = false
	_keeps = Callable()


func _release() -> void:
	_sliding = false
	if is_instance_valid(_clock):
		_clock.callback_mode_process = _mode
		if is_instance_valid(_body) and is_instance_valid(person) and person is Crewmate:
			_body._start_carry()
			(person.get_node(^"Animator") as CrewAnimator).release_pose(0.15)
	_clock = null
	# This lets the player's body go too.
	_knife.finish()
	if is_instance_valid(person) and person is Player3D:
		_rearm(person as Player3D)
	if is_instance_valid(_blend):
		_blend.begin()
		_blend.lifting = false
	if is_instance_valid(person) and person is Player3D:
		(person as Player3D).reset_motion()
		if not _looking():
			(person as Player3D).controls_enabled = true


# There is a launcher in each hand while that slot is chosen, so choose an empty one. With
# none empty, the knife's will do: the knife is already put by.
func _free_hands(player: Player3D) -> void:
	_launchers = -1
	var bar: Toolbar = player.toolbar
	if bar.selected_tool() == null or bar.selected_tool().id != Grapple.TOOL.id:
		return
	var from: int = bar.selected_index
	for i: int in Toolbar.SLOT_COUNT:
		if bar.get_tool(i) == null and bar.get_item(i) == null:
			bar.select(i)
			break
	if bar.selected_index == from:
		bar.select_knife()
	if bar.selected_index != from:
		_launchers = from
		_emptied = bar.selected_index


# Unless they have chosen something else since.
func _rearm(player: Player3D) -> void:
	if _launchers >= 0 and player.toolbar.selected_index == _emptied:
		player.toolbar.select(_launchers)
	_launchers = -1


func _exit_tree() -> void:
	if is_busy() and not _bare:
		_release()
	_job = Job.NONE
	if is_instance_valid(_blend):
		_blend.queue_free()
