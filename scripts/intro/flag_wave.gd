extends Node3D
## The twins' flag in your hands as the Returners tie up (#952). Press to wave it
## over your head, and somebody aboard waves back. It never holds the arrival up:
## the launch comes in on its own, waved at or not.

signal done

const Landing = preload("res://scripts/intro/landing.gd")
const PROMPT: PackedScene = preload("res://ui/cutscene_prompt.tscn")
const CLOTH: PackedScene = preload("res://data/keepsakes/twins_flag_model.tscn")
const SOUND: AudioStream = preload("res://assets/audio/combat/cloth1.ogg")
const READY: StringName = &"Flag_Ready"
const WAVE: StringName = &"Flag_Wave"
const WORDS: String = "Wave your flag"
## How long the launch takes to come in, and how long it's seen tied up, in seconds.
const SAIL_SECONDS: float = 6.0
const BERTHED_SECONDS: float = 0.9
## Two swings each way.
const WAVE_SECONDS: float = 2.2
## How thick the bunched corner of the flag is in your fist, as a radius.
const HEM: float = 0.008
## The picture has a clear margin round the cloth: the share of it the cloth
## spans, and how far above its middle the cloth's top corners are, in widths.
const PAINTED_WIDTH: float = 0.954
const PAINTED_TOP: float = 0.277

## How many times you've waved it.
var waves: int = 0

var _landing: Landing
var _player: Player3D
var _clem: Crewmate
var _model: CharacterModel
var _cloth: Node3D
var _fists: Array[HandClasp] = []
var _prompt: CutscenePrompt
var _camera: Camera3D
var _previous: Camera3D
var _time: float = 0.0
var _waving: float = 0.0
var _over: bool = false


func begin(landing: Landing, player: Player3D, clem: Crewmate) -> void:
	_landing = landing
	_player = player
	_clem = clem
	_model = player.get_node_or_null(^"Model/Character") as CharacterModel
	landing.begin_sail_in()
	var berth: Vector3 = landing.berth()
	player.face_towards(berth)
	clem.face_towards(berth)
	player.reset_physics_interpolation()
	clem.reset_physics_interpolation()
	player.set_physics_process(false)
	if _model != null and _model.direct(READY, &"loop"):
		_cloth = CLOTH.instantiate() as Node3D
		_both_sides(_cloth)
		# It moves with the fingers every frame: smoothing between physics ticks
		# would draw it behind them.
		_cloth.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_cloth)
		_take_the_corners()
		# Hung once the fingers are where this frame has them, never a frame late.
		_model.skeleton.skeleton_updated.connect(_hang)
		_hang()
	_previous = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.fov = 48.0
	add_child(_camera)
	var back: Vector3 = (player.global_position - berth).slide(Vector3.UP).normalized()
	var side: Vector3 = back.cross(Vector3.UP)
	# Close over your shoulder, clear of the crowd's hats, with the launch beyond.
	_camera.global_position = player.global_position + back * 1.5 + side * 1.0 + Vector3.UP * 2.1
	_camera.look_at(player.global_position.lerp(berth, 0.5) + Vector3.UP * 0.9)
	_camera.make_current()
	_prompt = PROMPT.instantiate() as CutscenePrompt
	_prompt.delay_seconds = 0.4
	add_child(_prompt)
	_prompt.show_prompt(WORDS, true)


## Ties the launch up and puts the flag away, however far it had got.
func finish() -> void:
	if _over:
		return
	_over = true
	set_process(false)
	set_process_input(false)
	_landing.tie_up()
	for fist: HandClasp in _fists:
		if is_instance_valid(fist):
			fist.queue_free()
	_fists.clear()
	if is_instance_valid(_player):
		_player.set_physics_process(true)
		if _model != null:
			_model.release_pose()
	if is_instance_valid(_previous):
		_previous.make_current()
	queue_free()


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	wave()


## One wave, unless one is still going round.
func wave() -> void:
	if _over or _waving > 0.0:
		return
	_waving = WAVE_SECONDS
	waves += 1
	_prompt.hide_prompt()
	if _model != null:
		_model.direct(WAVE, &"loop")
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = SOUND
	sound.bus = Ambience.BUS
	sound.volume_db = -8.0
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	_landing.wave_back()


func _process(delta: float) -> void:
	_time += delta
	_landing.sail_in(smoothstep(0.0, SAIL_SECONDS, _time))
	if _waving > 0.0:
		_waving -= delta
		if _waving <= 0.0 and _model != null:
			_model.direct(READY, &"loop")
	if _time >= SAIL_SECONDS + BERTHED_SECONDS and _waving <= 0.0:
		finish()
		done.emit()


# A fist closed on each top corner, the left one first.
func _take_the_corners() -> void:
	for left: bool in [true, false]:
		var corner: Marker3D = Marker3D.new()
		add_child(corner)
		var fist: HandClasp = HandClasp.close_on(_model, left, corner, HEM)
		if fist == null:
			return
		fist.amount = 0.0
		_fists.append(fist)


# By its top corners, inside your two closed fists.
func _hang() -> void:
	if _cloth == null or _fists.size() < 2:
		return
	var left: Vector3 = _fists[0].pinch_point()
	var right: Vector3 = _fists[1].pinch_point()
	var across: Vector3 = right - left
	var wide: float = across.length()
	if wide < 0.05:
		return
	var x: Vector3 = across / wide
	var z: Vector3 = x.cross(Vector3.UP).normalized()
	var y: Vector3 = z.cross(x)
	# The painted cloth is as wide as your fists are apart, and hangs from them.
	var picture: float = wide / PAINTED_WIDTH
	_cloth.global_transform = Transform3D(Basis(x * picture, y * picture, z),
			(left + right) / 2.0 - y * picture * PAINTED_TOP)


func _both_sides(cloth: Node3D) -> void:
	var mesh: MeshInstance3D = cloth.get_node(^"Cloth") as MeshInstance3D
	var paint: StandardMaterial3D = mesh.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = paint
