class_name RopeSwing
extends Node3D
## A rope you jump to, pump and leap from (#1204). Put this node where the rope is tied and
## it hangs straight down, swaying along its own X. Jump so your hands come near the bottom
## of it and you have it, with the speed you brought. Nothing but you ever lets go.
##
## The stick pumps the swing, brakes it or curves it; jump leaps off; a tap of sneak drops;
## holding sneak steadies the rope, and the stick then turns you round. The player is moved
## by a [ChainSwing] and [method CharacterBody3D.move_and_slide], so it can never take them
## through anything.

signal caught
## [param leapt] is false for a drop.
signal released(leapt: bool)

const CLIP: StringName = &"Hook_Hang"
## Below this flat speed there is no "way you are swinging", so any push pumps.
const STILL: float = 0.35
## How much rope hangs below your hands, in metres.
const TAIL: float = 0.35

@export var player: Player3D
@export var feel: RopeSwingFeel = preload("res://data/grapple/rope_swing_feel.tres")
## Where a leap may be helped to land: a point a step in from each edge.
@export var landings: Array[Marker3D] = []

var _weight: ChainSwing = null
var _sim: SwingFeel = SwingFeel.new()
var _controls: int = 0
var _was_at: Vector3 = Vector3.ZERO
var _ahead: Vector3 = Vector3.FORWARD
var _time: float = 0.0
var _ride_time: float = 0.0
var _cooldown: float = 0.0
# From where the swing has you to where you caught it, easing away.
var _offset: Vector3 = Vector3.ZERO
# A jump pressed just before the catch, and one waiting for the grip to settle.
var _early: float = 0.0
var _jump_waiting: bool = false
# How long sneak has been down since it was pressed on the rope, or -1.
var _sneak_held: float = -1.0
var _was_airborne: bool = false
# The flat speed of a leap or drop, held until they land or push back.
var _flight: Vector3 = Vector3.ZERO
var _flying: bool = false
var _level: Tween = null
var _fist: Fist = null
# Where the palm is drawn, and where on the hand that is.
var _palm: Vector3 = Vector3.ZERO
var _seat: Vector3 = Vector3.ZERO
var _was_aside: bool = false
var _rope: RopeLine = RopeLine.new()
var _tail: RopeLine = RopeLine.new()

@onready var _model: Node3D = player.get_node(^"Model") as Node3D
@onready var _character: CharacterModel = player.get_node(^"Model/Character") as CharacterModel


func _ready() -> void:
	add_to_group(HomeKeeper.BUSY)
	_rope.radius = 0.028
	_tail.radius = 0.034
	add_child(_rope)
	add_child(_tail)
	_character.learn(CLIP, Grapple.CLIPS[CLIP])


func _exit_tree() -> void:
	if is_riding():
		_free_player()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if is_riding():
		_ride(delta)
	else:
		_watch(delta)
	_was_airborne = not player.is_on_floor()


func _process(_delta: float) -> void:
	if is_instance_valid(player):
		_draw_rope()


## Whether the rope has the player.
func is_riding() -> bool:
	return _weight != null


## You can't save in the middle of a swing or a leap.
func is_busy() -> bool:
	return is_riding() or _flying


## How far the rope is from hanging straight, in degrees. The empty rope's sway counts.
func angle() -> float:
	return rad_to_deg(_rope_way().angle_to(Vector3.DOWN))


## How fast the rider is going, or zero with nobody on.
func swing_velocity() -> Vector3:
	return _weight.velocity if is_riding() else Vector3.ZERO


## Where the handhold is as the rope hangs now.
func handhold() -> Vector3:
	return global_position + _rope_way() * feel.handhold


## Takes the player onto the rope, with the speed they have.
func take() -> void:
	if is_riding():
		return
	var at: Vector3 = player.global_position
	var out: Vector3 = (at - global_position).normalized()
	# Their flat speed, turned to run along the swing. The arms take up the rise or fall.
	var flat: Vector3 = player.velocity.slide(Vector3.UP)
	var along: Vector3 = flat.slide(out)
	if not along.is_zero_approx():
		along = along.normalized() * flat.length() * feel.catch_keep
	_ahead = flat.normalized() if flat.length() > 0.5 else player.facing.slide(Vector3.UP).normalized()
	_tune()
	# The swing starts on the full rope at once, so how high you caught it costs no speed.
	# Only the body takes a moment to get there.
	var on_the_arc: Vector3 = global_position + out * _length()
	_offset = at - on_the_arc
	_weight = ChainSwing.new(_sim, on_the_arc, along, global_position)
	_hold_to_the_angle()
	player.reset_motion()
	_controls = player.take_controls()
	player.set_physics_process(false)
	_was_at = at
	_flying = false
	_ride_time = 0.0
	_sneak_held = -1.0
	_jump_waiting = _early > 0.0
	_early = 0.0
	if _level != null:
		_level.kill()
	_character.direct(CLIP, &"loop", 0.0, 0.2)
	_grip()
	caught.emit()


## Off the rope with a kick upwards, as the jump button does.
func leap() -> void:
	if not is_riding():
		return
	var speed: Vector3 = _weight.velocity + Vector3.UP * feel.kick
	_release(_nudged(player.global_position, speed), true)


## Lets go with the speed you have.
func drop() -> void:
	if is_riding():
		_release(_weight.velocity, false)


# Closes the right hand round the rope, and puts away whatever it was holding.
func _grip() -> void:
	var stack: CarriedStack3D = player.get_node_or_null(^"CarriedStack") as CarriedStack3D
	if stack != null:
		_was_aside = stack.put_aside
		stack.put_aside = true
	if _character.skeleton == null or not is_instance_valid(_character.right_hand):
		return
	if _fist == null:
		_fist = Fist.new()
		_character.skeleton.add_child(_fist)
		_fist.fit(_character)
	_fist.active = true
	_seat = _character.knife_contact()
	_palm = player.global_position + Vector3.UP * feel.hang_height
	if not _character.hands_placed.is_connected(_on_hands_placed):
		_character.hands_placed.connect(_on_hands_placed)


func _open_hand() -> void:
	var stack: CarriedStack3D = player.get_node_or_null(^"CarriedStack") as CarriedStack3D
	if stack != null:
		stack.put_aside = _was_aside
	if _fist != null:
		_fist.active = false
	if _character.hands_placed.is_connected(_on_hands_placed):
		_character.hands_placed.disconnect(_on_hands_placed)


# Drawn from the hands as they are this frame, so the rope never trails them.
func _on_hands_placed() -> void:
	_palm = _character.right_hand.global_transform * _seat
	_draw_rope()


func _length() -> float:
	return feel.handhold + feel.hang_height


# The sliders may be changed while the game runs.
func _tune() -> void:
	_sim.gravity = feel.gravity


func _watch(delta: float) -> void:
	_early = maxf(0.0, _early - delta)
	# Only a press already in the air: the one that left the ground is just a jump.
	if _was_airborne and Input.is_action_just_pressed(&"jump"):
		_early = feel.early_jump_seconds
	if player.is_on_floor():
		_cooldown = 0.0
		_early = 0.0
	_fly()
	if _cooldown <= 0.0 and player.controls_enabled and not player.is_on_floor() \
			and not player.is_dodging() and not player.is_stumbling() and _is_in_reach():
		take()


func _is_in_reach() -> bool:
	var hands: Vector3 = player.global_position + Vector3.UP * feel.hang_height
	var way: Vector3 = _rope_way()
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(hands,
			global_position + way * (feel.handhold - feel.catch_above),
			global_position + way * (feel.handhold + TAIL))
	return hands.distance_to(near) <= feel.catch_radius


# After letting go, goes on at the speed they left with, so holding the stick forward
# doesn't add to the leap. Pushing back slows them, as after any launch.
func _fly() -> void:
	if not _flying:
		return
	if not player.controls_enabled:
		_flying = false
		return
	if player.is_on_floor():
		_flying = false
		player.lunge(_flight.limit_length(9.0) * 0.5)
		return
	if player.stick_direction().dot(_flight.normalized()) < -0.3:
		_flying = false
		return
	Commotion.flying(get_tree(), player.global_position, player.velocity)
	player.fly_along(_flight)


func _ride(delta: float) -> void:
	if player.global_position.distance_to(_was_at) > 3.0:
		# Something else has moved them, so they stay where they were put.
		_free_player()
		player.reset_motion()
		return
	if not player.holds_controls(_controls):
		# A conversation or a scene wants them.
		drop()
		return
	_ride_time += delta
	if _ride_buttons(delta):
		return
	_swing(delta)


# Jump and sneak. Whether that took them off the rope.
func _ride_buttons(delta: float) -> bool:
	if Input.is_action_just_pressed(&"jump"):
		_jump_waiting = true
	if _jump_waiting and _ride_time >= feel.settle_seconds:
		_jump_waiting = false
		leap()
		return true
	if Input.is_action_just_pressed(&"sneak"):
		_sneak_held = 0.0
	elif _sneak_held >= 0.0:
		if Input.is_action_pressed(&"sneak"):
			_sneak_held += delta
		else:
			var tapped: bool = _sneak_held < feel.tap_seconds
			_sneak_held = -1.0
			if tapped:
				drop()
				return true
	return false


func _swing(delta: float) -> void:
	_tune()
	var steadying: bool = _sneak_held >= feel.tap_seconds
	var stick: Vector3 = player.stick_direction()
	var push: Vector3 = Vector3.ZERO
	var damping: float = feel.damping
	if steadying:
		damping = feel.steady_damping
		if not stick.is_zero_approx():
			var turn: float = deg_to_rad(feel.turn_speed) * delta
			_ahead = _ahead.rotated(Vector3.UP, clampf(
					_ahead.signed_angle_to(stick.normalized(), Vector3.UP), -turn, turn))
	else:
		push = _push_of(stick)
	var here: Vector3 = player.global_position
	_weight.step(global_position, _length(), push, damping, delta)
	_hold_to_the_angle()
	_offset *= exp(-3.0 / feel.catch_ease_seconds * delta)
	player.velocity = (_weight.at + _offset - here) / delta
	player.move_and_slide()
	if player.get_slide_collision_count() > 0:
		_offset = Vector3.ZERO
		_weight.bumped(player.global_position, player.velocity)
	else:
		player.velocity = _weight.velocity
	_was_at = player.global_position
	Commotion.flying(get_tree(), player.global_position, _weight.velocity)
	ChainSwing.lean(_model, _weight.up(), _ahead, 14.0, delta)
	_hang_by_hand(_weight.up(), delta)


func _push_of(stick: Vector3) -> Vector3:
	var flat: Vector3 = _weight.velocity.slide(Vector3.UP)
	if flat.length() < STILL:
		return stick * feel.pump
	var way: Vector3 = flat.normalized()
	var along: float = stick.dot(way)
	return way * along * (feel.pump if along > 0.0 else feel.brake) \
			+ (stick - way * along) * feel.steer


# Takes away any speed that would carry the rope past its greatest angle.
func _hold_to_the_angle() -> void:
	var out: Vector3 = _weight.at - global_position
	var now: float = out.angle_to(Vector3.DOWN)
	var most: float = deg_to_rad(feel.max_angle)
	var room: float = 2.0 * feel.gravity * out.length() * (cos(now) - cos(most))
	if room > 0.0:
		_weight.velocity = _weight.velocity.limit_length(sqrt(room))
		return
	# Already as far as it goes: only the way back is open.
	var higher: Vector3 = Vector3.UP.slide(out.normalized()).normalized()
	var climbing: float = _weight.velocity.dot(higher)
	if climbing > 0.0:
		_weight.velocity -= higher * climbing


# Speed for a leap from [param from] at [param speed], helped onto a landing it would only
# just miss.
func _nudged(from: Vector3, speed: Vector3) -> Vector3:
	var flat: Vector3 = speed.slide(Vector3.UP)
	var fall: float = player.get_gravity().length()
	if flat.length() < 0.5 or fall <= 0.0:
		return speed
	var way: Vector3 = flat.normalized()
	for mark: Marker3D in landings:
		var to: Vector3 = mark.global_position - from
		var under: float = speed.y * speed.y - 2.0 * fall * to.y
		if under < 0.0 or way.dot(to) <= 0.0:
			continue
		var seconds: float = (speed.y + sqrt(under)) / fall
		var miss: Vector3 = to.slide(Vector3.UP) - flat * seconds
		var short: float = miss.dot(way)
		if short > 0.0 and short <= feel.nudge_reach and (miss - way * short).length() < 1.5:
			return speed + way * short / maxf(seconds, 0.1)
	return speed


func _release(speed: Vector3, leapt: bool) -> void:
	_free_player()
	if player.controls_enabled:
		player.launch(speed)
		_flight = speed.slide(Vector3.UP)
		_flying = true
	else:
		player.reset_motion()
	released.emit(leapt)


func _free_player() -> void:
	_weight = null
	_cooldown = feel.regrab_seconds
	_jump_waiting = false
	_sneak_held = -1.0
	_character.release_pose(0.2)
	_open_hand()
	_level = ChainSwing.stand_up(_model)
	player.set_physics_process(true)
	player.give_back_controls(_controls)


# Which way the rope runs from where it's tied.
func _rope_way() -> Vector3:
	if is_riding():
		return global_position.direction_to(_weight.at + _offset)
	var sway: float = deg_to_rad(feel.sway_angle) * sin(_time * sqrt(9.8 / maxf(feel.handhold, 0.5)))
	return (global_basis * Vector3(sin(sway), -cos(sway), 0.0)).normalized()


func _hand_bone() -> int:
	var rig: Skeleton3D = _character.skeleton
	return -1 if rig == null else rig.find_bone(_character.bone_name("hand_r"))


# Hangs the body under the hand that has the rope, as the launchers do.
func _hang_by_hand(way: Vector3, delta: float) -> void:
	var bone: int = _hand_bone()
	if bone < 0:
		return
	var rig: Skeleton3D = _character.skeleton
	var hand: Vector3 = _model.global_transform.affine_inverse() * rig.global_transform \
			* rig.get_bone_global_pose(bone).origin
	ChainSwing.hang_by(_model, hand, way, delta)


func _draw_rope() -> void:
	var way: Vector3 = _rope_way()
	var grip: Vector3 = handhold()
	if is_riding():
		way = global_position.direction_to(player.get_global_transform_interpolated().origin
				+ Vector3.UP * feel.hang_height)
		grip = _palm if _character.hands_placed.is_connected(_on_hands_placed) \
				else global_position + way * feel.handhold
	_rope.lay(global_position, grip, 0.0, 0.0)
	_tail.lay(grip, grip + way * TAIL, 0.0, 0.0)
	# Now, not on their next frame: the hands are only placed after everything has run.
	_rope.draw()
	_tail.draw()


# The fingers of the right hand closed as they are round a knife's grip.
class Fist extends SkeletonModifier3D:
	var _curl: Dictionary[int, Quaternion] = {}

	func fit(kid: CharacterModel) -> void:
		var parts: CharacterParts = kid._whole_parts
		if parts == null or not ArmReach.LAYERS.has_animation(parts.knife_hand):
			return
		var shape: Animation = ArmReach.LAYERS.get_animation(parts.knife_hand)
		var rig: Skeleton3D = kid.skeleton
		for track: int in shape.get_track_count():
			var joint: String = shape.track_get_path(track).get_concatenated_subnames()
			var bone: int = rig.find_bone(joint)
			if bone >= 0 and joint.begins_with("Right"):
				_curl[bone] = rig.get_bone_rest(bone).basis.get_rotation_quaternion() \
						* shape.rotation_track_interpolate(track, 0.0)

	func _process_modification() -> void:
		var rig: Skeleton3D = get_skeleton()
		for bone: int in _curl:
			rig.set_bone_pose_rotation(bone, _curl[bone])
