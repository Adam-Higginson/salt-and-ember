extends Node3D
## Isolated opening rehearsal. The story's later flag sighting and saves stay untouched.

signal telescope_opened

const HOME: String = "res://scenes/prototype/first_voyage/home.tscn"
const BeaconMatch = preload("res://scripts/first_voyage/beacon_match.gd")
const Lens = preload("res://scripts/intro/spyglass_lens.gd")
const GullIsland = preload("res://scripts/first_voyage/gulls_rest.gd")
const BOX: PackedScene = preload("res://ui/dialogue_box.tscn")
const OPEN: String = "res://assets/third_party/elevenlabs/quay/spyglass_open.ogg"
const CLICK: AudioStream = preload("res://assets/audio/combat/beltHandle1.ogg")

var cards: Overture = Overture.new()
var glass: Camera3D
var looking: bool = false
var _view: CanvasLayer
var _cover: ColorRect
var _words: DialogueBox
var _angle: Vector2
var _target: Vector2
var _zoom: float = 1.0
var _magnification: float = 1.0
var _previous_mouse: Input.MouseMode


func _ready() -> void:
	_previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var loading: CanvasLayer = CanvasLayer.new()
	loading.layer = 110
	add_child(loading)
	var painting: VoyageLoading = VoyageLoading.new()
	loading.add_child(painting)
	add_child(cards)
	BeaconMatch.extend_last_card(cards)
	cards.begin()
	var error: Error = ResourceLoader.load_threaded_request(HOME)
	if error != OK:
		push_error("Could not request the island")
		return
	var progress: Array = []
	while ResourceLoader.load_threaded_get_status(HOME, progress) == \
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var share: float = progress[0] if not progress.is_empty() else 0.0
		painting.progress = share * 0.5
		await get_tree().process_frame
	var scene: PackedScene = ResourceLoader.load_threaded_get(HOME) as PackedScene
	if scene == null:
		push_error("Could not load the island")
		return
	var world: ReefWaters = scene.instantiate() as ReefWaters
	_prepare(world)
	var watch: BuildWatch = BuildWatch.new(get_tree().root, func(share: float, delta: float) -> void:
		painting.progress = 0.5 + 0.5 * share
		cards.advance(delta))
	watch.watch(world)
	add_child(world)
	watch.built()
	world.set_process(false)
	world.set_physics_process(false)
	var gull: GullIsland = GullIsland.new()
	world.add_child(gull)
	gull.setup(world)
	_frame(world)
	var match_cut: BeaconMatch = BeaconMatch.new()
	add_child(match_cut)
	match_cut.set_up(cards, glass, world)
	match_cut.brass_heard.connect(_brass)
	watch.settle()
	cards.go_on()
	if not cards.is_over:
		loading.hide()
		await cards.finished
	var matched: bool = match_cut.matched
	if not matched:
		_cover.show()
	await match_cut.follow_brig()
	match_cut.queue_free()
	await FrameSettle.wait(get_tree())
	loading.queue_free()
	cards.queue_free()
	_open(world, matched)


func _brass() -> void:
	_cover.hide()
	if ResourceLoader.exists(OPEN):
		_play(load(OPEN) as AudioStream, -4.0)


func _exit_tree() -> void:
	Input.mouse_mode = _previous_mouse


func _prepare(world: ReefWaters) -> void:
	world.hosted = true
	world.title.enabled = false
	world.sibling = null
	(world.get_node("SoundBed") as SoundBed).hush = 1.0
	(world.get_node("EveningLight") as EveningLight).start_step = EveningLight.SUNSET
	for path: String in ["Walk", "Title", "Story", "Rowboat", "Screen", "Hud3D", "Meter",
			"Errand", "ClemComesAlong", "NellsDoor", "CottageDoor", "TwinsPromise",
			"Kitchen", "IslandStorm", "Stew", "BuoyTending", "LanternFlight", "Player",
			"Islanders/Twin/Routine", "Toys", "NetFishing"]:
		var part: Node = world.get_node_or_null(path)
		if part != null:
			part.process_mode = Node.PROCESS_MODE_DISABLED
			if part is CanvasLayer:
				(part as CanvasLayer).hide()
	world.walk.player.hide()
	world.boat.hide()


func _frame(world: ReefWaters) -> void:
	var stand: Node3D = world.get_node("SummitLookout") as Node3D
	glass = Camera3D.new()
	# The glass follows the eye every drawn frame, just like the ships.
	glass.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(glass)
	glass.global_position = stand.global_position + Vector3(-0.3, 1.45, -1.2)
	glass.fov = 10.0
	glass.far = 1200.0
	glass.make_current()
	_view = CanvasLayer.new()
	_view.layer = 80
	add_child(_view)
	var lens: Lens = Lens.new()
	_view.add_child(lens)
	lens.hide_hint()
	_words = BOX.instantiate() as DialogueBox
	_view.add_child(_words)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_cover)


func _open(world: ReefWaters, matched: bool) -> void:
	# Aim at the live brig, even when slow loading or a skip changed its position.
	var ship: FarShip = world.get_node("FarWorld/Ships/ShipLeft") as FarShip
	glass.look_at(ship.global_position + Vector3.UP * 9.0)
	glass.force_update_transform()
	_angle = Vector2(-glass.rotation_degrees.y, -glass.rotation_degrees.x)
	_target = _angle
	var clem: Person = (world.get_node("Islanders/Twin") as Crewmate).person
	var bed: SoundBed = world.get_node("SoundBed") as SoundBed
	create_tween().tween_property(bed, "hush", 0.0, 1.1)
	if not matched and ResourceLoader.exists(OPEN):
		_play(load(OPEN) as AudioStream, -4.0)
	looking = true
	telescope_opened.emit()
	var reveal: Tween = create_tween()
	reveal.tween_property(_cover, "modulate:a", 0.0, 0.75)
	reveal.tween_callback(_words.show_line.bind(clem, "Six.", false, false))
	reveal.tween_interval(1.65)
	reveal.tween_callback(_words.close)
	reveal.tween_interval(0.6)
	reveal.tween_callback(_words.show_line.bind(
			clem, "Hang on… Can you see the little one?", false, false))
	reveal.tween_interval(3.6)
	reveal.tween_callback(_words.close)


func _input(event: InputEvent) -> void:
	if not looking:
		return
	if event is InputEventMouseMotion:
		_pan((event as InputEventMouseMotion).screen_relative * 0.022)
	elif event.is_action_pressed(&"zoom_in"):
		_zoom_by(0.15)
		_play(CLICK, -18.0)
	elif event.is_action_pressed(&"zoom_out"):
		_zoom_by(-0.15)
		_play(CLICK, -18.0)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not looking:
		return
	var stick: Vector2 = Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	if stick.is_zero_approx():
		stick = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_pan(stick * delta * 15.0)
	for pad: int in Input.get_connected_joypads():
		var pressure: float = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) \
				- Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT)
		if absf(pressure) > 0.12:
			_zoom_by(pressure * delta * 0.8)
	var weight: float = 1.0 - exp(-12.0 * delta)
	_angle = _angle.lerp(_target, weight)
	_zoom = lerpf(_zoom, _magnification, weight)
	glass.rotation_degrees = Vector3(-_angle.y, -_angle.x, 0.0)
	glass.fov = 10.0 / _zoom


func _pan(amount: Vector2) -> void:
	_target = (_target + amount / _zoom).clamp(Vector2(-38, -3), Vector2(9, 22))


func _zoom_by(amount: float) -> void:
	_magnification = clampf(_magnification + amount, 0.68, 1.65)


func _play(sound: AudioStream, volume: float) -> void:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.stream = sound
	voice.volume_db = volume
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
