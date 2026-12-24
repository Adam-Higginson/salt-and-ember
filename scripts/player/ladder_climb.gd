class_name LadderClimb
extends Node3D
## You on a [RopeLadder], a rung at a time. Push up to climb and down to come
## back. The body's own movement is the Climb_Ladder clip (tools/anim/
## climb_clips.py); this carries the body along with it and keeps each hand and
## boot on its own rung, however the ladder sways, until it's time to step.
## Let go of the stick and you finish the step you're on and hold there.
##
## Works for any rope ladder: call [method start] with who and where from.

## Emitted when a hand or a boot takes a rung. [param hand] is false for a boot.
signal gripped(hand: bool)
## Emitted as both hands go to the rail, to go over the top.
signal topping_out
## Emitted when you're over the top and on your own feet.
signal topped_out
## Emitted when you push down at the bottom rung. You stay on until
## [method let_go].
signal let_down

## The clips, and how long one turn of the climb is: two rungs.
const CLIMB: StringName = &"Climb_Ladder"
const OVER: StringName = &"Climb_Over"
## When each limb lets go of its rung and has the next one, as shares of the loop:
## left hand, right hand, left boot, right boot. The clip is made to the same.
const STEPS: Array[Vector2] = [Vector2(0.02, 0.30), Vector2(0.52, 0.80),
	Vector2(0.60, 0.90), Vector2(0.10, 0.40)]
## Which rung each has at the start of the loop, counted from the lowest boot's.
const RUNGS: Array[int] = [3, 4, 1, 0]
const ACROSS: Array[float] = [-0.13, 0.13, -0.085, 0.085]
## Where the body's feet are as it goes over: seconds, metres inboard of the
## rail's middle, metres above it. The clip is made to the same.
const OVER_PATH: Array[Vector3] = [Vector3(0.0, -0.46, -1.42), Vector3(0.35, -0.44, -1.15),
	Vector3(0.75, -0.36, -0.66), Vector3(1.15, -0.16, -0.32), Vector3(1.5, 0.06, -0.16),
	Vector3(1.8, 0.50, -0.42), Vector3(2.1, 0.80, -1.24), Vector3(2.4, 0.84, -1.24),
	Vector3(3.05, 0.85, -1.24)]
## When they land.
const LANDS: float = 2.1
## How far through the going over the hands are on the rail.
const HANDS_ON_RAIL: float = 1.35

@export var ladder: RopeLadder
## Rungs a second.
@export var up_speed: float = 2.3
@export var down_speed: float = 1.9
## How far the body hangs out from the rungs, and how far its feet are above
## the rung the lower boot is on, at the start of the loop, in metres.
@export var hang_out: float = 0.27
@export var rise: float = 0.02
## Played at each grip, quietly and never at quite the same pitch.
@export var hand_sounds: Array[AudioStream] = []
@export var boot_sounds: Array[AudioStream] = []
@export var hand_volume: float = -22.0
@export var boot_volume: float = -26.0

## Whether someone else is moving them (a cutscene): the stick does nothing.
var hands_off: bool = false
## Which way a cutscene has them climb, -1 to 1, while [member hands_off].
var push: float = 0.0
## How many rungs the lower boot is above the bottom one, and the part of a step.
var climbed: float = 0.0
var player: Player3D

var _model: CharacterModel
var _spots: Array[Marker3D] = []
var _hands: Array[HandHold] = []
var _boots: Array[LegReach] = []
var _was_stepping: Array[bool] = [false, false, false, false]
var _pushing: float = 0.0
## Seconds into going over the top, or below zero.
var _over: float = -1.0
var _voice: AudioStreamPlayer3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _way_up: float = 1.0


func _ready() -> void:
	set_physics_process(false)
	# After the ladder has swayed, so nobody lags a tick behind it.
	process_physics_priority = 10
	for i: int in STEPS.size():
		var spot: Marker3D = Marker3D.new()
		spot.top_level = true
		add_child(spot)
		_spots.append(spot)
	_voice = AudioStreamPlayer3D.new()
	_voice.max_polyphony = 4
	_voice.unit_size = 6.0
	add_child(_voice)


## Whether anyone is on it.
func is_climbing() -> bool:
	return player != null


## How far up you are: 0 at the bottom rung, 1 at the top.
func share() -> float:
	return clampf(climbed / maxf(_highest(), 1.0), 0.0, 1.0)


## Puts [param who] on the ladder with their lower boot on rung
## [param from_bottom], counted up from the lowest.
func start(who: Player3D, from_bottom: int = 0) -> void:
	player = who
	_model = who.get_node(^"Model/Character") as CharacterModel
	who.controls_enabled = false
	who.set_physics_process(false)
	who.reset_motion()
	climbed = clampf(float(from_bottom), 0.0, _highest())
	_over = -1.0
	_pushing = 0.0
	_take_hold()
	set_physics_process(true)
	_place()
	who.reset_physics_interpolation()
	for spot: Marker3D in _spots:
		spot.reset_physics_interpolation()


## Lets go, wherever they are. They have their own feet and the stick again.
func let_go() -> void:
	if player == null:
		return
	for hold: ArmReach in _limbs():
		hold.queue_free()
	_hands.clear()
	_boots.clear()
	_model.shown_clip = &""
	_empty_hands(false)
	var who: Player3D = player
	player = null
	set_physics_process(false)
	who.set_physics_process(true)
	who.reset_motion()
	who.controls_enabled = not hands_off


func _physics_process(delta: float) -> void:
	if player == null:
		return
	if _over >= 0.0:
		_go_over(delta)
		return
	var wanted: float = push if hands_off else Input.get_axis("move_down", "move_up")
	if absf(wanted) > 0.25:
		_way_up = signf(wanted)
	elif _between_steps():
		wanted = 0.0
	else:
		wanted = _way_up * 0.8  # nobody hangs there with a hand in the air
	_pushing = move_toward(_pushing, wanted, delta * 6.0)
	var before: float = climbed
	var speed: float = up_speed if _pushing > 0.0 else down_speed
	# Each pull comes in a heave.
	climbed += _pushing * speed * (1.0 + 0.28 * sin(TAU * (climbed - 0.2))) * delta
	if climbed <= 0.0:
		climbed = 0.0
		if before > 0.0 or wanted < -0.25:
			let_down.emit()
	elif climbed >= _highest() and wanted > 0.25:
		climbed = _highest()
		_over = 0.0
		topping_out.emit()
		_model.shown_clip = OVER
		_model.shown_at = 0.0
	climbed = minf(climbed, _highest())
	if _over < 0.0:
		_place()


# The lower boot's rung when both hands next go to the rail.
func _highest() -> float:
	return float(maxi((ladder.rung_count() - 5) / 2 * 2, 0)) if ladder != null else 0.0


func _loop() -> float:
	return fposmod(climbed * 0.5, 1.0)


func _between_steps() -> bool:
	var at: float = _loop()
	return at <= 0.03 or at >= 0.90 or (at >= 0.40 and at <= 0.53)


func _place() -> void:
	var out: Vector3 = ladder.outward()
	var turned: int = floori(climbed * 0.5)
	var at: float = _loop()
	var middle: Vector3 = Vector3.ZERO
	for limb: int in STEPS.size():
		var step: Vector2 = STEPS[limb]
		var rung: int = turned * 2 + RUNGS[limb]
		var gone: float = clampf((at - step.x) / (step.y - step.x), 0.0, 1.0)
		var ease_in: float = smoothstep(0.0, 1.0, gone)
		var here: Vector3 = _rung(rung).lerp(_rung(rung + 2), ease_in)
		middle += here * 0.25
		var stepping: bool = gone > 0.0 and gone < 1.0
		# A hand swings back off the rope and over; a boot clears the rung between.
		here += out * sin(PI * gone) * (0.09 if limb < 2 else 0.15)
		_rest_limb(limb, here, out)
		if limb < _hands.size():
			_hands[limb].curl = HandHold.FIST.lerp(Vector3(14, 20, 14), sin(PI * gone))
		if _was_stepping[limb] and not stepping:
			_take(limb < 2)
		_was_stepping[limb] = stepping
	var feet: Vector3 = _rung(0).lerp(_rung(ladder.rung_count() - 1),
			climbed / float(ladder.rung_count() - 1))
	player.global_position = Vector3(middle.x, feet.y + rise, middle.z) + out * hang_out
	player.face_towards(player.global_position - out)
	_model.shown_clip = CLIMB
	_model.shown_at = at * _model.clip_length(CLIMB)


# Both hands go to the rail, and the rest is the clip's.
func _go_over(delta: float) -> void:
	var before: float = _over
	_over += delta
	var rail: Vector3 = ladder.top_point() + Vector3.DOWN * 0.06
	var out: Vector3 = ladder.outward()
	var along: Vector2 = over_at(_over)
	var goal: Vector3 = rail - out * along.x + Vector3.UP * along.y
	var joined: float = smoothstep(0.0, 0.3, _over)
	player.global_position = (player.global_position if joined < 1.0 else goal).lerp(goal, joined)
	_model.shown_at = minf(_over, _model.clip_length(OVER) - 0.001)
	for limb: int in _hands.size():
		var over_there: Vector3 = rail + Vector3.UP * 0.02 + _aside(out) * ACROSS[limb] * 1.4
		_spots[limb].global_position = _spots[limb].global_position.lerp(over_there, joined)
		# Flat on top of the rail, fingers inboard.
		_spots[limb].global_basis = _spots[limb].global_basis.slerp(
				Basis((-out).cross(Vector3.DOWN), -out, Vector3.DOWN).orthonormalized(), joined).orthonormalized()
		_hands[limb].curl = HandHold.FIST.lerp(HandHold.CUPPED, joined)
		_hands[limb].amount = 1.0 - smoothstep(HANDS_ON_RAIL, HANDS_ON_RAIL + 0.3, _over)
	for boot: LegReach in _boots:
		boot.amount = 1.0 - smoothstep(0.02, 0.2, _over)
	if before < 0.2 and _over >= 0.2:
		_take(true)
	if before < LANDS and _over >= LANDS:
		_take(false)
	if _over >= OVER_PATH[-1].x:
		var who: Player3D = player
		let_go()
		# Feet on the deck and knowing it, or the body plays a frame or two of falling.
		who.move_and_collide(Vector3.DOWN * 0.3)
		who.velocity = Vector3.DOWN
		who.move_and_slide()
		who.velocity = Vector3.ZERO
		who.reset_physics_interpolation()
		topped_out.emit()


## Where the body's feet are [param seconds] into going over: metres inboard of
## the rail's middle, and above it.
static func over_at(seconds: float) -> Vector2:
	var last: int = OVER_PATH.size() - 1
	if seconds <= 0.0:
		return Vector2(OVER_PATH[0].y, OVER_PATH[0].z)
	if seconds >= OVER_PATH[last].x:
		return Vector2(OVER_PATH[last].y, OVER_PATH[last].z)
	var i: int = 0
	while seconds > OVER_PATH[i + 1].x:
		i += 1
	var a: Vector3 = OVER_PATH[i]
	var b: Vector3 = OVER_PATH[i + 1]
	var before: Vector3 = OVER_PATH[maxi(i - 1, 0)]
	var after: Vector3 = OVER_PATH[mini(i + 2, last)]
	var span: float = b.x - a.x
	var u: float = (seconds - a.x) / span
	var from: Vector2 = Vector2(a.y, a.z)
	var to: Vector2 = Vector2(b.y, b.z)
	var leaving: Vector2 = Vector2.ZERO
	if i > 0:
		leaving = (to - Vector2(before.y, before.z)) / (b.x - before.x) * span
	var arriving: Vector2 = Vector2.ZERO
	if i + 2 <= last:
		arriving = (Vector2(after.y, after.z) - from) / (after.x - a.x) * span
	return (2.0 * u ** 3 - 3.0 * u ** 2 + 1.0) * from + (u ** 3 - 2.0 * u ** 2 + u) * leaving \
			+ (3.0 * u ** 2 - 2.0 * u ** 3) * to + (u ** 3 - u ** 2) * arriving


# A rung's middle in the world, counted up from the lowest. Past the top one is
# where the next would be.
func _rung(from_bottom: int) -> Vector3:
	var points: PackedVector3Array = ladder.swayed_points()
	var last: int = points.size() - 1
	if from_bottom <= last:
		return ladder.to_global(points[last - maxi(from_bottom, 0)])
	var top: Vector3 = ladder.to_global(points[0])
	return top + Vector3.UP * ladder.rung_spacing * float(from_bottom - last)


func _aside(out: Vector3) -> Vector3:
	# To the climber's right: they face the hull.
	return (-out).cross(Vector3.UP).normalized()


func _rest_limb(limb: int, here: Vector3, out: Vector3) -> void:
	var spot: Marker3D = _spots[limb]
	if limb < 2:
		# Palm to the hull, fingers up and over the rung.
		var fingers: Vector3 = (Vector3.UP - out * 0.35).normalized()
		var palm: Vector3 = (-out - fingers * (-out).dot(fingers)).normalized()
		spot.global_basis = Basis(fingers.cross(palm), fingers, palm)
		spot.global_position = here + _aside(out) * ACROSS[limb]
	else:
		spot.global_position = here + _aside(out) * ACROSS[limb] + Vector3.UP * 0.024


func _take_hold() -> void:
	if _model == null or _model.skeleton == null or not _hands.is_empty():
		return
	_empty_hands(true)
	for limb: int in 2:
		var hand: HandHold = HandHold.take(_model, limb == 0, _spots[limb])
		hand.body = _model
		hand.elbow_pole = Vector3(-0.5 if limb == 0 else 0.5, -1.0, 0.35)
		hand.palm_out = 0.026
		_hands.append(hand)
	for limb: int in 2:
		var boot: LegReach = LegReach.take(_model, limb == 0, _spots[limb + 2])
		boot.toes_down = -0.12
		_boots.append(boot)


# You can't climb with a knife or a pan in your hand.
func _empty_hands(empty: bool) -> void:
	for hand: Node3D in [_model.left_hand, _model.right_hand]:
		if hand != null:
			hand.visible = not empty


func _limbs() -> Array[ArmReach]:
	var limbs: Array[ArmReach] = []
	limbs.append_array(_hands)
	limbs.append_array(_boots)
	return limbs


func _take(hand: bool) -> void:
	gripped.emit(hand)
	var sounds: Array[AudioStream] = hand_sounds if hand else boot_sounds
	if sounds.is_empty():
		return
	_voice.global_position = player.global_position + Vector3.UP * (1.0 if hand else 0.1)
	_voice.stream = sounds[_rng.randi() % sounds.size()]
	_voice.volume_db = (hand_volume if hand else boot_volume) + _rng.randf_range(-2.0, 1.0)
	_voice.pitch_scale = _rng.randf_range(0.85, 1.1)
	_voice.play()
