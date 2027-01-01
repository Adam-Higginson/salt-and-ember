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

## Below this flat speed there is no "way you are swinging", so any push pumps.
const STILL: float = 0.35
## How far below the feet ground still counts as about to be landed on, in metres.
const FOOTING: float = 0.5
## How long the drawn rope takes to come to the hands at a catch, and how long the arms
## take to leave it, in seconds.
const TAKE_UP: float = 0.1
const ARMS_LEAVE: float = 0.06
## How much of the rope below the handhold can be caught, in metres.
const TAIL: float = 0.35
## How long the second hand is behind the first, and how long each takes to close.
const SECOND_HAND: float = 0.16
const CLOSING: float = 0.16
## How long the body takes to go into its hang, and out of it again.
const SETTLING: float = 0.18
## How quickly the catch's bow in the rope shakes, and dies.
const WAVE_RATE: float = 24.0
const WAVE_FADE: float = 5.0
## How high the hips are, which a leap turns the model upright about.
const HIPS: float = 0.75
## How long the camera takes to draw back as you catch, and to come home after.
const CAMERA_OUT: float = 0.4
const CAMERA_HOME: float = 0.5
## A swing at least this far out creaks as it turns, louder up to the greatest angle.
const CREAK_FROM: float = 20.0
const CATCH_SOUND: AudioStream = preload("res://assets/audio/combat/clothBelt2.ogg")
const LEAVE_SOUND: AudioStream = preload("res://assets/audio/combat/cloth2.ogg")
const CREAKS: Array[AudioStream] = [
	preload("res://assets/audio/ship/hull_creak_1.ogg"),
	preload("res://assets/audio/ship/hull_creak_2.ogg"),
	preload("res://assets/audio/ship/hull_creak_3.ogg"),
	preload("res://assets/audio/ship/hull_creak_4.ogg"),
]

@export var player: Player3D
@export var feel: RopeSwingFeel = preload("res://data/grapple/rope_swing_feel.tres")
## Where a leap may be helped to land: a point a step in from each edge.
@export var landings: Array[Marker3D] = []
## The height of the water under the rope, if there is any: coming down in it is no landing.
@export var water_height: float = -10000.0

## Whether a jump near it may take the rope. Off while something else has them, as the clawshot.
var catching: bool = true

var _weight: ChainSwing = null
var _sim: SwingFeel = SwingFeel.new()
var _controls: int = 0
var _was_at: Vector3 = Vector3.ZERO
var _ahead: Vector3 = Vector3.FORWARD
var _time: float = 0.0
var _ride_time: float = 0.0
# Which way the empty rope ran as it was caught.
var _free_way: Vector3 = Vector3.DOWN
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
var _body: RopeBody = RopeBody.new()
var _pose: RopePose = null
# Which way up and round the body would be with no swing of its own.
var _frame: Basis = Basis.IDENTITY
# How the model stood as it caught.
var _from: Transform3D = Transform3D.IDENTITY
var _was_aside: bool = false
var _cord: RopeCord = RopeCord.new()
# The bow the catch puts in the rope, at its widest.
var _wave: Vector3 = Vector3.ZERO
var _leap: RopeLeap = RopeLeap.new()
# From each hand's place on the rope to the player, as they left it.
var _let_go_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _left_at: Vector3 = Vector3.ZERO
# How much longer the model is turned upright after a leap or drop.
var _righting: float = 0.0
var _amount_at_catch: float = 0.0
var _camera_out: float = 0.0
var _turned: Vector3 = Vector3.ZERO
var _creaks: int = 0
var _apex: float = 0.0
## A leap still owes its thud, however it was steered on the way down.
var _to_thud: bool = false

@onready var _model: Node3D = player.get_node(^"Model") as Node3D
@onready var _character: CharacterModel = player.get_node(^"Model/Character") as CharacterModel


func _ready() -> void:
	add_to_group(HomeKeeper.BUSY)
	add_child(_cord)
	_character.hands_placed.connect(_draw_rope)


func _exit_tree() -> void:
	if is_instance_valid(player):
		player.camera_rig.ride_hold = 0.0
		player.camera_rig.ride_back = 0.0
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
	_hold_the_camera(delta)
	_place_hands()
	_lay_rope(player.global_position)
	_cord.step(delta)
	_was_airborne = not player.is_on_floor()


func _process(_delta: float) -> void:
	if is_instance_valid(player):
		_draw_rope()


## Whether the rope has the player.
func is_riding() -> bool:
	return _weight != null


## You can't save in the middle of a swing or a leap.
func is_busy() -> bool:
	# Braking ends the steered flight, not the leap: busy until their feet are down.
	return is_riding() or _flying or _to_thud


## How far the rope is from hanging straight, in degrees. The empty rope's sway counts.
func angle() -> float:
	return rad_to_deg(_rope_way().angle_to(Vector3.DOWN))


## How fast the rider is going, or zero with nobody on.
func swing_velocity() -> Vector3:
	return _weight.velocity if is_riding() else Vector3.ZERO


## Where the handhold is as the rope hangs now.
func handhold() -> Vector3:
	return global_position + _rope_way() * feel.handhold


## What the body is doing since it left the rope.
func leap_phase() -> RopeLeap.Phase:
	return _leap.phase


## The rope as drawn, for a place that hangs something of its own on it.
func cord() -> RopeCord:
	return _cord


## Off the rope at once with nothing carried, and no leap: a checkpoint is being loaded.
func let_go_now() -> void:
	_flying = false
	_to_thud = false
	if is_riding():
		_free_player()
		player.reset_motion()
	# The view too, or it eases back from the rope to wherever they are put.
	_camera_out = 0.0
	if is_instance_valid(player):
		player.camera_rig.ride_hold = 0.0
		player.camera_rig.ride_back = 0.0
	if _level != null:
		_level.kill()
	_righting = 0.0
	_leap.clear()
	_model.transform.basis = Basis(Vector3.UP, _model.transform.basis.get_euler().y)
	_model.position = Vector3.ZERO
	if is_instance_valid(_pose):
		_pose.rest()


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
	_free_way = _rope_way()
	_offset = at - on_the_arc
	_weight = ChainSwing.new(_sim, on_the_arc, along, global_position)
	_hold_to_the_angle()
	player.reset_motion()
	_controls = player.take_controls()
	player.set_physics_process(false)
	_was_at = at
	_flying = false
	_to_thud = false
	_ride_time = 0.0
	var flat_speed: float = along.length()
	_body.catch(flat_speed, feel)
	_wave = -_ahead * feel.rope_whip * clampf(flat_speed / 5.0, 0.2, 1.0)
	_frame = _model.global_basis.orthonormalized()
	_from = _model.transform
	_sneak_held = -1.0
	_jump_waiting = _early > 0.0
	_early = 0.0
	if _level != null:
		_level.kill()
	_righting = 0.0
	_leap.clear()
	_grip()
	_turned = along
	var hard: float = clampf(flat_speed / 6.0, 0.0, 1.0)
	_sound(CATCH_SOUND, -6.0, 0.9)
	_rumble(0.15 + 0.25 * hard, 0.3 * hard, 0.08)
	caught.emit()


## Off the rope with a kick upwards, as the jump button does.
func leap() -> void:
	if not is_riding():
		return
	var speed: Vector3 = _weight.velocity + Vector3.UP * feel.kick
	_sound(LEAVE_SOUND, -8.0, 1.2)
	_rumble(0.2, 0.0, 0.06)
	_release(_nudged(player.global_position, speed), true)


## Lets go with the speed you have.
func drop() -> void:
	if is_riding():
		_sound(LEAVE_SOUND, -15.0, 1.0)
		_release(_weight.velocity, false)


# Takes up the rope with both hands, and puts away whatever they were holding.
func _grip() -> void:
	var stack: CarriedStack3D = player.get_node_or_null(^"CarriedStack") as CarriedStack3D
	if stack != null:
		_was_aside = stack.put_aside
		stack.put_aside = true
	if not is_instance_valid(_pose):
		_pose = RopePose.fit(_character, _model, Game.look)
		if _pose == null:
			return
	# Caught again mid-leap, it goes from the pose it is in.
	_amount_at_catch = _pose.amount if _pose.active else 0.0
	if _pose.active:
		_pose.blend_from_here()
	else:
		_pose.blend = 1.0
	_pose.leap = []
	_pose.on_feet = 0.0
	_pose.active = true
	_pose.amount = _amount_at_catch
	_pose.held = [0.0, 0.0]
	_pose.arms = 1.0
	_pose.let_go = -1.0
	_pose.still = 0.0
	_pose.breath = 0.0


# The rope takes the strain each time the swing turns, which is when to push.
func _creak() -> void:
	var flat: Vector3 = _weight.velocity.slide(Vector3.UP)
	if flat.length() < STILL:
		return
	if flat.dot(_turned) < 0.0:
		var far: float = angle()
		if far >= CREAK_FROM:
			_creaks += 1
			_sound(CREAKS[_creaks % CREAKS.size()],
					remap(minf(far, feel.max_angle), CREAK_FROM, feel.max_angle, -20.0, -10.0), 1.3)
	_turned = flat


func _sound(clip: AudioStream, level: float, pitch: float) -> void:
	var cue: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	cue.stream = clip
	cue.volume_db = level
	cue.pitch_scale = pitch
	cue.finished.connect(cue.queue_free)
	add_child(cue)
	cue.global_position = player.global_position + Vector3.UP
	cue.play()


func _rumble(light: float, heavy: float, seconds: float) -> void:
	if not GameSettings.steady_hud:
		HookLauncher.rumble(light, heavy, seconds)


# The thud and dust of coming down from the top of the leap.
func _thud() -> void:
	var contact: Node = player.get_node_or_null(^"GroundContact")
	if contact != null and player.global_position.y >= water_height:
		contact.call(&"land", maxf(_apex - player.global_position.y, 0.0))


func _hold_the_camera(delta: float) -> void:
	var riding: bool = is_riding()
	_camera_out = move_toward(_camera_out, 1.0 if riding else 0.0,
			delta / (CAMERA_OUT if riding else CAMERA_HOME))
	var rig: CameraRig = player.camera_rig
	# With Steady HUD & camera the view only follows, as it does on the ground.
	var eased: float = 0.0 if GameSettings.steady_hud else smoothstep(0.0, 1.0, _camera_out)
	rig.ride_anchor = global_position + Vector3.DOWN * _length() + Vector3.UP * rig.height
	rig.ride_hold = feel.camera_hold * eased
	rig.ride_back = feel.camera_back * eased


func _length() -> float:
	return feel.handhold + feel.hang_height


# The sliders may be changed while the game runs.
func _tune() -> void:
	_sim.gravity = feel.gravity


func _watch(delta: float) -> void:
	_after_leaving(delta)
	_early = maxf(0.0, _early - delta)
	# Only a press already in the air: the one that left the ground is just a jump.
	if _was_airborne and Input.is_action_just_pressed(&"jump"):
		_early = feel.early_jump_seconds
	if player.is_on_floor():
		_cooldown = 0.0
		_early = 0.0
	_come_down()
	_fly()
	if catching and _cooldown <= 0.0 and player.controls_enabled and not player.is_on_floor() \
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
		# The run carries on if they are asking for it; a landing they mean to stick doesn't skate.
		var carry: float = 0.5 if player.stick_direction().is_zero_approx() else 0.75
		player.lunge(_flight.limit_length(9.0) * carry)
		return
	if player.stick_direction().dot(_flight.normalized()) < -0.3:
		_flying = false
		return
	Commotion.flying(get_tree(), player.global_position, player.velocity)
	player.fly_along(_flight)


func _come_down() -> void:
	if not _to_thud:
		return
	if not player.controls_enabled:
		_to_thud = false
	elif player.is_on_floor():
		_to_thud = false
		_thud()
	else:
		_apex = maxf(_apex, player.global_position.y)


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
		var lost: Vector3 = player.velocity - _weight.velocity
		_body.jolt(_seen(lost), feel)
		_weight.bumped(player.global_position, player.velocity)
	else:
		player.velocity = _weight.velocity
	_creak()
	_was_at = player.global_position
	Commotion.flying(get_tree(), player.global_position, _weight.velocity)
	_move_body(push, stick, steadying, delta)


func _push_of(stick: Vector3) -> Vector3:
	var flat: Vector3 = _weight.velocity.slide(Vector3.UP)
	if flat.length() < STILL:
		return stick * feel.pump
	var way: Vector3 = flat.normalized()
	var along: float = stick.dot(way)
	return way * along * (feel.pump if along > 0.0 else feel.brake) \
			+ (stick - way * along) * feel.steer


# The body's own swing about the hands. Nothing here goes back into the swing.
func _move_body(push: Vector3, stick: Vector3, steadying: bool, delta: float) -> void:
	var up: Vector3 = _weight.up()
	var radius: float = _length()
	var load: float = maxf(0.0, -up.dot(Vector3.DOWN)) \
			+ _weight.velocity.length_squared() / (radius * feel.gravity)
	var forward: float = 0.0 if steadying else stick.dot(_ahead)
	_body.step(_seen(push), forward, load, feel, delta)
	var yaw: Basis = Basis(Vector3.UP, atan2(-_ahead.x, -_ahead.z))
	var upright: Basis = Basis(Quaternion(Vector3.UP, up)) * yaw
	_frame = Basis(_frame.get_rotation_quaternion().slerp(upright.get_rotation_quaternion(),
			1.0 - exp(-14.0 * delta)))
	# Hinged at the hands: tipped about the grip, and let down by what the arms give.
	var tipped: Basis = Basis(_frame.z, _body.lean.y) * Basis(_frame.x, _body.lean.x) * _frame
	var grip: Vector3 = _pose.grip_at if is_instance_valid(_pose) else Vector3(0.0, 1.4, -0.12)
	var hands: Vector3 = player.global_position + up * grip.y
	var goal: Transform3D = Transform3D(tipped, hands - tipped * grip - up * _body.give)
	var local: Transform3D = player.global_transform.affine_inverse() * goal
	_model.transform = _from.interpolate_with(local,
			smoothstep(0.0, 1.0, _ride_time / SETTLING))
	if is_instance_valid(_pose):
		_pose.amount = maxf(_amount_at_catch, minf(1.0, _ride_time / CLOSING))
		_pose.blend = minf(1.0, _ride_time / CLOSING)
		_pose.held = [clampf(_ride_time / CLOSING, 0.0, 1.0),
				clampf((_ride_time - SECOND_HAND) / CLOSING, 0.0, 1.0)]
		_pose.legs = _body.legs
		var quiet: bool = stick.is_zero_approx() and _weight.velocity.length() < 0.9 \
				and angle() < 8.0
		_pose.still = move_toward(_pose.still, 1.0 if quiet else 0.0, delta * 1.5)
		_pose.breath += delta


# A push or a change of speed as the body feels it: x the way it faces, y to its right.
func _seen(world: Vector3) -> Vector2:
	return Vector2(world.dot(_ahead), world.dot(_ahead.cross(Vector3.UP)))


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
	var free: bool = player.controls_enabled or player.holds_controls(_controls)
	if free and is_instance_valid(_pose):
		for side: int in 2:
			_let_go_at[side] = _pose.points[side] - player.global_position
	_free_player()
	if player.controls_enabled:
		player.launch(speed)
		_flight = speed.slide(Vector3.UP)
		_flying = true
		_to_thud = true
		_start_leap(speed, leapt)
	else:
		player.reset_motion()
	released.emit(leapt)


# The body's own part in leaving: nothing here moves the player.
func _start_leap(speed: Vector3, leapt: bool) -> void:
	var back: bool = _flight.length() > 0.5 and _flight.normalized().dot(_ahead) < -0.3
	_leap.start(speed, back, leapt)
	_left_at = player.global_position
	_apex = _left_at.y
	# Turned upright in the air about the hips, not snapped about the feet.
	if _level != null:
		_level.kill()
	_righting = 0.45
	if is_instance_valid(_pose) and _pose.active:
		_pose.blend_from_here()
		_pose.leap = _leap.layers()


func _free_player() -> void:
	_weight = null
	_cooldown = feel.regrab_seconds
	_jump_waiting = false
	_sneak_held = -1.0
	var stack: CarriedStack3D = player.get_node_or_null(^"CarriedStack") as CarriedStack3D
	if stack != null:
		stack.put_aside = _was_aside
	_level = ChainSwing.stand_up(_model)
	_leap.clear()
	player.set_physics_process(true)
	player.give_back_controls(_controls)


# After a leap or a drop: times the body's poses from the flight, and hands it back.
func _after_leaving(delta: float) -> void:
	_right_the_model(delta)
	if _leap.phase == RopeLeap.Phase.NONE:
		_let_go_of_pose(delta)
		return
	var moved: float = player.global_position.distance_to(_left_at)
	_left_at = player.global_position
	var wet: bool = player.global_position.y < water_height
	var hit: bool = player.is_on_wall() and not player.is_on_floor() and not _is_footing_close()
	if wet or hit or moved > 3.0 or not player.controls_enabled or player.is_dodging() \
			or player.is_stumbling():
		_leap.leave()
	var to_land: float = _seconds_to_land() if _leap.phase == RopeLeap.Phase.FLIGHT else INF
	_leap.step(delta, to_land, player.is_on_floor(), not player.stick_direction().is_zero_approx())
	if not is_instance_valid(_pose) or not _pose.active:
		return
	if _leap.phase == RopeLeap.Phase.NONE:
		_pose.amount = 0.0
		_pose.active = false
		_pose.leap = []
		_pose.on_feet = 0.0
		_pose.blend = 1.0
		return
	if _leap.phase != RopeLeap.Phase.LEAVING:
		_pose.leap = _leap.layers()
	_pose.amount = _leap.amount
	_pose.held = _leap.held()
	# The arms leave at once; the fingers open after them.
	var off: bool = _leap.phase == RopeLeap.Phase.FLIGHT
	_pose.let_go = _leap.time if off else -1.0
	_pose.arms = 1.0 - clampf(_leap.time / ARMS_LEAVE, 0.0, 1.0) if off else 1.0
	_pose.on_feet = _leap.on_feet()
	_pose.blend = minf(1.0, _pose.blend + delta / (0.16 if _leap.leapt else 0.28))
	for side: int in 2:
		_pose.points[side] = player.global_position + _let_go_at[side]


# Whether dry ground is just under the feet, so that what they brushed is on the way down
# to it.
func _is_footing_close() -> bool:
	var at: Vector3 = player.global_position
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.1, at + Vector3.DOWN * FOOTING, player.collision_mask,
			[player.get_rid()])
	var met: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if met.is_empty():
		return false
	var ground: Vector3 = met.position
	return ground.y >= water_height


# How long until the feet meet dry ground along the flight, or a long time.
func _seconds_to_land() -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var at: Vector3 = player.global_position
	var speed: Vector3 = player.velocity
	var fall: Vector3 = player.get_gravity()
	var step: float = 0.05
	for i: int in 12:
		var next: Vector3 = at + speed * step + fall * step * step * 0.5
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				at + Vector3.UP * 0.05, next, player.collision_mask, [player.get_rid()])
		var met: Dictionary = space.intersect_ray(ray)
		if not met.is_empty():
			var ground: Vector3 = met.position
			return INF if ground.y < water_height else step * i
		if next.y < water_height:
			break
		at = next
		speed += fall * step
	return INF


# Eases the model upright about the hips, keeping whichever way it has been turned.
func _right_the_model(delta: float) -> void:
	if _righting <= 0.0:
		return
	_righting -= delta
	var now: Transform3D = _model.transform
	var ahead: Vector3 = (-now.basis.z).slide(Vector3.UP)
	if ahead.length() < 0.01:
		ahead = now.basis.y.slide(Vector3.UP)
	var upright: Basis = Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))
	var weight: float = 1.0 - exp(-13.0 * delta) if _righting > 0.0 else 1.0
	var turned: Basis = Basis(now.basis.get_rotation_quaternion().slerp(
			upright.get_rotation_quaternion(), weight))
	var hips: Vector3 = Vector3(0.0, HIPS, 0.0)
	var held_at: Vector3 = (now * hips).lerp(hips, weight)
	_model.transform = Transform3D(turned, held_at - turned * hips)


# Which way the rope runs from where it's tied.
func _rope_way() -> Vector3:
	if is_riding():
		return global_position.direction_to(_weight.at + _offset)
	var sway: float = deg_to_rad(feel.sway_angle) * sin(_time * sqrt(9.8 / maxf(feel.handhold, 0.5)))
	return (global_basis * Vector3(sin(sway), -cos(sway), 0.0)).normalized()


# Eases the body and hands back to whatever the character is doing now.
func _let_go_of_pose(delta: float) -> void:
	if not is_instance_valid(_pose) or not _pose.active:
		return
	var step: float = delta / SETTLING
	_pose.amount = move_toward(_pose.amount, 0.0, step)
	_pose.held = [move_toward(_pose.held[0], 0.0, step * 2.0),
			move_toward(_pose.held[1], 0.0, step * 2.0)]
	_pose.active = _pose.amount > 0.0


# Where the upper and lower hand hold the rope with the feet at [param feet].
func _grips(feet: Vector3) -> Array[Vector3]:
	var way: Vector3 = global_position.direction_to(feet)
	var taken: float = smoothstep(0.0, TAKE_UP, _ride_time)
	if taken < 1.0:
		way = _free_way.slerp(way, taken).normalized()
	var high: float = _pose.grip_at.y if is_instance_valid(_pose) else 1.4
	var grip: Vector3 = global_position + way * (global_position.distance_to(feet) - high)
	return [grip - way * RopePose.APART, grip + way * RopePose.APART]


func _place_hands() -> void:
	if not is_riding() or not is_instance_valid(_pose):
		return
	_pose.points = _grips(player.global_position)
	_pose.rope_up = player.global_position.direction_to(global_position)
	_pose.ahead = _ahead


# Where the rope runs with the feet at [param feet]: through the hands, or down to where it
# sways.
func _lay_rope(feet: Vector3) -> void:
	if not is_riding():
		_cord.free_to(global_position, handhold())
		return
	var grips: Array[Vector3] = _grips(feet)
	var ringing: float = exp(-WAVE_FADE * _ride_time) * cos(WAVE_RATE * _ride_time)
	_cord.hold(global_position, grips[0], grips[1], _wave * ringing)


func _draw_rope() -> void:
	_lay_rope(player.get_global_transform_interpolated().origin)
	_cord.draw()
