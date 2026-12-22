extends Node3D
## The door is open and it is coming in (#834). The player has their own camera,
## the candle and as long as [code]HuntClock[/code] gives them to get into one of
## the hiding places. It comes by the way they went, so nowhere in the house is
## out of its reach.

## With where the player hid, or null if it reached them first.
signal over(place: Place)

const NightStage = preload("res://scripts/night/night_stage.gd")
const Clock = preload("res://scripts/night/hunt_clock.gd")
const Place = preload("res://scripts/night/hiding_place.gd")
const Lurker = preload("res://scripts/night/night_lurker.gd")
const BrokenWalk = preload("res://scripts/night/broken_walk.gd")
const ClemFollows = preload("res://scripts/night/clem_follows.gd")
const Recordings = preload("res://scripts/night/night_recordings.gd")
const HEAVY: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
const CRACK: AudioStream = preload("res://assets/audio/combat/impactWood_light_001.ogg")
const HIT: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_002.ogg")
const SNAP: AudioStream = preload("res://assets/audio/combat/crab_lunge.tres")

const DOORWAY: Vector3 = Vector3(0.7, 0.0, -3.55)
## In past the stools, so its first steps are towards the table.
const FIRST_STEPS: Array[Vector3] = [Vector3(-0.75, 0.0, -2.2), Vector3(-0.95, 0.0, 0.3)]
const STRIDE: float = 0.5
## From its feet to the front of its mask, when it stands up straight.
const MASK: Vector3 = Vector3(0, 1.62, -0.56)

var clock: Clock = Clock.new()
var stage: NightStage
var _shape: Lurker.Hollow
var _gait: BrokenWalk = BrokenWalk.new(271)
var _trail: PackedVector3Array = PackedVector3Array()
var _spots: Array[Interactable3D] = []
var _finished: bool = false
var _carried: float = 0.0


func begin(places: Array[Place]) -> void:
	_shape = Lurker.make(self)
	_shape.position = DOORWAY
	_shape.rotation.y = PI
	_gait.landed.connect(func() -> void:
		if _carried > 0.05:
			_carried = 0.0
			stage.sound_at(HEAVY, _shape.position, 2.0, randf_range(0.46, 0.6)))
	_gait.cracked.connect(func() -> void:
		stage.sound_at(CRACK, _shape.position + Vector3(0, 1.6, 0), -5.0, randf_range(1.1, 1.6)))
	for at: Vector3 in FIRST_STEPS:
		_trail.append(at)
	for place: Place in places:
		var words: String = place.words
		var spot: Interactable3D = stage.offer(place.at, place.size, func() -> String: return words)
		spot.interacted.connect(_hide_in.bind(place).unbind(1))
		_spots.append(spot)


func _exit_tree() -> void:
	for spot: Interactable3D in _spots:
		if is_instance_valid(spot):
			spot.queue_free()


func _hide_in(place: Place) -> void:
	if not _finished and clock.hide():
		_finished = true
		over.emit(place)


func _physics_process(delta: float) -> void:
	if _finished or stage == null:
		return
	var here: Vector3 = stage.house.to_local(stage.player.global_position)
	if _trail[-1].distance_to(here) > STRIDE:
		_trail.append(here)
	_gait.advance(delta, clock.haste() > 0.0)
	var step: float = _gait.pace * clock.haste() * delta
	while step > 0.0 and not _trail.is_empty():
		var next: Vector3 = _trail[0] if _trail.size() > 1 else here
		var gap: float = _shape.position.distance_to(next)
		var by: float = minf(step, gap)
		_shape.position = _shape.position.move_toward(next, by)
		_carried += by
		step -= by
		if _trail.size() == 1 or by <= 0.0 and gap > 0.001:
			break
		if gap - by < 0.001:
			_trail.remove_at(0)
	_shape.thrown_head = _gait.head
	_shape.thrown_chest = _gait.chest
	_shape.thrown_hands = _gait.hands
	_shape.thrown_knees = _gait.knees
	_shape.thrown_feet = _gait.feet
	if _gait.pace > 0.0:
		Lurker.walk(_shape, to_global(_trail[0] if _trail.size() > 1 else here), true)
	else:
		_shape.velocity = Vector3.ZERO
	clock.advance(delta, _shape.position.distance_to(here))
	if clock.caught:
		_finished = true
		over.emit(null)


## Too late. One look at it, and then it is all there is.
func take() -> void:
	var here: Vector3 = stage.house.to_local(stage.player.global_position)
	var eye: Vector3 = here + Vector3.UP * 1.22
	var ahead: Vector3 = (_shape.position - here) * Vector3(1, 0, 1)
	ahead = ahead.normalized() if ahead.length() > 0.01 else Vector3.FORWARD
	stage.hero.hide()
	_shape.position = here + ahead * 1.75
	_shape.rotation.y = atan2(ahead.x, ahead.z)
	_shape.velocity = Vector3.ZERO
	_shape.thrown_chest = Vector3.ZERO
	_shape.thrown_head = Vector3(0, -0.1, 0.55)
	stage.shot(eye, eye + ahead + Vector3.UP * 0.22, 58.0)
	stage.dim_the_air(0.05, 0.02)
	var glare: OmniLight3D = OmniLight3D.new()
	glare.light_color = Color("cfe0ff")
	glare.light_energy = 0.5
	glare.omni_range = 3.5
	add_child(glare)
	glare.position = eye + Vector3.DOWN * 0.65 + ahead * 0.2
	stage.lull(-60.0, 0.05)
	await stage.wait(0.62)
	var close: Vector3 = eye + ahead * (0.3 - MASK.z) - Vector3.UP * (MASK.y - 0.03)
	stage.sound(Recordings.clip(Recordings.CRY, SNAP), 3.0, 0.72)
	stage.sound(Recordings.clip(Recordings.RUSH, SNAP), 4.0, 0.9)
	stage.sound(HIT, 0.0, 0.5)
	glare.light_energy = 2.6
	_shape.hand_raised = 1.0
	var lunge: Tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	lunge.tween_property(_shape, "position", close, 0.13)
	stage.camera.look_at(stage.house.to_global(eye + ahead))
	stage.jolt(0.12)
	for i: int in 7:
		_shape.thrown_head = Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.1),
				0.55 * (1.0 if i % 2 == 0 else -1.0))
		await stage.wait(0.055)
	await stage.fade.fade_out(0.03)
	stage.hero.show()
