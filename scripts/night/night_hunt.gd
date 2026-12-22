extends Node3D
## The door is open and something is in the house (#834). The player has their
## own camera, the candle and as long as [code]HuntClock[/code] gives them to get
## into one of the hiding places. They never see it. They hear it, nearer each
## time, and the flame knows. If the time runs out, then they see it.

## With where the player hid, or null if the time ran out.
signal over(place: Place)

const NightStage = preload("res://scripts/night/night_stage.gd")
const Clock = preload("res://scripts/night/hunt_clock.gd")
const Place = preload("res://scripts/night/hiding_place.gd")
const Lurker = preload("res://scripts/night/night_lurker.gd")
const Props = preload("res://scripts/night/night_props.gd")
const Recordings = preload("res://scripts/night/night_recordings.gd")
const HEAVY: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
const CRACK: AudioStream = preload("res://assets/audio/combat/impactWood_light_001.ogg")
const HIT: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_002.ogg")
const SCREAM: AudioStream = preload("res://assets/audio/briar/scream_strike.wav")
const SNAP: AudioStream = preload("res://assets/audio/combat/crab_lunge.tres")

const DOORWAY: Vector3 = Vector3(0.7, 0.0, -3.55)
## Nothing at all for this long, and then the first step.
const HELD_BREATH: float = 3.5
## Seconds between its steps, at first and at the end.
const STEPS: Vector2 = Vector2(2.3, 0.55)
## It is never heard closer than this until it is there.
const BEHIND: float = 1.6
## From its feet to the front of its mask, when it stands up straight.
const MASK: Vector3 = Vector3(0, 1.62, -0.56)
## The room it needs to stand in front of you, and how high you look from.
const ROOM: float = 2.3
const EYES: float = 1.22

var clock: Clock = Clock.new()
var stage: NightStage
var candle: Node3D
var _spots: Array[Interactable3D] = []
var _finished: bool = false
var _next_step: float = HELD_BREATH


func begin(places: Array[Place]) -> void:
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
	clock.advance(delta)
	var near: float = clock.nearness()
	Props.trouble(candle, lerpf(1.0, 0.45, near), smoothstep(0.55, 1.0, near),
			0.75 * near + 0.15 * near * sin(clock.elapsed * 11.0))
	_next_step -= delta
	if _next_step <= 0.0:
		_next_step = lerpf(STEPS.x, STEPS.y, near) * randf_range(0.8, 1.25)
		_tread(near)
	if clock.caught:
		_finished = true
		over.emit(null)


# One step, somewhere between the front door and just behind you.
func _tread(near: float) -> void:
	var here: Vector3 = stage.house.to_local(stage.player.global_position)
	var gap: Vector3 = here - DOORWAY
	var far: float = maxf(gap.length() - BEHIND, 0.0)
	var at: Vector3 = DOORWAY + gap.normalized() * far * near
	stage.sound_at(HEAVY, at, lerpf(-2.0, 5.0, near), randf_range(0.46, 0.6))
	if randf() < 0.45:
		stage.sound_at(CRACK, at + Vector3.UP * 1.6, lerpf(-9.0, -2.0, near), randf_range(1.1, 1.6))


# Which way it is standing: behind you, if there is room for it there.
func _where_it_is(here: Vector3) -> Vector3:
	# People face their own -Z.
	var back: Vector3 = stage.house.global_basis.inverse() * stage.hero.global_basis.z
	back = (back * Vector3(1, 0, 1)).normalized()
	if back.length() < 0.5:
		back = Vector3.FORWARD
	var best: Vector3 = back
	var most: float = 0.0
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4, PI]:
		var way: Vector3 = back.rotated(Vector3.UP, turn)
		var room: float = _room(here + Vector3.UP * EYES, way)
		if room >= ROOM:
			return way
		if room > most:
			most = room
			best = way
	return best


func _room(from: Vector3, way: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			stage.house.to_global(from), stage.house.to_global(from + way * ROOM))
	ray.exclude = [stage.player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return ROOM
	var at: Vector3 = hit["position"]
	return stage.house.to_global(from).distance_to(at)


## Too late. One look at it, and then it is all there is.
func take() -> void:
	var here: Vector3 = stage.house.to_local(stage.player.global_position)
	var eye: Vector3 = here + Vector3.UP * EYES
	var ahead: Vector3 = _where_it_is(here)
	stage.hero.hide()
	var shape: Lurker.Hollow = Lurker.make(self)
	shape.position = here + ahead * 1.75
	shape.rotation.y = atan2(ahead.x, ahead.z)
	shape.thrown_head = Vector3(0, -0.1, 0.55)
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
	stage.sound(SCREAM, 2.0)
	stage.sound(Recordings.clip(Recordings.RUSH, SNAP), 4.0, 0.9)
	stage.sound(HIT, 0.0, 0.5)
	glare.light_energy = 2.6
	shape.hand_raised = 1.0
	var lunge: Tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	lunge.tween_property(shape, "position", close, 0.13)
	stage.camera.look_at(stage.house.to_global(eye + ahead))
	stage.jolt(0.12)
	for i: int in 7:
		shape.thrown_head = Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.1),
				0.55 * (1.0 if i % 2 == 0 else -1.0))
		await stage.wait(0.055)
	await stage.fade.fade_out(0.03)
	stage.hero.show()
