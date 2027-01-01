extends Node3D
## Isolated opening rehearsal. The story's later flag sighting and saves stay untouched.

signal telescope_opened

const Watch = preload("res://scripts/first_voyage/summit_watch.gd")
const SHUT: String = "res://assets/third_party/elevenlabs/quay/spyglass_shut.ogg"
const SIGHTED: String = "res://assets/third_party/elevenlabs/quay/sighting.ogg"
const HALO: Shader = preload("res://shaders/beacon_halo.gdshader")
const HOME: String = "res://scenes/prototype/first_voyage/home.tscn"
const BeaconMatch = preload("res://scripts/first_voyage/beacon_match.gd")
const Lens = preload("res://scripts/intro/spyglass_lens.gd")
const VoyageRun = preload("res://scripts/first_voyage/island.gd")
const Departure = preload("res://scripts/first_voyage/summit_departure.gd")
const BOX: PackedScene = preload("res://ui/dialogue_box.tscn")
const OPEN: String = "res://assets/third_party/elevenlabs/quay/spyglass_open.ogg"
## How much of the loading bar is filled once the files are read, and once the island is
## in the tree. What the voyage adds to it is the rest.
const READ: float = OpeningFlow.LOADED
const ISLAND_IN: float = 0.8
const CLICK: AudioStream = preload("res://assets/audio/combat/beltHandle1.ogg")

var at_nest: bool = false
## The credit and the legend. They play once the island is ready, so nothing holds them up.
var cards: Overture = Overture.new()
## Art read before this opened, kept until the island has it (see [OpeningFlow]).
var read_ahead: SceneArt = null
var glass: Camera3D
var looking: bool = false
var resume_walk: bool = false
var watch_state: Watch = Watch.new()
var _clem: Person
var _lens: Lens
var _prompt: Label
var _cutter: FarShip
var _flagship: FarShip
var _beacon: Node3D
var _hills: Node3D
var voyage: VoyageRun
var departure: Departure
var _fade: Tween
var _last_click: float = 1.0
var _view: CanvasLayer
var _cover: ColorRect
var _words: DialogueBox
var _angle: Vector2
var _target: Vector2
var _zoom: float = 1.0
var _magnification: float = 1.0
var _previous_mouse: Input.MouseMode
var _watch: BuildWatch = null
var _art: SceneArt = null
# The island's own modes, while it rests under the film.
var _resting: Dictionary[Node, Node.ProcessMode] = {}


func _ready() -> void:
	if voyage == null:
		voyage = VoyageRun.new()
		departure = Departure.new()
	_previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var loading: CanvasLayer = CanvasLayer.new()
	loading.layer = 110
	add_child(loading)
	var painting: VoyageLoading = VoyageLoading.new()
	loading.add_child(painting)
	add_child(cards)
	if not resume_walk:
		BeaconMatch.extend_last_card(cards)
	# The flow's own bar had got this far.
	var from: float = READ if read_ahead != null else 0.0
	painting.progress = from
	var error: Error = ResourceLoader.load_threaded_request(HOME)
	if error != OK:
		push_error("Could not request the island")
		return
	var progress: Array = []
	while ResourceLoader.load_threaded_get_status(HOME, progress) == \
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var share: float = progress[0] if not progress.is_empty() else 0.0
		painting.progress = maxf(from, share * READ * 0.5)
		await get_tree().process_frame
	var scene: PackedScene = ResourceLoader.load_threaded_get(HOME) as PackedScene
	if scene == null:
		push_error("Could not load the island")
		return
	await _read_art(scene, painting)
	# With every file read already, nothing has waited yet. The loading screen must be drawn
	# once before the build: in the frames drawn from inside that, nothing new is.
	for _drawn: int in 2:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var world: ReefWaters = scene.instantiate() as ReefWaters
	_prepare(world)
	_watch = BuildWatch.new(get_tree().root, func(share: float, delta: float) -> void:
		if share < 1.0:
			painting.progress = lerpf(READ, ISLAND_IN, share)
		else:
			# Nobody knows how much the voyage has yet to make, so it only nears the end.
			painting.progress = lerpf(painting.progress, 1.0, 1.0 - exp(-delta * 0.2)))
	_watch.watch(world)
	_watch.watch_what_it_makes()
	add_child(world)
	add_child(voyage)
	await voyage.island_ready
	_art = null
	read_ahead = null
	if resume_walk:
		cards.queue_free()
		departure.talk.free()
		departure.free()
		voyage.begin_walk()
		_watch.settle()
		loading.queue_free()
		return
	_frame()
	add_child(departure)
	departure.stage(voyage, glass, _words)
	var match_cut: BeaconMatch = BeaconMatch.new()
	add_child(match_cut)
	var eye: Vector3 = voyage.hut.lookout_eye() if at_nest else BeaconMatch.EYE
	match_cut.set_up(cards, glass, world, eye)
	match_cut.brass_heard.connect(_brass)
	match_cut.island_needed.connect(_wake_the_island)
	_watch.settle()
	# The island's first frames take seconds, so they go under the loading screen too.
	await FrameSettle.wait(get_tree())
	if not is_inside_tree():
		return
	cards.go_on()
	if not cards.is_over:
		_rest_the_island(world)
		loading.hide()
		cards.begin()
		await cards.finished
		_wake_the_island()
	var matched: bool = match_cut.matched
	if not matched:
		_cover.show()
	await match_cut.follow_brig(at_nest)
	match_cut.queue_free()
	await FrameSettle.wait(get_tree())
	loading.queue_free()
	cards.queue_free()
	_open(world, matched)


# What the island's nodes would otherwise read one file at a time, with the game stopped.
func _read_art(scene: PackedScene, painting: VoyageLoading) -> void:
	if Seeding.is_on() or ThirdPartyModel.reads_at_once:
		return
	_art = SceneArt.new()
	_art.start(SceneArt.named_in(scene))
	while is_inside_tree() and not _art.is_done():
		painting.progress = maxf(painting.progress, READ * (0.5 + 0.5 * _art.progress()))
		await get_tree().process_frame


# Running and drawing an island nobody can see would take the film's smoothness.
func _rest_the_island(world: ReefWaters) -> void:
	for part: Node in [world, voyage]:
		_resting[part] = part.process_mode
		part.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.disable_3d = true


func _wake_the_island() -> void:
	if _resting.is_empty():
		return
	for part: Node in _resting:
		part.process_mode = _resting[part]
	_resting.clear()
	get_tree().root.disable_3d = false


func _brass() -> void:
	_cover.hide()
	if ResourceLoader.exists(OPEN):
		_play(load(OPEN) as AudioStream, -4.0)


func _exit_tree() -> void:
	# Left part way, or whatever comes next would be neither drawn nor able to hear a key.
	if _watch != null:
		_watch.settle()
	_wake_the_island()
	if _art != null:
		_art.finish()
	Input.mouse_mode = _previous_mouse


func _prepare(world: ReefWaters) -> void:
	voyage.prepare(world)
	voyage.continue_voyage = false
	voyage.book.prefix = "user://first_voyage_summit"
	(world.get_node("SoundBed") as SoundBed).hush = 0.0 if resume_walk else 1.0
	world.walk.player.controls_enabled = false


func _frame() -> void:
	glass = Camera3D.new()
	# The glass follows the eye every drawn frame, just like the ships.
	glass.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(glass)
	glass.far = 1200.0
	glass.make_current()
	_view = CanvasLayer.new()
	_view.layer = 80
	add_child(_view)
	_lens = Lens.new()
	_view.add_child(_lens)
	_lens.hide_hint()
	_words = BOX.instantiate() as DialogueBox
	_view.add_child(_words)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_child(_cover)


func _open(world: ReefWaters, matched: bool) -> void:
	# Keep the last optical frame untouched as the player takes control.
	glass.force_update_transform()
	_angle = Vector2(-glass.rotation_degrees.y, -glass.rotation_degrees.x)
	_target = _angle
	_cutter = world.get_node("FarWorld/Ships/ShipTiny") as FarShip
	_flagship = world.get_node("FarWorld/Ships/ShipRight") as FarShip
	_beacon = world.buoy
	_hills = world.get_node("FarWorld/Isles/ArchRight") as Node3D
	_bow_light()
	_make_prompt()
	_clem = (world.get_node("Islanders/Twin") as Crewmate).person
	var bed: SoundBed = world.get_node("SoundBed") as SoundBed
	create_tween().tween_property(bed, "hush", 0.0, 1.1)
	if not matched and ResourceLoader.exists(OPEN):
		_play(load(OPEN) as AudioStream, -4.0)
	looking = true
	telescope_opened.emit()
	if matched and at_nest:
		_cover.modulate.a = 0.0
	else:
		_fade_to(0.0, 0.75)


func _bow_light() -> void:
	# The cutter's own hull carries the light as it pitches on the waves.
	var lamp: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.22
	var glow: ShaderMaterial = ShaderMaterial.new()
	glow.shader = HALO
	glow.set_shader_parameter(&"strength", 1.6)
	quad.material = glow
	lamp.mesh = quad
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cutter.get_node("Body").add_child(lamp)
	lamp.position = Vector3(0, 0.17, -0.48)
	# The pale sail swallows additive light. Give the lantern a case and a hot wick.
	_lantern_pane(lamp, Vector2(0.092, 0.116), Color("311d15"), 0.012)
	_lantern_pane(lamp, Vector2(0.052, 0.073), Color(6.0, 4.5, 1.6), 0.018)


func _lantern_pane(lamp: Node3D, size: Vector2, colour: Color, offset: float) -> void:
	var pane: MeshInstance3D = MeshInstance3D.new()
	var face: QuadMesh = QuadMesh.new()
	face.size = size
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	paint.disable_fog = true
	paint.albedo_color = colour
	face.material = paint
	pane.mesh = face
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(pane)
	pane.position.x = offset


func _make_prompt() -> void:
	_prompt = Label.new()
	_view.add_child(_prompt)
	InputGlyphs.smooth(_prompt)
	add_to_group(InputGlyphs.USERS)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt.offset_top = -28
	_prompt.offset_bottom = -6
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_override(&"font", Lens.HINT_FONT)
	_prompt.add_theme_font_size_override(&"font_size", 11)
	_prompt.add_theme_color_override(&"font_color", Color("ffe1ae"))
	_prompt.add_theme_color_override(&"font_outline_color", Color("160f0b"))
	_prompt.add_theme_constant_override(&"outline_size", 4)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	refresh_glyphs()


func refresh_glyphs() -> void:
	if not looking:
		_prompt.text = ""
	elif watch_state.can_prompt():
		_prompt.text = "%s  Lower the glass" % InputGlyphs.name_of(&"back")
	elif watch_state.elapsed >= 7.3 and watch_state.line.is_empty():
		var zoom: String = InputGlyphs.name_of(&"zoom_in")
		if InputGlyphs.on_pad():
			zoom = "%s / %s" % [InputGlyphs.trigger_name(false), InputGlyphs.trigger_name(true)]
		_prompt.text = "%s  Look around     %s  Zoom" % [InputGlyphs.name_of(&"look"), zoom]
	else:
		_prompt.text = ""


func _fade_to(alpha: float, seconds: float) -> void:
	if _fade != null:
		_fade.kill()
	_cover.show()
	_fade = create_tween()
	_fade.tween_property(_cover, "modulate:a", alpha, seconds)


func _lower() -> void:
	await _close_lens()
	await _reveal_twins()


func _close_lens() -> void:
	looking = false
	_words.close()
	refresh_glyphs()
	if ResourceLoader.exists(SHUT):
		_play(load(SHUT) as AudioStream, -8.0)
	var iris: Tween = create_tween()
	var optics: ShaderMaterial = _lens.material as ShaderMaterial
	iris.tween_method(func(size: float) -> void:
		optics.set_shader_parameter(&"opening", size), 1.0, 0.025, 0.42) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(0.29).timeout
	_fade_to(1.0, 0.14)
	await _fade.finished
	_lens.hide()


func _reveal_twins() -> void:
	_fade_to(0.0, 0.42)
	await departure.reveal(watch_state.found)
	_view.hide()


func _input(event: InputEvent) -> void:
	if not looking:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back"):
		_lower()
	elif event is InputEventMouseMotion:
		_pan((event as InputEventMouseMotion).screen_relative * 0.022)
	elif event.is_action_pressed(&"zoom_in"):
		_zoom_by(0.15)
	elif event.is_action_pressed(&"zoom_out"):
		_zoom_by(-0.15)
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
	var before: Vector2 = _angle
	var weight: float = 1.0 - exp(-12.0 * delta)
	_angle = _angle.lerp(_target, weight)
	_zoom = lerpf(_zoom, _magnification, weight)
	glass.rotation_degrees = Vector3(-_angle.y, -_angle.x, 0.0)
	glass.fov = BeaconMatch.FIELD / _zoom
	var speed: float = _angle.distance_to(before) / maxf(delta, 0.0001)
	_lens.focus = lerpf(_lens.focus, 1.0 - smoothstep(0.7, 10.0, speed), weight)
	var to_cutter: Vector2 = _offset(_cutter, 6.5)
	var previous: String = watch_state.line
	var found: bool = watch_state.found
	var sight: StringName = _sight(to_cutter) if speed < 4.0 else &""
	watch_state.advance(delta, sight, to_cutter)
	if not found and watch_state.found and ResourceLoader.exists(SIGHTED):
		_play(load(SIGHTED) as AudioStream, -10.0)
	if previous != watch_state.line:
		if watch_state.line.is_empty():
			_words.close()
		else:
			_words.show_line(_clem, watch_state.line, false, false)
	refresh_glyphs()


# Project onto the centre of the round lens in units of its diameter.
func _offset(thing: Node3D, height: float) -> Vector2:
	return _offset_at(thing.global_position + Vector3.UP * height)


func _offset_at(at: Vector3) -> Vector2:
	var point: Vector3 = glass.to_local(at)
	var span: float = -2.0 * point.z * tan(deg_to_rad(glass.fov * 0.5))
	return Vector2(point.x, -point.y) / maxf(0.001, span)


func _sight(cutter: Vector2) -> StringName:
	if cutter.length() < 0.26:
		return &"cutter"
	var tower: Vector2 = _offset(_beacon, 4.6)
	if absf(tower.x) < 0.19 and absf(tower.y) < 0.47:
		return &"beacon"
	if _offset(_flagship, 11.0).length() < 0.28:
		return &"flagship"
	if _offset(_hills, 21.0).length() < 0.34:
		return &"hills"
	# The chain crosses this edge of the view. The opposite end is open fog.
	if _angle.x < -38.0 and absf(_angle.y) < 2.4:
		return &"chain"
	if _angle.x > 13.0 and absf(_angle.y) < 2.6:
		return &"fog"
	return &""


func _pan(amount: Vector2) -> void:
	_target = (_target + amount / _zoom).clamp(Vector2(-44, -4), Vector2(22, 4))


func _zoom_by(amount: float) -> void:
	_magnification = clampf(_magnification + amount, 0.68, 1.65)
	if absf(_magnification - _last_click) >= 0.1:
		_play(CLICK, -18.0)
		_last_click = _magnification


func _play(sound: AudioStream, volume: float) -> void:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.stream = sound
	voice.volume_db = volume
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
