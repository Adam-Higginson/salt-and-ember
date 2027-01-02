class_name Rowboat
extends Node3D
## A small rowing boat you row yourself (#226): forward on the stick rows,
## left and right turn. Each stroke surges the boat on, then it glides.
##
## It isn't a physics body: a script moves it every physics tick, so it goes
## where you steer and can never capsize. Its height and tilt come from the
## sea: the waves are sampled at the bow, the stern and either side, and the
## boat sits on them, pitching and rolling with the swell (never more than
## [member max_tilt_degrees]).
##
## Its looks are Meshy models (#234, docs/meshy.md): the hull and two oars,
## over greybox stand-ins. Attach points: [code]BowPole/LanternHook[/code]
## (where the lantern hangs), and [code]OarlockPort[/code] and
## [code]OarlockStarboard[/code] (where the oars pivot; [code]OarPort[/code] and
## [code]OarStarboard[/code] are placed on them).
##
## A [SeaCurrent] can take it over. As the current's [code]takeover[/code]
## rises, the water carries the boat along and your strokes and turns count
## for less; at full takeover the oars still move but do nothing.

## Emitted as the blades drop into the water at the start of each drive.
signal blade_in
## Emitted as the blades lift out at the end of the drive.
signal blade_out
## Emitted with [signal blade_in], when the blades bite: kept for whatever
## follows the strokes (a shoal startling).
signal stroked

## How long it may go without riding the waves when nobody can see it, in seconds.
const MOORED_GAP: float = 0.25

## The current that can carry the boat away. Optional.
@export var current: SeaCurrent
## Whether the stick rows it. Off, it drifts and glides.
@export var controls_enabled: bool = true

@export_group("Rowing")
## The stroke's timing (#291), measured off the rowing clip: how long it
## takes, when the blades are in, how the oars swing. The rower plays the
## same clip at the same moment.
@export var stroke: StrokeData = preload("res://data/rowing/relaxed_stroke.tres")
## How hard a stroke pushes at its peak, in metres per second per second.
@export var stroke_power: float = 5.0
## How hard backing water pushes astern, as a share of a forward stroke.
@export_range(0.0, 1.0) var backing_share: float = 0.4
## How much the water slows the boat going forward, per second. Low: it glides.
@export var forward_drag: float = 0.45
## How much the water stops it sliding sideways, per second. High, like a keel.
@export var side_drag: float = 3.0

@export_group("Turning")
## How fast it turns with the stick hard over, in degrees per second.
@export var turn_speed: float = 40.0
## How quickly it starts and stops turning: higher is snappier.
@export var turn_response: float = 2.0
## How fast the current swings the bow round to run with it at full
## takeover, in degrees per second.
@export var current_turn_speed: float = 12.0

@export_group("Riding the sea")
## Half the boat's length and beam, in metres: where the waves are sampled.
@export var half_size: Vector2 = Vector2(0.7, 1.6)
## How far above the sea's surface the boat's origin sits, in metres.
@export var float_height: float = 0.0
## The most it pitches or rolls, in degrees.
@export var max_tilt_degrees: float = 12.0

@export_group("Oars")
## How far the oars sweep fore and aft of square, in degrees. How far the
## blades dip comes from the stroke: the handles rise as the hands do.
@export var oar_sweep_degrees: float = 32.0
## How big the splash is where each blade bites, as a share of a wave's
## splash ([method SeaSplashes.splash]'s grow). 0: no splash.
@export var catch_splash: float = 0.4
## Played at the blades as they bite, at about [member catch_pitch]. Empty:
## silent.
@export var catch_sound: AudioStream
@export var catch_pitch: float = 1.0

## How far the boat has tipped over, in radians about its length: 0 upright,
## about 1.9 on its side and keeled over (the capsize, #230). Added to the
## swell's own roll; the opening's cutscene tweens it.
var capsize_roll: float = 0.0

## How fast the boat is moving over the ground, as x and z in metres per second.
var velocity: Vector2 = Vector2.ZERO
## Which way the bow points: radians about Y, 0 facing -Z.
var heading: float = 0.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _turn_rate: float = 0.0
## Seconds into the stroke, from the catch. Resting, it's the stroke's rest.
var _stroke_time: float = 0.0
## Whether the stroke is moving on (rowing, or finishing a stroke).
var _moving: bool = false
## Whether the stick is rowing.
var _stroking: bool = false
var _sea: Sea = null
var _unridden: float = 0.0
var _catch_player: AudioStreamPlayer3D = null
## The oars' swing and dip as shown, in radians.
var _oar_angle: float = 0.0
var _oar_dip: float = 0.0

@onready var _oar_port: Node3D = $OarPort
@onready var _oar_starboard: Node3D = $OarStarboard


func _ready() -> void:
	heading = rotation.y
	Seeding.apply(_rng, self, &"rowboat")
	_stroke_time = stroke.rest
	_pose_oars()
	blade_in.connect(_on_blade_in)


func _physics_process(delta: float) -> void:
	var input: Vector2 = Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Forward on the stick is up, which get_vector gives as negative y.
	row(-input.y, input.x, delta)
	# Moored with nobody looking, it needn't be on top of every wave (#1215).
	_unridden += delta
	if _unridden < MOORED_GAP and _is_left_alone():
		return
	_unridden = 0.0
	ride()
	_pose_oars()


# Nobody aboard, not going anywhere, and out of sight.
func _is_left_alone() -> bool:
	return not controls_enabled and not _moving and velocity.length_squared() < 0.0001 \
			and (current == null or current.takeover <= 0.0) \
			and InSight.share(self, global_position, half_size.length() * 2.0 + 2.0) <= 0.0


## One tick of rowing: [param pull] from -1 (backing water) to 1 (rowing
## ahead), [param turn] from -1 (port) to 1 (starboard). Moves the boat over
## the water; [method ride] then sets its height and tilt.
func row(pull: float, turn: float, delta: float) -> void:
	var share: float = own_share()
	_advance_stroke(pull, delta)

	var forward: Vector2 = forward_of(heading)
	var thrust: float = stroke.push_at(_stroke_time) * stroke_power * share
	if _stroking:
		thrust *= pull if pull > 0.0 else pull * backing_share
	else:
		thrust = 0.0
	velocity += forward * thrust * delta

	# The water drags the boat towards moving with it: slowly ahead, hard
	# sideways.
	var water: Vector2 = current.flow() if current != null else Vector2.ZERO
	var through_water: Vector2 = velocity - water
	var right: Vector2 = right_of(heading)
	var ahead: float = through_water.dot(forward) * exp(-forward_drag * delta)
	var across: float = through_water.dot(right) * exp(-side_drag * delta)
	velocity = water + forward * ahead + right * across

	var wanted_turn: float = -turn * deg_to_rad(turn_speed) * share
	_turn_rate = lerpf(_turn_rate, wanted_turn, 1.0 - exp(-turn_response * delta))
	heading += _turn_rate * delta
	if current != null and current.takeover > 0.0 and water.length() > 0.0:
		var towards: float = atan2(-water.x, -water.y)
		var swing: float = deg_to_rad(current_turn_speed) * current.takeover * delta
		heading = rotate_toward(heading, towards, swing)

	position += Vector3(velocity.x, 0.0, velocity.y) * delta


## Sets the boat's height and tilt from the sea under it. Without a sea it
## stays level at its height.
func ride() -> void:
	var sea: Sea = _find_sea()
	if sea == null:
		basis = Basis.from_euler(Vector3(0.0, heading, capsize_roll))
		return
	var forward: Vector2 = forward_of(heading)
	var right: Vector2 = right_of(heading)
	var here: Vector2 = Vector2(global_position.x, global_position.z)
	var bow: float = _surface(sea, here + forward * half_size.y)
	var stern: float = _surface(sea, here - forward * half_size.y)
	var port: float = _surface(sea, here - right * half_size.x)
	var starboard: float = _surface(sea, here + right * half_size.x)
	global_position.y = (bow + stern + port + starboard) / 4.0 + float_height
	var tilt: Vector2 = tilt_from_heights(bow, stern, port, starboard, half_size,
			deg_to_rad(max_tilt_degrees))
	basis = Basis.from_euler(Vector3(tilt.x, heading, tilt.y + capsize_roll))


## How much of the steering is still yours, 0 to 1: everything the current
## hasn't taken.
func own_share() -> float:
	return 1.0 - current.takeover if current != null else 1.0


## Where the oars are in their stroke, 0 to 1: 0 is the catch (blades about
## to go in, forward), the stroke's finish over its length the end of the
## drive.
func stroke_phase() -> float:
	return _stroke_time / stroke.length if stroke.length > 0.0 else 0.0


## Seconds into the stroke, from the catch: the moment of the rowing clip
## the rower shows.
func stroke_time() -> float:
	return _stroke_time


## Whether the oars are working (rowing, or finishing a stroke).
func is_stroking() -> bool:
	return _moving


## Puts the stroke at [param seconds] from the catch and the oars with it,
## without rowing: for showing a moment of the stroke (the Animation Lab).
func set_stroke_time(seconds: float) -> void:
	_stroke_time = stroke.wrap_time(seconds)
	_pose_oars()


## Where the oars are in their swing, as shown: 1 at the catch (handles
## reached away towards the stern, where the rower leans forward), -1 at
## the end of the drive (handles in at the rower's ribs), 0 square, at rest.
func oar_swing() -> float:
	var sweep: float = deg_to_rad(oar_sweep_degrees)
	return clampf(_oar_angle / sweep, -1.0, 1.0) if sweep > 0.0 else 0.0


## How hard it's turning, from -1 (to port, at full speed) to 1 (to
## starboard): the boat's own turn, easing as it does.
func turning() -> float:
	var full: float = deg_to_rad(turn_speed)
	return clampf(-_turn_rate / full, -1.0, 1.0) if full > 0.0 else 0.0


## The flat direction the bow points for [param yaw], as x and z.
static func forward_of(yaw: float) -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


## The flat direction of the boat's starboard side for [param yaw], as x and z.
static func right_of(yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


## The pitch and roll, in radians, for a boat whose bow, stern, port and
## starboard sit at these sea heights, [param half] (half its beam and length)
## apart, each limited to [param max_tilt]. Positive pitch lifts the bow;
## positive roll lifts the starboard side.
static func tilt_from_heights(bow: float, stern: float, port: float, starboard: float,
		half: Vector2, max_tilt: float) -> Vector2:
	var pitch: float = atan2(bow - stern, half.y * 2.0)
	var roll: float = atan2(starboard - port, half.x * 2.0)
	return Vector2(clampf(pitch, -max_tilt, max_tilt), clampf(roll, -max_tilt, max_tilt))


# Moves the stroke on while rowing. Letting go finishes the stroke under way,
# so the oars come back to rest rather than freezing mid-air: it stops at the
# stroke's rest, where it starts from.
func _advance_stroke(pull: float, delta: float) -> void:
	var rowing: bool = absf(pull) > 0.1
	_stroking = rowing
	if not rowing and not _moving:
		return
	_moving = true
	var was: float = _stroke_time
	var now: float = stroke.wrap_time(was + delta)
	if not rowing and StrokeData.passes(was, now, stroke.rest, stroke.length):
		now = stroke.rest
		_moving = false
	_stroke_time = now
	if StrokeData.passes(was, now, stroke.blade_in, stroke.length):
		blade_in.emit()
		if rowing:
			stroked.emit()
	if StrokeData.passes(was, now, stroke.blade_out, stroke.length):
		blade_out.emit()


# Swings the oars to where the stroke has them: aft through the water on the
# drive, forward through the air on the recovery, the blades dipping while
# they're in. Straight from the stroke, so they keep time with the rower.
func _pose_oars() -> void:
	var sweep: float = deg_to_rad(oar_sweep_degrees)
	_oar_angle = stroke.oar_angle(_stroke_time, sweep)
	_oar_dip = stroke.oar_dip(_stroke_time, sweep)
	# The starboard oar reaches out along +X, the port oar along -X, so the
	# same stroke is mirrored between them.
	_oar_starboard.rotation = Vector3(0.0, _oar_angle, -_oar_dip)
	_oar_port.rotation = Vector3(0.0, -_oar_angle, _oar_dip)


# The blades bite: a small splash where each goes in, and the catch's sound.
func _on_blade_in() -> void:
	var splashes: SeaSplashes = get_tree().get_first_node_in_group(&"sea_splashes") as SeaSplashes
	var sea: Sea = _find_sea()
	for oar: Node3D in [_oar_port, _oar_starboard]:
		var blade: Node3D = oar.get_node_or_null("Oar/Blade") as Node3D
		if blade == null or splashes == null or catch_splash <= 0.0:
			continue
		var at: Vector3 = blade.global_position
		if sea != null:
			at.y = _surface(sea, Vector2(at.x, at.z))
		splashes.splash(at, SeaSplashes.Shape.CROWN, forward_of(heading), 0.15, catch_splash)
	if catch_sound != null:
		if _catch_player == null:
			_catch_player = AudioStreamPlayer3D.new()
			_catch_player.name = "CatchSound"
			_catch_player.volume_db = -8.0
			add_child(_catch_player)
		_catch_player.stream = catch_sound
		_catch_player.pitch_scale = catch_pitch * _rng.randf_range(0.9, 1.1)
		_catch_player.play()


func _surface(sea: Sea, spot: Vector2) -> float:
	return sea.global_position.y + sea.height_at(spot)


func _find_sea() -> Sea:
	if not is_instance_valid(_sea):
		_sea = get_tree().get_first_node_in_group(&"sea") as Sea
	return _sea
