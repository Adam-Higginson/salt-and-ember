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

## Its breath, through the mask, over the last of the time.
const BREATHS: PackedStringArray = [
	"res://assets/third_party/elevenlabs/house/mask_breath_1.ogg",
	"res://assets/third_party/elevenlabs/house/mask_breath_2.ogg",
	"res://assets/third_party/elevenlabs/house/mask_breath_3.ogg",
]
const BREATHES_AT: Array[float] = [0.62, 0.78, 0.92]
## How far the storm sinks under its steps, in decibels, at first and at the end.
const HUSH: Vector2 = Vector2(0.0, -15.0)
## What the candle gives, at first and at the end.
const GLOW: Vector2 = Vector2(0.9, 0.44)
const WARM: Color = Color("ffb566")
const COLD: Color = Color("7fa6e8")

const DOORWAY: Vector3 = Vector3(0.7, 0.0, -3.55)
## Nothing at all for this long, and then the first step.
const HELD_BREATH: float = 3.5
## Seconds between its steps, at first and at the end.
const STEPS: Vector2 = Vector2(2.3, 0.55)
## It is never heard closer than this until it is there.
const BEHIND: float = 1.6
## From its feet to the front of its mask, when it stands up straight.
## How far short of the lens the mask stops: both eye holes still in the frame.
const MASK_STOPS: float = 0.58
const MASK_NEAREST: float = 0.46
const LUNGE_SECONDS: float = 0.3
const MASK: Vector3 = Vector3(0, 1.62, -0.56)
## How high you look from, how high the table and stools are, and the room it takes up.
const EYES: float = 1.22
const KNEES: float = 0.4
const GIRTH: float = 0.4
## How far off it is when the lightning shows it, and how long you have to see it.
const STANDS: float = 1.9
## How far behind you, the second time, looking past you at the camera.
const AT_YOUR_BACK: float = 0.95
const SEEN: float = 0.75

var clock: Clock = Clock.new()
var stage: NightStage
var candle: Node3D
var friends: Array[Crewmate] = []
var _spots: Array[Interactable3D] = []
var _finished: bool = false
var _next_step: float = HELD_BREATH
var _breaths: int = 0


func begin(places: Array[Place]) -> void:
	for place: Place in places:
		var words: String = place.words
		var spot: Interactable3D = stage.offer(place.at, place.size, func() -> String: return words)
		spot.interacted.connect(_hide_in.bind(place).unbind(1))
		_spots.append(spot)


func _exit_tree() -> void:
	_burn(0.0)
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
	_burn(near)
	if _breaths < BREATHES_AT.size() and near >= BREATHES_AT[_breaths]:
		_breaths += 1
		var breath: AudioStream = Recordings.clip(BREATHS[_breaths - 1])
		if breath != null:
			stage.sound_at(breath, _behind(near) + Vector3.UP * 1.5, lerpf(-6.0, 3.0, near))
	_next_step -= delta
	if _next_step <= 0.0:
		_next_step = lerpf(STEPS.x, STEPS.y, near) * randf_range(0.8, 1.25)
		_tread(near)
	if clock.caught:
		_finished = true
		over.emit(null)


# The candle shrinks and goes blue, so the room closes in as it comes.
func _burn(near: float) -> void:
	if not is_instance_valid(candle):
		return
	var glow: OmniLight3D = candle.get_node(^"Glow") as OmniLight3D
	var gone: float = smoothstep(0.25, 1.0, near)
	glow.light_energy = lerpf(GLOW.x, GLOW.y, gone)
	glow.light_color = WARM.lerp(COLD, 0.75 * gone)


# Somewhere between the front door and just behind you.
func _behind(near: float) -> Vector3:
	var gap: Vector3 = stage.house.to_local(stage.player.global_position) - DOORWAY
	return DOORWAY + gap.normalized() * maxf(gap.length() - BEHIND, 0.0) * near


func _tread(near: float) -> void:
	var at: Vector3 = _behind(near)
	stage.lull(lerpf(HUSH.x, HUSH.y, near), 0.5)
	stage.sound_at(HEAVY, at, lerpf(-2.0, 5.0, near), randf_range(0.46, 0.6))
	if randf() < 0.45:
		stage.sound_at(CRACK, at + Vector3.UP * 1.6, lerpf(-9.0, -2.0, near), randf_range(1.1, 1.6))


# Which way from you it is standing: [param first], if there is room for it there.
func _where_it_is(here: Vector3, first: Vector3, off: float) -> Vector3:
	var back: Vector3 = (first * Vector3(1, 0, 1)).normalized()
	if back.length() < 0.5:
		back = Vector3.FORWARD
	var best: Vector3 = back
	var most: float = 0.0
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4, PI]:
		var way: Vector3 = back.rotated(Vector3.UP, turn)
		# Clear of the walls, and of the table and stools under them.
		var room: float = minf(_room(here + Vector3.UP * EYES, way, off + GIRTH),
				_room(here + Vector3.UP * KNEES, way, off + GIRTH))
		if room >= off + GIRTH:
			return way
		if room > most:
			most = room
			best = way
	return best


func _room(from: Vector3, way: Vector3, wanted: float) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			stage.house.to_global(from), stage.house.to_global(from + way * wanted))
	# The other two are in the way of nothing: see take().
	ray.exclude = [stage.player.get_rid(), friends[0].get_rid(), friends[1].get_rid()] \
			if friends.size() == 2 else [stage.player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return wanted
	var at: Vector3 = hit["position"]
	return stage.house.to_global(from).distance_to(at)


## Too late. Its steps stop and so does the storm. You still have the controls
## when the lightning shows you where it is: in front of you, or, once you know
## that, between you and the way you came. Then it is all there is.
func take(from_behind: bool = false) -> void:
	stage.lull(-60.0, 0.12)
	await stage.wait(1.3)
	var eye: Camera3D = get_viewport().get_camera_3d()
	var here: Vector3 = stage.house.to_local(stage.player.global_position)
	var ahead: Vector3 = stage.house.global_basis.inverse() * -eye.global_basis.z
	var shape: Lurker.Hollow = Lurker.make(self)
	var off: float = AT_YOUR_BACK if from_behind else STANDS
	var way: Vector3 = _where_it_is(here, -ahead if from_behind else ahead, off)
	shape.position = here + way * off
	# It looks at you, or past you at whoever is holding the controls.
	var facing: Vector3 = way
	if from_behind:
		facing = shape.position - stage.house.to_local(eye.global_position)
	shape.rotation.y = atan2(facing.x, facing.z)
	shape.thrown_head = Vector3(0, -0.1, 0.55)
	shape.stare_at = eye.global_position
	shape.stare = 1.0
	# Whoever was standing there isn't, by the time you can see.
	for friend: Crewmate in friends:
		if friend.global_position.distance_to(shape.global_position) < 1.1:
			friend.set_present(false)
	stage.storm.strike(2.4, -8.0)
	var glare: OmniLight3D = OmniLight3D.new()
	glare.light_color = Color("cfe0ff")
	glare.light_energy = 1.4
	glare.omni_range = 3.5
	add_child(glare)
	glare.position = shape.position - facing.normalized() * 0.9 + Vector3.UP * 1.5
	stage.lull(-60.0, 0.05)
	await stage.wait(SEEN)
	stage.player.controls_enabled = false
	here = stage.house.to_local(stage.player.global_position)
	stage.walk.hud.hide()
	stage.sound(SCREAM, 2.0)
	stage.sound(Recordings.clip(Recordings.RUSH, SNAP), 4.0, 0.9)
	stage.sound(HIT, 0.0, 0.5)
	glare.light_energy = 2.6
	shape.hand_raised = 1.0
	await _come_at(shape, eye, glare)
	await stage.fade.fade_out(0.03)


# At you, wherever you have got to, its mask coming to a stop just short of the camera,
# thrashing on the way and dead still when it gets there.
func _come_at(shape: Lurker.Hollow, eye: Camera3D, glare: OmniLight3D) -> void:
	var from: Vector3 = shape.global_position
	var lens: Vector3 = eye.global_position
	# At your back it may already be closer than that, and it mustn't draw off.
	var off: float = clampf(shape.mask_at().distance_to(lens), MASK_NEAREST, MASK_STOPS)
	var stop: Vector3 = lens - eye.global_basis.z * off
	var began: float = 0.0
	var side: float = 1.0
	while began < LUNGE_SECONDS + 0.1:
		var part: float = clampf(began / LUNGE_SECONDS, 0.0, 1.0)
		var still: bool = part > 0.7
		side = -side
		shape.thrown_head = Vector3.ZERO if still else Vector3(
				randf_range(-0.12, 0.12), randf_range(-0.1, 0.1), 0.45 * side)
		var mask: Vector3 = shape.mask_at() - shape.global_position
		shape.global_position = from.lerp(stop - mask, pow(part, 3.0))
		shape.stare_at = lens
		glare.global_position = lens + eye.global_basis.x * 0.35 + Vector3.UP * 0.2
		glare.light_energy = lerpf(2.6, 0.8, part)
		await get_tree().process_frame
		while get_tree().paused:
			await get_tree().process_frame
		began += get_process_delta_time()

