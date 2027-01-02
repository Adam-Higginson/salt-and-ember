class_name CameraRig
extends Node3D
## A free third-person camera that orbits its parent (the player). Turn it
## with the mouse or the right stick. Its [SpringArm3D] pulls the camera in
## when something (a wall, the mast) is between the camera and the player.
##
## The rig turns left and right ([member yaw]) and its [code]Pitch[/code]
## child tilts up and down ([member pitch]), so the two never mix. The mouse
## wheel zooms in and out ([member zoom]), easing the arm to the new length.
##
## Inside a [CameraZone] (the galley), the camera glides to the zone's fixed
## shot instead, and glides back when the player leaves. A cutscene can ask
## for a shot of its own with [method hold_shot], which wins over any zone
## until [method release_shot]; a [Camera3D] shot also lends its field of
## view, which is given back afterwards. While the player is locked on to something
## ([member look_target]) the free camera swings round behind the player,
## a little to one side, so both stay in view, and can't be turned. The spring arm only
## moves a [code]FreeSpot[/code] marker, where the free camera would be; the
## rig places the real [Camera3D] somewhere between that spot and the shot.
##
## The rig is [member Node3D.top_level] with physics interpolation off. Every
## rendered frame it moves to where the player is [i]drawn[/i] and applies
## turns straight away, so the camera follows smoothly and looking around
## never waits for a physics tick. It also turns with the floor the player
## stands on, so a turning ship doesn't swing the view round.
##
## Close in (#467), where a bank or a wall behind the player would shorten the
## arm to nothing, the camera first rises over it ([member lift]): the arm is
## tried at steeper tilts and the first that leaves [member lift_comfort]
## metres wins. Where the arm is long enough the lift is zero and nothing
## changes, and under a roof (below deck, indoors) the camera never rises. If the camera
## still ends up close, the player steps out of the picture
## ([member fade_start]) so it never fills the view with the back of a head.
## People ([constant Crewmate.GROUP]) don't stop the arm at all: someone
## standing behind the player is no wall. Instead they step out of the picture
## too, while they're between the camera and the player or the camera is inside
## them.

## The steps the camera rises over an obstacle by, in degrees, tried in order.
const LIFT_STEP_DEGREES: float = 7.5
## How far the camera can rise over an obstacle, in degrees.
const LIFT_MAX_DEGREES: float = 45.0
## How far short of a wall the look-ahead stops the arm's ball, in metres: past its margin.
const LEAD_CLEAR: float = 0.15
## A ceiling this close over the camera's pivot counts as a roof, in metres.
const ROOF_METRES: float = 2.5
## A lift that can't reach the comfort length is still taken if it gets the
## camera this far out, in metres.
const LIFT_WORTH: float = 0.7
## Something as solid and as tall as a wall that the camera looks past, not one it stops at: a
## giant you can slip behind. He thins while he stands between you and it.
const LOOKED_PAST: StringName = &"camera_looks_past"
## How near the line of sight he must be, and how thin he goes.
const GIANT_ROOM: float = 1.5
const GIANT_THINS: float = 0.72
## How far above a person's feet the camera can still be inside them, in metres.
const PERSON_TALL: float = 2.1
## How long the player takes to go, or come back, when the camera is up against
## them, and how far it must back off first, past [member fade_start].
const STEP_ASIDE_SECONDS: float = 0.12
## What the player has in their hands that isn't part of them, and goes when they do.
const IN_HAND: StringName = &"in_players_hands"
const STEP_ASIDE_METRES: float = 0.05
## The lantern spirit goes when the camera is this near him, and is back once it
## is this far off, in metres. He glows: up against the lens he lights it all.
const SPIRIT_GOES: float = 0.75
const SPIRIT_RETURNS: float = 0.9
## How far below their feet it can still be inside them, in metres.
const PERSON_BELOW: float = 0.3
## A person this far to one side of the line from the player to the camera
## hides nothing, in metres.
const PERSON_CLEAR: float = 0.7
## This close to the line they're squarely in the way.
const PERSON_BLOCKING: float = 0.35
## How far from the player towards the camera someone must be to count as in
## the way, in metres.
const PERSON_AHEAD: float = 0.3
## How much in the way a person must be to step out of the picture, and how
## little before they come back, from 0 to 1.
const PERSON_GOES: float = 0.5
const PERSON_RETURNS: float = 0.15
## How far the camera can tilt down, in degrees.
const PITCH_MIN_DEGREES: float = -70.0
## How far the camera can tilt up, in degrees.
const PITCH_MAX_DEGREES: float = 15.0
## How far up [method show_point] may tilt it, in degrees: more than the mouse can.
const SHOW_PITCH_DEGREES: float = 40.0
## How far below what it's showing the view aims, so it sits in the upper part of the screen.
const SHOW_UNDER_DEGREES: float = 22.0
## How quickly it turns to what it's showing.
const SHOW_EASE: float = 4.0
## How long it holds the view there, walking or not, unless they move it themselves.
const SHOW_SECONDS: float = 1.6
## The same for turning square to a doorway. It has to be done by the time they're in it.
const THROUGH_EASE: float = 9.0
const THROUGH_SECONDS: float = 0.45
## Nearer square than this they're left as they are, and nearer side-on than this, in radians,
## they look the way they're going.
const SQUARE: float = 0.12
const SIDE_ON: float = 0.45
## How long a shake takes to fade, in seconds per metre of shake.
const SHAKE_FADE_SECONDS_PER_METRE: float = 1.6

## Degrees turned per pixel of mouse movement.
@export var mouse_sensitivity: float = 0.2
## Degrees per second turned with the right stick pushed all the way.
@export var stick_speed: float = 150.0
## How high above the player's feet the camera orbits, in metres: about
## the kid's shoulders (#278; [constant PlayerLook.HEIGHT]).
@export var height: float = 1.2
@export_range(0.0, 0.8) var look_ahead: float = 0.32
@export_range(0.0, 1.0) var sprint_pullback: float = 0.4
@export_range(0.0, 10.0) var sprint_fov: float = 4.0
## How much wider the view opens at full [member rush], in degrees.
@export_range(0.0, 30.0) var rush_fov: float = 13.0
## How far the player pulls away from the camera at full [member rush], in metres.
@export_range(0.0, 3.0) var rush_pullback: float = 0.9
## Where the camera sits at full [member shoulder]: how far behind them and to
## their left, in metres, how much narrower the view, and how much further up it
## can look, in degrees.
@export var shoulder_zoom: float = 1.9
@export var shoulder_aside: float = 0.97
@export var shoulder_fov: float = -8.0
@export var shoulder_up: float = 55.0
@export_range(0.0, 30.0) var align_degrees: float = 12.0
## How long the arm must stay (up to its own length) before the camera rises
## over whatever is behind the player, in metres. Shorter than this and it lifts.
@export var lift_comfort: float = 1.2
## How quickly the camera rises over an obstacle: higher is snappier.
@export var lift_rise_ease: float = 10.0
## How quickly it settles back once clear. Slow on purpose: a stair is a run
## of small ledges, and a quick fall would make the camera bob on every step.
@export var lift_fall_ease: float = 1.2
## From this close to the player's head the player steps out of the picture, in
## metres: all the way, however long the camera stays there, because a head left
## half faded shows its teeth and the backs of its eyes.
@export var fade_start: float = 0.45
## The player goes, and comes back, between one frame and the next. For small rooms, where
## the camera passes close so often that a half gone head is seen from the inside.
@export var cuts_aside: bool = false
## Seconds to glide between the free camera and a zone's fixed shot.
@export var blend_seconds: float = 0.6
## The closest the free camera zooms in, in metres from the player.
@export var zoom_min: float = 1.2
## The furthest the free camera zooms out, in metres from the player.
@export var zoom_max: float = 9.0
## How far one notch of the mouse wheel zooms, in metres.
@export var zoom_step: float = 0.75
## The distances a controller's right stick click steps through, nearest first, in metres.
@export var zoom_stops: Array[float] = [2.75, 5.0, 8.0]
## How quickly the arm eases to a new zoom: higher is snappier.
@export var zoom_ease: float = 10.0
## How quickly the camera swings round to a locked-on target: higher is snappier.
@export var lock_ease: float = 8.0
## The tilt the camera settles at while locked on, in degrees (negative looks down).
@export var lock_pitch_degrees: float = -22.0
## How far round to one side of "straight behind the player" the camera sits
## while locked on, in degrees. Straight behind, the player would stand
## exactly between the camera and the target and hide it.
@export var lock_side_degrees: float = 32.0
## The fastest it swings round to a locked-on target, in degrees a second (0: as fast as it likes).
@export var lock_turn_limit: float = 0.0

## Whether the lock's view stays where it points for now, while something rushes past. Let go, it
## takes the target up again over [member lock_regain].
var lock_held: bool = false
## How long it takes to take hold again, in seconds.
var lock_regain: float = 0.5

var _lock_grip: float = 1.0

## How much of a rush the player is in, 0 to 1: flying on a line or a hook.
## Whatever carries them sets it, and eases it back to 0.
var rush: float = 0.0
## How far the camera has come in over the player's shoulder, 0 to 1, to aim.
## Whatever aims sets it, and eases it back to 0.
var shoulder: float = 0.0
## How much further up than usual the camera may look without aiming, in degrees.
## Whatever needs it sets it, and eases it back to 0.
var look_up: float = 0.0:
	set(value):
		look_up = value
		# The limit comes back down with it.
		pitch = pitch
## How much of looking up the lens does by itself, in degrees. The rest swings the camera
## down behind the player, which soon has it on the ground, or flat against a wall they're on.
var head_tilt: float = 0.0
## How much further back than usual the camera sits, in metres.
var stand_back: float = 0.0
## Whether it goes up over whatever is in its way. Off while you hang by a wall with
## something to look at, where that would be a view of the top of your head.
var climbs: bool = true
## How far the camera's pivot is held at [member ride_anchor] instead of going with the
## player, 0 to 1, and how much further back it sits meanwhile. A rope swing sets them, so
## you see yourself swing away and back, and eases them to 0.
var ride_hold: float = 0.0
var ride_anchor: Vector3 = Vector3.ZERO
var ride_back: float = 0.0
## The same for the throwing arm (#1142), which has its own so that neither eases the
## other's aim away. See [method over_shoulder].
var throw_shoulder: float = 0.0
## And a fight's, to hold the view where it is for a moment after a pull.
var held_shoulder: float = 0.0

## Left/right turn in radians. 0 looks along -Z (Godot's forward).
var yaw: float:
	get:
		return rotation.y
	set(value):
		rotation.y = wrapf(value, -PI, PI)

## Up/down tilt in radians, clamped to the pitch limits. Negative looks down.
var pitch: float:
	get:
		return _pitch.rotation.x
	set(value):
		_pitch.rotation.x = clampf(value, deg_to_rad(PITCH_MIN_DEGREES),
				deg_to_rad(PITCH_MAX_DEGREES
						+ maxf(maxf(shoulder_up * over_shoulder(), _crane), look_up)))

## The rig's camera, so a scene can hand the view to it or hand the view on.
var camera: Camera3D:
	get:
		return _camera

## The zone whose fixed shot the camera is using, or null on the free camera.
var active_zone: CameraZone:
	get:
		_forget_freed_zones()
		if _zones.is_empty():
			return null
		return _zones[_zones.size() - 1]

## How far the camera has glided from the free camera (0) to the fixed
## shot (1). Goes up while in a zone and back down after leaving.
var blend: float:
	get:
		return _blend

## How many times [method show_point] has turned the view, so whoever is walking can tell it has.
var shows_made: int = 0

## Whether the player has turned the view since the last [method show_point]. A turn from
## before it doesn't count, unlike [method is_steered].
var steered_since_shown: bool = false

## The yaw [method show_point] last turned to, in radians.
var shown_yaw: float:
	get:
		return _show_to.x

## The yaw of the view you actually see, in radians: the free [member yaw]
## outside zones, the shot's yaw inside one, and in between while gliding.
## Movement follows this, so "up" always walks away from the camera.
var view_yaw: float:
	get:
		var shot: Node3D = _current_shot()
		if shot == null:
			return yaw
		return lerp_angle(yaw, yaw_of(shot.global_basis), blend_curve(_blend))

## How far the free camera wants to be from the player, in metres, within
## [member zoom_min] and [member zoom_max]. The arm eases towards it.
var zoom: float = 5.0:
	set(value):
		zoom = clampf(value, zoom_min, zoom_max)

## How far the camera has risen over an obstacle behind the player, in
## radians (0 on open ground). The arm is tilted up by this, so the camera
## looks down at the player from higher.
var lift: float:
	get:
		return _lift

## Whether the camera is on a fixed shot (a zone's, or one being held), so
## it can't be turned.
var is_fixed: bool:
	get:
		return is_instance_valid(_held) or active_zone != null

## What the player is locked on to, or null. While it's set the free camera
## sits behind the player looking at it. Set by [LockOn].
var look_target: Node3D = null

## Zones the player is inside, in the order they entered. The last one wins.
var _zones: Array[CameraZone] = []
## A shot asked for by a cutscene (a Marker3D or a Camera3D), or null.
var _held: Node3D = null
var _first_person: Node3D
## The shot being glided to, or back from after leaving its zone.
var _last_shot: Node3D
var _blend: float = 0.0
## World-space recoil for a known blow. Zero uses the ordinary random jolt.
var _recoil: Vector3 = Vector3.ZERO
## How far the camera is being shaken, in metres, fading away.
var _shake: float = 0.0
## Picks which way each jolt of a shake goes.
var _shake_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The eased lift in radians, see [member lift].
var _lift: float = 0.0
## The meshes that are faded (the player's or a person's), by instance id,
## and what each one's transparency was.
var _faded: Dictionary[int, float] = {}
## How far gone the player is for being in the camera's way, from 0 to 1.
var _gone: float = 0.0
## The same for each person who has, by instance id.
var _people_gone: Dictionary[int, float] = {}
## The bodies of the people the arm passes through.
var _people: Array[RID] = []
var _lead: Vector3 = Vector3.ZERO
var _pace: float = 0.0
# Which shoulder it looks over: 1 the right, -1 the left.
var _side: float = 1.0
var _manual: float = 0.0
# Where [method show_point] is turning the view (yaw, pitch), while it is.

var _showing: bool = false
var _show_left: float = 0.0
## Whether what it is turning to is a doorway.
var _is_through: bool = false
var _show_pace: float = SHOW_EASE
var _show_to: Vector2 = Vector2.ZERO
# How far past the usual upper limit it may be tilted after that, in degrees.
var _crane: float = 0.0
var _forward_time: float = 0.0

@onready var _target: Node3D = get_parent() as Node3D
@onready var _pitch: Node3D = $Pitch
@onready var _arm: SpringArm3D = $Pitch/SpringArm3D
@onready var _free_spot: Marker3D = $Pitch/SpringArm3D/FreeSpot
@onready var _camera: Camera3D = $Camera3D
## The camera's own field of view, given back after a Camera3D shot.
@onready var _own_fov: float = _camera.fov
## The camera's own attributes (depth of field and the rest), given back after
## a Camera3D shot that brought its own.
@onready var _own_attributes: CameraAttributes = _camera.attributes


func _ready() -> void:
	# The pivot can be held away from the player (see [member ride_hold]), who mustn't
	# then count as something in the way.
	var body: CollisionObject3D = _target as CollisionObject3D
	if body != null:
		_arm.add_excluded_object(body.get_rid())
	zoom = _arm.spring_length
	_follow_target()
	_place_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Seeding.apply(_shake_rng, self, &"camera_shake")


func _notification(what: int) -> void:
	# Switched off or taken away (the player is, while rowing): the rig stops
	# running, so nothing must be left faded behind it.
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_EXIT_TREE:
		for id: int in _faded.keys():
			_give_back(id)


func _process(delta: float) -> void:
	_pass_through_people()
	# Fixed shots are framed by hand, so the camera can't be turned in them.
	if is_fixed:
		_showing = false
	elif is_locked():
		_showing = false
		_swing_to_target(delta)
	else:
		var stick: Vector2 = Input.get_vector("camera_left", "camera_right", "camera_up",
				"camera_down")
		# Right turns clockwise seen from above, which is a negative yaw.
		orbit(-stick.x * stick_speed * delta, -stick.y * stick_speed * delta)
		_turn_to_shown(delta)
	_turn_with_platform(delta)
	# Ease towards the chosen zoom; the same each frame however fast the game
	# runs, because the step is 1 - e^(-ease * delta).
	_follow_target(delta)
	var distance: float = minf(zoom_max, zoom + _pace * sprint_pullback + rush * rush_pullback)
	if over_shoulder() > 0.0:
		distance = lerpf(distance, shoulder_zoom, over_shoulder())
		# The limit comes back down with it.
		pitch = pitch
	distance += stand_back + ride_back
	_arm.spring_length = lerpf(_arm.spring_length, distance, 1.0 - exp(-zoom_ease * delta))
	_update_lift(delta)
	_update_blend(delta)
	_place_camera()
	_apply_shake(delta)
	_fade_near()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		zoom -= zoom_step
	elif event.is_action_pressed("zoom_out"):
		zoom += zoom_step
	elif event.is_action_pressed("camera_zoom"):
		zoom = next_zoom()
	elif event.is_action_pressed("ui_cancel") and not PauseScreen.claims(self, event):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and not is_fixed and not is_locked():
		var motion: Vector2 = (event as InputEventMouseMotion).relative
		orbit(-motion.x * mouse_sensitivity, -motion.y * mouse_sensitivity)


## The next of [member zoom_stops] out from here, or the nearest from the last.
func next_zoom() -> float:
	for stop: float in zoom_stops:
		if stop > zoom + 0.1:
			return stop
	return zoom_stops[0]


## How far in over the shoulder the camera is, 0 to 1, for whatever is aiming.
func over_shoulder() -> float:
	return maxf(maxf(shoulder, throw_shoulder), held_shoulder)


## Turns the camera by [param yaw_degrees] (positive turns left) and tilts it by
## [param pitch_degrees] (positive looks up), keeping the tilt within its limits.
func orbit(yaw_degrees: float, pitch_degrees: float) -> void:
	var moved: bool = not is_zero_approx(yaw_degrees) or not is_zero_approx(pitch_degrees)
	if moved:
		_manual = 1.25
		_showing = false
		steered_since_shown = true
	yaw += deg_to_rad(yaw_degrees)
	pitch += deg_to_rad(pitch_degrees)
	# Once they've looked down again, the usual limit is back.
	if moved:
		_crane = minf(_crane, maxf(rad_to_deg(pitch) - PITCH_MAX_DEGREES, 0.0))


## Turns the view to [param point] over a moment, tilting up further than usual if it has to:
## for something overhead that they'd have no reason to look for. Moving the view takes it back.
## A lower [param pace] is a calmer turn, and wants longer to arrive: [param seconds].
func show_point(point: Vector3, pace: float = SHOW_EASE, seconds: float = SHOW_SECONDS) -> void:
	if _target == null or is_fixed or is_locked():
		return
	var to: Vector3 = point - (_target.global_position + Vector3.UP * height)
	var up: float = rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))
	var tilt: float = clampf(up - SHOW_UNDER_DEGREES, PITCH_MIN_DEGREES, SHOW_PITCH_DEGREES)
	_crane = maxf(tilt - PITCH_MAX_DEGREES, 0.0)
	_show_to = Vector2(yaw_along(to), deg_to_rad(tilt))
	_showing = true
	_show_left = seconds
	_show_pace = pace
	_is_through = false
	shows_made += 1
	steered_since_shown = false


## Turns the view to look along [param way], a flat line through a doorway, from whichever end is
## nearer how they look now: the camera then fits through the opening behind them or before them.
## The stick goes on meaning what it did, as with [method show_point]. Somebody who has just turned
## the view keeps it.
func look_through(way: Vector3) -> void:
	var walker: Player3D = _target as Player3D
	if walker == null or is_fixed or is_locked() or is_steered() or (_showing and not _is_through):
		return
	var turn: float = angle_difference(yaw, yaw_along(way))
	if absf(absf(turn) - PI / 2.0) < SIDE_ON:
		if way.dot(walker.travel) < 0.0:
			turn = angle_difference(yaw, yaw_along(-way))
	elif absf(turn) > PI / 2.0:
		turn = angle_difference(yaw, yaw_along(-way))
	if absf(turn) < SQUARE:
		return
	_show_to = Vector2(yaw + turn, pitch)
	_showing = true
	_show_left = THROUGH_SECONDS
	_show_pace = THROUGH_EASE
	_is_through = true
	shows_made += 1
	steered_since_shown = false


## Whether the view is still turning to, or holding on, what [method show_point] gave it.
func is_showing() -> bool:
	return _showing


## Whether the player has just been turning the view themselves.
func is_steered() -> bool:
	return _manual > 0.0


## Shakes the camera by up to [param metres], fading away: a blow landing.
## A stronger shake already running isn't weakened.
func shake(metres: float, direction: Vector3 = Vector3.ZERO) -> void:
	if GameSettings.steady_hud:
		return
	if metres >= _shake:
		_recoil = direction
		_shake = metres


## How far the camera is being shaken right now, in metres.
func shake_amount() -> float:
	return _shake


## Whether the camera is following a locked-on target (see [member look_target]).
func is_locked() -> bool:
	return is_instance_valid(look_target)


## Turns the free camera at once to look along [param direction], a flat
## world direction: behind the player, if it's the way they face.
func look_along(direction: Vector3) -> void:
	_showing = false
	if Vector2(direction.x, direction.z).is_zero_approx():
		return
	yaw = yaw_along(direction)


## Ease towards a guide while travelling, yielding to manual orbit and fixed shots.
func follow_heading(direction: Vector3, delta: float) -> void:
	if _manual > 0.0 or is_fixed or is_locked() or _target == null:
		return
	var walker: Player3D = _target as Player3D
	if walker == null or walker.travel.length() < 1.0:
		return
	var turn: float = angle_difference(yaw, yaw_along(direction))
	yaw += clampf(turn * 2.2, -1.6, 1.6) * delta


## Eases round to look along [param direction], standing or moving, until the player turns it.
func ease_towards(direction: Vector3, delta: float) -> void:
	if _manual > 0.0 or is_fixed or is_locked() or _target == null:
		return
	yaw += clampf(angle_difference(yaw, yaw_along(direction)) * 5.0, -2.6, 2.6) * delta


## Starts gliding to [param zone]'s fixed shot. Called by the zone when the
## player walks in.
func enter_zone(zone: CameraZone) -> void:
	_zones.erase(zone)
	_zones.append(zone)
	_last_shot = zone.shot


## Glides back to the previous zone's shot, or to the free camera if there
## isn't one. Called by the zone when the player walks out.
func leave_zone(zone: CameraZone) -> void:
	_zones.erase(zone)
	var still_in: CameraZone = active_zone
	if still_in != null:
		_last_shot = still_in.shot


## Glides to [param shot] (a Marker3D, or a Camera3D whose field of view comes
## with it) and stays there, whatever zone the player is in,
## until [method release_shot]. From the free camera it glides; from another
## shot it cuts, as a film would. Set [param cut] to cut straight to it from
## the free camera too.
func hold_shot(shot: Node3D, cut: bool = false, first_person: bool = false) -> void:
	_held = shot
	_first_person = shot if first_person else null
	_last_shot = shot
	if cut:
		_blend = 1.0
		# A shot is read through its interpolated transform, so a shot a clip
		# has just moved would be drawn gliding from wherever it used to be.
		# A cut has nowhere to glide from.
		shot.reset_physics_interpolation()


## Looks through the held shot as it is now, without waiting for a frame: for
## one moved while the game is held.
func reframe() -> void:
	_place_camera(true)


## Lets the camera back away through [param body], or not any more. Whoever asks for it has to make
## what it looks like give way.
func see_through(body: CollisionObject3D, yes: bool) -> void:
	if yes:
		_arm.add_excluded_object(body.get_rid())
	else:
		_arm.remove_excluded_object(body.get_rid())


## Takes a ride's hold and pull-back off at once, the distance already eased out too, for
## somebody put elsewhere mid-swing. The zoom they chose stays.
func end_ride() -> void:
	if ride_hold <= 0.0 and ride_back <= 0.0:
		return
	ride_hold = 0.0
	ride_back = 0.0
	_arm.spring_length = minf(zoom_max, zoom) + stand_back


## The shot being held now (see [method hold_shot]), or null.
func held_shot() -> Node3D:
	return _held if is_instance_valid(_held) else null


## Lets go of a held shot: the camera glides back to the free camera, or to
## the shot of the zone the player is standing in. Set [param cut] to cut
## straight back instead (from a shot in another room, say, where a glide
## would pass through the wall).
func release_shot(cut: bool = false) -> void:
	if _held == null:
		return
	_held = null
	var still_in: CameraZone = active_zone
	if still_in != null:
		_last_shot = still_in.shot
	if cut:
		_blend = 1.0 if still_in != null else 0.0


## The yaw of something rotated by [param rotation_basis] (a camera or
## marker), looking along its -Z: the turn about the up axis that points
## Godot's forward the same way, ignoring any tilt.
static func yaw_of(rotation_basis: Basis) -> float:
	var forward: Vector3 = -rotation_basis.z
	# Looking straight down, forward has no flat part: use the top of the
	# view instead, which points the way "up" on screen does.
	if Vector2(forward.x, forward.z).is_zero_approx():
		forward = rotation_basis.y
	return atan2(-forward.x, -forward.z)


## The yaw that looks along [param direction], ignoring any up or down in it.
static func yaw_along(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


## The field of view [param lens] shows up and down on a screen [param aspect]
## (width over height) wide, in degrees. The rig's camera keeps its height, so
## a camera that keeps its width is converted to frame the same.
static func vertical_fov(lens: Camera3D, aspect: float) -> float:
	return upright_fov(lens.fov, lens.keep_aspect, aspect)


## [param fov], as a lens keeping [param keep] means it, in degrees up and
## down on a screen [param aspect] wide.
static func upright_fov(fov: float, keep: Camera3D.KeepAspect, aspect: float) -> float:
	if keep == Camera3D.KEEP_HEIGHT or aspect <= 0.0:
		return fov
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) / 2.0) / aspect))


## Shapes the glide: [param t] runs steadily from 0 to 1 over
## [member blend_seconds], and this says how far along the camera is at each
## point. It must give 0 at the start and 1 at the end.
static func blend_curve(t: float) -> float:
	# Slow at both ends and quicker between, so it neither lurches off nor
	# stops dead.
	return smoothstep(0.0, 1.0, t)


## How far the player fades out with the camera [param distance] metres from
## the player's head: 0 (solid) at [param start] or further, 1 (gone) at
## [param end] or closer, eased between.
static func fade_amount(distance: float, start: float, end: float) -> float:
	if start <= end:
		return 1.0 if distance <= end else 0.0
	return smoothstep(0.0, 1.0, (start - distance) / (start - end))


## Which of the arm [param lengths] to rise to: the first (the least lift)
## that is at least [param needed]. If none is, the longest, as long as it
## reaches [param worth]; otherwise 0, because swinging up for a camera that
## stays on top of the player only spoils the view (the fade covers it).
static func first_clear(lengths: Array[float], needed: float, worth: float) -> int:
	var best: int = 0
	for i: int in lengths.size():
		if lengths[i] >= needed:
			return i
		if lengths[i] > lengths[best]:
			best = i
	return best if lengths[best] >= worth else 0


## Whether the arm stops at thick tree trunks as well as at walls. Off by day, when the camera
## passes through them.
func stop_at_trunks(on: bool) -> void:
	if on:
		_arm.collision_mask |= TreePlanter.LENS_LAYER
	else:
		_arm.collision_mask &= ~TreePlanter.LENS_LAYER


# Moves the rig above where the player is drawn this frame. With physics
# interpolation on, that's part-way between the player's last two physics
# positions, so the camera glides instead of stepping 60 times a second.
# Turns with whatever the player stands on (the ship as it sails its loop),
# so the view stays put relative to the deck instead of slowly swinging round.
func _turn_with_platform(delta: float) -> void:
	var body: CharacterBody3D = _target as CharacterBody3D
	if body == null or not body.is_on_floor():
		return
	yaw += body.get_platform_angular_velocity().y * delta


func _turn_to_shown(delta: float) -> void:
	var walker: CharacterBody3D = _target as CharacterBody3D
	var walking: bool = walker != null and walker.velocity.slide(Vector3.UP).length() > 1.0
	if _showing:
		var step: float = 1.0 - exp(-_show_pace * delta)
		yaw = lerp_angle(yaw, _show_to.x, step)
		pitch = lerp_angle(pitch, _show_to.y, step)
		# By the clock, not by arriving: they may walk off meanwhile, and a tilt the limit
		# stops short would never arrive.
		_show_left -= delta
		_showing = _show_left > 0.0
	elif walking and _crane > 0.0:
		# Walking off puts the view back within its usual limits.
		_crane = move_toward(_crane, 0.0, 30.0 * delta)
		pitch = pitch


# Eases the free camera round to look from the player towards the locked-on
# target, and to the lock-on tilt. lerp_angle takes the short way round.
func _swing_to_target(delta: float) -> void:
	if _target == null:
		return
	var away: Vector3 = look_target.global_position - _target.global_position
	if Vector2(away.x, away.z).length() < 0.01:
		return
	if lock_held:
		_lock_grip = 0.0
		return
	_lock_grip = minf(1.0, _lock_grip + delta / maxf(lock_regain, 0.01))
	# The same each frame however fast the game runs (see the zoom).
	var step: float = 1.0 - exp(-lock_ease * _lock_grip * delta)
	var turn: float = step * angle_difference(yaw, yaw_along(away) + deg_to_rad(lock_side_degrees))
	if lock_turn_limit > 0.0:
		turn = clampf(turn, -deg_to_rad(lock_turn_limit) * delta, deg_to_rad(lock_turn_limit) * delta)
	yaw += turn
	pitch = lerp_angle(pitch, deg_to_rad(lock_pitch_degrees), step)


func _follow_target(delta: float = 0.0) -> void:
	if _target == null:
		return
	var anchor: Vector3 = _target.get_global_transform_interpolated().origin + Vector3.UP * height
	if not is_fixed and not is_locked():
		anchor = anchor.lerp(ride_anchor, ride_hold)
	var walker: Player3D = _target as Player3D
	_manual = maxf(0.0, _manual - delta)
	if walker == null or is_fixed or is_locked() or not walker.controls_enabled or delta <= 0.0:
		_lead = Vector3.ZERO
		_pace = 0.0
		_forward_time = 0.0
		global_position = anchor + _clear_offset(anchor, _aside(anchor, delta))
		return
	var motion: Vector3 = walker.travel
	var step: float = 1.0 - exp(-6.0 * delta)
	var sprint: float = smoothstep(walker.speed, walker.speed * walker.sprint_factor,
			motion.length()) if walker.sprint_factor > 1.0 else 0.0
	_pace = lerpf(_pace, sprint, step)
	_lead = _lead.lerp(motion.limit_length(4.0) * (look_ahead / 4.0), step)
	var rise: float = global_position.y - anchor.y
	if absf(rise) < 1.5:
		anchor.y += clampf(rise * exp(-10.0 * delta), -0.32, 0.32)
	global_position = anchor + _clear_offset(anchor, _lead + _aside(anchor, delta))
	# Only assist a sustained forward run. Never chase a sideways or backwards input.
	var turn: float = angle_difference(yaw, yaw_along(motion))
	if motion.length() < 2.5 or absf(turn) > deg_to_rad(50.0) or _manual > 0.0:
		_forward_time = 0.0
		return
	_forward_time += delta
	if _forward_time > 0.7:
		yaw += clampf(turn, -1.0, 1.0) * deg_to_rad(align_degrees) * delta


# The launcher fires from the right hand first. Look past the other shoulder
# so the chain crosses the view. Swap sides if a wall blocks it.
func _aside(anchor: Vector3, delta: float) -> Vector3:
	if over_shoulder() <= 0.0 or is_fixed:
		_side = 1.0
		return Vector3.ZERO
	var left: Vector3 = -global_basis.x * shoulder_aside
	var room: float = _clear_offset(anchor, left).length()
	var swap: bool = room < shoulder_aside * 0.7 and _clear_offset(anchor, -left).length() > room
	_side = move_toward(_side, -1.0 if swap else 1.0, delta * 5.0)
	return left * _side * over_shoulder()


# As much of the look-ahead as keeps the arm's ball out of the walls. A cast
# ignores whatever its ball starts inside, so with the pivot run up against a
# wall the arm would flip between no length and all of it, tick by tick.
func _clear_offset(anchor: Vector3, offset: Vector3) -> Vector3:
	if _arm.shape == null or offset.is_zero_approx():
		return offset
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _arm.shape
	query.transform = Transform3D(Basis.IDENTITY, anchor)
	# Asked a little further on, so it stops short of the wall and never on it.
	var spare: Vector3 = offset.normalized() * LEAD_CLEAR
	query.motion = offset + spare
	query.collision_mask = _arm.collision_mask
	query.exclude = _unseen()
	var hit: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	if hit.is_empty() or hit[0] >= 1.0:
		return offset
	return (query.motion * hit[0] - spare).limit_length(offset.length()) \
			if query.motion.length() * hit[0] > LEAD_CLEAR else Vector3.ZERO


# The bodies no cast from the rig should stop at: people, and the player.
func _unseen() -> Array[RID]:
	var unseen: Array[RID] = _people.duplicate()
	var body: CollisionObject3D = _target as CollisionObject3D
	if body != null:
		unseen.append(body.get_rid())
	return unseen


# Rises over whatever shortens the arm, and settles back when it's clear.
# The goal is worked out afresh each frame from level (never from the current
# lift, so it can't feed back on itself), and the lift eases fast up and slow down.
func _update_lift(delta: float) -> void:
	# Shots and the lock-on camera are framed their own way.
	var goal: float = 0.0 if is_fixed or is_locked() else _lift_goal()
	if over_shoulder() > 0.1 or not climbs:
		# Rising would take the aim off what they're looking at.
		goal = -1.0
	var ease_rate: float = lift_rise_ease if goal > _lift else lift_fall_ease
	# Nothing to rise to (a negative goal): come down as fast as it went up,
	# rather than hang there looking at the ground while pushed in close.
	if goal < 0.0:
		goal = 0.0
		ease_rate = lift_rise_ease
	_lift = lerpf(_lift, goal, 1.0 - exp(-ease_rate * delta))
	# A lift already in place obeys the tilt limit too: look right down while
	# raised and the two together still mustn't roll over the top.
	_lift = minf(_lift, maxf(pitch - deg_to_rad(PITCH_MIN_DEGREES), 0.0))
	if absf(_lift) < 0.0005:
		_lift = 0.0
	_arm.rotation.x = -_lift - _tilted()


# How far the lens is tilted up from the arm it's on, in radians.
func _tilted() -> float:
	return minf(maxf(pitch, 0.0), deg_to_rad(head_tilt))


# Which way the arm would point if it were raised by [param lifted] radians.
func _arm_along(lifted: float) -> Vector3:
	return _pitch.global_basis * Basis(Vector3.RIGHT, -lifted - _tilted()) * Vector3.BACK


# How far up to tilt the arm, in radians: none if it's long enough as it is,
# and -1 if it's short and no tilt is worth taking. Never under a roof, where
# rising only turns a view over the shoulder into one from the ceiling.
func _lift_goal() -> float:
	var needed: float = minf(_arm.spring_length, lift_comfort)
	if _arm.shape == null or needed <= 0.0:
		return 0.0
	var level: float = _clear_length(0.0)
	if level >= needed and not _hides_player(0.0, level):
		return 0.0
	if _is_roofed():
		return -1.0
	# The player's own tilt counts: together they never pass the tilt limit, so
	# looking down with a wall behind can't roll the camera over the top.
	var room: float = minf(LIFT_MAX_DEGREES, rad_to_deg(pitch) - PITCH_MIN_DEGREES)
	var steps: int = maxi(floori(room / LIFT_STEP_DEGREES), 0)
	var lengths: Array[float] = [level]
	for i: int in range(1, steps + 1):
		var angle: float = deg_to_rad(LIFT_STEP_DEGREES * i)
		var reach: float = _clear_length(angle)
		if reach >= needed and not _hides_player(angle, reach):
			return angle
		lengths.append(reach)
	var step: int = first_clear(lengths, INF, LIFT_WORTH)
	return deg_to_rad(LIFT_STEP_DEGREES * step) if step > 0 else -1.0


# A low bank can hide the torso even when the arm clears it at head height.
func _hides_player(lifted: float, reach: float) -> bool:
	var walker: Player3D = _target as Player3D
	if walker == null or not walker.controls_enabled or not is_instance_valid(walker.shore):
		return false
	var along: Vector3 = _arm_along(lifted)
	var unseen: Array[RID] = _people.duplicate()
	unseen.append(walker.get_rid())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			walker.global_position + Vector3.UP * 0.42, global_position + along * reach,
			_arm.collision_mask, unseen)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# Whether there's a ceiling or a roof close over the player's head.
func _is_roofed() -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position, global_position + Vector3.UP * ROOF_METRES, _arm.collision_mask)
	query.exclude = _unseen()
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# How far the arm would reach if it were tilted up by [param lifted] radians:
# the same sphere cast the SpringArm3D makes, from the rig along the arm.
func _clear_length(lifted: float) -> float:
	var length: float = _arm.spring_length
	var along: Vector3 = _arm_along(lifted)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _arm.shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.motion = along * length
	query.collision_mask = _arm.collision_mask
	query.exclude = _unseen()
	var hit: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	if hit.is_empty():
		return length
	return hit[0] * length


# Keeps people out of the arm's way, taking in anyone who has turned up.
func _pass_through_people() -> void:
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP) \
			+ get_tree().get_nodes_in_group(LOOKED_PAST):
		var body: CollisionObject3D = node as CollisionObject3D
		if body != null and not _people.has(body.get_rid()):
			_people.append(body.get_rid())
			_arm.add_excluded_object(body.get_rid())


# Fades what the camera has come too close to see past (the player, or a
# person it is standing in) and gives back what it has left. Only while the
# rig's camera is the one on screen: an opening shot or the rowing camera
# frames its own view. First-person shots also clear the body on the way back.
func _fade_near() -> void:
	var wanted: Dictionary[int, float] = {}
	var shown: float = 0.0
	if _camera.current and not is_locked():
		shown = 1.0 - blend_curve(_blend)
	var near_face: float = 0.0
	if _camera.current and is_instance_valid(_first_person) and _current_shot() == _first_person:
		# Partly transparent hair draws behind the eyes on the painted rigs.
		near_face = 1.0 if blend_curve(_blend) >= 0.65 else 0.0
	if _target != null and (shown > 0.0 or near_face > 0.0):
		var eye: Vector3 = _free_spot.global_position
		var amount: float = _step_aside(eye.distance_to(global_position)) * shown
		amount = maxf(amount, near_face)
		if cuts_aside:
			amount = roundf(amount)
		# The body, and what's carried, so nothing is left hanging in the air.
		_want_faded(wanted, _target.get_node_or_null(^"Model"), amount)
		_want_faded(wanted, _target.get_node_or_null(^"CarriedStack"), amount)
		for held: Node in get_tree().get_nodes_in_group(IN_HAND):
			_want_faded(wanted, held, amount)
		var spirit: LanternSpirit = _target.get_node_or_null(^"LanternSpirit") as LanternSpirit
		if spirit != null:
			_want_faded(wanted, spirit.get_node_or_null(^"Body"), _spirit_aside(spirit, eye) * shown)
		for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
			var person: Node3D = node as Node3D
			if person != null:
				# Their body only: what they're saying stays readable.
				_want_faded(wanted, person.get_node_or_null(^"Model"),
						_person_aside(person, eye) * shown)
		for node: Node in get_tree().get_nodes_in_group(LOOKED_PAST):
			var giant: Node3D = node as Node3D
			if giant != null:
				_want_faded(wanted, giant, GIANT_THINS * shown
						* _ease_aside(giant, _is_giant_between(giant, eye)))
	for id: int in _faded.keys():
		if not wanted.has(id):
			_give_back(id)
	for id: int in wanted:
		var mesh: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
		if not _faded.has(id):
			_faded[id] = mesh.transparency
		mesh.transparency = lerpf(_faded[id], 1.0, wanted[id])


# There or gone, and quick about it. A squeezed camera can rest at any distance,
# and a head left half faded shows its teeth and the backs of its eyes.
func _step_aside(distance: float) -> float:
	var limit: float = fade_start + (STEP_ASIDE_METRES if _gone > 0.0 else 0.0)
	var goal: float = 1.0 if distance < limit else 0.0
	if cuts_aside:
		_gone = goal
		return _gone
	_gone = move_toward(_gone, goal, get_process_delta_time() / STEP_ASIDE_SECONDS)
	return _gone


# There or gone, like the player.
func _person_aside(person: Node3D, eye: Vector3) -> float:
	var limit: float = PERSON_RETURNS if _people_gone.has(person.get_instance_id()) \
			else PERSON_GOES
	return _ease_aside(person, _person_in_the_way(person, eye) > limit)


# The lantern spirit, before he can float across the lens.
func _spirit_aside(spirit: LanternSpirit, eye: Vector3) -> float:
	var limit: float = SPIRIT_RETURNS if _people_gone.has(spirit.get_instance_id()) \
			else SPIRIT_GOES
	return _ease_aside(spirit, spirit.global_position.distance_to(eye) < limit)


# How far gone [param who] is this frame, on the way to going or coming back.
func _ease_aside(who: Node3D, going: bool) -> float:
	var id: int = who.get_instance_id()
	var gone: float = _people_gone.get(id, 0.0)
	gone = move_toward(gone, 1.0 if going else 0.0,
			get_process_delta_time() / STEP_ASIDE_SECONDS)
	if gone > 0.0:
		_people_gone[id] = gone
	else:
		_people_gone.erase(id)
	return gone


# How much a person is in the way of the camera at [param eye]: 1 as it gets
# inside them, or while they stand squarely between it and the player.
func _person_in_the_way(person: Node3D, eye: Vector3) -> float:
	var up: float = eye.y - person.global_position.y
	var them: Vector2 = Vector2(person.global_position.x, person.global_position.z)
	var seen_from: Vector2 = Vector2(eye.x, eye.z)
	var amount: float = 0.0
	if up >= -PERSON_BELOW and up <= PERSON_TALL:
		amount = fade_amount(them.distance_to(seen_from), PERSON_CLEAR, PERSON_BLOCKING)
	var head: Vector2 = Vector2(global_position.x, global_position.z)
	var line: Vector2 = seen_from - head
	var length: float = line.length()
	if length < 0.01 or absf(person.global_position.y - _target.global_position.y) > PERSON_TALL:
		return amount
	# Only someone on the camera's side of the player, not one you're facing.
	var along: float = (them - head).dot(line / length)
	if along > PERSON_AHEAD and along < length:
		var aside: float = absf((them - head).cross(line / length))
		amount = maxf(amount, fade_amount(aside, PERSON_CLEAR, PERSON_BLOCKING))
	return amount


func _is_giant_between(giant: Node3D, eye: Vector3) -> bool:
	var at: Vector2 = Vector2(giant.global_position.x, giant.global_position.z)
	var from: Vector2 = Vector2(eye.x, eye.z)
	var to: Vector2 = Vector2(global_position.x, global_position.z)
	var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, from, to)
	# Not when it is the player's own end he is nearest: that is only standing close.
	return at.distance_to(near) < GIANT_ROOM and near.distance_to(to) > 0.35


func _want_faded(wanted: Dictionary[int, float], root: Node, amount: float) -> void:
	if root == null or amount <= 0.0:
		return
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		wanted[node.get_instance_id()] = amount


func _give_back(id: int) -> void:
	var mesh: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
	if mesh != null:
		mesh.transparency = _faded[id]
	_faded.erase(id)


func _update_blend(delta: float) -> void:
	var goal: float = 1.0 if is_fixed else 0.0
	if blend_seconds <= 0.0:
		_blend = goal
	else:
		# move_toward never overshoots, and if the player turns back half way
		# the glide simply reverses from where it had got to.
		_blend = move_toward(_blend, goal, delta / blend_seconds)


# Puts the camera between the free spot and the current shot, by the blend.
# Its field of view goes the same way, to the shot's if it's a Camera3D.
func _place_camera(exact: bool = false) -> void:
	var free: Transform3D = _free_spot.global_transform
	free.basis = free.basis * Basis(Vector3.RIGHT, _tilted())
	var shot: Node3D = _current_shot()
	if shot == null:
		_camera.global_transform = free
		_camera.fov = _own_fov + _pace * sprint_fov + rush * rush_fov \
				+ over_shoulder() * shoulder_fov
		_camera.attributes = _own_attributes
		return
	var along: float = blend_curve(_blend)
	# The shot rides the ship, so read where it's drawn this frame. Held, nothing
	# moves between ticks, and where it's drawn isn't brought up to date.
	var fixed: Transform3D = shot.global_transform if exact \
			else shot.get_global_transform_interpolated()
	_camera.global_transform = free.interpolate_with(fixed, along)
	var lens: Camera3D = shot as Camera3D
	var shot_fov: float = _own_fov
	if lens != null:
		var screen: Vector2 = get_viewport().get_visible_rect().size
		shot_fov = vertical_fov(lens, screen.x / screen.y)
	_camera.fov = lerpf(_own_fov, shot_fov, along)
	# Attributes - depth of field above all - cannot be blended, so they swap
	# at the half way point of a glide and at once on a cut.
	var want: CameraAttributes = _own_attributes
	if lens != null and lens.attributes != null and along >= 0.5:
		want = lens.attributes
	if _camera.attributes != want:
		_camera.attributes = want


# The shot being used or glided back from, or null on the free camera.
func _current_shot() -> Node3D:
	if _blend <= 0.0 and not is_fixed:
		return null
	if not is_instance_valid(_last_shot):
		return null
	return _last_shot


# Drops zones that were freed without the player walking out (a scene change).
func _forget_freed_zones() -> void:
	for i: int in range(_zones.size() - 1, -1, -1):
		if not is_instance_valid(_zones[i]):
			_zones.remove_at(i)


# Jolts the camera a random distance, up to the shake, each frame. While the
# game is frozen by a hit, delta is tiny, so the shake holds at full strength
# until the freeze ends, then fades.
func _apply_shake(delta: float) -> void:
	if GameSettings.steady_hud:
		_shake = 0.0
	if _shake <= 0.0:
		return
	var jolt: Vector3 = Vector3(_shake_rng.randf_range(-1.0, 1.0),
			_shake_rng.randf_range(-1.0, 1.0), 0.0) * _shake
	if _recoil.is_zero_approx():
		_camera.global_position += _camera.global_basis * jolt
	else:
		_camera.global_position += _recoil * _shake
	_shake = maxf(_shake - delta / SHAKE_FADE_SECONDS_PER_METRE, 0.0)
