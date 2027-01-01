class_name ReefSwimmer
extends Node
## Swimming (#1143). It takes the player over when the water is deep enough to float them and
## gives them back when they can stand, as a ladder or the clawshot does, so nothing about
## walking changes. The body is moved here and the strokes are clips made in Blender
## (tools/anim/reef_clips.py): this only chooses which one shows, and how far through it.

signal entered(at: Vector3, speed: Vector3, headfirst: bool)
signal dived(at: Vector3)
signal surfaced(at: Vector3, speed: float)
signal stroked(at: Vector3, strength: float)
signal pushed_off(at: Vector3)
signal leapt(at: Vector3, speed: float)
signal came_ashore(at: Vector3)
signal breath_spent

enum State { LAND, SURFACE, UNDER, CLIMB }

const ROUND_SPEED: float = 1.8
const HIPS: float = 0.80
const SWIM_RADIUS: float = 0.40
const MIDDLE: float = 0.90
const FLOATS_AT: float = 1.28
const STANDS_AT: float = 0.98
const HEAD_UP: float = 0.42
const REACHES: float = 0.75
const TRAIL_STEP: float = 1.5
# Rising this fast and off the ground, they are leaving the water.
const LEAVING: float = 1.5
## Water this strong, as shares of a hard kick: it starts to take whoever is only hanging there and
## has them; it throws them about; it turns the view home; and it has all the say in their heading.
const TAKES: Vector2 = Vector2(0.3, 0.6)
const TOSSES: float = 0.6
const TURNS_THE_VIEW: float = 0.55
const STEERS: float = 1.0
## Rising at this share of a hard kick, they come clean out of the water.
const BREACHES: float = 0.58
## How much of their pace on foot the stick has as they fly out of the water, or a hop would be
## quicker than any swimming.
const STEERS_A_LEAP: float = 0.05
## How long the lens and the heart take to settle once they have air, in seconds.
const SETTLES: float = 1.5
## How fast they sink once the sea has them, in metres a second.
const SINKS: float = 0.5
## How long a press is remembered while there's nothing it could do yet, in seconds.
const REMEMBERS: float = 0.15
## When the climb is at the edge, heaving, and up, as parts of it.
const CLIMB_TIMES: Array[float] = [0.0, 0.3, 0.62, 1.0]
## The body goes back to upright this fast as you leave the water, in radians a second.
const RIGHTS_ITSELF: float = 6.5
## Another button that also does it: your hands are empty here, so the triggers are free.
const ALSO: Dictionary[StringName, StringName] = {&"sneak": &"lock_on", &"sprint": &"use_tool"}
## Clips and, until a twin knows one, the nearest they have.
const INSTEAD: Dictionary[StringName, StringName] = {
	&"Reef_Tread": &"Swim_Hold", &"Reef_Paddle": &"Swim_Kick", &"Reef_Crawl": &"Swim_Reach",
	&"Reef_Stroke": &"Swim_Kick", &"Reef_Dolphin": &"Swim_Reach", &"Reef_Glide": &"Swim_Hold",
	&"Reef_Hover": &"Swim_Hold", &"Reef_Rise": &"Swim_Reach", &"Reef_Sink": &"Swim_Hold",
	&"Reef_Duck": &"Swim_Kick", &"Reef_Header": &"Swim_Reach", &"Reef_Climb": &"Climb_Over",
	&"Reef_Tossed": &"Swim_Struck", &"Reef_Turn_L": &"Swim_Hold", &"Reef_Turn_R": &"Swim_Hold",
	&"Reef_Gasp": &"Surface_Gasp",
}

## The gasp's hand is over the face, eyes shut, between these parts of it, and then it is done:
## what comes next brings the hand down.
const WIPES: Vector2 = Vector2(0.40, 0.66)
const GASPED: float = 0.70
## When in a stroke the arms begin to pull, as parts of it.
const PULL: Array[float] = [0.12]
const PULLS: Dictionary[StringName, Array] = {&"Reef_Crawl": [0.02, 0.52], &"Reef_Paddle": [0.12],
	&"Reef_Dolphin": [0.4], &"Reef_Tread": [0.3], &"Reef_Rise": [0.14, 0.64]}

## Hanging and gliding: no stroke in them to hear or see.
const QUIET: Array[StringName] = [&"Reef_Hover", &"Reef_Glide", &"Reef_Sink", &"Reef_Turn_L",
	&"Reef_Turn_R"]

@export var player: Player3D
@export var sea: Sea
## Optional inland surface. Return -INF outside the basin.
var inland_level: Callable
@export var feel: ReefFeel

## Temporary meal effect, local to this swimmer. Never mutate the shared feel resource.
var meal_breath: float = 1.0
var meal_swim_cost: float = 1.0

var state: State = State.LAND
## The way you're going, in metres a second.
var flow: Vector3 = Vector3.ZERO
## The way your head points under water.
var facing: Vector3 = Vector3.FORWARD
## Breath left, 1 full to 0 spent: the player's own ring.
var breath: float:
	get:
		return player.stamina.left if player != null else 1.0
## Whether the sea is bringing you up.
var helped: bool = false
## Whatever the water itself is doing here, in metres a second (see [ReefCurrents]).
var current: Vector3 = Vector3.ZERO
## Whether they are kicking hard under the water, by their own choice.
var kicking: bool = false
## Set by whoever knows about rock overhead: whether [param spot] has open water above it.
var open_above: Callable = Callable()

var _model: Node3D
var _body: CharacterModel
var _shape: CollisionShape3D
var _own_shape: Shape3D
var _own_shape_at: Vector3
var _round: SphereShape3D = SphereShape3D.new()
var _controls: int = -1
var _rig_height: float = 1.2
## How long something has held them where they are, in seconds.
var _pinned: float = 0.0
## How far the sea has turned them about on top of it, 0 to 1.
var _turned_back: float = 0.0
# The view is on its way round to face home.
var _view_turns: bool = false
# How hard the wave they are on has hold of them.
var _wave_hold: float = 0.0
var _yaw: float = 0.0
var _tilt: float = 0.0
var _bank: float = 0.0
var _phase: float = 0.0
var _clip: StringName = &""
var _once: StringName = &""
var _once_at: float = 0.0
var _eyes_shut: bool = false
var _once_length: float = 1.0
var _idle: float = 0.0
var _under_for: float = 0.0
var _fresh: float = 0.0
var _fall: Vector3 = Vector3.ZERO
var _air: float = 0.0
var _header: bool = false
var _wall: Vector3 = Vector3.ZERO
var _wall_left: float = 0.0
var _own_slide_angle: float = 0.0
var _stuck: float = 0.0
var _round_it: Vector3 = Vector3.ZERO
var _round_left: float = 0.0
var _level: float = 0.0
var _press: float = 0.0
var _climb: PackedVector3Array = []
var _held_down: float = 0.0
var _trail: PackedVector3Array = []
var _pushed: float = 0.0
var _dry_for: float = 1.0
var _stowed: int = 0
var _hands_empty: bool = false
var _asked: Dictionary[StringName, float] = {&"jump": 0.0, &"sneak": 0.0}
var _hopping: bool = false
var _kicks: float = 0.0
var _down_for: float = 0.0
var _falls_for: float = 1.0
var _need: float = 0.0
var _duellist: Duellist
# Out of breath, and how long until the next half a heart.
var _spent: bool = false
var _next_hurt: float = 0.0
# Losing hearts this tick, or about to.
var _drowning: bool = false


func _ready() -> void:
	process_physics_priority = 20
	if feel == null:
		feel = ReefFeel.new()
	_round.radius = SWIM_RADIUS
	_model = player.get_node(^"Model") as Node3D
	_body = player.get_node(^"Model/Character") as CharacterModel
	_duellist = player.get_node_or_null(^"Duellist") as Duellist
	_shape = player.get_node(^"Shape") as CollisionShape3D
	_own_shape = _shape.shape
	_own_shape_at = _shape.position
	_rig_height = player.camera_rig.height
	ReefMoves.teach(_body, Game.look)


## Whether they're in the water and swimming.
func is_swimming() -> bool:
	return state != State.LAND


## Whether their hands are still for swimming with: in the water, or in the air over it.
func is_hands_free() -> bool:
	return _hands_empty


## Whether they're off the edge, hands first, on the way down to the water.
func is_diving_in() -> bool:
	return _header and state == State.LAND


## Whether the stick steers the swimming: not while a conversation, a book or a menu has it.
func is_listening() -> bool:
	return player.holds_controls(_controls) and not get_tree().paused


func is_under() -> bool:
	return state == State.UNDER


## How deep the middle of the body is, in metres: above zero is under water.
func depth() -> float:
	return surface() - middle().y


func middle() -> Vector3:
	return player.global_position + Vector3.UP * MIDDLE


func surface() -> float:
	return water_at(player.global_position)


func water_at(point: Vector3) -> float:
	if inland_level.is_valid():
		var inland: float = inland_level.call(point)
		if is_finite(inland):
			return inland
	return FloatOnSea.surface_height(sea, point)


# Everything under the surface: all but the head while they swim on top, and then the hair too.
func _get_wet() -> void:
	if _body == null or _body.soaking == null:
		return
	if state == State.UNDER:
		_body.soaking.drench()
	elif state == State.SURFACE:
		_body.soaking.wade(_body.soaking.tall * 0.85)


func _physics_process(delta: float) -> void:
	if player == null or sea == null or not player.is_inside_tree():
		return
	_dry_for += delta
	_remember(delta)
	if is_swimming():
		_take_free_controls()
	_drowning = false
	if is_swimming() and state != State.CLIMB and _duellist != null and _duellist.is_down:
		_go_limp(delta)
		return
	match state:
		State.LAND:
			_on_land(delta)
		State.SURFACE:
			_on_surface(delta)
		State.UNDER:
			_under_water(delta)
		State.CLIMB:
			_climbing(delta)
	if state != State.UNDER:
		kicking = false
	_get_wet()
	_breathe(delta)


# --- On land ---------------------------------------------------------------------------

func _on_land(delta: float) -> void:
	_right_themselves(delta)
	if not player.is_physics_processing():
		_call_off_the_dive()
		_air = 0.0
		return  # A ladder or the clawshot has them.
	if player.is_on_floor():
		player.wade_factor = 1.0
		_air = 0.0
		_call_off_the_dive()
		_hopping = false
		_keep_the_view_dry(delta, true)
		if _hands_empty and _dry_for > 0.3:
			_empty_hands(false)  # Once they have straightened up, not in the same breath.
	else:
		_air += delta
		_fall = player.velocity
		_look_before_diving()
	if not player.is_on_floor() and player.velocity.y > LEAVING:
		return  # On the way out of it, not in.
	var level: float = surface()
	var wet: float = level - player.global_position.y
	if _header and wet > 0.15:
		_go_in(true)
	elif wet > FLOATS_AT or (not player.is_on_floor() and wet > 0.75 and _fall.y < -2.0
			and _bed_below() > FLOATS_AT):
		_go_in(false)


# A running jump off something high, over deep water, turns into a dive.
func _look_before_diving() -> void:
	if _header:
		_tilt = lerpf(_tilt, _tilt_along(_fall), 0.16)
		_pose_body(player.global_position)
		# All in a line as the hands touch, however short the fall.
		_show(&"Reef_Header", clampf(_air / _falls_for, 0.0, 1.0) * _length(&"Reef_Header"), 0.16)
		return
	var flat: float = _fall.slide(Vector3.UP).length()
	if _air < 0.12 or flat < 2.4 or player.is_dodging():
		return
	var height: float = player.global_position.y - surface()
	if height < 1.0 or not player.controls_enabled:
		return
	var heavy: float = _falls_at()
	var seconds: float = (_fall.y + sqrt(maxf(_fall.y * _fall.y + 2.0 * heavy * height, 0.0))) / heavy
	var there: Vector3 = player.global_position + _fall.slide(Vector3.UP) * seconds
	if seconds < 0.3 or _something_in_the_way(seconds) or -ReefBed.at(Vector2(there.x, there.z)).x < 2.3:
		return
	_header = true
	_falls_for = _air + seconds
	_empty_hands(true)
	_yaw = atan2(-_fall.x, -_fall.z)
	_tilt = 0.0
	_bank = 0.0


# They came down on something dry after all: they land like anybody.
func _call_off_the_dive() -> void:
	if not _header:
		return
	_header = false
	_body.shown_fade = 0.12
	_body.shown_clip = &""


# What pulls them down: a jump has a gravity of its own, about twice the world's.
func _falls_at() -> float:
	if player.jumping:
		return 2.0 * player.jump_height / (player.rise_seconds * player.rise_seconds)
	return player.get_gravity().length()


# Whether a deck, a rock or a boat is where a fall of [param seconds] would end: the bed's own
# heights know nothing of those.
func _something_in_the_way(seconds: float) -> bool:
	var from: Vector3 = player.global_position + Vector3.UP * 0.4
	for i: int in range(1, 5):
		var after: float = seconds * i / 4.0
		var to: Vector3 = player.global_position + Vector3.UP * 0.4 + _fall * after \
				+ Vector3.DOWN * _falls_at() * 0.5 * after * after
		if not _ray(from, to).is_empty():
			return true
		from = to
	return not _ray(from, from + Vector3.DOWN * 1.4).is_empty()


func _bed_below() -> float:
	return surface() - ReefBed.at(Vector2(player.global_position.x, player.global_position.z)).x


func _go_in(headfirst: bool) -> void:
	var speed: Vector3 = player.velocity if player.velocity.length() > 0.1 else _fall
	_take_over()
	var hard: float = maxf(-speed.y, 0.0)
	flow = speed * feel.plunge_keeps
	_level = surface()
	var hopped: bool = _hopping
	if player.stamina.is_winded and not hopped:
		# A breath before you go in, however hard you ran to get here.
		player.stamina.gasp(feel.gasp)
	_hopping = false
	if hopped and not headfirst:
		# Only a hop out of the sea and back: you stay on top of it.
		state = State.SURFACE
		flow.y = maxf(flow.y, -1.6)
		_tilt = 0.0
	elif headfirst or hard > 3.2:
		state = State.UNDER
		_under_for = 0.0
		_fresh = 0.55 if headfirst else 0.35
		facing = speed.normalized() if headfirst else _ahead()
		if not headfirst:
			flow.x *= 0.8
			flow.z *= 0.8
			_tilt = 0.15
	else:
		state = State.SURFACE
		_tilt = 0.0
	# Last, so that whoever hears of it can ask whether they went under.
	entered.emit(Vector3(player.global_position.x, _level, player.global_position.z), speed,
			headfirst)


func _take_over() -> void:
	_header = false
	player.wade_factor = 1.0
	if _model.rotation.x != 0.0:
		_model.global_basis = Basis(Vector3.UP, _model.global_rotation.y)
	_controls = -1
	_take_free_controls()
	player.set_physics_process(false)
	player.reset_motion()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# Else a rock met nearly head on stops you dead instead of letting you slide by.
	_own_slide_angle = player.wall_min_slide_angle
	player.wall_min_slide_angle = 0.0
	_shape.shape = _round
	_shape.position = Vector3.UP * MIDDLE
	_yaw = _model.global_rotation.y
	_bank = 0.0
	_phase = 0.0
	_turned_back = 0.0
	_once = &""
	_idle = 0.0
	_trail.clear()
	player.camera_rig.look_up = 65.0
	_empty_hands(true)


# You swim with your hands: whatever they held is stowed until you're out.
func _empty_hands(empty: bool) -> void:
	if empty == _hands_empty:
		return
	var bar: Toolbar = player.toolbar
	_hands_empty = empty
	if not empty:
		bar.select(_stowed)
		return
	_stowed = bar.selected_index
	for i: int in Toolbar.SLOT_COUNT:
		if bar.get_tool(i) == null and bar.get_item(i) == null:
			bar.select(i)
			return


func _give_back(speed: Vector3) -> void:
	state = State.LAND
	_dry_for = 0.0
	_air = 0.0
	_shape.shape = _own_shape
	_shape.position = _own_shape_at
	player.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	player.wall_min_slide_angle = _own_slide_angle
	# What's left of the tilt dies away on land (see _right_themselves).
	_tilt = clampf(_tilt, -1.45, 1.45)
	_bank = 0.0
	_once = &""
	_pose_body(player.global_position)
	_body.shown_fade = 0.18
	_body.shown_clip = &""
	player.camera_rig.height = _rig_height
	player.set_physics_process(true)
	player.give_back_controls(_controls)
	helped = false
	if speed.is_zero_approx():
		player.reset_motion()
	else:
		player.launch(speed)
	player.reset_physics_interpolation()


# Out of the water leaning, upright a moment later; and the view comes down with them.
func _right_themselves(delta: float) -> void:
	var rig: CameraRig = player.camera_rig
	if rig.look_up > 0.0:
		rig.look_up = move_toward(rig.look_up, 0.0, 130.0 * delta)
	rig.rush = 0.0 if rig.rush < 0.01 else rig.rush
	if _kicks > 0.0:
		_kicks = move_toward(_kicks, 0.0, delta * 3.0)
		rig.rush = _kicks
	if _header or _tilt == 0.0 or not player.is_physics_processing():
		return
	_tilt = move_toward(_tilt, 0.0, RIGHTS_ITSELF * delta)
	_yaw = _model.global_rotation.y
	_pose_body(player.global_position)
	if _tilt == 0.0:
		_model.position = Vector3.ZERO


# Keeps a view that only just dips under from doing it: a split view should be meant. With your
# feet down it never goes under at all.
func _keep_the_view_dry(delta: float, wading: bool) -> void:
	var rig: CameraRig = player.camera_rig
	var eye: Vector3 = rig.camera.global_position
	if wading and ReefBed.at(Vector2(eye.x, eye.z)).x > 0.6:
		return
	var short: float = water_at(eye) + 0.25 - eye.y
	if short > 0.0 and (wading or short < 0.6):
		rig.pitch -= minf(short / maxf(rig.zoom, 1.0), 0.3) * (1.0 - exp(-9.0 * delta))


## Puts them in under the water, looking along [param way], as if they had swum there.
func begin_under(way: Vector3) -> void:
	_take_over()
	state = State.UNDER
	facing = way
	flow = way * 1.5
	_under_for = 0.0
	_yaw = atan2(-way.x, -way.z)
	_tilt = _tilt_along(way)
	player.camera_rig.pitch = asin(clampf(way.y, -1.0, 1.0))
	player.stamina.refill()


## Gives them their feet back, wherever they are.
func let_go() -> void:
	if is_swimming():
		_give_back(Vector3.ZERO)


# --- On the surface --------------------------------------------------------------------

func _on_surface(delta: float) -> void:
	var wish: Vector3 = _stick_flat()
	var fast: bool = _held(&"sprint") and wish.length() > 0.3 and not player.stamina.is_winded
	_tire_on_top(fast, wish.length() > 0.12, delta)
	_kicks = move_toward(_kicks, 0.0, delta * 2.0)
	player.camera_rig.rush = _kicks
	var top: float = feel.crawl_speed if fast else feel.paddle_speed
	# Out where the sea turns you back, it turns you, before it has all your speed: no swimming on
	# the spot.
	var pull: Vector3 = current.slide(Vector3.UP)
	var taken: float = -wish.dot(pull) / top
	_turned_back = move_toward(_turned_back, smoothstep(0.55, 0.85, taken), delta * 0.8)
	if _turned_back > 0.0 and wish.length() > 0.1 and pull.length() > 0.5:
		wish = _toward(wish.normalized(), pull.normalized(), _turned_back * PI) * wish.length()
	_turn_the_view_home(delta, _turned_back > 0.0)
	var level: float = surface()
	# The arms pull once or twice a stroke, and the body surges with them.
	var surge: float = 1.0 + (0.10 * sin(_phase * TAU * 2.0) if fast \
			else 0.20 * cos((_phase - 0.72) * TAU))
	var goal: Vector3 = _on_the_waves(wish * top * surge) + current.slide(Vector3.UP)
	var flat: Vector3 = flow.slide(Vector3.UP)
	var grip: float = maxf(feel.surface_grip * (1.0 if wish.length() > 0.1 else 0.9), _wave_hold)
	flat = flat.lerp(goal, 1.0 - exp(-grip * delta))
	# Up and down with the swell, never bolted to it.
	var goal_y: float = level - feel.float_line + (0.12 if wish.length() > 0.12 else 0.0)
	if _drowning:
		goal_y -= feel.goes_under
	var lift: float = (goal_y - player.global_position.y) * 26.0 - flow.y * 6.5
	flow = Vector3(flat.x, clampf(flow.y + lift * delta, -4.0, 4.0), flat.z)
	_move(delta)
	if wish.length() > 0.12:
		_turn_yaw(wish, 420.0, delta)
		_idle = 0.0
	else:
		_idle += delta
	var pace: float = clampf(flat.length() / feel.crawl_speed, 0.0, 1.0)
	var lying: float = 1.42 if fast else (1.12 if wish.length() > 0.12 else 0.10)
	_tilt = lerpf(_tilt, lying, 1.0 - exp(-(4.2 if lying > 0.5 else 2.6) * delta))
	_bank = lerpf(_bank, 0.0, 1.0 - exp(-5.0 * delta))
	facing = _ahead()
	_pose_body(player.global_position)
	# Held down under a rock or a hull, this isn't the surface at all.
	_held_down = _held_down + delta if depth() > 1.3 else 0.0
	if _held_down > 0.4:
		_held_down = 0.0
		_under_for = 0.0
		state = State.UNDER
		return
	if not _play_once(delta):
		if _turned_back > 0.3 and pull.length() > feel.crawl_speed * 0.5:
			_stroke(&"Reef_Tossed", delta, 1.0, 0.4)
		elif wish.length() <= 0.12:
			_stroke(&"Reef_Tread", delta, 1.0, 0.24 if _clip == &"Reef_Gasp" else 0.45)
		elif fast:
			_stroke(&"Reef_Crawl", delta, lerpf(0.75, 1.15, pace), 0.35)
		else:
			_stroke(&"Reef_Paddle", delta, lerpf(0.7, 1.1, wish.length()), 0.35)
	if _leave_for_land(wish, delta):
		return
	_keep_the_view_dry(delta, false)
	# Looking down into it and swimming that way is asking to go there.
	var down: bool = player.camera_rig.pitch < -deg_to_rad(feel.dive_look) and _stick().y < -0.6
	_down_for = _down_for + delta if down else 0.0
	if _pressed(&"sneak") or _down_for > 0.4:
		_down_for = 0.0
		_dive(wish)
	elif _pressed(&"jump"):
		_leap(wish)


# The waves coming in carry you with them.
func _on_the_waves(swims: Vector3) -> Vector3:
	_wave_hold = 0.0
	var surf: ReefSea = sea as ReefSea
	if surf == null:
		return swims
	var wave: ReefSurf = surf.surf_at(Vector2(player.global_position.x, player.global_position.z))
	var flat: Vector2 = Vector2(swims.x, swims.z)
	_wave_hold = ReefSurf.HOLD if wave.catches(flat) else 0.0
	var moved: Vector2 = wave.ride(flat)
	return Vector3(moved.x, swims.y, moved.y)


# Under a wave the water still rocks you, less the deeper you are.
func _wave_overhead() -> Vector3:
	var surf: ReefSea = sea as ReefSea
	if surf == null:
		return Vector3.ZERO
	var push: Vector2 = surf.surf_at(
			Vector2(player.global_position.x, player.global_position.z)).carries()
	return Vector3(push.x, 0.0, push.y) * 1.6 * exp(-maxf(depth(), 0.0) / 1.2)


func _dive(wish: Vector3) -> void:
	if _bed_below() < 1.6 or _is_out_of_breath():
		# No room to go anywhere, or no breath to go on, but your head goes under.
		if _once.is_empty():
			flow.y = -2.6
			_start_once(&"Reef_Duck", 0.6)
		return
	state = State.UNDER
	_turned_back = 0.0
	_under_for = 0.0
	_fresh = 0.45
	var way: Vector3 = (_ahead() * (1.0 if wish.length() > 0.1 else 0.55) + Vector3.DOWN).normalized()
	facing = way
	flow = flow.slide(Vector3.UP) * 0.6 + way * feel.kick_speed * 0.75
	_start_once(&"Reef_Duck", 0.7)
	dived.emit(Vector3(player.global_position.x, surface(), player.global_position.z))


func _leap(wish: Vector3) -> void:
	var up: Vector3 = Vector3.UP * feel.leap_speed
	var pace: float = feel.crawl_speed if _held(&"sprint") and not player.stamina.is_winded \
			else feel.paddle_speed
	var on: Vector3 = wish * pace if wish.length() > 0.1 else flow.slide(Vector3.UP) * 0.6
	if _find_ledge(wish if wish.length() > 0.1 else _ahead()):
		return
	leapt.emit(Vector3(player.global_position.x, surface(), player.global_position.z),
			feel.leap_speed)
	_hopping = true
	_give_back(on + up)
	player.wade_factor = STEERS_A_LEAP


## Throws them clean out of the water at [param speed]: the breathing hole.
func throw_out(speed: Vector3) -> void:
	if not is_swimming():
		return
	leapt.emit(Vector3(player.global_position.x, surface(), player.global_position.z),
			speed.length())
	_give_back(speed)


# Feet on the bed, or a ledge you're swimming into.
func _leave_for_land(wish: Vector3, delta: float) -> bool:
	var from: Vector3 = player.global_position + Vector3.UP * 0.9
	var hit: Dictionary = _ray(from, from + Vector3.DOWN * 1.35)
	if not hit.is_empty():
		var normal: Vector3 = hit.normal
		var at: Vector3 = hit.position
		var stands: float = surface() - at.y
		if stands < STANDS_AT and normal.y > 0.7:
			player.global_position.y = maxf(player.global_position.y, at.y + 0.02)
			came_ashore.emit(at)
			var walk: Vector3 = flow.slide(Vector3.UP).limit_length(player.speed)
			_give_back(Vector3.ZERO)
			player.lunge(walk * 0.7)
			return true
	_press = _press + delta if wish.length() > 0.5 else 0.0
	return _press > 0.24 and _find_ledge(wish)


# --- Under the water -------------------------------------------------------------------

func _under_water(delta: float) -> void:
	_under_for += delta
	_fresh = maxf(_fresh - delta, 0.0)
	_wall_left = maxf(_wall_left - delta, 0.0)
	_pushed = maxf(_pushed - delta, 0.0)
	var stick: Vector2 = _stick()
	var rises: float = (1.0 if _held(&"jump") else 0.0) - (1.0 if _held(&"sneak") else 0.0)
	var wish: Vector3 = _look() * -stick.y + _look_right() * stick.x
	if helped:
		wish = _way_home()
		rises = 0.0
	var along: float = minf(wish.length(), 1.0)
	var asked: Vector3 = wish + Vector3.UP * rises * (0.9 if along > 0.1 else 1.0)
	var can_kick: bool = _held(&"sprint") and not _is_out_of_breath()
	var fast: bool = (can_kick or helped) and asked.length() > 0.1
	kicking = fast and not helped
	if _fresh > 0.0:
		_carry_on(delta)
	elif asked.length() > 0.12:
		if _idle > 0.15:
			# The first pull comes at once, wherever the last stroke was left.
			_phase = 0.12
		_idle = 0.0
		_steer(asked.normalized(), minf(asked.length(), 1.0), along, fast, delta)
	else:
		_idle += delta
		_round_it = Vector3.ZERO
		flow = flow.lerp(resting_drift(current, feel.kick_speed), 1.0 - exp(-feel.stop_drag * delta))
		_bank = lerpf(_bank, 0.0, 1.0 - exp(-4.0 * delta))
		# Looks about where they hang, and slowly comes upright.
		var level: Vector3 = _ahead() + Vector3.DOWN * 0.1
		facing = _ease(facing, level.normalized(), 1.0 - exp(-1.2 * delta))
	# Going up isn't pushing off: only with nothing asked for, or away from what you touched.
	if _wall_left > 0.0 and _pushed <= 0.0 and (along < 0.1 or wish.dot(_wall) > -0.1) \
			and _pressed(&"jump"):
		_push_off(wish)
	flow += _wave_overhead() * delta
	_move(delta)
	_tilt_under(asked, delta)
	_pose_body(player.global_position)
	_strokes(asked, along, rises, fast, delta)
	_leave_trail()
	_follow_with_the_view(fast, delta)
	_come_up(asked, delta)


# A kick opens the view a little; and where the sea turns you back, it turns you to face home.
func _follow_with_the_view(fast: bool, delta: float) -> void:
	var goal: float = feel.kick_view * smoothstep(feel.swim_speed, feel.kick_speed, flow.length()) \
			if fast else 0.0
	_kicks = lerpf(_kicks, goal, 1.0 - exp(-4.0 * delta))
	player.camera_rig.rush = _kicks
	_turn_the_view_home(delta, current.slide(Vector3.UP).length() > feel.kick_speed * TURNS_THE_VIEW)


# Once begun it goes right round, or whoever holds on would be sent along the edge and not home.
func _turn_the_view_home(delta: float, begins: bool) -> void:
	var pull: Vector3 = current.slide(Vector3.UP)
	var facing_it: float = _look().slide(Vector3.UP).normalized().dot(pull.normalized())
	if pull.length() < 0.6 or facing_it > 0.85:
		_view_turns = false
	elif begins and facing_it < 0.0:
		_view_turns = true
	if _view_turns:
		var gap: float = angle_difference(player.camera_rig.yaw, atan2(-pull.x, -pull.z))
		player.camera_rig.yaw += clampf(gap, -1.0, 1.0) * deg_to_rad(55.0) * delta


# The water has only just taken you: whatever brought you in carries on.
func _carry_on(delta: float) -> void:
	flow = flow.lerp(Vector3.ZERO, 1.0 - exp(-1.25 * delta))
	var steer: Vector3 = _look() * -_stick().y + _look_right() * _stick().x
	if steer.length() > 0.2:
		var speed: float = flow.length()
		facing = _toward(facing, steer.normalized(), deg_to_rad(110.0) * delta)
		flow = flow.lerp(facing * speed, 1.0 - exp(-2.0 * delta))


func _steer(way: Vector3, push: float, along: float, fast: bool, delta: float) -> void:
	var before: Vector3 = facing
	# Water stronger than you are has a say in which way you point.
	var pull: Vector3 = current.slide(Vector3.UP)
	var strong: float = pull.length() / feel.kick_speed
	if strong > TURNS_THE_VIEW and not helped:
		way = _toward(way, pull.normalized(), smoothstep(TURNS_THE_VIEW, STEERS, strong) * 2.0)
	var rate: float = deg_to_rad(feel.turn_rate) * (0.72 if fast else 1.0)
	facing = _toward(facing, way, rate * delta)
	var turned: float = before.signed_angle_to(facing, Vector3.UP) / maxf(delta, 0.0001)
	_bank = lerpf(_bank, clampf(turned * 0.30, -0.85, 0.85), 1.0 - exp(-6.0 * delta))
	var top: float = (feel.kick_speed if fast else feel.swim_speed) * push
	if along < 0.1:
		top = feel.rise_speed * push * (1.5 if fast else 1.0)
	_ease_round(way, delta)
	# A kick drives; between kicks you glide.
	var drive: float = _drive(fast)
	var goal: float = top * drive
	var own: Vector3 = flow - current
	var speed: float = own.length()
	speed = lerpf(speed, goal, 1.0 - exp(-(5.5 if goal > speed else feel.glide_drag * 2.4) * delta))
	var carve: float = 1.0 - exp(-feel.carve * delta)
	var heading: Vector3 = own.normalized() if own.length() > 0.2 else facing
	heading = _ease(heading, facing, carve)
	# The turning circle tightens by giving up some speed, as it does in water.
	speed *= lerpf(1.0, maxf(own.normalized().dot(facing), 0.0) * 0.25 + 0.75, 4.0 * delta) \
			if own.length() > 0.5 else 1.0
	flow = heading * speed + current


## How far a [param stream] carries somebody who is only looking about. They hold their
## place in a gentle one, sculling; one stronger than they are, who can kick at [param kick],
## takes them all the same.
static func resting_drift(stream: Vector3, kick: float) -> Vector3:
	return stream * smoothstep(TAKES.x, TAKES.y, stream.length() / kick)


# Held against a rock with somewhere still to go: a hand on it, and round by whichever
# side is open and nearest the way you were going.
func _ease_round(way: Vector3, delta: float) -> void:
	_round_left = maxf(_round_left - delta, 0.0)
	if _round_left > 0.0:
		return
	_round_it = _round_it.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
	var held: bool = _wall_left > 0.0 and player.get_real_velocity().dot(way) < 0.5
	_stuck = _stuck + delta if held else 0.0
	if _stuck < 0.25:
		return
	_stuck = 0.0
	var step: Vector3 = _open_side(way)
	_round_it = step.normalized() * ROUND_SPEED
	_round_left = step.length() / ROUND_SPEED


# The shortest step that gets past what is in front of them, from where they are or,
# in a corner, from a push back off it.
func _open_side(way: Vector3) -> Vector3:
	var side: Vector3 = way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.1 else _look_right()
	var here: Transform3D = player.global_transform
	var met: KinematicCollision3D = KinematicCollision3D.new()
	var best: float = 0.0
	var chosen: Vector3 = Vector3.ZERO
	for back: float in [0.08, 0.5, 1.1]:
		var off: Vector3 = -way * back
		if player.test_move(here, off):
			continue
		for i: int in 8:
			var out: Vector3 = side.rotated(way, TAU * i / 8.0)
			for reach: float in [0.5, 1.0, 1.6, 2.3]:
				if player.test_move(here.translated(off), out * reach):
					break
				var past: float = 2.2
				if player.test_move(here.translated(off + out * reach), way * 2.2, met):
					past = met.get_travel().length()
				var worth: float = past - back - reach * 0.2
				if past > back + 0.3 and worth > best:
					best = worth
					chosen = off + out * reach
	return chosen


# How hard the stroke pushes at this moment of it, about 1 on the whole.
func _drive(fast: bool) -> float:
	if fast:
		return 1.0 + 0.14 * sin(_phase * TAU - 0.6)
	# The arms pull, the legs gather, and the kick is what sends you. A little early, because the
	# body takes a moment to answer.
	return 0.86 + 0.40 * smoothstep(0.08, 0.18, _phase) * (1.0 - smoothstep(0.30, 0.42, _phase)) \
			+ 0.53 * smoothstep(0.56, 0.64, _phase) * (1.0 - smoothstep(0.76, 0.94, _phase))


func _push_off(wish: Vector3) -> void:
	var way: Vector3 = _look()
	if _wall.y > 0.6:
		way = (Vector3.UP * 1.2 + wish).normalized()  # Off the sea bed, up.
	if way.dot(_wall) < 0.15:
		way = (way - _wall * (way.dot(_wall) - 0.5)).normalized()
	facing = way
	flow = way * feel.push_off_speed
	_pushed = 0.5
	_fresh = 0.3
	_phase = 0.0
	_start_once(&"Reef_Glide", 0.6)
	pushed_off.emit(middle())


func _tilt_under(asked: Vector3, delta: float) -> void:
	var goal: float = _tilt_along(facing)
	if asked.length() <= 0.12 and _fresh <= 0.0:
		goal = lerpf(goal, 0.75, smoothstep(0.7, 2.6, _idle))
	elif asked.slide(Vector3.UP).length() < 0.1 and asked.y > 0.0:
		goal = 0.75  # Straight up, but never like someone standing.
	_tilt = lerpf(_tilt, goal, 1.0 - exp(-7.0 * delta))
	var flat: Vector3 = facing.slide(Vector3.UP)
	if flat.length() > 0.22:
		_turn_yaw(flat, 540.0, delta)


func _strokes(asked: Vector3, along: float, rises: float, fast: bool, delta: float) -> void:
	if current.length() > feel.kick_speed * TOSSES and not helped:
		_stroke(&"Reef_Tossed", delta, 1.0, 0.4)
	elif _play_once(delta):
		return
	elif _fresh > 0.0:
		_stroke(&"Reef_Glide", delta, 1.0, 0.25)
	elif _pinned > 0.25:
		_stroke(&"Reef_Hover", delta, 1.0, 0.35)
	elif asked.length() <= 0.12:
		_stroke(&"Reef_Glide" if flow.length() > feel.swim_speed * 0.4 else &"Reef_Hover", delta, 1.0, 0.5)
	elif along < 0.1:
		_stroke(&"Reef_Rise" if rises > 0.0 else &"Reef_Sink", delta, 1.0, 0.4)
	elif fast:
		_stroke(&"Reef_Dolphin", delta, 1.0, 0.3)
	elif _rounding():
		_stroke(&"Reef_Turn_L" if _bank > 0.0 else &"Reef_Turn_R", delta, 1.0, 0.32)
	else:
		var pace: float = (flow - current).length() / feel.swim_speed
		_stroke(&"Reef_Stroke", delta, clampf(pace, 0.7, 1.25), 0.3)


# Whether they're leaning hard round a corner: into it late and out of it later, so a wobble of
# the stick doesn't flick the arms about.
func _rounding() -> bool:
	var turning: bool = _clip == &"Reef_Turn_L" or _clip == &"Reef_Turn_R"
	return absf(_bank) > (0.28 if turning else 0.55)


func _come_up(asked: Vector3, delta: float) -> void:
	var level: float = surface()
	var head: float = level - middle().y - HEAD_UP
	if _under_for < 0.35 or head > 0.0 or flow.y < -0.4:
		return
	var rising: float = flow.y / feel.kick_speed
	if rising > BREACHES and asked.y > 0.2 and _held(&"sprint") and not helped:
		# Kicked hard for the light: out you come.
		var out: Vector3 = flow
		out.y = clampf(rising * feel.breach_speed, feel.breach_least, feel.breach_speed)
		leapt.emit(Vector3(player.global_position.x, level, player.global_position.z), out.y)
		_give_back(out)
		player.wade_factor = STEERS_A_LEAP
		return
	if asked.y < -0.35:
		return
	surfaced.emit(Vector3(player.global_position.x, level, player.global_position.z), flow.y)
	state = State.SURFACE
	helped = false
	flow.y = minf(flow.y, 1.6)
	_phase = 0.0
	if player.stamina.is_winded and feel.breath == ReefFeel.Breath.DROWNS:
		player.stamina.gasp(feel.gasp)
	if breath < 0.55:
		_start_once(&"Reef_Gasp", 1.1)
	_idle = delta


# --- Climbing out ----------------------------------------------------------------------

# A ledge ahead you could get up on to: a jetty, a rock, a boat, a step.
func _find_ledge(way: Vector3) -> bool:
	var ahead: Vector3 = way.slide(Vector3.UP).normalized()
	if ahead.is_zero_approx():
		return false
	var level: float = surface()
	var here: Vector3 = Vector3(player.global_position.x, level, player.global_position.z)
	for reach: float in [REACHES, REACHES + 0.3]:
		var over: Vector3 = here + ahead * reach
		var hit: Dictionary = _ray(over + Vector3.UP * (feel.climb_height + 0.1),
				over + Vector3.DOWN * 0.35)
		if hit.is_empty() or hit.collider is CharacterBody3D or hit.collider is RigidBody3D:
			continue
		var top: Vector3 = hit.position
		var normal: Vector3 = hit.normal
		if normal.y < 0.7 or top.y - level < -0.3:
			continue
		var stand: Vector3 = top + ahead * 0.30 + Vector3.UP * 0.05
		if not _room_at(stand):
			continue
		_start_climb(Vector3(over.x, top.y, over.z) - ahead * 0.35, stand, ahead)
		return true
	return false


func _room_at(spot: Vector3) -> bool:
	var ask: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.4
	ask.shape = body
	ask.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.85)
	ask.collision_mask = player.collision_mask
	ask.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


func _start_climb(lip: Vector3, stand: Vector3, ahead: Vector3) -> void:
	state = State.CLIMB
	_yaw = atan2(-ahead.x, -ahead.z)
	_climb = [player.global_position, lip + Vector3.DOWN * 1.05 - ahead * 0.12,
			lip + Vector3.DOWN * 0.42 - ahead * 0.05, stand]
	flow = Vector3.ZERO
	_once_at = 0.0
	leapt.emit(Vector3(lip.x, surface(), lip.z), 1.2)


func _climbing(delta: float) -> void:
	_once_at += delta
	var high: float = _climb[3].y - _climb[0].y
	var seconds: float = clampf(0.62 + high * 0.24, 0.7, 1.15)
	var t: float = clampf(_once_at / seconds, 0.0, 1.0)
	# Up to the edge, a heave, and over it, in one movement that is slowest under the heave.
	var at: Vector3 = _climb[3]
	for i: int in 3:
		if t < CLIMB_TIMES[i + 1]:
			var span: float = CLIMB_TIMES[i + 1] - CLIMB_TIMES[i]
			var last: int = mini(i + 2, 3)
			at = _climb[i].cubic_interpolate_in_time(_climb[i + 1], _climb[maxi(i - 1, 0)],
					_climb[last], (t - CLIMB_TIMES[i]) / span, span,
					CLIMB_TIMES[maxi(i - 1, 0)] - CLIMB_TIMES[i] if i > 0 else -0.3,
					CLIMB_TIMES[last] - CLIMB_TIMES[i] if i < 2 else span + 0.3)
			break
	player.global_position = at
	_tilt = lerpf(_tilt, 0.0, 1.0 - exp(-9.0 * delta))
	_bank = 0.0
	_pose_body(at)
	_show(&"Reef_Climb", t * _length(&"Reef_Climb"), 0.15)
	if t >= 1.0:
		came_ashore.emit(_climb[3])
		_give_back(Vector3.ZERO)


# --- Breath ----------------------------------------------------------------------------

# Under the water it goes. On land the player looks after their own ring, and on top it's
# _tire_on_top that does.
func _breathe(delta: float) -> void:
	if not player.stamina.is_winded or (state == State.LAND and player.is_on_floor()):
		_spent = false
		_next_hurt = feel.drown_after
	if state == State.CLIMB:
		player.rest(delta)
	if state != State.UNDER or feel.breath == ReefFeel.Breath.ENDLESS:
		_need = move_toward(_need, 1.0 if _drowning else 0.0, delta / SETTLES)
		if is_swimming() and feel.breath == ReefFeel.Breath.ENDLESS:
			player.stamina.refill()
		return
	var lasts: float = _breath_lasts()
	var cost: float = delta / lasts
	if kicking:
		cost *= feel.breath_seconds / feel.kick_seconds * meal_swim_cost
	player.stamina.spend(cost)
	_need = 1.0 - clampf(breath * lasts / feel.warning_seconds, 0.0, 1.0)
	if _is_out_of_breath():
		_run_out()
		helped = feel.breath == ReefFeel.Breath.GENEROUS
		_drown(delta)


# How long a full ring lasts them down there, in seconds, not kicking.
func _breath_lasts() -> float:
	return feel.breath_seconds * meal_breath * (feel.gear_breath if feel.diving_gear else 1.0)


func _is_out_of_breath() -> bool:
	return player.stamina.is_winded and feel.breath != ReefFeel.Breath.ENDLESS


# Said once for each time it goes, however long they go without.
func _run_out() -> void:
	if not _spent:
		_spent = true
		breath_spent.emit()


# Every moment of this costs hearts in the end. It stops counting, but never starts again, while
# something else has the stick (a talk, a book) or they lie still on top.
func _drown(delta: float) -> void:
	if feel.breath != ReefFeel.Breath.DROWNS or not is_listening():
		return
	_drowning = true
	_next_hurt -= delta
	if _next_hurt > 0.0 or _duellist == null:
		return
	_next_hurt += feel.drown_every
	player.stamina.refused.emit()
	_duellist.drown()


# The sea has them: nothing moves but the water, and down they go.
func _go_limp(delta: float) -> void:
	state = State.UNDER
	kicking = false
	helped = false
	flow = flow.lerp(Vector3.DOWN * SINKS + current, 1.0 - exp(-1.5 * delta))
	_kicks = move_toward(_kicks, 0.0, delta * 2.0)
	player.camera_rig.rush = _kicks
	_once = &""
	_bank = lerpf(_bank, 0.0, 1.0 - exp(-2.0 * delta))
	_tilt = lerpf(_tilt, 0.5, 1.0 - exp(-1.5 * delta))
	_move(delta)
	_pose_body(player.global_position)
	_stroke(&"Reef_Sink", delta, 0.4, 0.6)


# A crawl spends the ring. Floating gives it back as standing does on land, and paddling slowly.
# Out of breath altogether, only floating does, and swimming on drowns you (#1207).
func _tire_on_top(crawls: bool, paddles: bool, delta: float) -> void:
	var drowns: bool = player.stamina.is_winded and feel.breath == ReefFeel.Breath.DROWNS
	if crawls:
		player.stamina.spend(delta * meal_swim_cost / feel.crawl_seconds)
	elif drowns and paddles:
		_run_out()
		_drown(delta)
	else:
		player.rest(delta, feel.paddle_rest if paddles else 1.0)
		if drowns and breath >= feel.gasp:
			player.stamina.gasp(feel.gasp)


## How near the end of a breath they are, under the water: 0 plenty, 1 none.
func need() -> float:
	return _need


# Where there was open water overhead, every stride of the way in, so there's always a way out.
func _leave_trail() -> void:
	if helped:
		return
	var here: Vector3 = middle()
	if not _is_open(here):
		if _trail.is_empty() or _trail[-1].distance_to(here) > TRAIL_STEP:
			_trail.append(here)
	else:
		_trail = [here]


func _is_open(spot: Vector3) -> bool:
	if not open_above.is_valid():
		return true
	var open: bool = open_above.call(spot)
	return open


func _way_home() -> Vector3:
	var here: Vector3 = middle()
	while not _trail.is_empty() and _trail[-1].distance_to(here) < 1.0:
		_trail.remove_at(_trail.size() - 1)
	if _trail.is_empty() or _is_open(here):
		return Vector3.UP
	return (_trail[-1] - here).normalized()


# --- The body --------------------------------------------------------------------------

func _move(delta: float) -> void:
	# The hand that eases them round a rock moves them, but gives them no speed of their own.
	if state != State.UNDER:
		_round_it = Vector3.ZERO
	player.velocity = flow + _round_it
	player.move_and_slide()
	if player.get_slide_collision_count() > 0:
		_wall = player.get_slide_collision(0).get_normal()
		_wall_left = 0.35
		# Held against a rock, they are as slow as they look.
		flow = (player.velocity - _round_it.slide(_wall)).limit_length(
				minf(flow.length(), player.get_real_velocity().length() + 0.6))
	_pinned = _pinned + delta if _wall_left > 0.0 \
			and player.get_real_velocity().length() < 0.2 else 0.0
	player.travel = flow
	var level: float = surface()
	_level = lerpf(_level, level, 1.0 - exp(-0.9 * delta))
	# The view keeps out of the swell while you float on it.
	var goal: float = _rig_height
	if state == State.SURFACE:
		goal += clampf((_level - level) * feel.steady_view, -0.8, 0.8) + 0.12
	elif state == State.UNDER:
		goal += _over_the_back()
	player.camera_rig.height = lerpf(player.camera_rig.height, goal,
			1.0 - exp(-(4.0 if state == State.UNDER else 9.0) * delta))


# Stands the figure in the water: turned, tipped and banked about the hips, not the feet.
func _pose_body(_at: Vector3) -> void:
	var turned: Basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_tilt) \
			* Basis(Vector3.UP, _bank)
	_model.global_basis = turned
	var hips: Vector3 = Vector3.UP * (HIPS + 0.14 * sin(clampf(_tilt, 0.0, PI)))
	_model.position = hips - player.global_basis.inverse() * (turned * (Vector3.UP * HIPS))
	var part: float = _once_at / _once_length if _once == &"Reef_Gasp" else 0.0
	_shut_eyes(part > WIPES.x and part < WIPES.y)


func _shut_eyes(shut: bool) -> void:
	if shut != _eyes_shut:
		_eyes_shut = shut
		_body.eyes_shut = shut


static func _tilt_along(way: Vector3) -> float:
	return PI / 2.0 - asin(clampf(way.normalized().y, -1.0, 1.0))


func _turn_yaw(way: Vector3, rate: float, delta: float) -> void:
	_yaw = rotate_toward(_yaw, atan2(-way.x, -way.z), deg_to_rad(rate) * delta)


func _ahead() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


# Part of the way from one heading to another. All the way when they are as good as the same, as
# the engine can't find an axis to turn about there, or nearly opposite.
static func _ease(from: Vector3, to: Vector3, part: float) -> Vector3:
	if from.angle_to(to) < 0.01 or from.dot(to) <= -0.95:
		return to
	return from.slerp(to, part).normalized()


# Turns [param from] towards [param to] by at most [param step] radians, the short way round.
static func _toward(from: Vector3, to: Vector3, step: float) -> Vector3:
	var gap: float = from.angle_to(to)
	if gap <= step or gap < 0.0001:
		return to
	if gap > PI - 0.02:
		from = from.rotated(Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT, 0.05)
	return from.slerp(to, step / gap).normalized()


# --- Clips -----------------------------------------------------------------------------

func _known(clip: StringName) -> StringName:
	return clip if _body.clip_length(clip) > 0.0 else INSTEAD.get(clip, clip)


func _length(clip: StringName) -> float:
	return maxf(_body.clip_length(_known(clip)), 0.01)


func _show(clip: StringName, at: float, fade: float) -> void:
	var known: StringName = _known(clip)
	if _clip != known or _body.shown_clip != known:
		_body.shown_fade = fade
		_clip = known
	_body.shown_clip = known
	_body.shown_at = minf(at, _length(clip) - 0.001)


# One of the strokes that go round, at [param rate] times its own pace.
func _stroke(clip: StringName, delta: float, rate: float, fade: float) -> void:
	var before: float = _phase
	_phase = fposmod(_phase + delta * rate / _length(clip), 1.0)
	# Heard as the arms begin to pull.
	for pull: float in PULLS.get(clip, PULL):
		if fposmod(pull - before, 1.0) < fposmod(_phase - before, 1.0) and not QUIET.has(clip):
			stroked.emit(middle(), clampf(flow.length() / feel.kick_speed, 0.0, 1.0))
	_show(clip, _phase * _length(clip), fade)


func _start_once(clip: StringName, seconds: float) -> void:
	_once = clip
	_once_at = 0.0
	_once_length = seconds


func _play_once(delta: float) -> bool:
	if _once.is_empty():
		return false
	_once_at += delta
	if _once_at >= _once_length * (GASPED if _once == &"Reef_Gasp" else 1.0):
		_once = &""
		_phase = 0.0
		return false
	_show(_once, _once_at / _once_length * _length(_once), 0.18)
	return true


# --- Asking ----------------------------------------------------------------------------

# The controls belong to the swimming for as long as it lasts, but a book or a conversation that
# had them first, or asked for them since, keeps them until it switches them back on.
func _take_free_controls() -> void:
	if player.controls_enabled:
		_controls = player.take_controls()


func _stick() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down") \
			if is_listening() else Vector2.ZERO


func _stick_flat() -> Vector3:
	return Player3D.camera_relative(_stick(), player.camera_rig.view_yaw)


func _held(action: StringName) -> bool:
	return is_listening() and (Input.is_action_pressed(action)
			or (ALSO.has(action) and Input.is_action_pressed(ALSO[action])))


# Whether it was pressed just now, or a moment ago when there was nothing for it to do.
func _pressed(action: StringName) -> bool:
	if _asked[action] <= 0.0:
		return false
	_asked[action] = 0.0
	return true


func _remember(delta: float) -> void:
	for action: StringName in [&"jump", &"sneak"]:
		_asked[action] = maxf(_asked[action] - delta, 0.0)
		if is_swimming() and is_listening() and (Input.is_action_just_pressed(action)
				or (ALSO.has(action) and Input.is_action_just_pressed(ALSO[action]))):
			_asked[action] = REMEMBERS


# Where the view looks, and exactly where you swim.
func _look() -> Vector3:
	var rig: CameraRig = player.camera_rig
	return Vector3.FORWARD.rotated(Vector3.RIGHT, rig.pitch).rotated(Vector3.UP, rig.view_yaw)


# How much higher the view rides under the water, to look over your back and not at your boots.
# Less when you look up or down, and no higher than the roof of a cave.
func _over_the_back() -> float:
	var rig: CameraRig = player.camera_rig
	var up: float = rig.zoom * tan(deg_to_rad(feel.over_the_back)) * maxf(cos(rig.pitch * 1.3), 0.0)
	# Nor out through the top, in the shallows.
	up = minf(up, maxf(depth() - 0.55, 0.0))
	var from: Vector3 = middle()
	var hit: Dictionary = _ray(from, from + Vector3.UP * (up + 0.9))
	if hit.is_empty():
		return up
	var roof: Vector3 = hit.position
	return clampf(roof.y - from.y - 0.9, 0.0, up)


func _look_right() -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, player.camera_rig.view_yaw)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var ask: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to,
			player.collision_mask, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(ask)
