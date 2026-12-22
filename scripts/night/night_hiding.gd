extends Node3D
## Under Nell's table with one candle (#834). [code]HidingClock[/code] decides
## what the thing does; this shows it, and only from under the table: how it
## stands, the mugs going cold, the frost on the floor and the steps. There is no
## leaning out for a better look. All the player can do is put the candle out, and
## nothing here can fail.

signal over

const NightStage = preload("res://scripts/night/night_stage.gd")
const Clock = preload("res://scripts/night/hiding_clock.gd")
const Props = preload("res://scripts/night/night_props.gd")
const Lurker = preload("res://scripts/night/night_lurker.gd")
const FROST: Shader = preload("res://shaders/floor_frost.gdshader")
const HEAVY: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
const TICK: AudioStream = preload("res://assets/audio/combat/glass_002.ogg")
const PINCH: AudioStream = preload("res://assets/audio/ui/click_002.wav")

## Under the table, looking at the front door.
const UNDER: Array[Vector3] = [Vector3(0.5, 0.47, 0.62), Vector3(0.42, 0.3, -1.2)]
const DOOR: Vector3 = Vector3(0.7, 0, -3.3)
const SEEN_FROM: float = 1.05
## It walks upright, like anybody. Once it wants the candle it comes down on its
## hands, over this many seconds.
const UNFOLD_SECONDS: float = 7.0

var clock: Clock = Clock.new()
var stage: NightStage
var mugs: Array[Node3D] = []
var steam: Array[CPUParticles3D] = []
var candle: Node3D
var _shape: Lurker.Hollow
var _frost: ShaderMaterial
var _next_step: float = 0.0
var _next_tick: float = 0.0
var _was: Clock.Step = Clock.Step.COMING


func begin() -> void:
	_shape = Lurker.make(self)
	_shape.position = DOOR
	_shape.rotation.y = PI
	var floor_frost: MeshInstance3D = MeshInstance3D.new()
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(2.6, 2.5)
	_frost = ShaderMaterial.new()
	_frost.shader = FROST
	sheet.material = _frost
	floor_frost.mesh = sheet
	floor_frost.position = Vector3(0.45, 0.034, -1.18)
	add_child(floor_frost)
	stage.peer(UNDER[0], UNDER[1], 62.0, Vector2(28, 12))


func _process(delta: float) -> void:
	if stage == null or clock.step == Clock.Step.DONE:
		return
	clock.advance(delta)
	if clock.step != _was:
		_was = clock.step
		_changed()
	_move(delta)
	_frost.set_shader_parameter(&"amount", clock.frost)
	for i: int in mugs.size():
		var cold: float = clock.cold(i)
		steam[i].emitting = cold < 0.25
		Props.chill(mugs[i], cold)
	if candle.get_node(^"Flame").get(&"visible"):
		if clock.candle_lit:
			_gutter()
		else:
			Props.snuff(candle)
			stage.sound(PINCH, -8.0, 0.5)


func _changed() -> void:
	match clock.step:
		Clock.Step.TURNED:
			stage.voice.cue(&"the_candle", 2.6)
			stage.notice.show_text("Interact: pinch out the candle", 9.0, true)
		Clock.Step.PASSING:
			stage.notice.clear()
		Clock.Step.STILL:
			stage.lull(-42.0, 1.5)
		Clock.Step.BOARD:
			# It was never gone. A board gives, close enough to touch.
			stage.sound_at(NightStage.BOARD, Vector3(1.0, 0.0, 0.7), 5.0, 0.42)
		Clock.Step.DONE:
			over.emit()


# The flame leans away and turns blue as the frost comes up to it.
func _gutter() -> void:
	var glow: OmniLight3D = candle.get_node(^"Glow") as OmniLight3D
	var beat: float = sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0047)
	glow.light_energy = lerpf(0.75, 0.3, clock.frost) * (1.0 + 0.12 * beat)
	glow.light_color = Color("ffb566").lerp(Color("9cc4ff"), smoothstep(0.5, 1.0, clock.frost))
	Props.trouble(candle, lerpf(1.0, 0.45, clock.frost), smoothstep(0.4, 1.0, clock.frost),
			0.8 * clock.frost + 0.1 * beat)


# Where it stands: the door, along the far side of the table past each mug, then
# round the end towards whoever is still giving off warmth.
func _place_now() -> Vector3:
	match clock.step:
		Clock.Step.COMING:
			return DOOR.lerp(_by_mug(0), smoothstep(0.1, 1.0,
					clock.elapsed / Clock.COMING_SECONDS))
		Clock.Step.MUGS:
			return _by_mug(clock.mug_now())
		Clock.Step.TURNED:
			return _by_mug(2).lerp(Vector3(0.7, 0, -SEEN_FROM + 0.22), clock.frost)
		Clock.Step.PASSING:
			# Someone who put the light out hears it go by at arm's length. If it
			# had to put the light out itself, it goes by much closer.
			var round_by: float = 1.9 if clock.pinched else 1.62
			var t: float = clock.elapsed / Clock.PASSING_SECONDS
			return Vector3(lerpf(0.9, round_by, smoothstep(0.0, 0.35, t)), 0,
					lerpf(-SEEN_FROM - 0.1, 2.6, smoothstep(0.1, 1.0, t)))
	return Vector3(1.4, 0, 2.6)


func _by_mug(i: int) -> Vector3:
	return Vector3(mugs[clampi(i, 0, mugs.size() - 1)].position.x, 0, -SEEN_FROM - 0.12)


func _move(delta: float) -> void:
	var goal: Vector3 = _place_now()
	var gap: float = _shape.position.distance_to(goal)
	_shape.position = _shape.position.move_toward(goal, delta * 0.85)
	# It looks where it is going, and then down at what is warm.
	# From mug to mug it only sidles, so its back is never turned to you.
	var sidling: bool = clock.step == Clock.Step.MUGS or clock.step == Clock.Step.TURNED
	var towards: Vector3 = _shape.position + Vector3.BACK if sidling or gap < 0.12 else goal
	Lurker.walk(_shape, to_global(towards), gap > 0.12)
	var down: bool = clock.step == Clock.Step.TURNED
	_shape.unfolding = move_toward(_shape.unfolding, _shape.REVEAL if down else 0.0,
			delta * _shape.REVEAL / (UNFOLD_SECONDS if down else 1.6))
	_next_step -= delta
	if gap > 0.12 and _next_step <= 0.0:
		_next_step = 1.15
		stage.sound_at(HEAVY, _shape.position, -4.0, randf_range(0.52, 0.58))
	_next_tick -= delta
	if (clock.step == Clock.Step.MUGS or (clock.step == Clock.Step.TURNED and clock.candle_lit)) \
			and _next_tick <= 0.0:
		_next_tick = randf_range(0.25, 0.7)
		stage.sound_at(TICK, Vector3(_shape.position.x, 0.8, -0.5), -17.0, randf_range(1.9, 2.8))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and clock.step >= Clock.Step.MUGS and clock.pinch():
		get_viewport().set_input_as_handled()
		stage.notice.clear()
