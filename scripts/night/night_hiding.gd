extends Node3D
## Hidden in Nell's house with one candle (#834). [code]HidingClock[/code]
## decides what the thing does; this shows it, and only from where you hid: the
## steps, how it comes in, the frost on the floor and what is left standing there.
## There is no leaning out for a better look. All the player can do is put the
## candle out.

## It has found you, and somebody outside had better shout.
signal over

const NightStage = preload("res://scripts/night/night_stage.gd")
const Clock = preload("res://scripts/night/hiding_clock.gd")
const Place = preload("res://scripts/night/hiding_place.gd")
const Props = preload("res://scripts/night/night_props.gd")
const Lurker = preload("res://scripts/night/night_lurker.gd")
const BrokenWalk = preload("res://scripts/night/broken_walk.gd")
const FROST: Shader = preload("res://shaders/floor_frost.gdshader")
const HEAVY: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
const TICK: AudioStream = preload("res://assets/audio/combat/glass_002.ogg")
## Something in a neck.
const CRACK: AudioStream = preload("res://assets/audio/combat/impactWood_light_001.ogg")
## It has found you.
const SCREAM: AudioStream = preload("res://assets/audio/briar/scream_long.wav")
const PINCH: AudioStream = preload("res://assets/audio/ui/click_002.wav")

## Lightning behind it as it comes: each time it is nearer.
const FLASHES: Array[float] = [3.2, 6.0, 8.6]
## It walks upright, like anybody. Once it wants the candle it comes down on its
## hands, over this many seconds.
const UNFOLD_SECONDS: float = 6.0
## How far it stoops to look in at you.
const STOOP: Vector3 = Vector3(0, -0.6, 0)
const COLD: Color = Color("8fb4f0")
const TORCH: Color = Color("ff8a3c")
## Its head coming round to the shout outside.
const TURN_SECONDS: float = 0.4

var clock: Clock = Clock.new()
var stage: NightStage
var place: Place
var candle: Node3D
var _shape: Lurker.Hollow
var _frost: ShaderMaterial
var _behind: OmniLight3D
var _gait: BrokenWalk = BrokenWalk.new()
var _carried: float = 0.0
var _flashed: int = 0
var _next_tick: float = 0.0
var _next_tread: float = 1.2
var _was: Clock.Step = Clock.Step.LISTENING
var _stooped: float = 0.0
var _gone: bool = false


func begin() -> void:
	_shape = Lurker.make(self)
	_shape.hide()
	_gait.landed.connect(_put_foot_down)
	_gait.cracked.connect(func() -> void:
		if _shape.visible:
			stage.sound_at(CRACK, _shape.position + Vector3(0, 1.4, 0), -7.0,
					randf_range(1.15, 1.7)))
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(2.6, 2.4)
	_frost = ShaderMaterial.new()
	_frost.shader = FROST
	sheet.material = _frost
	var floor_frost: MeshInstance3D = MeshInstance3D.new()
	floor_frost.mesh = sheet
	add_child(floor_frost)
	floor_frost.position = place.frost
	var to_you: Vector3 = place.eye - place.frost
	floor_frost.rotation.y = atan2(to_you.x, to_you.z)
	_behind = OmniLight3D.new()
	_behind.light_color = COLD
	_behind.omni_range = 5.0
	_behind.light_volumetric_fog_energy = 0.0
	_behind.shadow_enabled = true
	add_child(_behind)
	_behind.position = place.behind
	if not place.below:
		_make_bed_boards()
	stage.peer(place.eye, place.aim, 62.0, Vector2(26, 9))
	stage.dim_the_air(0.05, 0.1)


# The underside of the bed over your eyes, and the blanket hanging past its edge.
func _make_bed_boards() -> void:
	var over: Node3D = Node3D.new()
	add_child(over)
	over.position = place.eye
	var ahead: Vector3 = place.aim - place.eye
	over.rotation.y = atan2(-ahead.x, -ahead.z)
	var oak: StandardMaterial3D = NightStage.paint(Color("2a1a11"))
	for i: int in 5:
		var slat: BoxMesh = BoxMesh.new()
		slat.size = Vector3(1.9, 0.03, 0.1)
		slat.material = oak
		_piece(over, slat, Vector3(0, 0.225 + 0.004 * (i % 2), 0.12 - 0.13 * i))
	var wool: StandardMaterial3D = NightStage.paint(Color("33507a"))
	for i: int in 9:
		var fold: BoxMesh = BoxMesh.new()
		fold.size = Vector3(0.262, 0.06 + 0.02 * sin(i * 2.3), 0.02)
		fold.material = wool
		_piece(over, fold, Vector3(-1.0 + 0.25 * i, 0.215, -0.5 - 0.02 * (i % 2)))


func _piece(under: Node3D, mesh: Mesh, at: Vector3) -> void:
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = mesh
	under.add_child(piece)
	piece.position = at


func _process(delta: float) -> void:
	if stage == null or _gone:
		return
	_behind.light_energy = lerpf(0.55, 7.0, stage.storm.flash)
	if clock.step != Clock.Step.DONE:
		clock.advance(delta)
	if clock.step == Clock.Step.COMING and _flashed < FLASHES.size() \
			and clock.elapsed > FLASHES[_flashed]:
		_flashed += 1
		stage.storm.strike(1.9, -9.0)
	if clock.step != _was:
		_was = clock.step
		_changed()
	if clock.step == Clock.Step.LISTENING:
		_walk_about_in_the_kitchen(delta)
	else:
		_move(delta)
	_frost.set_shader_parameter(&"amount", clock.frost)
	if (candle.get_node(^"Flame") as Node3D).visible:
		if clock.candle_lit:
			_gutter()
		else:
			Props.snuff(candle)
			stage.sound(PINCH, -8.0, 0.5)


# Three mugs, one after another. You don't have to see it.
func _walk_about_in_the_kitchen(delta: float) -> void:
	_next_tread -= delta
	if _next_tread <= 0.0:
		_next_tread = randf_range(0.7, 2.1)
		var there: Vector3 = Vector3(randf_range(-0.4, 1.3), 0.0, randf_range(-1.6, -0.6))
		stage.sound_at(HEAVY, there, 4.0, randf_range(0.42, 0.55))
	_next_tick -= delta
	if _next_tick <= 0.0:
		_next_tick = randf_range(0.5, 1.5)
		stage.sound_at(TICK, Vector3(0.5, 0.8, -0.3), -8.0, randf_range(1.7, 2.6))


func _changed() -> void:
	match clock.step:
		Clock.Step.COMING:
			_shape.position = place.way_in[0]
			_shape.show()
			stage.lull(-20.0, 3.0)
		Clock.Step.TURNED:
			stage.voice.cue(&"the_candle", 2.6)
			stage.notice.ask("Pinch out the candle")
		Clock.Step.PASSING:
			stage.notice.clear()
		Clock.Step.STILL:
			_shape.hide()
			stage.lull(-42.0, 1.5)
		Clock.Step.FOUND:
			_find_you()
		Clock.Step.DONE:
			over.emit()


# It was never gone. The lightning shows it, down on the boards with you.
func _find_you() -> void:
	_shape.position = place.found
	_shape.arms_hidden = true
	_shape.unfolding = _shape.REVEAL
	_stooped = 1.0
	_shape.thrown_chest = STOOP
	var gap: Vector3 = place.eye - place.found
	_shape.rotation.y = atan2(-gap.x, -gap.z)
	# Its mask square to your eyes, under the edge of whatever you're under (#995).
	_shape.stare_at = to_global(place.eye)
	_shape.stare = 1.0
	_shape.show()
	# Just enough to see that it is looking at you.
	var glint: OmniLight3D = OmniLight3D.new()
	glint.light_color = COLD
	glint.light_energy = 0.55
	glint.omni_range = 1.6
	glint.light_volumetric_fog_energy = 0.0
	add_child(glint)
	glint.position = place.eye + Vector3(0, -0.12, 0)
	stage.sound_at(NightStage.BOARD, place.found, 5.0, 0.42)
	stage.storm.strike(0.9, -6.0, true)
	# It looks at you first.
	await stage.wait(0.7)
	if _gone or clock.step != Clock.Step.FOUND:
		return
	stage.sound_at(SCREAM, place.found + Vector3.UP * 0.5, 5.0)
	await stage.wait(1.5)
	if not _gone:
		stage.jolt(0.05)


# The flame leans away and turns blue as the frost comes up to it.
func _gutter() -> void:
	var glow: OmniLight3D = candle.get_node(^"Glow") as OmniLight3D
	var beat: float = sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0047)
	glow.light_energy = lerpf(0.75, 0.3, clock.frost) * (1.0 + 0.12 * beat)
	glow.light_color = Color("ffb566").lerp(Color("9cc4ff"), smoothstep(0.5, 1.0, clock.frost))
	Props.trouble(candle, lerpf(1.0, 0.45, clock.frost), smoothstep(0.4, 1.0, clock.frost),
			0.8 * clock.frost + 0.1 * beat)


## How far along [param way] it should be at [param t], from 0 to 1.
static func along(way: PackedVector3Array, t: float) -> Vector3:
	var whole: float = 0.0
	for i: int in range(1, way.size()):
		whole += way[i].distance_to(way[i - 1])
	var left: float = whole * clampf(t, 0.0, 1.0)
	for i: int in range(1, way.size()):
		var span: float = way[i].distance_to(way[i - 1])
		if left <= span:
			return way[i - 1].lerp(way[i], left / maxf(span, 0.001))
		left -= span
	return way[-1]


func _place_now() -> Vector3:
	match clock.step:
		Clock.Step.COMING:
			return along(place.way_in, 0.94 * clock.elapsed / (Clock.COMING_SECONDS * 0.92))
		Clock.Step.TURNED:
			return along(place.way_in, 0.94 + 0.06 * clock.frost)
		Clock.Step.PASSING:
			return along(place.way_on, clock.elapsed / (Clock.PASSING_SECONDS * 0.85))
	return _shape.position


func _move(delta: float) -> void:
	var goal: Vector3 = _place_now()
	var gap: float = _shape.position.distance_to(goal)
	var before: Vector3 = _shape.position
	var turned: bool = clock.step == Clock.Step.TURNED
	var found: bool = clock.step >= Clock.Step.FOUND
	# Down on its hands it has other things to do than twitch.
	_gait.advance(delta, gap > 0.12, 0.35 if turned else (0.2 if found else 1.0))
	# Far behind, it makes up the ground between one look and the next.
	_shape.position = before.move_toward(goal, delta * _gait.pace * clampf(gap, 1.0, 3.0))
	_carried += before.distance_to(_shape.position)
	# Once it has heard the shout, its head is that turn's to move.
	if not _gone:
		_shape.thrown_head = _gait.head
	_shape.thrown_chest = _gait.chest + STOOP * _stooped
	_shape.thrown_hands = _gait.hands
	_shape.thrown_knees = _gait.knees
	_shape.thrown_feet = _gait.feet
	# Once it has turned to you, the mask stays on your eyes.
	_shape.stare_at = to_global(place.eye)
	if not _gone:
		_shape.stare = move_toward(_shape.stare, 1.0 if turned or found else 0.0, delta * 2.0)
	if found:
		return
	# It looks where it is going, and then at what is warm.
	var towards: Vector3 = place.eye if turned or gap < 0.12 else goal
	if _gait.pace > 0.0 or turned:
		Lurker.walk(_shape, to_global(towards), _gait.pace > 0.0)
	else:
		_shape.velocity = Vector3.ZERO
	_shape.unfolding = move_toward(_shape.unfolding, _shape.REVEAL if turned else 0.0,
			delta * _shape.REVEAL / (UNFOLD_SECONDS if turned else 1.6))
	_stooped = move_toward(_stooped, 0.55 if turned else 0.0, delta / UNFOLD_SECONDS)
	_next_tick -= delta
	if turned and clock.candle_lit and _next_tick <= 0.0:
		_next_tick = randf_range(0.25, 0.7)
		stage.sound_at(TICK, place.frost, -15.0, randf_range(1.9, 2.8))


# Each lurch ends in one step, and they never come when you expect them.
func _put_foot_down() -> void:
	if _carried < 0.05:
		return
	_carried = 0.0
	stage.sound_at(HEAVY, _shape.position, -1.0, randf_range(0.46, 0.6))


## Somebody outside has shouted. It turns its head to hear.
func hear() -> void:
	_gone = true
	# Hidden only for the close look at its mask: it leaves with them.
	_shape.arms_hidden = false
	# Out from behind it as its head swings, not there all at once.
	_shape.arms_out = 0.0
	create_tween().tween_property(_shape, "arms_out", 1.0, 0.25)
	stage.sound_at(CRACK, _shape.position + Vector3(0, 0.6, 0), 0.0, 0.8)
	# One turn towards the voice, quick, and slow enough at each end to watch the mask go.
	var turn: Tween = create_tween().set_parallel() \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_property(_shape, "stare", 0.0, TURN_SECONDS)
	turn.tween_property(_shape, "thrown_head", Vector3(1.35, 0.1, 0.5), TURN_SECONDS)
	_behind.light_color = TORCH
	create_tween().tween_property(_behind, "light_energy", 3.0, 0.8)


## And comes apart, into the fog it was made of.
func dissolve() -> void:
	await _shape.come_apart()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and clock.step >= Clock.Step.COMING \
			and clock.step < Clock.Step.STILL and clock.pinch():
		get_viewport().set_input_as_handled()
		stage.notice.clear()
