extends Node3D
## Under Nell's table with one candle (#834). [code]HidingClock[/code] decides
## what the thing does; this shows it: the shape, the mugs going cold, the frost
## on the floor and the steps. The player leans out to look, or puts the candle
## out. Nothing here can fail.

signal over

const NightStage = preload("res://scripts/night/night_stage.gd")
const Clock = preload("res://scripts/night/hiding_clock.gd")
const FROST: Shader = preload("res://shaders/floor_frost.gdshader")
const HEAVY: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")
const TICK: AudioStream = preload("res://assets/audio/combat/glass_002.ogg")
const PINCH: AudioStream = preload("res://assets/audio/ui/click_002.wav")

## Under the table looking at the front door, and leaning out past its end to
## see the top of it.
const UNDER: Array[Vector3] = [Vector3(0.5, 0.47, 0.62), Vector3(0.42, 0.3, -1.2)]
const OUT: Array[Vector3] = [Vector3(1.62, 1.0, 0.78), Vector3(0.25, 0.9, -0.42)]
const DOOR: Vector3 = Vector3(0.7, 0, -3.3)
const LEAN_SECONDS: float = 0.55
const SEEN_FROM: float = 1.05

var clock: Clock = Clock.new()
var stage: NightStage
var mugs: Array[Node3D] = []
var steam: Array[CPUParticles3D] = []
var candle: Node3D
var _shape: Node3D
var _frost: ShaderMaterial
var _lean: float = 0.0
var _next_step: float = 0.0
var _next_tick: float = 0.0
var _told_lean: bool = false
var _told_candle: bool = false
var _was: Clock.Step = Clock.Step.COMING


func begin() -> void:
	_shape = make_shape()
	add_child(_shape)
	_shape.position = DOOR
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
	_look(delta)
	_move(delta)
	_frost.set_shader_parameter(&"amount", clock.frost)
	for i: int in mugs.size():
		var cold: float = clock.cold(i)
		steam[i].emitting = cold < 0.25
		var glaze: StandardMaterial3D = (mugs[i].get_node(^"Wall") as MeshInstance3D).mesh \
				.surface_get_material(0) as StandardMaterial3D
		var warm: Color = glaze.get_meta(&"warm")
		glaze.albedo_color = warm.lerp(Color("dcecff"), smoothstep(0.1, 1.0, cold) * 0.85)
	if candle.get_node(^"Flame").get(&"visible"):
		if clock.candle_lit:
			_gutter()
		else:
			NightStage.snuff(candle)
			stage.sound(PINCH, -8.0, 0.5)


func _changed() -> void:
	match clock.step:
		Clock.Step.MUGS:
			stage.notice.show_text("Hold forward to lean out", 5.0, true)
			_told_lean = true
		Clock.Step.TURNED:
			stage.voice.cue(&"the_candle", 2.6)
			stage.notice.show_text("Interact: pinch out the candle", 9.0, true)
			_told_candle = true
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
	var flame: Node3D = candle.get_node(^"Flame") as Node3D
	var beat: float = sin(Time.get_ticks_msec() * 0.011) * sin(Time.get_ticks_msec() * 0.0047)
	glow.light_energy = lerpf(0.75, 0.3, clock.frost) * (1.0 + 0.12 * beat)
	glow.light_color = Color("ffb566").lerp(Color("9cc4ff"), smoothstep(0.5, 1.0, clock.frost))
	flame.rotation.x = 0.7 * clock.frost + 0.08 * beat
	flame.scale = Vector3.ONE * lerpf(1.0, 0.55, clock.frost)


func _look(delta: float) -> void:
	var wants: bool = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down") \
			.length() > 0.4 and clock.step < Clock.Step.STILL
	var before: float = _lean
	_lean = move_toward(_lean, 1.0 if wants else 0.0, delta / LEAN_SECONDS)
	if _lean == before:
		return
	var eased: float = smoothstep(0.0, 1.0, _lean)
	stage.lean(UNDER[0].lerp(OUT[0], eased), UNDER[1].lerp(OUT[1], eased))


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
			var round_by: float = 1.95 if clock.pinched else 1.5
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
	var bent: float = 0.36 if clock.step == Clock.Step.MUGS and gap < 0.1 else 0.06
	_shape.rotation.x = lerp_angle(_shape.rotation.x, bent, 1.0 - exp(-1.6 * delta))
	_shape.rotation.z = sin(clock.elapsed * 0.7) * 0.025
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


## Never seen whole: a tall dark lean of something, a little lighter at the rim.
static func make_shape() -> Node3D:
	var shape: Node3D = Node3D.new()
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.albedo_color = Color("05070c")
	dark.roughness = 1.0
	dark.rim_enabled = true
	dark.rim = 0.6
	dark.rim_tint = 0.0
	for part: Vector4 in [Vector4(0, 0.62, 0, 0.4), Vector4(0, 1.3, 0.05, 0.33),
			Vector4(0.02, 1.86, 0.2, 0.2)]:
		var bulk: MeshInstance3D = MeshInstance3D.new()
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radius = part.w
		mesh.height = part.w * 3.6
		mesh.material = dark
		bulk.mesh = mesh
		bulk.position = Vector3(part.x, part.y, part.z)
		shape.add_child(bulk)
	return shape
