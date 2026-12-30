extends Node
## Puts one person's two hands on a lever or the capstan. They step up to it, the clip
## plays, and the iron moves on the clip's own clock, so bar and palms travel together.
## Both twins' clips are baked in Blender by tools/anim/lever_clips.py, which has the same
## measurements: change both. With no clip to play, [method pull] and [method turn] say so,
## and whoever asked moves the machine without hands.

enum Job { NONE, PULL, TUG, TURN, SLIP }

const Pose = preload("res://scripts/great_mooring/lift_pose.gd")
const Blend = preload("res://scripts/great_mooring/lift_blend.gd")
const CLIPS: String = "res://assets/placeholder/anims/lever/%s/%s.glb"
const PULL: StringName = &"Pull_Lever"
const HEAVE: StringName = &"Heave_Capstan"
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
const PULLED: float = 1.2
## The capstan: how far out its posts are, how far behind one they push from, one turn.
const OUT: float = 0.92
const BEHIND: float = 0.56
const NOTCH: float = PI / 3.0
const CATCH: float = 1.0 / 3.0
const TURNED: float = 1.0
const LETS_GO: float = 34.0 / 30.0
const HEAVED: float = 1.5
## Where the clip is, by the seconds gone, when the thing won't move: a strain, another, and
## the way in played backwards.
const TUGS: Array[Vector2] = [Vector2(0, 0), Vector2(0.3, 0.3), Vector2(0.42, 0.42),
	Vector2(0.52, 0.34), Vector2(0.64, 0.43), Vector2(0.78, 0.3), Vector2(1.02, 0.05)]
const SLIPS: Array[Vector2] = [Vector2(0, 0), Vector2(0.333, 0.333), Vector2(0.48, 0.47),
	Vector2(0.57, 0.43), Vector2(0.70, 0.48), Vector2(0.86, 0.333), Vector2(1.14, 0.05)]
## Metres a second, on average, up to the machine. At its quickest it is still a walk.
const PACE: float = 2.2
## Near enough to take hold while the feet are still settling.
const CLOSE: float = 0.18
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


## Pulls [param handle] over towards them. [param moves] is called as it starts to go and
## [param lands] as it stops, once each whatever happens on the way.
## Returns whether there are hands to do it.
func pull(handle: Node3D, moves: Callable, lands: Callable = Callable()) -> bool:
	return _begin(Job.PULL, handle, PULL, moves, lands)


## Pulls and gets nowhere. [param moves] is called as they find that out.
func tug(handle: Node3D, moves: Callable) -> bool:
	return _begin(Job.TUG, handle, PULL, moves, Callable())


## Heaves [param capstan] round one notch, and another for as long as [param again] says so.
## [param moves] is told each notch, 0 to 1, on every tick of it, and [param lands] its end.
func turn(capstan: Node3D, moves: Callable, lands: Callable, again: Callable) -> bool:
	_again = again
	return _begin(Job.TURN, capstan, HEAVE, moves, lands)


## Too heavy for one.
func slip(capstan: Node3D, moves: Callable) -> bool:
	return _begin(Job.SLIP, capstan, HEAVE, moves, Callable())


func is_busy() -> bool:
	return _job != Job.NONE


## Whether the capstan is going round, and another press asks for more.
func is_turning() -> bool:
	return _job == Job.TURN and not _stepping and _time >= CATCH


func _begin(job: Job, iron: Node3D, clip: StringName, moves: Callable, lands: Callable) -> bool:
	if is_busy() or not _can_play(clip):
		return false
	_job = job
	_iron = iron
	_moves = moves
	_lands = lands
	_told = 0
	_time = 0.0
	_shown = 0.0
	_bare = false
	_turned_from = iron.rotation.y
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
	if job in [Job.PULL, Job.TUG]:
		iron.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plan_steps()
	_stepping = _legs[-1] > CLOSE / PACE or player == null
	_face(0.19)
	if not _stepping:
		_take_hold(clip)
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
	return ResourceLoader.exists(path) and _body.learn(clip, path)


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
			_show_at(_time, delta)
			_iron.rotation.x = lean(_time)
			_tell(BAR_GOES, 0, _moves)
			_tell(BAR_LANDS, 1, _lands)
			if _time >= (BAR_LANDS + 0.1 if _bare else PULLED) or _time > 0.93 and _is_leaving():
				_finish()
		Job.TUG:
			_show_at(_along(TUGS), delta)
			_iron.rotation.x = lean(_shown)
			_tell(TUGS[1].x, 0, _moves)
			if _time >= TUGS[-1].x:
				_iron.rotation.x = -SWING
				_finish()
		Job.TURN:
			_heave(delta)
		Job.SLIP:
			_show_at(_along(SLIPS), delta)
			_carry_round(turned(_shown), delta)
			_tell(SLIPS[1].x, 0, _moves)
			if _time >= SLIPS[-1].x:
				_iron.rotation.y = _turned_from
				_finish()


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
	elif _time >= (TURNED if _bare else HEAVED) or _time > LETS_GO + 0.1 and _is_leaving():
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
	if _job in [Job.PULL, Job.TUG]:
		return -frame.z
	return Vector3.UP.cross(_post_way()).normalized()


func _post_way() -> Vector3:
	return _iron.global_basis.z.rotated(Vector3.UP, NOTCH * _post).normalized()


# Which post they took, counted from the capstan's own first.
var _post: int = 0


func _stand() -> Vector3:
	var at: Vector3 = _iron.global_position - _ahead() * STAND
	if _job in [Job.TURN, Job.SLIP]:
		at = _iron.global_position + _post_way() * OUT - _ahead() * BEHIND
	at.y = person.global_position.y
	return at


func _plan_steps() -> void:
	var from: Vector3 = person.global_position
	if _job in [Job.TURN, Job.SLIP]:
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
	if _job in [Job.PULL, Job.TUG]:
		# Round the corner of the block, and round its side from behind it.
		var frame: Basis = (_iron.get_parent() as Node3D).global_basis
		var local: Vector3 = frame.inverse() * (from - _iron.global_position)
		var side: float = 1.0 if local.x > 0.0 else -1.0
		if local.z < 0.0 and absf(local.x) < 0.76:
			_path.append(from + frame * Vector3(side * 0.76 - local.x, 0, 0))
		if local.z < 0.44:
			_path.append(from + frame * Vector3(side * 0.52 - local.x, 0, STAND - local.z))
	_path.append(_stand())
	_legs = [0.0]
	for i: int in range(1, _path.size()):
		_legs.append(_legs[-1] + _path[i - 1].distance_to(_path[i]) / PACE)


func _step(delta: float) -> void:
	var whole: float = _legs[-1]
	var gone: float = whole * smoothstep(0.0, whole, _time)
	var goal: Vector3 = _path[-1]
	for i: int in range(1, _path.size()):
		if gone < _legs[i]:
			goal = _path[i - 1].lerp(_path[i], inverse_lerp(_legs[i - 1], _legs[i], gone))
			break
	_move_to(goal, delta)
	var crew: Crewmate = person as Crewmate
	if _time < whole or crew and not crew.has_turned(0.08) and _time < whole + 1.0:
		return
	_stepping = false
	var clip: StringName = PULL if _job in [Job.PULL, Job.TUG] else HEAVE
	if _flat(_stand() - person.global_position).length() > MISSED:
		_time = BAR_GOES if clip == PULL else CATCH
		_let_go()
	else:
		_time = 0.0
		_take_hold(clip)


func _take_hold(clip: StringName) -> void:
	if person is Player3D:
		(person as Player3D).reset_motion()
	_slide_from = person.global_position
	_sliding = true
	_face(0.12)
	var crew: CrewAnimator = person.get_node_or_null(^"Animator") as CrewAnimator
	var plays: bool = crew.direct(clip, &"hold", 0.0, 0.16) if crew \
			else _body.direct(clip, &"hold", 0.0, 0.16)
	if not plays:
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
		# The last few centimetres, under the step the clip takes.
		var there: Vector3 = _slide_from.lerp(_stand(), smoothstep(0.0, 0.2, _time))
		_move_to(there, delta)
		_sliding = _time < 0.2
	elif _job in [Job.PULL, Job.TUG] \
			and _flat(_stand() - person.global_position).length() > MISSED:
		_let_go()
		return
	if seconds >= _shown:
		_clock.advance(seconds - _shown)
	else:
		_clock.seek(seconds, true)
	_shown = seconds


func _along(keys: Array[Vector2]) -> float:
	for i: int in range(1, keys.size()):
		if _time < keys[i].x:
			return lerpf(keys[i - 1].y, keys[i].y, smoothstep(keys[i - 1].x, keys[i].x, _time)
					if i > 1 else inverse_lerp(keys[0].x, keys[1].x, _time))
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
