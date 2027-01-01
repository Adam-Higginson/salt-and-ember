class_name Player3D
extends CharacterBody3D
## The player in 3D. Walks relative to the camera, turns to face the way it
## walks, falls under gravity, and rides whatever floor it stands on, so the
## ship's deck carries it along as the ship sails. Carries tools and items on
## its [member toolbar]; the selected item is what it holds.
##
## When the camera switches (walking into or out of a [CameraZone]) while you
## hold a direction, the player keeps walking the same way until you let go
## or change direction. Otherwise "up" would flip with the camera and walk
## you straight back where you came from.
##
## The body itself never rotates: only [code]Model[/code] turns to face the
## way you walk. The camera rig is a child of the body, so a turning body
## would swing the camera round with every step.

## Emitted as a dodge (a sidehop, backflip or roll) starts.
signal dodged(move: DodgeMove)
## Drop from the last grounded takeoff, excluding the height of the jump.
signal landed(drop: float, takeoff: Vector3)
## Emitted as the player leaves the ground in a jump.
signal jumped
signal mantle_started(seconds: float, lip: Vector3)

## The group the player is in, so others can find them.
const GROUP: StringName = &"player"
const GroundContact = preload("res://scripts/player/ground_contact.gd")
const StairGait = preload("res://scripts/player/stair_gait.gd")
const MANTLE_SECONDS: float = 0.34
## How much of their speed they keep on stairs as steep as a cottage's: a brisk
## walk, a foot to each tread. A gentle flight hardly slows them.
const STAIR_PACE: float = 0.42
## The same on a long flight, which would drag at that.
const STAIR_LONG_PACE: float = 0.55
## And sprinting, two treads at a time.
const STAIR_SPRINT_PACE: float = 0.52
## How much of a dodge's speed carries them up a flight, so it isn't the quick
## way up. Down or across it they get clear as fast as anywhere.
const STAIR_DODGE_PACE: float = 0.45

## Moving speed in metres per second: a gentle jog, the same aboard and
## ashore. A half-pushed stick goes at half of it.
@export var speed: float = 3.5
## How many times faster you go while holding sprint (Shift, or B on a
## controller).
@export var sprint_factor: float = 1.6
## How long a full ring of breath lasts at a sprint, in seconds (#1182).
@export_range(1.0, 60.0) var sprint_seconds: float = 4.0
## How long after sprinting before it starts to come back, in seconds.
@export_range(0.0, 3.0) var breath_pause: float = 0.6
## The same after spending every bit of it, so letting go in time is worth it (#1207).
@export_range(0.0, 5.0) var winded_pause: float = 1.0
## How long an empty ring takes to fill, in seconds, jogging or standing.
@export_range(0.5, 30.0) var breath_refill_seconds: float = 3.0
## How fast the model turns to face the way you walk, in degrees per second.
@export var turn_speed: float = 960.0
@export_range(0.02, 0.5) var launch_seconds: float = 0.12
@export_range(0.02, 0.5) var brake_seconds: float = 0.09
@export_range(0.1, 2.0) var jump_height: float = 0.78
@export_range(0.15, 0.6) var rise_seconds: float = 0.28
@export_range(0.0, 1.0) var air_control: float = 0.32
@export_range(0.0, 0.2) var ledge_grace: float = 0.09
@export_range(0.0, 0.25) var jump_buffer: float = 0.12
## How far, in degrees, you must swing the stick while walking through a
## camera switch before "up" follows the new camera.
@export var reaim_degrees: float = 45.0
## How fast a knock back dies away, in metres per second, per second.
@export var knockback_fade: float = 20.0
## How fast pushing back slows them after a [method launch], in metres per
## second, per second.
@export var launch_brake: float = 22.0
## The tools on the toolbar at the start, from the first slot on.
@export var start_tools: Array[HandTool] = []
## The items on the toolbar at the start, after the tools: the frying pan
## you cook with and parry with.
@export var start_items: Array[Item] = []

## Whether the player walks when you push the stick. Off while asleep or in
## a cutscene: they stand still, but the deck still carries them as it sails.
var controls_enabled: bool = true:
	set(on):
		controls_enabled = on
		_controls_set += 1

## Player-driven speed over the floor, excluding the deck's own motion.
var travel: Vector3 = Vector3.ZERO
var acceleration: Vector3 = Vector3.ZERO
var jumping: bool = false
var shore: ShoreGuard
## True once the feet have dropped clear of an edge, ignoring ordinary steps.
var falling: bool:
	get:
		return not is_on_floor() and (_launched
				or (_track_drop and _takeoff.y - global_position.y > 0.35))

## Aim follows input immediately even while the visible model catches up.
var facing: Vector3:
	get:
		return _aim if not _aim.is_zero_approx() else -_model.global_basis.z

## What they have left to sprint with. Not saved: a loaded voyage starts with it full.
var stamina: Stamina = Stamina.new()

## How much of their speed the player walks at: 1 normally, less while
## something slows them (charging the knife). Set by whatever slows them.
var stride_factor: float = 1.0
## The same, for something you are wading through (the storm night's fog, #876).
var wade_factor: float = 1.0

## The staircase they're on or stepping onto, or null.
var stairs: StairFlight = null

## How fast the player moves when they walk, in metres per second: their
## [member speed], or faster while sprinting, times the [member stride_factor].
var move_speed: float:
	get:
		return ((speed * sprint_factor if is_sprinting() else speed)
				* stride_factor * wade_factor * _stair_pace())

## Whether the player walked on the last physics tick, from your input
## (riding the sailing ship doesn't count).
var is_walking: bool:
	get:
		return _walking

## The player's tools and items, with one slot selected. Created once and
## never replaced, so signal connections to it keep working.
var toolbar: Toolbar = Toolbar.new()
## The [member toolbar], seen as [Arms] by the cooking rules, the pantry and
## the plate rack: its "top" item is the selected one.
var arms: Arms:
	get:
		return toolbar

## What the player is locked on to, or null. While it's set the model keeps
## facing it, so walking sideways circles it. Set by [LockOn].
var lock_target: Node3D = null

## The player's camera. Camera zones tell it when to use their fixed shot.
var camera_rig: CameraRig:
	get:
		return _camera_rig

## World direction captured when the dodge began.
var dodge_direction: Vector3:
	get:
		return _dodge_direction

## The dodge being made, or null.
var dodge_move: DodgeMove:
	get:
		return _dodge if is_dodging() else null

var _contact: GroundContact
var _jump_remaining: float = 0.0
var _can_shorten: bool = false
var _press_time: float = 0.0
var _mantle_from: Vector3 = Vector3.ZERO
var _mantle_by: Vector3 = Vector3.ZERO
var _mantle_time: float = 0.0
var _takeoff: Vector3 = Vector3.ZERO
var _track_drop: bool = false
var _turning: Tween = null
var _aim: Vector3 = Vector3.ZERO
var _drive: Vector3 = Vector3.ZERO
var _carry: Vector3 = Vector3.ZERO
var _controls_set: int = 0
# What the last [method take_controls] returned, and whether they were on before it.
var _controls_taken: int = -1
var _controls_were_on: bool = true
# Whether [method launch] threw them, so pushing back slows them in the air.
var _launched: bool = false
var _grace: float = 0.0
var _queued: float = 0.0
var _walking: bool = false
## The flat velocity a blow threw the player back with, dying away.
var _push: Vector3 = Vector3.ZERO
## Seconds left of stumbling after a blow, while the stick is ignored.
var _stumble_left: float = 0.0
## The dodge being made, the flat direction it goes in, and its seconds left.
var _dodge: DodgeMove = null
var _dodge_direction: Vector3 = Vector3.ZERO
var _dodge_left: float = 0.0
## Where the stick was as the dodge began, to tell when it's swung away.
var _dodge_stick: Vector2 = Vector2.ZERO
## The camera yaw movement used last tick.
var _move_yaw: float = 0.0
## Whether movement is held to [member _held_yaw] after a camera switch.
var _holding: bool = false
var _shows_seen: int = 0
## Whether the hold is for a view that turned by itself, not for a camera switch.
var _held_for_show: bool = false
var _stick_was_idle: bool = true
var _held_yaw: float = 0.0
## The stick direction when the hold started.
var _held_input: Vector2 = Vector2.ZERO
## The camera zone in use when you last weren't walking through a switch.
var _zone_seen: CameraZone

@onready var _detector: InteractionDetector3D = get_node_or_null("InteractionDetector") as InteractionDetector3D
@onready var _model: Node3D = $Model
@onready var _camera_rig: CameraRig = $CameraRig


## Progress through the water dip, 0 to 1, or -1 outside the interaction.
var fill_progress: float = -1.0


func _ready() -> void:
	add_to_group(GROUP)
	collision_mask |= IslandPiece.SOLID_LAYER
	_contact = GroundContact.new()
	_contact.name = "GroundContact"
	add_child(_contact)
	floor_snap_length = 0.25
	floor_constant_speed = true
	for i: int in mini(start_tools.size(), Toolbar.SLOT_COUNT):
		toolbar.set_tool(i, start_tools[i])
	for item: Item in start_items:
		toolbar.add(ItemInstance.new(item))
	toolbar.select(0)
	# Tools you've found are kept as flags, so they come back with a saved
	# voyage (restored after we're ready) and arrive the moment one is set.
	give_owned_tools()
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	stamina.emptied.connect(func() -> void: Game.dialogue.set_flag(&"home_winded"))


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		_track_drop = false
	elif is_on_floor():
		_takeoff = global_position
		_track_drop = true
	stairs = StairFlight.at(get_tree(), global_position)
	var input: Vector2 = Vector2.ZERO
	_stumble_left = maxf(_stumble_left - delta, 0.0)
	_break_dodge_if_asked()
	var was_dodging: bool = is_dodging()
	_dodge_left = maxf(_dodge_left - delta, 0.0)
	_step_stamina(delta)
	if controls_enabled and not is_stumbling() and not is_dodging():
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction: Vector3 = _move_direction(input, _movement_yaw(input))
	if was_dodging and not is_dodging():
		_drive = _pace_out_of_dodge(direction)
		if _queued > 0.0 and not is_on_floor():
			# A hop comes down just after it ends: the jump waits for the ground.
			_queued = maxf(_queued, jump_buffer)
	if _mantle_step(direction, delta):
		return
	if is_on_floor():
		_carry = Vector3.ZERO
		_launched = false
	elif _launched and direction.dot(_carry) < 0.0:
		_carry = _carry.move_toward(Vector3.ZERO, launch_brake * delta)
	_update_jump(delta)
	_steer(direction, delta)
	# The platform already moves us on the take-off tick.
	var carry: Vector3 = Vector3.ZERO if is_on_floor() else _carry
	velocity.x = _drive.x + _push.x + carry.x
	velocity.z = _drive.z + _push.z + carry.z
	if is_dodging():
		# Mid-dodge the stick does nothing: the dodge carries them.
		var dodge_speed: float = _dodge.speed_at(dodge_progress(), move_speed,
				_stair_dodge_pace())
		velocity.x = _dodge_direction.x * dodge_speed
		velocity.z = _dodge_direction.z * dodge_speed
	if is_instance_valid(shore) and controls_enabled:
		var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		var guarded: Vector3 = shore.guard_motion(flat, _jump_remaining if jumping else 0.0, delta)
		if guarded != flat:
			velocity.x = guarded.x
			velocity.z = guarded.z
			_drive = guarded.limit_length(_drive.length())
	_push = _push.move_toward(Vector3.ZERO, knockback_fade * delta)
	if not is_on_floor():
		if jumping:
			velocity.y -= 2.0 * jump_height / (rise_seconds * rise_seconds) * delta
		else:
			velocity += get_gravity() * delta
	# Moves and slides along walls. Standing on a moving body (the ship),
	# it also adds that body's velocity, which is how the deck carries us.
	var airborne: bool = not is_on_floor()
	move_and_slide()
	if is_on_floor():
		if airborne and _track_drop and controls_enabled:
			var drop: float = _takeoff.y - global_position.y
			if jumping or drop >= 0.7:
				landed.emit(maxf(drop, 0.0), _takeoff)
		jumping = false
		_jump_remaining = 0.0
	var relative: Vector3 = get_real_velocity() - get_platform_velocity() - _carry
	var previous: Vector3 = travel
	travel = relative.slide(Vector3.UP).limit_length(_drive.length())
	acceleration = (travel - previous) / delta
	# Squeezed between two walls, they cancel out and there is no one normal.
	if is_on_wall() and not get_wall_normal().is_zero_approx():
		_drive = _drive.slide(get_wall_normal().normalized()).slide(Vector3.UP)
	_walking = not direction.is_zero_approx()
	if is_instance_valid(lock_target):
		face_towards(lock_target.global_position)
	elif is_dodging():
		if _dodge.turns:
			face_towards(global_position + _dodge_direction)
	elif controls_enabled:
		if _walking:
			_aim = direction.normalized()
		if not _aim.is_zero_approx():
			_face(_aim, delta)


# A short, sustained push into a ledge distinguishes climbing from brushing
# past it. Sweep the capsule on both legs of the move, even after the preflight.
func _mantle_step(direction: Vector3, delta: float) -> bool:
	if not is_instance_valid(shore) or not controls_enabled or is_stumbling() or is_dodging():
		_mantle_time = 0.0
		_press_time = 0.0
		return false
	if _mantle_time <= 0.0:
		if not is_on_floor() or not is_on_wall() or direction.length() < 0.65 \
				or direction.dot(get_wall_normal()) > -0.65 or _queued > 0.0 \
				or is_instance_valid(lock_target) or (_detector != null and _detector.focused != null):
			_press_time = 0.0
			return false
		_press_time += delta
		if _press_time < 0.10:
			return false
		_press_time = 0.0
		_mantle_by = shore.mantle_offset(direction)
		if _mantle_by.is_zero_approx():
			return false
		reset_motion()
		_mantle_from = global_position
		_mantle_time = MANTLE_SECONDS
		face_towards(global_position + direction)
		var lip: Vector3 = _mantle_from + direction.normalized() * 0.44
		lip.y += _mantle_by.y - 0.08
		mantle_started.emit(MANTLE_SECONDS, lip)
	_queued = 0.0
	_mantle_time = maxf(0.0, _mantle_time - delta)
	var t: float = 1.0 - _mantle_time / MANTLE_SECONDS
	var lift: Vector3 = Vector3.UP * _mantle_by.y
	var target: Vector3 = _mantle_from + lift * smoothstep(0.0, 0.56, t)
	target += (_mantle_by - lift) * smoothstep(0.47, 1.0, t)
	if move_and_collide(target - global_position) != null:
		_mantle_time = 0.0
	return true


func _steer(direction: Vector3, delta: float) -> void:
	if not controls_enabled or is_dodging() or is_stumbling():
		_drive = Vector3.ZERO
		return
	var target: Vector3 = direction * move_speed
	var rate: float = move_speed / launch_seconds
	if not is_on_floor():
		rate *= air_control
	elif target.is_zero_approx():
		rate = move_speed / brake_seconds
	else:
		# Shed sideways drift quickly when the camera or the stick turns sharply.
		var sideways: Vector3 = _drive.slide(direction.normalized())
		_drive -= sideways.limit_length(rate * delta)
		if _drive.dot(target) < 0.0:
			rate *= 1.6
	_drive = _drive.move_toward(target, rate * delta)


# Late in a roll, a jump or a swing of the stick takes over from it. Holding the
# stick as it was, or letting go, sees the roll through.
func _break_dodge_if_asked() -> void:
	if not is_dodging():
		return
	var stick: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var swung: bool = not stick.is_zero_approx() and (_dodge_stick.is_zero_approx()
			or absf(stick.angle_to(_dodge_stick)) > deg_to_rad(reaim_degrees))
	if swung or _queued > 0.0:
		break_dodge()


# What a dodge leaves them moving at: their own pace, as far as the stick
# (pointing [param direction]) carries on the same way. Never the dodge's speed.
func _pace_out_of_dodge(direction: Vector3) -> Vector3:
	return _dodge_direction * maxf(0.0, direction.dot(_dodge_direction)) * move_speed


# Only running costs breath: not holding the button standing still, nor a dodge.
func _step_stamina(delta: float) -> void:
	if is_sprinting() and _walking and not is_dodging():
		stamina.spend(delta / sprint_seconds)
	else:
		rest(delta)


## Gets breath back for [param delta] seconds, at [param share] of the pace of standing still.
func rest(delta: float, share: float = 1.0) -> void:
	if share > 0.0:
		stamina.rest(delta, winded_pause if stamina.is_winded else breath_pause,
				breath_refill_seconds / share)


func _stair_pace() -> float:
	var way: Vector3 = facing if _aim.is_zero_approx() else _aim
	var on: float = _stair_reach(way)
	if on <= 0.0:
		return 1.0
	var near: float = _stair_hold(way)
	var pace: float = STAIR_SPRINT_PACE if is_sprinting() else lerpf(
			STAIR_PACE, STAIR_LONG_PACE, smoothstep(12.0, 30.0, float(stairs.steps)))
	# The pace on the treads themselves, blended in over the approach only once.
	var full: float = lerpf(1.0, pace, smoothstep(14.0, 34.0, stairs.steepness()))
	# However gentle the flight, the boots still have a tread to find each step.
	var flat: float = speed * (sprint_factor if is_sprinting() else 1.0) * stride_factor \
			* wade_factor
	if flat > 0.0:
		# The pace is measured up the slope, and the limit over the floor.
		var limit: float = StairGait.pace_limit(stairs, is_sprinting()) \
				/ cos(deg_to_rad(stairs.steepness())) / flat
		full = minf(full, limit)
	var result: float = lerpf(1.0, full, on)
	# On the treads the pace is measured up the slope, so it covers less floor
	# than it says. Hopping keeps to the same, or it is the quick way up.
	if not is_on_floor():
		result *= lerpf(1.0, cos(deg_to_rad(stairs.steepness())), near)
	return result


func _stair_dodge_pace() -> float:
	var near: float = _stair_hold(_dodge_direction)
	if near <= 0.0:
		return 1.0
	var up: Vector3 = (-stairs.global_basis.z).slide(Vector3.UP).normalized()
	return lerpf(1.0, STAIR_DODGE_PACE, near * maxf(0.0, _dodge_direction.dot(up)))


# How much say the stairs have in their pace, going [param way], from 0 to 1.
# All of it on a steep flight's treads. Over the last stride before them they
# slow by as much as they are heading along it (arriving at a run threw them
# into the running climb for half a second), so walking by doesn't drag.
func _stair_hold(way: Vector3) -> float:
	if not is_instance_valid(stairs):
		return 0.0
	return _stair_reach(way) * smoothstep(14.0, 34.0, stairs.steepness())


# How far onto a staircase they are, going [param way], whatever its slope.
func _stair_reach(way: Vector3) -> float:
	if not is_instance_valid(stairs):
		return 0.0
	var along: float = -stairs.to_local(global_position).z
	var short_of: float = maxf(-along, along - stairs.run())
	var near: float = 1.0
	if short_of > 0.0:
		var axis: Vector3 = stairs.global_basis.z.slide(Vector3.UP).normalized()
		near = (1.0 - clampf(short_of / StairFlight.APPROACH, 0.0, 1.0)) * absf(way.dot(axis))
	return near


func _update_jump(delta: float) -> void:
	_jump_remaining = maxf(0.0, _jump_remaining - delta)
	if not controls_enabled or is_stumbling() or is_dodging():
		# A jump pressed as a dodge ends is kept, and made as it lets them go.
		_queued = maxf(0.0, _queued - delta) if controls_enabled and is_dodging() else 0.0
		_grace = 0.0
		jumping = false
		_carry = Vector3.ZERO
		return
	if is_on_floor():
		_grace = ledge_grace
	if _queued > 0.0 and not jumping and (is_on_floor() or _grace > 0.0):
		# Keep the deck's horizontal momentum until we land.
		_carry = get_platform_velocity().slide(Vector3.UP)
		velocity.y = jump_height * (2.0 - delta / rise_seconds) / rise_seconds
		jumping = true
		_jump_remaining = 2.0 * rise_seconds
		_can_shorten = true
		_queued = 0.0
		_grace = 0.0
		jumped.emit()
	if jumping and _can_shorten and not Input.is_action_pressed("jump"):
		_can_shorten = false
		if velocity.y > 0.0:
			# Cut only the remaining ascent. Repressing cannot add lift.
			velocity.y *= 0.6
			# The shore guard needs the shorter time back to takeoff height.
			var gravity: float = 2.0 * jump_height / (rise_seconds * rise_seconds)
			var rise: float = maxf(0.0, global_position.y - _takeoff.y)
			var down: float = sqrt(velocity.y * velocity.y + 2.0 * gravity * rise)
			_jump_remaining = minf(_jump_remaining, (velocity.y + down) / gravity)
	_grace = maxf(0.0, _grace - delta)
	_queued = maxf(0.0, _queued - delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump") and controls_enabled:
		_queued = maxf(jump_buffer, get_physics_process_delta_time())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("journal") and controls_enabled and not ViewButton.is_raw(event) \
			and Game.dialogue.is_set(RecipeBook.OWNED_FLAG):
		get_viewport().set_input_as_handled()
		RecipeBook.open_journal(self)
	elif event is InputEventKey and event.is_action_pressed("journal_recipes") \
			and controls_enabled and Game.dialogue.is_set(RecipeBook.OWNED_FLAG):
		get_viewport().set_input_as_handled()
		RecipeBook.open_journal(self)
		var view: BookView = BookView.find(self)
		if view != null:
			view.show_recipes()
	elif event.is_action_pressed("select_slot_next"):
		get_viewport().set_input_as_handled()
		toolbar.select_next()
	elif event.is_action_pressed("select_slot_previous"):
		get_viewport().set_input_as_handled()
		toolbar.select_previous()
	else:
		for i: int in Toolbar.SLOT_COUNT:
			if event.is_action_pressed("select_slot_%d" % (i + 1)):
				get_viewport().set_input_as_handled()
				toolbar.select(i)
				return


## Puts every tool and item the voyage owns on the toolbar, if it isn't there
## already: a tool or item is owned when its conversation flag
## [code]has_<id>[/code] is set (see [member HandTool.owned_flag]), which a
## chest or a gift sets. The selected slot doesn't change. Called as the
## player arrives (a saved voyage's flags are back by then).
func give_owned_tools() -> void:
	for tool: HandTool in Catalog.load_default().tools:
		_give(tool.owned_flag)
	for item: Item in Catalog.load_default().items:
		_give(StringName("has_%s" % item.id))


## Hands you any tool you own that isn't on your toolbar. Tools only: an item you
## own may be somewhere you put it down.
func give_missing_tools() -> void:
	# A toolbar just put back from a save may hold one that has since been left behind.
	_leave_tools_behind()
	_retry_owned_tools()


## Switches the controls off for something that carries the player for a while.
## Keep what it returns for [method give_back_controls].
func take_controls() -> int:
	# Taking them over from another ride isn't finding them off.
	if not holds_controls(_controls_taken):
		_controls_were_on = controls_enabled
	controls_enabled = false
	_controls_taken = _controls_set
	return _controls_set


## Whether nothing has switched the controls on or off since [param taken].
func holds_controls(taken: int) -> bool:
	return _controls_set == taken


## Puts them back as they were, unless something else has switched them since: a
## conversation keeps them, whether it began before or on the way.
func give_back_controls(taken: int) -> void:
	if holds_controls(taken):
		controls_enabled = _controls_were_on


## Stop after a rescue or teleport, including any movement queued before it.
func reset_motion() -> void:
	if _contact != null:
		_contact.reset()
	_mantle_time = 0.0
	_press_time = 0.0
	_track_drop = false
	_jump_remaining = 0.0
	velocity = Vector3.ZERO
	_drive = Vector3.ZERO
	_carry = Vector3.ZERO
	_launched = false
	_push = Vector3.ZERO
	_queued = 0.0
	_grace = 0.0
	_dodge_left = 0.0
	jumping = false
	travel = Vector3.ZERO
	acceleration = Vector3.ZERO
	_walking = false


## Throws the player along [param push], a flat velocity in metres per second
## that dies away (see [member knockback_fade]), and has them stumble, deaf to
## the stick, for [param stumble_seconds]. A zero push stops any knock back.
func knock_back(push: Vector3, stumble_seconds: float) -> void:
	_push = Vector3(push.x, 0.0, push.z)
	_stumble_left = stumble_seconds
	# Knocked out of any dodge.
	_dodge_left = 0.0


## Sends the player along [param push], a flat velocity in metres per second
## that dies away like a knock back, without taking the stick from them: a
## step into a cut.
func lunge(push: Vector3) -> void:
	_push = Vector3(push.x, 0.0, push.z)


## Throws the player into the air at [param speed_now], keeping its flat part until
## they land: letting go of something moving.
func launch(speed_now: Vector3) -> void:
	reset_motion()
	velocity = speed_now
	# Moves off the ground at once: it still remembers where it last stood.
	move_and_slide()
	velocity = speed_now
	_carry = speed_now.slide(Vector3.UP)
	_launched = true


## In the air after [method launch], goes along at [param flat] and no faster, whatever the
## stick has built up. Call it each tick for as long as it matters.
func fly_along(flat: Vector3) -> void:
	_carry = flat.slide(Vector3.UP)
	_drive = Vector3.ZERO


## Makes [param move] (a sidehop, backflip or roll) along [param direction],
## a flat world direction. Returns whether it started: not mid-air, mid-dodge,
## stumbling, or while they can't act.
func dodge(move: DodgeMove, direction: Vector3) -> bool:
	if not can_dodge() or move == null:
		return false
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.01:
		return false
	_dodge = move
	_dodge_direction = flat.normalized()
	_dodge_left = move.seconds
	_dodge_stick = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_queued = 0.0
	_push = Vector3.ZERO
	velocity.y = move.hop
	dodged.emit(move)
	return true


## Whether the player could dodge right now: free to act, on the ground,
## and not already dodging or stumbling.
func can_dodge() -> bool:
	return controls_enabled and is_on_floor() and not is_dodging() and not is_stumbling() \
			and _mantle_time <= 0.0


## Breaks off the dodge being made, if it's far enough along to be (see
## [member DodgeMove.break_from]) and on the ground. Returns whether it did.
func break_dodge() -> bool:
	if not controls_enabled or not is_dodging() or not is_on_floor() \
			or dodge_progress() < _dodge.break_from:
		return false
	_dodge_left = 0.0
	_drive = _pace_out_of_dodge(stick_direction())
	var body: CharacterModel = get_node_or_null(^"Model/Character") as CharacterModel
	if body != null:
		body.stop_acting(_dodge.animation)
	return true


## Whether the player is mid-dodge.
func is_dodging() -> bool:
	return _dodge_left > 0.0


## How far through the dodge being made they are, from 0 to 1 (0 with none).
func dodge_progress() -> float:
	if not is_dodging():
		return 0.0
	return clampf(1.0 - _dodge_left / maxf(_dodge.seconds, 0.001), 0.0, 1.0)


## Where the stick (or WASD) points right now, as a flat world direction
## relative to the target in a duel or the camera while exploring.
func stick_direction() -> Vector3:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return _move_direction(input, _camera_rig.view_yaw)


## Read the live target even when a dodge arrives before the next facing update.
func combat_forward() -> Vector3:
	if is_instance_valid(lock_target):
		var offset: Vector3 = (lock_target.global_position - global_position).slide(Vector3.UP)
		if offset.length_squared() >= 0.0001:
			return offset.normalized()
	return facing


## Whether the player is sprinting: holding sprint while they can move and have
## the breath for it.
func is_sprinting() -> bool:
	return controls_enabled and not is_stumbling() and not stamina.is_winded \
			and Input.is_action_pressed("sprint")


## Whether the player is stumbling after a blow, so the stick does nothing.
func is_stumbling() -> bool:
	return _stumble_left > 0.0


## Turns the model to face [param point], a place in the world, at once
## (to face whoever you're talking to).
func face_towards(point: Vector3) -> void:
	if _turning != null:
		_turning.kill()
	var away: Vector3 = point - global_position
	away.y = 0.0
	if away.length() < 0.01:
		return
	_aim = Vector3.ZERO
	_model.global_rotation.y = atan2(-away.x, -away.z)


## Turns the model to face [param point] over [param seconds], for a turn the
## camera can see. [method face_towards] cuts it short.
func turn_towards(point: Vector3, seconds: float) -> void:
	var from: float = _model.global_rotation.y
	face_towards(point)
	var to: float = _model.global_rotation.y
	_model.global_rotation.y = from
	_turning = create_tween()
	_turning.tween_method(func(done: float) -> void:
		_model.global_rotation.y = lerp_angle(from, to, done), 0.0, 1.0, seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Puts a hand out to what's just been used (a door, a lock, a log for the fire), if
## they're standing at it and have the clip for it.
func reach_out() -> void:
	var body: CharacterModel = get_node_or_null(^"Model/Character") as CharacterModel
	if body != null and not is_walking and is_on_floor():
		body.act(&"Reach_Use", 0.0, 0.0, 0.85, CharacterModel.Pose.IDLE)


## Turns stick or WASD [param input] (as from [method Input.get_vector]: x is
## right, y is down) into a flat world direction, for a camera turned
## [param yaw] radians about the up axis. Pushing up walks away from the camera.
static func camera_relative(input: Vector2, yaw: float) -> Vector3:
	return Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)


# The lock camera sits off to one side. Steering by it would make a strafe spiral.
func _move_direction(input: Vector2, view: float) -> Vector3:
	if not is_instance_valid(lock_target):
		return camera_relative(input, view)
	var forward: Vector3 = combat_forward()
	return forward.cross(Vector3.UP) * input.x - forward * input.y


# The camera yaw to walk by this tick. Usually the view's yaw, so in the
# galley's fixed shot up still walks away from the camera you look through.
# But if the camera switches, or turns by itself to show something, while you hold a
# direction, keep walking by the yaw from before until you let go or swing the stick away.
# A direction pressed while the view is still turning goes by where it's turning to, so they
# don't walk an arc. After a turn of its own, turning it yourself gives the steering back too.
func _movement_yaw(input: Vector2) -> float:
	var zone: CameraZone = _camera_rig.active_zone
	if _holding and (input.is_zero_approx()
			or absf(input.angle_to(_held_input)) > deg_to_rad(reaim_degrees)
			or (_held_for_show and _camera_rig.steered_since_shown)):
		_holding = false
	var stick: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not _holding:
		var pressed_on_show: bool = _stick_was_idle and _camera_rig.is_showing()
		if not input.is_zero_approx() and (zone != _zone_seen
				or _camera_rig.shows_made != _shows_seen or pressed_on_show):
			_holding = true
			_held_for_show = zone == _zone_seen
			# Pressed with the view on its way: the way it's going. Held from before: the old way.
			_held_yaw = _camera_rig.shown_yaw if _held_for_show and pressed_on_show \
					else _move_yaw
			_held_input = input
		_zone_seen = zone
		_shows_seen = _camera_rig.shows_made
	_stick_was_idle = stick.is_zero_approx()
	_move_yaw = _held_yaw if _holding else _camera_rig.view_yaw
	return _move_yaw


func _face(direction: Vector3, delta: float) -> void:
	var goal: float = atan2(-direction.x, -direction.z)
	var angle: float = _model.global_rotation.y
	var pivot: float = 1.25 if absf(angle_difference(angle, goal)) > PI / 2.0 else 1.0
	_model.global_rotation.y = rotate_toward(angle, goal, deg_to_rad(turn_speed) * pivot * delta)


# Gives the tool or item that the flag [param flag] ([code]has_<id>[/code])
# says you own, if it's set and you haven't got it on the toolbar.
func _give(flag: StringName) -> void:
	if flag == RecipeBook.OWNED_FLAG or not Game.dialogue.is_set(flag) \
			or not String(flag).begins_with("has_"):
		return
	var id: StringName = StringName(String(flag).trim_prefix("has_"))
	var catalog: Catalog = Catalog.load_default()
	var selected: int = toolbar.selected_index
	var tool: HandTool = catalog.find_tool(id)
	var item: Item = catalog.find_item(id)
	if tool != null and _is_left_behind(tool):
		return
	if tool != null:
		# A gift can arrive with a full belt. Wait for the current transaction
		# to finish before trying the free slot, so a swap stays atomic.
		if not toolbar.add_tool(tool) and not toolbar.changed.is_connected(_retry_owned_tools):
			toolbar.changed.connect(_retry_owned_tools, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	elif item != null and not toolbar.has_item(id):
		toolbar.add(ItemInstance.new(item))
	toolbar.select(selected)


func _is_left_behind(tool: HandTool) -> bool:
	return tool.left_behind_flag != &"" and Game.dialogue.is_set(tool.left_behind_flag)


# Takes any tool that is done with off the toolbar. The flag that says you own it stays.
func _leave_tools_behind() -> void:
	for i: int in Toolbar.SLOT_COUNT:
		var tool: HandTool = toolbar.get_tool(i)
		if tool != null and _is_left_behind(tool):
			toolbar.set_tool(i, null)


func _retry_owned_tools() -> void:
	for tool: HandTool in Catalog.load_default().tools:
		_give(tool.owned_flag)


# Just this flag's: a pan you've already put down on the hob isn't handed to
# you again because some other flag was set.
func _on_flag_changed(flag: StringName, value: int) -> void:
	if value > 0:
		_give(flag)
		_leave_tools_behind()
