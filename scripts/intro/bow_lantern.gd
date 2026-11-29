class_name BowLantern
extends Node3D
## The lantern on the rowing boat's bow pole, as the opening plays (#228): how
## warm he is, and going where the story needs him.
##
## [b]Warmth.[/b] He starts at full flame. [method give_flame] hands some of it
## away over a few seconds (to the buoy's lamp): his flame shrinks and cools
## (his [LanternFace]'s strength, the same look the companion has) and the
## boat's light dims with it, so you can see it cost him. It sets up the ship's
## stove, which he lights with the rest (#231).
##
## [b]Going places.[/b] [method carry_to] floats him, his light and his
## voice to a spot (up on the buoy's platform, beside the lamp) and
## [method send_home] floats them back to the pole. While he's away they
## leave the boat (top level), then rejoin it on arriving home.
##
## [b]Waking and flying (#294).[/b] [method wake] has him yawn and stretch on
## his hook. [method follow] has him go wherever a node goes (the point on the
## [LanternFlight] that a timeline clip moves along), turning gently to face
## the way he's going, plus [member extra_turn] (a clip can key a happy spin);
## [method stop_following] leaves him at a spot, as if carried there with
## [method carry_to].

## Emitted when he has given away the flame he was giving.
signal flame_given
## Emitted when he has finished waking up on his hook.
signal woken

## The least warmth he fades to: dim, but never out. Matches [LanternSpirit].
@export var min_warmth: float = 0.25
## How much warmth he gives or regains a second, while giving.
@export var warmth_per_second: float = 0.3
## How quickly he glides to where he's going: higher is snappier.
@export var glide_response: float = 3.5
## How near counts as arrived, in metres.
@export var arrive_distance: float = 0.08
## How far he bobs up and down while away, in metres.
@export var bob_height: float = 0.05
## His body.
@export var face: LanternFace
## The boat's light that goes with him.
@export var light: Flicker
## His voice (where his speech bubble floats).
@export var voice: Speaker

## A turn added to the way he faces while he follows something, in radians:
## a clip can key it to spin him.
@export var extra_turn: float = 0.0
## How quickly he turns to face the way he's going while following: higher is
## snappier.
@export var turn_response: float = 3.0
## How big the walking lantern's body is against his on the pole (the
## [LanternSpirit] scene draws him at 1.35): [method grow_to_walking] makes
## him that size, so the one can take over from the other unseen.
@export var walking_scale: float = 1.35

## How warm and bright he is, 0 to 1.
var warmth: float = 1.0:
	set(value):
		warmth = clampf(value, min_warmth, 1.0)
		_apply()

## Whether he's away from the pole, or on his way there or back.
var is_away: bool:
	get:
		return _goal != null or _leader != null

var _goal: Node3D = null
## Whether he's on his way back to the pole.
var _returning: bool = false
## Whether he's giving flame away just now.
var _giving: bool = false
var _looking_at: Node3D = null
var _warmth_goal: float = 1.0
var _time: float = 0.0
var _base_energy: float = 1.0
var _base_range: float = 1.0
## Where each part sits on the pole: its position and, for his body, its turn.
var _rest: Dictionary[Node3D, Vector3] = {}
var _rest_yaw: float = 0.0
var _rest_scale: Vector3 = Vector3.ONE
## What he's following, if anything, and the way he was facing.
var _leader: Node3D = null
var _heading_yaw: float = 0.0


func _ready() -> void:
	if light != null:
		_base_energy = light.base_energy
		_base_range = light.omni_range
	for part: Node3D in _parts():
		_rest[part] = part.position
	if face != null:
		_rest_yaw = face.rotation.y
		_rest_scale = face.scale
	_apply()


func _physics_process(delta: float) -> void:
	_time += delta
	if not is_equal_approx(warmth, _warmth_goal):
		var was: float = warmth
		warmth = move_toward(warmth, _warmth_goal, warmth_per_second * delta)
		if not is_equal_approx(was, _warmth_goal) and is_equal_approx(warmth, _warmth_goal) \
				and _warmth_goal < was:
			flame_given.emit()
	if _leader != null:
		_follow_leader(delta)
	elif _goal != null:
		_glide(delta)


## Starts handing away [param amount] of his warmth (a share of full): he
## dims over a few seconds, then [signal flame_given] is emitted.
func give_flame(amount: float) -> void:
	_warmth_goal = maxf(warmth - amount, min_warmth)
	_giving = not is_equal_approx(warmth, _warmth_goal)


## Whether he's still giving away the flame he was asked to.
func is_giving() -> bool:
	return _giving


## Has him wake up on his hook over [param seconds]: a yawn (a stretch up
## and a squash down) and a startled blink, then [signal woken]. Returns the
## tween, so a caller can wait for it.
func wake(seconds: float = 1.2) -> Tween:
	var tween: Tween = create_tween()
	if face == null:
		tween.tween_interval(seconds)
		tween.tween_callback(woken.emit)
		return tween
	var base: Vector3 = face.scale
	face.direct("asleep")
	var step: float = seconds / 4.0
	var stretched: Vector3 = base * Vector3(0.92, 1.16, 0.92)
	var squashed: Vector3 = base * Vector3(1.12, 0.86, 1.12)
	tween.tween_property(face, "scale", stretched, step).set_trans(Tween.TRANS_SINE)
	tween.tween_property(face, "scale", squashed, step).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: face.direct("surprised"))
	tween.tween_property(face, "scale", base, step * 2.0) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(woken.emit)
	return tween


## Has him (with his light and voice) go wherever [param leader] goes, each
## physics step, until [method stop_following].
func follow(leader: Node3D) -> void:
	if leader == null or face == null:
		return
	_leave_the_pole()
	_goal = null
	_leader = leader
	_heading_yaw = face.global_rotation.y


## Grows him to the walking lantern's size over [param seconds] (see
## [member walking_scale]); back on the pole he's his own size again.
func grow_to_walking(seconds: float = 1.0) -> void:
	if face == null:
		return
	var grow: Tween = create_tween()
	var walking: Vector3 = _rest_scale * walking_scale
	grow.tween_property(face, "scale", walking, seconds).set_trans(Tween.TRANS_SINE)


## Whether he's following something just now.
func is_following() -> bool:
	return _leader != null


## Stops following and has him stay at [param spot] (floating there if he
## isn't there yet).
func stop_following(spot: Node3D) -> void:
	_leader = null
	if face != null:
		face.rotation = Vector3(0.0, face.rotation.y, 0.0)
	carry_to(spot)


## Floats him (with his light and voice) to [param spot], turned to look at
## [param watching] if there is one.
func carry_to(spot: Node3D, watching: Node3D = null) -> void:
	_leave_the_pole()
	_goal = spot
	_looking_at = watching
	_returning = false


## Floats him back to the pole.
func send_home() -> void:
	if _goal == null:
		return
	_goal = get_parent() as Node3D
	_looking_at = null
	_returning = true


## Shows or hides his body and his light (not his voice), for when another
## lantern takes his place (the walking [LanternSpirit], #294).
func set_shown(shown: bool) -> void:
	for part: Node3D in [face, light]:
		if part != null:
			part.visible = shown


## Moves his parts at once, so his body is at [param point]. Meant for while
## he's away from the pole.
func jump_to(point: Vector3) -> void:
	if face == null:
		return
	var move: Vector3 = point - face.global_position
	for part: Node3D in _parts():
		part.global_position += move
		part.reset_physics_interpolation()


## Whether he's arrived at the spot he was sent to (or back on the pole).
func has_arrived() -> bool:
	if _goal == null:
		return true
	return face.global_position.distance_to(_goal_point()) <= arrive_distance


## How strong his flame is for how warm he is, 0 to 1: never quite out.
func flame_strength() -> float:
	return remap(warmth, min_warmth, 1.0, 0.35, 1.0)


# His parts stop riding the boat (top level), staying where they are.
func _leave_the_pole() -> void:
	for part: Node3D in _parts():
		if part.top_level:
			continue
		var here: Vector3 = part.global_position
		part.top_level = true
		part.global_position = here
		part.reset_physics_interpolation()


# One step of following: where the leader is, turning gently to face the
# way he's moving (plus any keyed spin), leaning a little into the turn.
func _follow_leader(delta: float) -> void:
	var move: Vector3 = _leader.global_position - face.global_position
	for part: Node3D in _parts():
		part.global_position += move
	var flat: Vector2 = Vector2(move.x, move.z)
	var turn: float = 1.0 - exp(-turn_response * delta)
	var before: float = _heading_yaw
	if flat.length() > 0.002:
		_heading_yaw = lerp_angle(_heading_yaw, atan2(-move.x, -move.z), turn)
	var lean: float = clampf(angle_difference(before, _heading_yaw) * 8.0, -0.4, 0.4)
	face.rotation = Vector3(0.0, _heading_yaw + extra_turn,
			lerpf(face.rotation.z, lean, turn))


func _parts() -> Array[Node3D]:
	var parts: Array[Node3D] = []
	for part: Node3D in [face, light, voice]:
		if part != null:
			parts.append(part)
	return parts


# Where his body should be: the spot (bobbing a little), or its place on the
# pole once he's headed home.
func _goal_point() -> Vector3:
	if _returning:
		return get_parent_node_3d().to_global(_rest[face])
	return _goal.global_position + Vector3.UP * sin(_time * TAU * 0.6) * bob_height


func _glide(delta: float) -> void:
	var step: float = 1.0 - exp(-glide_response * delta)
	var goal: Vector3 = _goal_point()
	var before: Vector3 = face.global_position
	var after: Vector3 = before.lerp(goal, step)
	var move: Vector3 = after - before
	for part: Node3D in _parts():
		part.global_position += move
	if _looking_at != null:
		var look: Vector3 = _looking_at.global_position - face.global_position
		if Vector2(look.x, look.z).length() > 0.01:
			face.rotation.y = lerp_angle(face.rotation.y, atan2(-look.x, -look.z),
					1.0 - exp(-6.0 * delta))
	if _returning and face.global_position.distance_to(goal) <= arrive_distance:
		_rejoin()


# Back on the pole: the parts ride the boat again.
func _rejoin() -> void:
	for part: Node3D in _parts():
		part.top_level = false
		part.position = _rest[part]
		part.reset_physics_interpolation()
	if face != null:
		face.rotation.y = _rest_yaw
		face.scale = _rest_scale
	_goal = null
	_returning = false


# His flame and the boat's light follow his warmth.
func _apply() -> void:
	if face != null:
		face.strength = flame_strength()
	if light != null:
		light.base_energy = _base_energy * lerpf(0.35, 1.0, warmth)
		light.omni_range = _base_range * lerpf(0.55, 1.0, warmth)
